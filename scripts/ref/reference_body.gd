extends Node3D
class_name ReferenceBody

const FuelConfigScript := preload("res://scripts/fuel_config.gd")
const BackpackScript := preload("res://scripts/backpack.gd")

const STEP_HEIGHT := 0.6

var sim_pos := Vector3.ZERO
var prev_pos := Vector3.ZERO
var velocity := Vector3.ZERO
var on_ground := false
var mc_yaw := 0.0
var mc_pitch := 0.0
var boost := 0.0
var gas := 100.0
var winch := 100.0
var fuel := 100.0
var fuel_cfg = FuelConfigScript.new()
var backpack = BackpackScript.new()
var fuel_spent_total := 0.0
var fuel_spent_boost := 0.0
var fuel_spent_reel := 0.0
var travel_time := 0.0
var travel_distance := 0.0
var fail_reason := ""
var ui_busy := false
var _reeled_tick := false
var momentum := Vector3.ZERO
var has_momentum := false
var last_hook_ms := 0.0
var has_last_hook := false
var was_dual := false
var has_dual_start := false
var dual_start_ms := 0.0
var partial := 0.0
var tilt := 0.0
var prev_tilt := 0.0
var tilt_target := 0.0
var base_fov := 70.0
var mouse_sensitivity := 0.5
var reel_speed := 1.0
var gas_speed := 1.0
var fov_multiplier := 1.0
var prev_fov_multiplier := 1.0
var limb_angle := 0.0
var prev_limb_angle := 0.0
var limb_distance := 0.0
var prev_limb_distance := 0.0
var spawn_point := Vector3.ZERO
var look_target := Vector3.ZERO
var limit_min_y := -28.0
var limit_max_y := 230.0
var limit_radius := 240.0
var tuning_open := false
var debug_visible := true
var warning := ""
var warning_until_ms := 0.0

var left := RefHook.new()
var right := RefHook.new()

var _collision := McCollision.new()
var _camera: Camera3D
var _accum := 0.0
var _shoot_toggle := false
var _flight: AudioStreamPlayer
var _boost_audio: AudioStreamPlayer
var _step_player: AudioStreamPlayer
var _steps: Array[AudioStream] = []
var _step_accum := 0.0
var _step_last := -1
var _was_ground := false
var _fall_time := 0.0
var _fall_wind := 0.0
var _oneshots: Array[AudioStreamPlayer] = []
var _shot_stream: AudioStream
var _attach_stream: AudioStream
var _retract_stream: AudioStream
var _key_a := false
var _key_d := false
var _key_w := false
var _key_s := false
var _key_jump := false
var _key_sneak := false
var _key_sprint := false
var _hold_left := false
var _hold_right := false
var _puffs: Array[Dictionary] = []
var _puff_mesh: ImmediateMesh
var _puff_instance: MeshInstance3D


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = base_fov
	add_child(_camera)
	_collision.setup(get_world_3d().direct_space_state)
	AudioSynth.setup_world_bus()
	_shot_stream = AudioSynth.shot()
	_attach_stream = _load_stream("res://audio/hook_hit.wav", false)
	_retract_stream = _load_stream("res://audio/retract.mp3", false)
	_flight = _loop_player(_load_stream("res://audio/flight.ogg", true))
	_boost_audio = _loop_player(_load_stream("res://audio/boost.ogg", true))
	_step_player = AudioStreamPlayer.new()
	_step_player.bus = AudioSynth.HALL_BUS
	add_child(_step_player)
	for path in ["res://audio/steps/step_01.wav", "res://audio/steps/step_02.wav", "res://audio/steps/step_03.wav", "res://audio/steps/step_04.wav", "res://audio/steps/step_06.wav"]:
		var step := AudioSynth.load_wav_file(path, false)
		if step:
			_steps.append(step)
	for _i in 8:
		var player := AudioStreamPlayer.new()
		player.bus = AudioSynth.HALL_BUS
		add_child(player)
		_oneshots.append(player)
	_puff_instance = MeshInstance3D.new()
	_puff_mesh = ImmediateMesh.new()
	_puff_instance.mesh = _puff_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_puff_instance.material_override = mat
	_puff_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puff_instance.top_level = true
	add_child(_puff_instance)
	var ropes := Node3D.new()
	ropes.name = "Ropes"
	ropes.set_script(load("res://scripts/ref/rope_view.gd"))
	ropes.body = self
	add_child(ropes)
	_aim_at_target()
	restore_kit()


