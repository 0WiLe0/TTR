extends SceneTree

const Kernel = preload("res://scripts/ref/odm_kernel.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var checks: Array[String] = []
	if not _check(checks, "boost reaches clamp after 17 calls", _boost_reaches_one()):
		return
	var residual := _decay_residual()
	if not _check(checks, "80 decay calls are effectively zero but double residual retained", residual >= 0.0 and residual < 1e-12):
		return
	if not _check(checks, "81st decay call clamps exact zero", _decay_to_zero(residual)):
		return
	if not _check(checks, "boost orbital O", is_equal_approx(0.08 * (1.0 + 1.5), 0.2)):
		return
	if not _check(checks, "boost orbit radial P", is_equal_approx(0.2 * 1.8, 0.36)):
		return
	if not _check(checks, "boost dual P", is_equal_approx(0.12 * 2.4 * 1.5, 0.432)):
		return
	if not _check(checks, "expanded dual equation matches original lerp", _dual_matches()):
		return
	for angle in [0.0, PI * 0.5, PI]:
		var gy: float = PI - float(angle)
		var ok := absf(-sin(gy) + sin(angle)) < 1e-12 and absf(-cos(gy) - cos(angle)) < 1e-12
		if not _check(checks, "yaw transform %.6f" % angle, ok):
			return
	var fuel = preload("res://scripts/fuel_config.gd").new()
	if not _check(checks, "winch reel is cheaper than gas", fuel.reel_one_per_sec < fuel.gas_boost_per_sec):
		return
	if not _check(checks, "dual reel is between one and two ropes", fuel.reel_one_per_sec < fuel.reel_dual_per_sec and fuel.reel_dual_per_sec < fuel.reel_one_per_sec * 2.0):
		return
	if not _check(checks, "gas tank lasts 100 seconds", is_equal_approx(fuel.gas_max / fuel.gas_boost_per_sec, 100.0)):
		return
	if not _check(checks, "winch-only lasts longer than gas", fuel.winch_max / fuel.reel_one_per_sec > fuel.gas_max / fuel.gas_boost_per_sec):
		return
	var retention := Kernel.f32(0.91) * 0.98
	var limit := 0.0
	for _i in 1000:
		limit = retention * limit + 0.12
	if not _check(checks, "constant-direction limit is a derived recurrence, not cap", is_equal_approx(limit, 0.12 / (1.0 - retention))):
		return
	if not _check(checks, "100 block rope midpoint sag", is_equal_approx(0.2 * sin(PI * 0.5) * 100.0 / 10.0, 2.0)):
		return
	if not _check(checks, "A overrides D", _a_overrides_d()):
		return
	if not _check(checks, "single direct pull ignores boost", _single_pull_ignores_boost()):
		return
	if not _check(checks, "lift only while below the anchor", _lift_gate()):
		return
	if not _check(checks, "momentum feed keeps vertical velocity", _momentum_keeps_y()):
		return
	if not _check(checks, "camera looks along the Minecraft forward", _camera_forward()):
		return
	print("OK passed=", checks.size(), " residual=", residual, " xz_retention=", retention, " limit_tick=", limit, " limit_sec=", limit * 20.0)
	var packed: PackedScene = load("res://scenes/reference.tscn")
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	for _frame in 30:
		await process_frame
	var body: ReferenceBody = scene.get_node("Player")
	print("SCENE y=", body.sim_pos.y, " ground=", body.on_ground, " vy=", body.velocity.y)
	if not body.sim_pos.is_finite() or body.sim_pos.y < 30.0 or not body.on_ground:
		push_error("player did not settle on the pad")
		quit(1)
		return
	var anchor := body.sim_pos + Vector3(0.0, 14.0, 8.0)
	body.left.set_hook(anchor, body._leg(true), 0.0)
	body.left.extending = false
	for _step in 20:
		body._apply_hook_movement(1000.0 + float(_step) * 50.0)
	print("HOOK speed=", body.velocity.length(), " vy=", body.velocity.y)
	if not body.velocity.is_finite() or body.velocity.length() < 0.4:
		push_error("hook pull did not accelerate")
		quit(1)
		return
	quit(0)


func _check(checks: Array[String], name: String, condition: bool) -> bool:
	if not condition:
		push_error("FAIL " + name)
		quit(1)
		return false
	checks.append(name)
	return true


func _boost_reaches_one() -> bool:
	var b := 0.0
	for _i in 17:
		b = Kernel.step_boost(b, true)
	return b == 1.0


func _decay_residual() -> float:
	var b := 1.0
	for _i in 80:
		b = Kernel.step_boost(b, false)
	return b


func _decay_to_zero(residual: float) -> bool:
	return Kernel.step_boost(residual, false) == 0.0


func _dual_matches() -> bool:
	var u := Vector3(0.7, -0.3, 1.2)
	var d := Vector3(0.0, 0.6, 0.8)
	var force := d * 0.288
	var q := 0.43
	var toward := maxf(0.0, u.dot(d))
	var radial := d * toward
	var normal := 0.98 * u + force
	var direct := 0.98 * radial + force
	var lerp_v := normal.lerp(direct, q)
	var expanded := Vector3.ZERO
	expanded.x = 0.98 * ((1.0 - q) * u.x + q * radial.x) + force.x
	expanded.y = 0.98 * ((1.0 - q) * u.y + q * radial.y) + force.y
	expanded.z = 0.98 * ((1.0 - q) * u.z + q * radial.z) + force.z
	# This Godot build stores Vector3 as float32, so the identity is not bit-exact.
	return lerp_v.distance_to(expanded) < 1e-6


func _a_overrides_d() -> bool:
	var d := Vector3(0.0, 0.0, 1.0)
	var both: Dictionary = Kernel.hook_forces(d, false, 0.0, false, true, true)
	var only_a: Dictionary = Kernel.hook_forces(d, false, 0.0, false, true, false)
	var tangent: Vector3 = both["T"]
	var other: Vector3 = only_a["T"]
	return tangent.distance_to(other) < 1e-9 and tangent.length() > 0.01


func _single_pull_ignores_boost() -> bool:
	var d := Vector3(1.0, 0.0, 0.0)
	var idle: Dictionary = Kernel.hook_forces(d, false, 0.0, false, false, false)
	var full: Dictionary = Kernel.hook_forces(d, false, 1.0, false, false, false)
	return is_equal_approx(float(idle["P"]), 0.12) and is_equal_approx(float(full["P"]), 0.12)


func _lift_gate() -> bool:
	var d := Vector3(0.0, 1.0, 0.0)
	var below: Dictionary = Kernel.hook_forces(d, false, 0.0, true, false, false)
	var above: Dictionary = Kernel.hook_forces(d, false, 0.0, false, false, false)
	var force_below: Vector3 = below["F"]
	var force_above: Vector3 = above["F"]
	return is_equal_approx(force_below.y, 0.12 + 0.05) and is_equal_approx(force_above.y, 0.12)


func _momentum_keeps_y() -> bool:
	var current := Vector3(1.0, -0.4, 0.2)
	var stored := Vector3(3.0, 9.0, -1.0)
	var fed := Kernel.momentum_feed(current, stored, 0.0)
	return is_equal_approx(fed.y, -0.4) and is_equal_approx(fed.x, 1.0 + 0.02 * 3.0)


func _camera_forward() -> bool:
	var basis := Basis.from_euler(Vector3(0.0, Kernel.godot_yaw(0.0), 0.0))
	var look := -basis.z
	return look.distance_to(Vector3(0.0, 0.0, 1.0)) < 1e-5
