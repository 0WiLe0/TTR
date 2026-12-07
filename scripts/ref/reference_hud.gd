extends CanvasLayer

var player: ReferenceBody
var world: Node
var look_loot: Node
var on_pad := false
var confirm_extract := false
var _debug: Label
var _gas: Label
var _hint: Label
var _warn: Label
var _prompt: Label
var _compass: Label
var _summary: Label
var _panel: PanelContainer
var _flight_panel: PanelContainer
var _sens: HSlider
var _fov: HSlider
var _reel: HSlider
var _gas_speed: HSlider
var _gas_max: HSlider
var _winch_max: HSlider
var _reel_one: HSlider
var _reel_dual: HSlider
var _boost_cost: HSlider
var _weight_ref: HSlider
var _raid_min: HSlider
var _reel_label: Label
var _gas_label: Label
var _gas_max_label: Label
var _winch_max_label: Label
var _reel_one_label: Label
var _reel_dual_label: Label
var _boost_cost_label: Label
var _weight_label: Label
var _raid_label: Label
var _f1_was := false
var _f3_was := false
var _f5_was := false


func _ready() -> void:
	layer = 20
	_gas = _label(16, Color(0.93, 0.91, 0.84))
	_gas.position = Vector2(24, 16)
	add_child(_gas)
	_compass = _label(15, Color(0.75, 0.92, 0.7))
	_compass.position = Vector2(24, 118)
	add_child(_compass)
	_debug = _label(14, Color(0.88, 0.92, 0.86))
	_debug.position = Vector2(24, 148)
	add_child(_debug)
	_warn = _label(20, Color(0.95, 0.55, 0.35))
	_warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warn.position = Vector2(-180, 72)
	_warn.custom_minimum_size = Vector2(360, 32)
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_warn)
	_prompt = _label(16, Color(0.95, 0.93, 0.78))
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-280, -150)
	_prompt.custom_minimum_size = Vector2(560, 80)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)
	_summary = _label(16, Color(0.92, 0.9, 0.82))
	_summary.set_anchors_preset(Control.PRESET_CENTER)
	_summary.position = Vector2(-280, -160)
	_summary.custom_minimum_size = Vector2(560, 280)
	_summary.visible = false
	add_child(_summary)
	_hint = _label(15, Color(0.9, 0.88, 0.8, 0.9))
	_hint.text = "ЛКМ / ПКМ — трос    Пробел — газ    E — поднять    Tab — рюкзак"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-420, -96)
	_hint.custom_minimum_size = Vector2(840, 48)
	add_child(_hint)
	_crosshair()
	_build_panel()
	_build_flight_panel()


func tuning_open() -> bool:
	return _panel.visible or _flight_panel.visible


func _process(delta: float) -> void:
	if player == null:
		return
	var f1 := Input.is_physical_key_pressed(KEY_F1)
	if f1 and not _f1_was:
		_panel.visible = not _panel.visible
		if _panel.visible:
			_sens.value = player.mouse_sensitivity
			_fov.value = player.base_fov
		_sync_mouse()
	_f1_was = f1
	var f5 := Input.is_physical_key_pressed(KEY_F5)
	if f5 and not _f5_was:
		_flight_panel.visible = not _flight_panel.visible
		if _flight_panel.visible:
			_sync_flight_sliders()
			_show_flight_values()
		_sync_mouse()
	_f5_was = f5
	var f3 := Input.is_physical_key_pressed(KEY_F3)
	if f3 and not _f3_was:
		player.debug_visible = not player.debug_visible
	_f3_was = f3
	_gas.text = _status_text()
	_compass.text = _compass_text()
	_prompt.text = _prompt_text()
	_summary.visible = world != null and world.raid_state == 2
	if _summary.visible:
		_summary.text = _summary_text()
	_debug.visible = player.debug_visible
	if player.debug_visible:
		_debug.text = _debug_text()
	var now := Time.get_unix_time_from_system() * 1000.0
	if player.gas_is_empty() and player.fuel_is_empty():
		_warn.visible = true
		_warn.text = "Нет газа и энергии"
	elif player.fuel_is_empty():
		_warn.visible = true
		_warn.text = "Нет энергии лебёдок"
	elif player.gas_is_empty():
		_warn.visible = true
		_warn.text = "Нет газа"
	elif player.fuel_is_low() or player.gas_is_low():
		_warn.visible = true
		_warn.text = "Ресурсы на исходе"
	else:
		_warn.visible = player.warning != "" and now < player.warning_until_ms
		_warn.text = player.warning
	if world != null and world.raid_state == 1 and world.time_left <= world.raid_cfg.warn_sec:
		_warn.visible = true
		_warn.text = "Перестройка: %s" % _clock(world.time_left)
	if _hint.modulate.a > 0.0:
		_hint.modulate.a = maxf(0.0, _hint.modulate.a - delta * 0.04)