func _load_stream(path: String, looped: bool) -> AudioStream:
	var stream: AudioStream = load(path)
	if stream == null:
		push_error("audio missing: %s" % path)
		return null
	if not looped:
		return stream
	var copy: AudioStream = stream.duplicate()
	if copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
	elif copy is AudioStreamMP3:
		(copy as AudioStreamMP3).loop = true
	elif copy is AudioStreamWAV:
		var wav := copy as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		if wav.loop_end <= wav.loop_begin:
			wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))
	return copy


func _loop_player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = AudioSynth.HALL_BUS
	player.volume_db = linear_to_db(0.01)
	add_child(player)
	return player


func _aim_at_target() -> void:
	var flat := look_target - spawn_point
	flat.y = 0.0
	if flat.length_squared() < 0.001:
		return
	flat = flat.normalized()
	mc_yaw = rad_to_deg(atan2(-flat.x, flat.z))
	var to := (look_target - (spawn_point + Vector3(0.0, OdmKernel.EYE_HEIGHT, 0.0))).normalized()
	mc_pitch = rad_to_deg(-asin(clampf(to.y, -1.0, 1.0)))


func reset_to_spawn() -> void:
	teleport_to_spawn()
	restore_kit()
	reset_fuel_stats()


func teleport_to_spawn() -> void:
	sim_pos = spawn_point
	prev_pos = spawn_point
	velocity = Vector3.ZERO
	on_ground = false
	boost = 0.0
	has_momentum = false
	has_last_hook = false
	was_dual = false
	has_dual_start = false
	left.release()
	right.release()
	left.smoothed_bend = Vector3.ZERO
	right.smoothed_bend = Vector3.ZERO
	warning = ""
	fail_reason = ""
	_step_accum = 0.0
	_was_ground = false
	_fall_time = 0.0
	_fall_wind = 0.0
	if _flight:
		_flight.stop()
	global_position = sim_pos


func visual_feet() -> Vector3:
	return prev_pos.lerp(sim_pos, partial)


func visual_origin(is_left: bool) -> Vector3:
	var yaw := deg_to_rad(mc_yaw)
	var side := 0.3 if is_left else -0.3
	return visual_feet() + Vector3(cos(yaw) * side, 0.6, sin(yaw) * side)


func camera_position() -> Vector3:
	return _camera.global_position


func render_tilt() -> float:
	return lerpf(prev_tilt, tilt, partial)


func render_fov() -> float:
	return base_fov * lerpf(prev_fov_multiplier, fov_multiplier, partial)


func _process(delta: float) -> void:
	if _collision.space == null and get_world_3d():
		_collision.setup(get_world_3d().direct_space_state)
	_accum += delta
	var steps := 0
	while _accum >= OdmKernel.TICK_DT and steps < 5:
		_accum -= OdmKernel.TICK_DT
		_logic_tick()
		steps += 1
	partial = clampf(_accum / OdmKernel.TICK_DT, 0.0, 1.0)
	_apply_camera()
	_update_puffs(delta)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event is InputEventMouseButton:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not tuning_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		var held: bool = event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not tuning_open and not ui_busy
		if event.button_index == MOUSE_BUTTON_LEFT:
			_hold_left = held
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_hold_right = held
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not tuning_open and not ui_busy:
		var scaled := _mouse_scale()
		mc_yaw += event.relative.x * scaled
		mc_pitch += event.relative.y * scaled
		mc_pitch = clampf(mc_pitch, -90.0, 90.0)


func _mouse_scale() -> float:
	var f := mouse_sensitivity * 0.6 + 0.2
	return f * f * f * 8.0 * 0.15


func _logic_tick() -> void:
	prev_pos = sim_pos
	_snapshot_keys()
	_vanilla_tick()
	_odm_tick()
	_camera_tick()
	_fov_tick()
	_wind_tick()
	_footstep_tick()
	_winch_regen_tick()
	travel_time += OdmKernel.TICK_DT
	travel_distance += prev_pos.distance_to(sim_pos)
	fuel = winch
	if sim_pos.y < limit_min_y or sim_pos.y > limit_max_y or Vector2(sim_pos.x, sim_pos.z).length() > limit_radius:
		if get_parent() != null and get_parent().has_method("_fail_raid"):
			fail_reason = "bounds"
		else:
			reset_to_spawn()


