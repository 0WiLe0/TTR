extends Node3D

const RaidConfigScript := preload("res://scripts/raid_config.gd")
const LootPickupScript := preload("res://scripts/loot_pickup.gd")
const InventoryHudScript := preload("res://scripts/inventory_hud.gd")
const ItemCatalog := preload("res://scripts/item_catalog.gd")

enum Raid { PREP, ACTIVE, SUMMARY }

var raid_cfg = RaidConfigScript.new()
var storage: Array = []
var raid_state := Raid.PREP
var time_left := 600.0
var _warned_timer := false
var _e_was := false
var _g_was := false
var _tab_was := false
var _confirm_extract := false
var _summary: Dictionary = {}
var _loot_root: Node3D
var _look_loot: Node3D
var _inv
var _beep: AudioStreamPlayer
var _regen_lock := 0.0
var _ambience: AudioStreamPlayer
var _ambience_pool: Array[AudioStream] = []
var _ambience_wait := 7.0


func _ready() -> void:
	_environment()
	_sun()
	_loot_root = Node3D.new()
	_loot_root.name = "Loot"
	add_child(_loot_root)
	_inv = InventoryHudScript.new()
	_inv.world = self
	add_child(_inv)
	_bind_player()
	_setup_ambience()
	_setup_beep()
	var hud := $HUD
	hud.player = $Player
	hud.world = self
	hud.load_settings($Player)
	($Player as ReferenceBody).restore_kit()
	_spawn_loot()
	_enter_prep(false)
	_set_hint()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	_tick_ambience(delta)
	_regen_lock = maxf(0.0, _regen_lock - delta)
	var body := $Player as ReferenceBody
	var level := $Megastructure
	body.ui_busy = _inv.visible or raid_state == Raid.SUMMARY
	_look_loot = _find_look_loot(body)
	_handle_keys(body, level)
	if raid_state == Raid.ACTIVE:
		time_left -= delta
		if time_left <= raid_cfg.warn_sec and not _warned_timer:
			_warned_timer = true
			body._warn("Перестройка близко", 4000.0)
			_play_beep()
		if time_left <= 0.0:
			_fail_raid("timer")
			return
	if body.fail_reason != "":
		_fail_raid(body.fail_reason)
		return
	if _regen_lock > 0.0:
		return
	if level.is_in_refuel(body.sim_pos):
		body.restore_kit()
		if raid_state == Raid.PREP:
			body.warning = ""
	elif raid_state == Raid.PREP:
		_begin_raid()
	$HUD.look_loot = _look_loot
	$HUD.on_pad = level.is_in_refuel(body.sim_pos)
	$HUD.confirm_extract = _confirm_extract


func _handle_keys(body: ReferenceBody, level: Node) -> void:
	var e := Input.is_physical_key_pressed(KEY_E)
	var g := Input.is_physical_key_pressed(KEY_G)
	var tab := Input.is_physical_key_pressed(KEY_TAB)
	if tab and not _tab_was and raid_state != Raid.SUMMARY:
		_inv.visible = not _inv.visible
		_sync_mouse()
	_tab_was = tab
	if raid_state == Raid.SUMMARY:
		if e and not _e_was:
			_start_next_raid()
		_e_was = e
		_g_was = g
		return
	if _inv.visible:
		_e_was = e
		_g_was = g
		return
	if e and not _e_was:
		if level.is_in_refuel(body.sim_pos) and raid_state == Raid.ACTIVE:
			if _confirm_extract:
				_extract()
			else:
				_confirm_extract = true
				body._warn("E ещё раз — эвакуация", 2500.0)
		elif _look_loot != null:
			_try_pickup(body, _look_loot)
		else:
			_confirm_extract = false
	if g and not _g_was and level.is_in_refuel(body.sim_pos) and raid_state == Raid.ACTIVE:
		_fail_raid("abandon")
	if not e:
		pass
	_e_was = e
	_g_was = g


func _begin_raid() -> void:
	raid_state = Raid.ACTIVE
	time_left = raid_cfg.duration_sec
	_warned_timer = false
	_confirm_extract = false
	var body := $Player as ReferenceBody
	body.reset_fuel_stats()