func _status_text() -> String:
	var gas_bar := _bar(player.gas_ratio())
	var winch_bar := _bar(player.fuel_ratio())
	var pack = player.backpack
	var fill := 0.0
	if pack.cells_total() > 0:
		fill = float(pack.cells_used()) / float(pack.cells_total())
	var clock := ""
	if world != null:
		clock = "время  %s\n" % _clock(world.time_left)
	return "газ     %s  %.0f / %.0f\nлебёдки %s  %.0f / %.0f\nрюкзак  %.1f кг   %d/%d кл   %d\n%s" % [
		gas_bar, player.gas, player.fuel_cfg.gas_max,
		winch_bar, player.winch, player.fuel_cfg.winch_max,
		pack.total_mass(), pack.cells_used(), pack.cells_total(), pack.total_value(),
		clock,
	]


func _compass_text() -> String:
	if player.spawn_point == Vector3.ZERO and player.spawn_point == player.sim_pos:
		pass
	var delta := player.spawn_point - player.sim_pos
	var dist := delta.length()
	var yaw_to := rad_to_deg(atan2(-delta.x, delta.z))
	var diff := wrapf(yaw_to - player.mc_yaw, -180.0, 180.0)
	var arrow := "↑"
	if diff > 25.0:
		arrow = "→"
	elif diff < -25.0:
		arrow = "←"
	elif absf(diff) > 12.0:
		arrow = "↗" if diff > 0.0 else "↖"
	return "эвак %s  %.0f м" % [arrow, dist]


func _prompt_text() -> String:
	if world != null and world.raid_state == 2:
		return "E — следующая вылазка"
	if look_loot != null and look_loot.get("item") != null:
		var item = look_loot.get("item")
		var def = item.def
		var fp: Vector2i = def.footprint(0)
		return "%s\n%.1f кг   %d×%d   %d\nE — поднять" % [def.name, def.mass, fp.x, fp.y, def.value]
	if on_pad and world != null and world.raid_state == 1:
		if confirm_extract:
			return "E ещё раз — подтвердить эвакуацию\nG — сдаться и потерять добычу"
		return "E — эвакуация    G — сдаться"
	if on_pad and world != null and world.raid_state == 0:
		return "Поселение. Уйдите с площадки, чтобы начать вылазку."
	return ""


func _summary_text() -> String:
	if world == null:
		return ""
	var s: Dictionary = world._summary
	if s.is_empty():
		return ""
	var lines: PackedStringArray = []
	if bool(s.get("ok", false)):
		lines.append("Эвакуация")
	else:
		lines.append("Провал  (%s)" % s.get("reason", ""))
	for item in s.get("items", []):
		var def = item.def
		lines.append("• %s   %.1f кг   %d" % [def.name, def.mass, def.value])
	if (s.get("items", []) as Array).is_empty():
		lines.append("пусто")
	lines.append("вес %.1f кг   стоимость %d" % [s.get("mass", 0.0), s.get("value", 0)])
	lines.append("время %.0f с   газ %.1f   лебёдки %.1f" % [s.get("time", 0.0), s.get("gas", 0.0), s.get("winch", 0.0)])
	if world.storage.size() > 0:
		lines.append("хранилище: %d шт." % world.storage.size())
	if bool(s.get("ok", false)):
		lines.append("E — новая вылазка")
	return "\n".join(lines)


func _debug_text() -> String:
	var speed := player.velocity.length()
	var text := "скорость  %.2f б/тик   %.1f б/с\nтросы  Л %s   П %s   газ-усил %.3f\nгаз расход %.1f   лебёдки расход %.1f\nвремя %.1f с   путь %.1f   нагрузка %.2f\n" % [
		speed, speed * OdmKernel.TICK_HZ,
		player.left.state_name(), player.right.state_name(), player.boost,
		player.fuel_spent_boost, player.fuel_spent_reel,
		player.travel_time, player.travel_distance,
		player.fuel_cfg.burden(player.backpack.total_mass()),
	]
	var mega := player.get_parent().get_node_or_null("Megastructure")
	if mega != null and "last_seed" in mega:
		text += "сид  %s" % mega.last_seed
	return text