func _snapshot_keys() -> void:
	if tuning_open or ui_busy:
		_key_a = false
		_key_d = false
		_key_w = false
		_key_s = false
		_key_jump = false
		_key_sneak = false
		_key_sprint = false
		return
	_key_w = Input.is_physical_key_pressed(KEY_W)
	_key_s = Input.is_physical_key_pressed(KEY_S)
	_key_a = Input.is_physical_key_pressed(KEY_A)
	_key_d = Input.is_physical_key_pressed(KEY_D)
	_key_jump = Input.is_physical_key_pressed(KEY_SPACE)
	_key_sneak = Input.is_physical_key_pressed(KEY_SHIFT)
	_key_sprint = Input.is_physical_key_pressed(KEY_CTRL) and _key_w and not _key_sneak
	if Input.is_physical_key_pressed(KEY_R):
		if get_parent() != null and get_parent().has_method("_fail_raid"):
			fail_reason = "debug"
		else:
			reset_to_spawn()


func _vanilla_tick() -> void:
	if absf(velocity.x) < 0.003:
		velocity.x = 0.0
	if absf(velocity.y) < 0.003:
		velocity.y = 0.0
	if absf(velocity.z) < 0.003:
		velocity.z = 0.0
	var forward := (1.0 if _key_w else 0.0) - (1.0 if _key_s else 0.0)
	var side := (1.0 if _key_a else 0.0) - (1.0 if _key_d else 0.0)
	forward *= 0.98
	side *= 0.98
	if _key_sneak:
		forward *= 0.3
		side *= 0.3
	if on_ground and _key_jump:
		velocity.y = 0.42
		if _key_sprint:
			var yaw := deg_to_rad(mc_yaw)
			velocity.x -= sin(yaw) * 0.2
			velocity.z += cos(yaw) * 0.2
	var slip := 0.6
	var started_on_ground := on_ground
	var speed := 0.02
	if on_ground:
		var attr := 0.1 * (1.3 if _key_sprint else 1.0)
		speed = attr * (0.21600002 / (slip * slip * slip))
	elif _key_sprint:
		speed = 0.025999999
	velocity += OdmKernel.movement_input_to_velocity(Vector3(side, 0.0, forward), speed, mc_yaw)
	var before := sim_pos
	_collide(velocity, _key_sneak and on_ground)
	_update_limbs(sim_pos - before)
	velocity = OdmKernel.vanilla_drag(velocity, started_on_ground, slip)


func _collide(motion: Vector3, sneak_ledge: bool) -> void:
	var hooked := left.ready() or right.ready()
	if hooked or (not on_ground and motion.length() > 0.45):
		_collide_slide(motion, hooked)
		return
	var start := sim_pos
	var moved := _collision.sweep(start, motion)
	if sneak_ledge:
		moved = _sneak_clip(start, motion, moved)
	var hit_x := absf(moved.x - motion.x) > 1e-5
	var hit_z := absf(moved.z - motion.z) > 1e-5
	var hit_down := motion.y < 0.0 and moved.y > motion.y + 1e-5
	var hit_up := motion.y > 0.0 and moved.y < motion.y - 1e-5
	if (hit_x or hit_z) and (on_ground or hit_down) and not sneak_ledge:
		var stepped := _try_step(start, motion)
		if stepped.x * stepped.x + stepped.z * stepped.z > moved.x * moved.x + moved.z * moved.z + 0.000001:
			moved = stepped
			hit_x = absf(moved.x - motion.x) > 1e-5
			hit_z = absf(moved.z - motion.z) > 1e-5
			hit_down = true
			hit_up = false
	sim_pos = start + moved
	if hit_x:
		velocity.x = 0.0
	if hit_z:
		velocity.z = 0.0
	if hit_down:
		velocity.y = 0.0
		on_ground = true
	elif hit_up:
		velocity.y = 0.0
		on_ground = false
	else:
		on_ground = false