func _enter_prep(keep_stats: bool) -> void:
	raid_state = Raid.PREP
	time_left = raid_cfg.duration_sec
	_warned_timer = false
	_confirm_extract = false
	_inv.visible = false
	var body := $Player as ReferenceBody
	if not keep_stats:
		body.reset_fuel_stats()
	body.fail_reason = ""
	_sync_mouse()


func _extract() -> void:
	var body := $Player as ReferenceBody
	var brought := body.backpack.take_all()
	for item in brought:
		storage.append(item)
	_summary = {
		"ok": true,
		"items": brought.duplicate(),
		"mass": _mass_of(brought),
		"value": _value_of(brought),
		"time": body.travel_time,
		"gas": body.fuel_spent_boost,
		"winch": body.fuel_spent_reel,
		"seed": $Megastructure.last_seed,
	}
	raid_state = Raid.SUMMARY
	_inv.visible = false
	body.ui_busy = true
	_sync_mouse()


func _fail_raid(reason: String) -> void:
	var body := $Player as ReferenceBody
	var lost := body.backpack.take_all()
	_summary = {
		"ok": false,
		"reason": reason,
		"items": lost,
		"mass": _mass_of(lost),
		"value": _value_of(lost),
		"time": body.travel_time,
		"gas": body.fuel_spent_boost,
		"winch": body.fuel_spent_reel,
		"seed": $Megastructure.last_seed,
	}
	body.restore_kit()
	body.teleport_to_spawn()
	body.fail_reason = ""
	_enter_prep(true)
	body._warn("Вылазка провалена", 3500.0)


func _start_next_raid() -> void:
	var level := $Megastructure
	level.generate()
	_bind_player()
	_spawn_loot()
	_enter_prep(false)
	($Player as ReferenceBody).restore_kit()
	_summary.clear()
	_regen_lock = 0.8


func _try_pickup(body: ReferenceBody, loot: Node3D) -> void:
	if loot == null or loot.get("item") == null:
		return
	if body.backpack.auto_add(loot.get("item")):
		loot.queue_free()
		_look_loot = null
	else:
		body._warn("Нет места в рюкзаке", 1600.0)


func drop_item(item) -> void:
	var body := $Player as ReferenceBody
	var look := OdmKernel.look_vector(body.mc_yaw, 0.0)
	look.y = 0.0
	if look.length_squared() < 0.01:
		look = Vector3.FORWARD
	var pos := body.sim_pos + look.normalized() * 1.4 + Vector3(0.0, 0.2, 0.0)
	_make_loot(pos, item)