func _bar(ratio: float) -> String:
	var filled := clampi(int(round(clampf(ratio, 0.0, 1.0) * 10.0)), 0, 10)
	var bars := ""
	for i in 10:
		bars += "█" if i < filled else "░"
	return bars


func _clock(sec: float) -> String:
	var t := maxi(0, int(ceil(sec)))
	return "%d:%02d" % [t / 60, t % 60]


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _crosshair() -> void:
	var mark := Label.new()
	mark.text = "+"
	mark.add_theme_font_size_override("font_size", 22)
	mark.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	mark.set_anchors_preset(Control.PRESET_CENTER)
	mark.position = Vector2(-8, -16)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mark)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.position = Vector2(24, 260)
	_panel.custom_minimum_size = Vector2(360, 160)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	box.add_child(_label(16, Color(0.93, 0.84, 0.62)))
	box.get_child(0).text = "Мышь и FOV"
	_sens = _slider(box, "Чувствительность", 0.0, 1.0, 0.01)
	_fov = _slider(box, "Базовый FOV", 30.0, 110.0, 1.0)
	add_child(_panel)


func _sync_mouse() -> void:
	var open := _panel.visible or _flight_panel.visible
	player.tuning_open = open or player.ui_busy
	if player.ui_busy:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _build_flight_panel() -> void:
	_flight_panel = PanelContainer.new()
	_flight_panel.visible = false
	_flight_panel.position = Vector2(400, 200)
	_flight_panel.custom_minimum_size = Vector2(380, 560)
	var box := VBoxContainer.new()
	_flight_panel.add_child(box)
	box.add_child(_label(16, Color(0.93, 0.84, 0.62)))
	box.get_child(0).text = "Газ, лебёдки, вес"
	_reel_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_reel_label)
	_reel = _flight_slider(box, 0.25, 4.0, 0.05)
	_gas_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_gas_label)
	_gas_speed = _flight_slider(box, 0.25, 4.0, 0.05)
	_gas_max_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_gas_max_label)
	_gas_max = _flight_slider(box, 20.0, 300.0, 5.0)
	_winch_max_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_winch_max_label)
	_winch_max = _flight_slider(box, 20.0, 300.0, 5.0)
	_reel_one_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_reel_one_label)
	_reel_one = _flight_slider(box, 0.05, 4.0, 0.05)
	_reel_dual_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_reel_dual_label)
	_reel_dual = _flight_slider(box, 0.05, 6.0, 0.05)
	_boost_cost_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_boost_cost_label)
	_boost_cost = _flight_slider(box, 0.2, 8.0, 0.1)
	_weight_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_weight_label)
	_weight_ref = _flight_slider(box, 8.0, 60.0, 1.0)
	_raid_label = _label(13, Color(0.9, 0.9, 0.86))
	box.add_child(_raid_label)
	_raid_min = _flight_slider(box, 1.0, 20.0, 1.0)
	_show_flight_values()
	add_child(_flight_panel)


func _sync_flight_sliders() -> void:
	_reel.value = player.reel_speed
	_gas_speed.value = player.gas_speed
	_gas_max.value = player.fuel_cfg.gas_max
	_winch_max.value = player.fuel_cfg.winch_max
	_reel_one.value = player.fuel_cfg.reel_one_per_sec
	_reel_dual.value = player.fuel_cfg.reel_dual_per_sec
	_boost_cost.value = player.fuel_cfg.gas_boost_per_sec
	_weight_ref.value = player.fuel_cfg.weight_ref_kg
	if world:
		_raid_min.value = world.raid_cfg.duration_sec / 60.0


func _show_flight_values() -> void:
	_reel_label.text = "Сила сматывания  %.2f" % _reel.value
	_gas_label.text = "Сила газа  %.2f" % _gas_speed.value
	if _gas_max_label:
		_gas_max_label.text = "Макс. газ  %.0f" % _gas_max.value
		_winch_max_label.text = "Макс. энергия лебёдок  %.0f" % _winch_max.value
		_reel_one_label.text = "Расход лебёдки (1)  %.2f /с" % _reel_one.value
		_reel_dual_label.text = "Расход лебёдки (2)  %.2f /с" % _reel_dual.value
		_boost_cost_label.text = "Расход газа  %.2f /с" % _boost_cost.value
		_weight_label.text = "Опорная масса веса  %.0f кг" % _weight_ref.value
		_raid_label.text = "Таймер вылазки  %.0f мин" % _raid_min.value