func _collide_slide(motion: Vector3, hooked: bool) -> void:
	var result: Dictionary = _collision.slide_move(sim_pos, motion)
	var pos: Vector3 = result["position"]
	var vel: Vector3 = result["velocity"]
	sim_pos = pos
	velocity = vel
	if hooked:
		on_ground = false
	else:
		var grounded: bool = result["grounded"]
		on_ground = grounded
		if on_ground and velocity.y < 0.0:
			velocity.y = 0.0


func _sneak_clip(start: Vector3, motion: Vector3, moved: Vector3) -> Vector3:
	var x := moved.x
	var z := moved.z
	if not _collision.has_support(start + Vector3(x, moved.y, 0.0)):
		x = 0.0
	if not _collision.has_support(start + Vector3(x, moved.y, z)):
		z = 0.0
	return Vector3(x, moved.y, z)


func _try_step(start: Vector3, motion: Vector3) -> Vector3:
	var up := _collision.sweep(start, Vector3(0.0, STEP_HEIGHT, 0.0))
	var raised := start + Vector3(0.0, up.y, 0.0)
	var horiz := _collision.sweep(raised, Vector3(motion.x, 0.0, motion.z))
	var across := raised + Vector3(horiz.x, 0.0, horiz.z)
	var down := _collision.sweep(across, Vector3(0.0, -STEP_HEIGHT, 0.0))
	return Vector3(horiz.x, up.y + down.y, horiz.z)


func _update_limbs(delta_pos: Vector3) -> void:
	prev_limb_angle = limb_angle
	prev_limb_distance = limb_distance
	var distance := Vector2(delta_pos.x, delta_pos.z).length()
	var capped := minf(distance * 4.0, 1.0)
	limb_distance += (capped - limb_distance) * 0.4
	limb_angle += limb_distance


func _odm_tick() -> void:
	var now := Time.get_unix_time_from_system() * 1000.0
	var was_hooked := left.ready() or right.ready()
	left.player_velocity = velocity
	right.player_velocity = velocity
	if tuning_open or ui_busy:
		_hold_left = false
		_hold_right = false
	else:
		_handle_side(left, _hold_left, true, now)
		_handle_side(right, _hold_right, false, now)
	var hooked := left.ready() or right.ready()
	if hooked:
		_apply_hook_movement(now)
		last_hook_ms = now
		has_last_hook = true
	else:
		if was_hooked:
			last_hook_ms = now
			has_last_hook = true
		_fade(_boost_audio, false, 1.0)
	if on_ground and not hooked:
		boost = 0.0
		has_momentum = false
		has_last_hook = false
	if not hooked and not on_ground and has_last_hook and has_momentum:
		var elapsed := now - last_hook_ms
		if elapsed < 4500.0:
			velocity = OdmKernel.momentum_feed(velocity, momentum, elapsed)


func _handle_side(hook: RefHook, held: bool, is_left: bool, now: float) -> void:
	if held:
		if hook.active:
			return
		var hit := _find_target()
		if hit.is_empty():
			return
		_play_one(_shot_stream, 1.0 if _shoot_toggle else 0.92, 1.0)
		_shoot_toggle = not _shoot_toggle
		var leg := _leg(is_left)
		hook.set_hook(hit["position"], leg, now)
		_play_one(_attach_stream, 0.94 if is_left else 1.06, 0.95)
		_spawn_block_particles(hit["position"])
	elif hook.active and not hook.retracting:
		_play_one(_retract_stream, 1.0, 0.7)
		hook.start_retract(_leg(is_left), now)


func _find_target() -> Dictionary:
	var eye := sim_pos + Vector3(0.0, OdmKernel.EYE_HEIGHT, 0.0)
	var end := eye + OdmKernel.look_vector(mc_yaw, mc_pitch) * OdmKernel.REACH
	var query := PhysicsRayQueryParameters3D.create(eye, end)
	query.collision_mask = 1
	if _collision.space == null:
		return {}
	return _collision.space.intersect_ray(query)


func _leg(is_left: bool) -> Vector3:
	var yaw := deg_to_rad(mc_yaw)
	var side := 0.3 if is_left else -0.3
	return sim_pos + Vector3(cos(yaw) * side, 0.1, sin(yaw) * side)


