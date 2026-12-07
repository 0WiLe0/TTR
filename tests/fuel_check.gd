extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/generated.tscn")
	if packed == null:
		push_error("generated scene missing")
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	for _i in 8:
		await process_frame
	var level: Node = world.get_node("Megastructure")
	var body: ReferenceBody = world.get_node("Player")
	level.generate(4242)
	world._bind_player()
	await process_frame
	var cfg = body.fuel_cfg
	cfg.gas_max = 100.0
	cfg.winch_max = 100.0
	cfg.reel_one_per_sec = 0.4
	cfg.reel_dual_per_sec = 0.55
	cfg.gas_boost_per_sec = 1.0
	body.restore_kit()
	body.reset_fuel_stats()
	_leave_refuel(body, level)
	var dt := OdmKernel.TICK_DT
	var ticks := 40
	_hook_ready(body, false)
	var gas_before := body.gas
	for _i in ticks:
		body._key_jump = false
		body._apply_hook_movement(1000.0 + float(_i) * 50.0)
	var reel_only := body.fuel_spent_reel
	var expect_reel: float = cfg.reel_one_per_sec * dt * float(ticks)
	if absf(reel_only - expect_reel) > 0.08 or body.fuel_spent_boost > 1e-6:
		push_error("rope-only spend mismatch reel=%s expect=%s boost=%s" % [reel_only, expect_reel, body.fuel_spent_boost])
		quit(1)
		return
	if absf(body.gas - gas_before) > 1e-6:
		push_error("reel spent gas")
		quit(1)
		return
	body.restore_kit()
	body.reset_fuel_stats()
	body.velocity = Vector3.ZERO
	_hook_ready(body, false)
	for _i in ticks:
		body._key_jump = true
		body._apply_hook_movement(2000.0 + float(_i) * 50.0)
	var expect_boost: float = cfg.gas_boost_per_sec * dt * float(ticks)
	if absf(body.fuel_spent_boost - expect_boost) > 0.12:
		push_error("boost spend mismatch %s vs %s" % [body.fuel_spent_boost, expect_boost])
		quit(1)
		return
	if body.fuel_spent_reel <= 0.0:
		push_error("boost path must still spend winch")
		quit(1)
		return
	body.gas = 0.0
	body.winch = 100.0
	body.reset_fuel_stats()
	body.velocity = Vector3.ZERO
	_hook_ready(body, false)
	var winch_before := body.winch
	body._key_jump = true
	body._apply_hook_movement(2100.0)
	if body.fuel_spent_boost > 1e-6:
		push_error("empty gas spent boost")
		quit(1)
		return
	if body.winch >= winch_before:
		push_error("empty gas should still reel")
		quit(1)
		return
	body.restore_kit()
	body.reset_fuel_stats()
	body.velocity = Vector3.ZERO
	_hook_ready(body, true)
	for _i in ticks:
		body._key_jump = false
		body._apply_hook_movement(3000.0 + float(_i) * 50.0)
	var expect_dual: float = cfg.reel_dual_per_sec * dt * float(ticks)
	if absf(body.fuel_spent_reel - expect_dual) > 0.08:
		push_error("dual reel spend mismatch %s vs %s" % [body.fuel_spent_reel, expect_dual])
		quit(1)
		return
	body.winch = 0.04
	body.reset_fuel_stats()
	_hook_ready(body, false)
	body.velocity = Vector3(0.4, 0.2, 0.1)
	for _i in 8:
		body._key_jump = false
		body._apply_hook_movement(4000.0 + float(_i) * 50.0)
	if not body.left.ready():
		push_error("empty winch released the hook")
		quit(1)
		return
	if body.winch > 0.0 and body.fuel_spent_reel <= 0.0:
		push_error("exhaustion did not drain remaining winch")
		quit(1)
		return
	body.winch = 0.0
	body.gas = 100.0
	body.reset_fuel_stats()
	body.boost = 1.0
	body.velocity = Vector3(0.5, 0.3, 0.0)
	var before := body.velocity
	body._key_jump = true
	body._apply_hook_movement(5000.0)
	if not body.left.ready() or body.boost >= 1.0:
		push_error("empty winch should keep hook and decay boost")
		quit(1)
		return
	if body.velocity.distance_to(before) > 1e-6:
		push_error("empty winch must not apply reel/boost forces")
		quit(1)
		return
	body.left.release()
	body.right.release()
	body.winch = 0.0
	body._reeled_tick = false
	for _i in int(cfg.winch_regen_seconds / dt) + 2:
		body._winch_regen_tick()
	if absf(body.winch - cfg.winch_regen_cap) > 0.05:
		push_error("winch regen cap failed %s" % body.winch)
		quit(1)
		return
	body._winch_regen_tick()
	if body.winch > cfg.winch_regen_cap + 0.01:
		push_error("winch regenerated past cap")
		quit(1)
		return
	body.left.release()
	body.right.release()
	body.restore_kit()
	body.reset_fuel_stats()
	body.on_ground = true
	body._key_w = true
	for _i in 24:
		body._vanilla_tick()
	if body.fuel_spent_total > 1e-6:
		push_error("walking spent resources")
		quit(1)
		return
	body._key_w = false
	var pad: Vector3 = level.get_node("Spawn").position
	body.winch = 0.0
	body.gas = 0.0
	body.sim_pos = pad
	body.spawn_point = pad
	body.prev_pos = body.sim_pos
	world._process(0.05)
	if body.winch < cfg.winch_max - 0.01 or body.gas < cfg.gas_max - 0.01:
		push_error("spawn refill failed gas=%s winch=%s" % [body.gas, body.winch])
		quit(1)
		return
	print("FUEL OK reel=", snapped(expect_reel, 0.01), " dual=", snapped(expect_dual, 0.01), " boost=", snapped(expect_boost, 0.01))
	quit(0)


func _leave_refuel(body: ReferenceBody, level: Node) -> void:
	body.sim_pos = level.get_node("Spawn").position + Vector3(40.0, 8.0, 0.0)
	body.prev_pos = body.sim_pos
	body.spawn_point = body.sim_pos


func _hook_ready(body: ReferenceBody, dual: bool) -> void:
	var origin := body.sim_pos + Vector3(0.0, 1.0, 0.0)
	body.left.set_hook(origin + Vector3(0.0, 14.0, 8.0), body._leg(true), 0.0)
	body.left.extending = false
	if dual:
		body.right.set_hook(origin + Vector3(6.0, 12.0, 4.0), body._leg(false), 0.0)
		body.right.extending = false
	else:
		body.right.release()