func _flight_slider(parent: Node, min_value: float, max_value: float, step: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = min_value
	slider.custom_minimum_size = Vector2(320, 20)
	slider.value_changed.connect(func(value: float) -> void:
		if player == null:
			return
		if slider == _reel:
			player.reel_speed = value
		elif slider == _gas_speed:
			player.gas_speed = value
		elif slider == _gas_max:
			player.fuel_cfg.gas_max = value
			player.gas = minf(player.gas, value)
		elif slider == _winch_max:
			player.fuel_cfg.winch_max = value
			player.winch = minf(player.winch, value)
		elif slider == _reel_one:
			player.fuel_cfg.reel_one_per_sec = value
		elif slider == _reel_dual:
			player.fuel_cfg.reel_dual_per_sec = value
		elif slider == _boost_cost:
			player.fuel_cfg.gas_boost_per_sec = value
		elif slider == _weight_ref:
			player.fuel_cfg.weight_ref_kg = value
		elif slider == _raid_min and world:
			world.raid_cfg.duration_sec = value * 60.0
		_show_flight_values()
		_save()
	)
	parent.add_child(slider)
	return slider


func _slider(parent: Node, title: String, min_value: float, max_value: float, step: float) -> HSlider:
	parent.add_child(_label(13, Color(0.9, 0.9, 0.86)))
	parent.get_child(parent.get_child_count() - 1).text = title
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(320, 20)
	slider.value_changed.connect(func(value: float) -> void:
		if player == null:
			return
		if slider == _sens:
			player.mouse_sensitivity = value
		else:
			player.base_fov = value
		_save()
	)
	parent.add_child(slider)
	return slider


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("view", "sensitivity", player.mouse_sensitivity)
	file.set_value("view", "fov", player.base_fov)
	file.set_value("flight", "reel", player.reel_speed)
	file.set_value("flight", "gas", player.gas_speed)
	file.set_value("fuel", "gas_max", player.fuel_cfg.gas_max)
	file.set_value("fuel", "winch_max", player.fuel_cfg.winch_max)
	file.set_value("fuel", "reel_one", player.fuel_cfg.reel_one_per_sec)
	file.set_value("fuel", "reel_dual", player.fuel_cfg.reel_dual_per_sec)
	file.set_value("fuel", "gas_boost", player.fuel_cfg.gas_boost_per_sec)
	file.set_value("fuel", "weight_ref", player.fuel_cfg.weight_ref_kg)
	if world:
		file.set_value("raid", "minutes", world.raid_cfg.duration_sec / 60.0)
	file.save("user://odm_reference.cfg")


func load_settings(body: ReferenceBody) -> void:
	var file := ConfigFile.new()
	if file.load("user://odm_reference.cfg") != OK:
		return
	body.mouse_sensitivity = float(file.get_value("view", "sensitivity", body.mouse_sensitivity))
	body.base_fov = float(file.get_value("view", "fov", body.base_fov))
	body.reel_speed = float(file.get_value("flight", "reel", body.reel_speed))
	body.gas_speed = float(file.get_value("flight", "gas", body.gas_speed))
	body.fuel_cfg.gas_max = float(file.get_value("fuel", "gas_max", body.fuel_cfg.gas_max))
	body.fuel_cfg.winch_max = float(file.get_value("fuel", "winch_max", body.fuel_cfg.winch_max))
	body.fuel_cfg.reel_one_per_sec = float(file.get_value("fuel", "reel_one", body.fuel_cfg.reel_one_per_sec))
	body.fuel_cfg.reel_dual_per_sec = float(file.get_value("fuel", "reel_dual", body.fuel_cfg.reel_dual_per_sec))
	body.fuel_cfg.gas_boost_per_sec = float(file.get_value("fuel", "gas_boost", body.fuel_cfg.gas_boost_per_sec))
	body.fuel_cfg.weight_ref_kg = float(file.get_value("fuel", "weight_ref", body.fuel_cfg.weight_ref_kg))
	if world:
		world.raid_cfg.duration_sec = float(file.get_value("raid", "minutes", 10.0)) * 60.0
	body.gas = minf(body.gas, body.fuel_cfg.gas_max)
	body.winch = minf(body.winch, body.fuel_cfg.winch_max)