func _apply_hook_movement(now: float) -> void:
	var left_ready := left.ready()
	var right_ready := right.ready()
	var dual := left_ready and right_ready
	var anchor := Vector3.ZERO
	if dual:
		anchor = (left.position + right.position) * 0.5
	elif left_ready:
		anchor = left.position
	elif right_ready:
		anchor = right.position
	else:
		was_dual = false
		has_dual_start = false
		return
	var previous_dual := was_dual
	var just_released_one := previous_dual and not dual
	if not previous_dual and dual:
		dual_start_ms = now
		has_dual_start = true
	elif not dual:
		has_dual_start = false
	var q := 0.0
	if dual and has_dual_start:
		q = minf(1.0, (now - dual_start_ms) / 2000.0)
	was_dual = dual
	var direction := OdmKernel.mc_normalize(anchor - sim_pos)
	var dt := OdmKernel.TICK_DT
	var mass := backpack.total_mass()
	var cost := fuel_cfg.cost_scale(mass)
	var accel := fuel_cfg.accel_scale(mass)
	var can_reel := winch > 0.0
	if can_reel:
		_spend_winch(fuel_cfg.reel_per_sec(dual) * dt * cost)
		_reeled_tick = true
		var want_boost := _key_jump and gas > 0.0
		if want_boost:
			_spend_gas(fuel_cfg.gas_boost_per_sec * dt * cost)
		boost = OdmKernel.step_boost(boost, want_boost)
		var packed := OdmKernel.hook_forces(direction, dual, boost, sim_pos.y < anchor.y, _key_a, _key_d, gas_speed * accel, reel_speed * accel)
		var force: Vector3 = packed["F"]
		var tangent: Vector3 = packed["T"]
		var stored := momentum if has_momentum else velocity
		var before := velocity
		velocity = OdmKernel.apply_hook_velocity(velocity, force, tangent, direction, dual, just_released_one, q, stored)
		var stick := fuel_cfg.turn_stick(mass)
		if stick > 0.001:
			velocity.x = lerpf(velocity.x, before.x, stick)
			velocity.z = lerpf(velocity.z, before.z, stick)
		momentum = velocity
		has_momentum = true
		var boosting := want_boost and boost > 0.1
		_fade(_boost_audio, boosting, 0.55)
		if boosting:
			_spawn_boost_particles()
		return
	boost = OdmKernel.step_boost(boost, false)
	_fade(_boost_audio, false, 1.0)
	if _key_jump:
		_warn("Нет энергии лебёдок", 900.0)


func _camera_tick() -> void:
	prev_tilt = tilt
	var one := left.ready() != right.ready()
	tilt_target = 0.0
	if one:
		if _key_a:
			tilt_target = -15.0
		elif _key_d:
			tilt_target = 15.0
	tilt += (tilt_target - tilt) * 0.2


func _fov_tick() -> void:
	prev_fov_multiplier = fov_multiplier
	var attr := 0.1 * (1.3 if _key_sprint else 1.0)
	var target := (attr / 0.1 + 1.0) / 2.0
	fov_multiplier += (target - fov_multiplier) * 0.5
	fov_multiplier = clampf(fov_multiplier, 0.1, 1.5)


func _apply_camera() -> void:
	var feet := visual_feet()
	if on_ground:
		feet.y = sim_pos.y
	var roll := render_tilt()
	var basis := Basis.from_euler(Vector3(-deg_to_rad(mc_pitch), OdmKernel.godot_yaw(mc_yaw), deg_to_rad(roll)))
	var eye := feet + Vector3(0.0, OdmKernel.EYE_HEIGHT, 0.0)
	_camera.global_transform = Transform3D(basis, eye)
	_camera.fov = render_fov()