func _spawn_loot() -> void:
	for child in _loot_root.get_children():
		child.queue_free()
	var level := $Megastructure
	var spots: Array[Vector3] = level.pick_loot_positions(raid_cfg.loot_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(level.last_seed) ^ 91722
	ItemCatalog.ensure()
	for i in spots.size():
		var item = ItemCatalog.make(ItemCatalog.weighted_id(rng), "loot-%s-%d" % [level.last_seed, i])
		_make_loot(spots[i], item)


func _make_loot(pos: Vector3, item) -> void:
	var node := Node3D.new()
	node.set_script(LootPickupScript)
	node.item = item
	node.position = pos
	_loot_root.add_child(node)


func _find_look_loot(body: ReferenceBody) -> Node3D:
	var best: Node3D = null
	var best_score := 0.0
	var eye := body.sim_pos + Vector3(0.0, OdmKernel.EYE_HEIGHT, 0.0)
	var look := OdmKernel.look_vector(body.mc_yaw, body.mc_pitch)
	for child in _loot_root.get_children():
		if child == null or not is_instance_valid(child):
			continue
		var loot := child as Node3D
		if loot == null or loot.get("item") == null:
			continue
		var delta := loot.global_position - eye
		var dist := delta.length()
		if dist > raid_cfg.pickup_range:
			continue
		var dir := delta / maxf(dist, 0.001)
		var facing := dir.dot(look)
		if dist < 1.6 or facing > 0.62:
			var score := (2.2 - dist) + facing
			if score > best_score:
				best_score = score
				best = loot
	return best


func _bind_player() -> void:
	var level := $Megastructure
	var body := $Player as ReferenceBody
	body.spawn_point = level.get_node("Spawn").position
	body.look_target = level.get_node("LookTarget").position
	body.limit_radius = level.limit_radius
	body.limit_min_y = level.limit_min_y
	body.limit_max_y = level.limit_max_y
	body.backpack.cols = raid_cfg.backpack_cols
	body.backpack.rows = raid_cfg.backpack_rows
	body.teleport_to_spawn()
	body.restore_kit()
	body._aim_at_target()


func _sync_mouse() -> void:
	var busy: bool = _inv.visible or raid_state == Raid.SUMMARY or $HUD.tuning_open()
	($Player as ReferenceBody).ui_busy = _inv.visible or raid_state == Raid.SUMMARY
	($Player as ReferenceBody).tuning_open = busy
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if busy else Input.MOUSE_MODE_CAPTURED


func loot_count() -> int:
	return _loot_root.get_child_count()


func _mass_of(items: Array) -> float:
	var m := 0.0
	for item in items:
		m += item.def.mass
	return m


func _value_of(items: Array) -> int:
	var v := 0
	for item in items:
		v += item.def.value
	return v


func _setup_beep() -> void:
	_beep = AudioStreamPlayer.new()
	_beep.stream = AudioSynth.timer_beep()
	_beep.bus = AudioSynth.HALL_BUS
	add_child(_beep)


func _play_beep() -> void:
	if _beep and _beep.stream:
		_beep.play()


func _setup_ambience() -> void:
	AudioSynth.setup_world_bus()
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = AudioSynth.FAR_BUS
	_ambience.volume_db = -8.0
	add_child(_ambience)
	var creak := AudioSynth.load_wav_file("res://audio/creak.wav", false)
	var metal := AudioSynth.load_wav_file("res://audio/hook_metal.wav", false)
	var hit := AudioSynth.load_wav_file("res://audio/hook_hit.wav", false)
	if creak:
		_ambience_pool.append(creak)
	if metal:
		_ambience_pool.append(metal)
	if hit:
		_ambience_pool.append(hit)
	_ambience_pool.append(AudioSynth.structure_boom())
	_ambience_pool.append(AudioSynth.structure_groan())
	_ambience_wait = randf_range(6.0, 12.0)


func _tick_ambience(delta: float) -> void:
	if _ambience_pool.is_empty() or _ambience == null:
		return
	if _ambience.playing:
		return
	_ambience_wait -= delta
	if _ambience_wait > 0.0:
		return
	_ambience.stream = _ambience_pool[randi() % _ambience_pool.size()]
	_ambience.pitch_scale = randf_range(0.58, 0.86)
	_ambience.volume_db = randf_range(-12.0, -6.0)
	_ambience.play()
	_ambience_wait = randf_range(14.0, 32.0)


func _set_hint() -> void:
	var hud := $HUD
	var hint: Label = hud.get("_hint")
	if hint == null:
		return
	hint.text = "Вылазка: соберите добычу и вернитесь на зелёную площадку\nE — поднять / эвакуация    Tab — рюкзак    G на площадке — сдаться\nЛКМ/ПКМ — трос    Пробел — газ    R — провал вылазки"


func _environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.065, 0.09)
	sky_mat.sky_horizon_color = Color(0.32, 0.3, 0.28)
	sky_mat.sky_curve = 0.1
	sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.035)
	sky_mat.ground_horizon_color = Color(0.14, 0.13, 0.12)
	sky_mat.sun_angle_max = 10.0
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = 2
	environment.tonemap_exposure = 0.82
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = Color(0.58, 0.6, 0.64)
	environment.fog_density = 0.0074
	environment.fog_aerial_perspective = 0.55
	environment.fog_sky_affect = 0.7
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.018
	environment.volumetric_fog_albedo = Color(0.66, 0.69, 0.74)
	environment.volumetric_fog_emission = Color(0.06, 0.07, 0.08)
	environment.volumetric_fog_length = 96.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 1.15
	environment.ssr_enabled = true
	environment.ssr_max_steps = 24
	environment.glow_enabled = true
	environment.glow_intensity = 0.4
	environment.glow_strength = 0.55
	environment.glow_bloom = 0.08
	$WorldEnvironment.environment = environment


func _sun() -> void:
	var sun := $Sun as DirectionalLight3D
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color(0.95, 0.92, 0.86)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 900.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.2
	sun.light_volumetric_fog_energy = 1.4
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-8, -150, 0)
	fill.light_color = Color(0.55, 0.66, 0.8)
	fill.light_energy = 0.18
	fill.shadow_enabled = false
	add_child(fill)