func _wind_tick() -> void:
	if _flight == null or _flight.stream == null:
		return
	var drop := maxf(0.0, -velocity.y)
	if not on_ground and drop > 0.18:
		_fall_time += OdmKernel.TICK_DT
	else:
		_fall_time = 0.0
	var horiz := Vector2(velocity.x, velocity.z).length()
	var target := 0.0
	if not on_ground and drop > 0.12:
		target = smoothstep(0.12, 1.7, drop)
		target = minf(1.0, target + clampf(_fall_time * 0.12, 0.0, 0.3))
	elif not on_ground:
		target = clampf(horiz / 2.4, 0.0, 0.32)
	var rise := target > _fall_wind
	_fall_wind = lerpf(_fall_wind, target, 0.14 if rise else 0.09)
	if _fall_wind < 0.025:
		if _flight.playing:
			var lin := db_to_linear(_flight.volume_db) - 0.08
			if lin <= 0.012:
				_flight.stop()
				_fall_wind = 0.0
			else:
				_flight.volume_db = linear_to_db(lin)
		return
	if not _flight.playing:
		_flight.volume_db = linear_to_db(0.02)
		_flight.play()
	_flight.volume_db = linear_to_db(lerpf(0.06, 0.82, _fall_wind))
	_flight.pitch_scale = lerpf(0.88, 1.22, _fall_wind)


func _footstep_tick() -> void:
	if _step_player == null or _steps.is_empty():
		_was_ground = on_ground
		return
	if on_ground and not _was_ground:
		_play_step(randf_range(0.88, 0.96), 0.9)
		_step_accum = 0.0
	_was_ground = on_ground
	if not on_ground or left.ready() or right.ready():
		_step_accum = 0.0
		return
	var horiz := Vector2(velocity.x, velocity.z).length()
	if horiz < 0.018:
		_step_accum = 0.0
		return
	_step_accum += horiz
	var stride := 0.62
	var vol := 0.62
	if _key_sprint:
		stride = 0.46
		vol = 0.88
	elif _key_sneak:
		stride = 0.88
		vol = 0.28
	if _step_accum < stride:
		return
	_step_accum = 0.0
	_play_step(randf_range(0.92, 1.1), vol)


func _play_step(pitch: float, volume: float) -> void:
	var pick := randi() % _steps.size()
	if pick == _step_last and _steps.size() > 1:
		pick = (pick + 1) % _steps.size()
	_step_last = pick
	_step_player.stream = _steps[pick]
	_step_player.pitch_scale = pitch
	_step_player.volume_db = linear_to_db(maxf(volume, 0.0001))
	_step_player.play()


func _fade(player: AudioStreamPlayer, want: bool, max_volume: float) -> void:
	if want:
		if not player.playing:
			player.volume_db = linear_to_db(0.01)
			player.play()
		var lin := minf(max_volume, db_to_linear(player.volume_db) + 0.1)
		player.volume_db = linear_to_db(maxf(lin, 0.0001))
	elif player.playing:
		var lin := db_to_linear(player.volume_db) - 0.1
		if lin <= 0.01:
			player.stop()
		else:
			player.volume_db = linear_to_db(lin)


func _play_one(stream: AudioStream, pitch: float, volume: float) -> void:
	for player in _oneshots:
		if not player.playing:
			player.stream = stream
			player.pitch_scale = pitch
			player.volume_db = linear_to_db(maxf(volume, 0.0001))
			player.play()
			return
	_oneshots[0].stream = stream
	_oneshots[0].pitch_scale = pitch
	_oneshots[0].volume_db = linear_to_db(maxf(volume, 0.0001))
	_oneshots[0].play()


func refill_fuel() -> void:
	restore_kit()


func restore_kit() -> void:
	gas = fuel_cfg.gas_max
	winch = fuel_cfg.winch_max
	fuel = winch


func reset_fuel_stats() -> void:
	fuel_spent_total = 0.0
	fuel_spent_boost = 0.0
	fuel_spent_reel = 0.0
	travel_time = 0.0
	travel_distance = 0.0


func _spend_winch(amount: float) -> void:
	if amount <= 0.0 or winch <= 0.0:
		return
	var take := minf(winch, amount)
	winch -= take
	fuel_spent_reel += take
	fuel_spent_total += take
	fuel = winch


func _spend_gas(amount: float) -> void:
	if amount <= 0.0 or gas <= 0.0:
		return
	var take := minf(gas, amount)
	gas -= take
	fuel_spent_boost += take
	fuel_spent_total += take


func _winch_regen_tick() -> void:
	if _reeled_tick:
		_reeled_tick = false
		return
	_reeled_tick = false
	if winch >= fuel_cfg.winch_regen_cap:
		return
	winch = minf(fuel_cfg.winch_regen_cap, winch + fuel_cfg.winch_regen_per_sec() * OdmKernel.TICK_DT)
	fuel = winch


func fuel_ratio() -> float:
	if fuel_cfg.winch_max <= 0.001:
		return 0.0
	return clampf(winch / fuel_cfg.winch_max, 0.0, 1.0)


func gas_ratio() -> float:
	if fuel_cfg.gas_max <= 0.001:
		return 0.0
	return clampf(gas / fuel_cfg.gas_max, 0.0, 1.0)


func fuel_is_empty() -> bool:
	return winch <= 0.0


func gas_is_empty() -> bool:
	return gas <= 0.0


func fuel_is_low() -> bool:
	return not fuel_is_empty() and fuel_ratio() <= fuel_cfg.low_ratio


func gas_is_low() -> bool:
	return not gas_is_empty() and gas_ratio() <= fuel_cfg.low_ratio


func _warn(text: String, ms: float) -> void:
	warning = text
	warning_until_ms = Time.get_unix_time_from_system() * 1000.0 + ms


func _spawn_boost_particles() -> void:
	var direction := OdmKernel.mc_normalize(velocity)
	var base := sim_pos + direction * -0.5 + Vector3(0.0, 0.5, 0.0)
	for _i in 2:
		_puff(base + _rand_vec(0.15), _rand_vec(0.025), Color(0.35, 0.35, 0.35, 0.45), 0.08)
	for _i in 2:
		_puff(base + _rand_vec(0.2), _rand_vec(0.015), Color(0.85, 0.85, 0.85, 0.35), 0.12)
	for _i in 3:
		var vel := Vector3(randf_range(-0.01, 0.01), -0.01, randf_range(-0.01, 0.01))
		_puff(base + _rand_vec(0.25), vel, Color(1, 1, 1, 0.55), 0.05)


func _spawn_block_particles(at: Vector3) -> void:
	for _i in 10:
		var vel := Vector3(randf_range(-0.15, 0.15), randf_range(0.0, 0.3), randf_range(-0.15, 0.15))
		_puff(at + _rand_vec(0.2), vel, Color(0.55, 0.52, 0.48, 0.9), 0.08)


func _rand_vec(extent: float) -> Vector3:
	return Vector3(randf_range(-extent, extent), randf_range(-extent, extent), randf_range(-extent, extent))


func _puff(pos: Vector3, vel: Vector3, color: Color, size: float) -> void:
	_puffs.append({"p": pos, "v": vel, "c": color, "s": size, "age": 0.0, "life": randf_range(0.4, 0.9)})


func _update_puffs(delta: float) -> void:
	_puff_mesh.clear_surfaces()
	if _puffs.is_empty():
		return
	_puff_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var alive: Array[Dictionary] = []
	for puff in _puffs:
		puff["age"] = float(puff["age"]) + delta
		if float(puff["age"]) >= float(puff["life"]):
			continue
		var step := delta * OdmKernel.TICK_HZ
		puff["v"] = puff["v"] + Vector3(0.0, -0.01, 0.0) * step
		puff["p"] = puff["p"] + puff["v"] * step
		alive.append(puff)
		var fade := 1.0 - float(puff["age"]) / float(puff["life"])
		var color: Color = puff["c"]
		color.a *= fade
		_quad(puff["p"], float(puff["s"]), color)
	_puffs = alive
	_puff_mesh.surface_end()


func _quad(pos: Vector3, size: float, color: Color) -> void:
	var cam := _camera.global_position
	var to := cam - pos
	if to.length_squared() < 0.0001:
		to = Vector3.BACK
	var right := to.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	var up := right.cross(to.normalized()).normalized()
	right *= size
	up *= size
	_puff_mesh.surface_set_color(color)
	_puff_mesh.surface_add_vertex(pos - right - up)
	_puff_mesh.surface_add_vertex(pos + right - up)
	_puff_mesh.surface_add_vertex(pos + right + up)
	_puff_mesh.surface_add_vertex(pos - right - up)
	_puff_mesh.surface_add_vertex(pos + right + up)
	_puff_mesh.surface_add_vertex(pos - right + up)
