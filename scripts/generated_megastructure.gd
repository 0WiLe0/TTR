extends Node3D

## 3D brutalist volume: stacked voids, shafts, wings. Not a corridor of kits.

const FuelStationScript := preload("res://scripts/fuel_station.gd")

const NX := 5
const NY := 6
const NZ := 5
const CELL_W := 240.0
const CELL_H := 200.0
const WALL := 16.0
const COL := 16.0
const HOOK_STEP := 52.0

var spawn_feet := Vector3(0.0, 1.2, 0.0)
var look_target := Vector3(20.0, 24.0, 0.0)
var goal_center := Vector3.ZERO
var goal_radius := 6.5
var map_end_x := 80.0
var limit_min_y := -48.0
var limit_max_y := 280.0
var limit_radius := 420.0
var last_seed := 0
var refuel_stations: Array = []
var loot_spots: Array[Vector3] = []

var _rng := RandomNumberGenerator.new()
var _shader: Shader
var _concrete: Material
var _dark: Material
var _stone: Material
var _wet: Material
var _metal: Material
var _rust: Material
var _hazard: Material
var _bench: Material
var _lamp_warm: Material
var _lamp_cold: Material
var _goal_mat: Material
var _geo: Node3D
var _lights := 0
var _occ: PackedByteArray
var _atrium: PackedByteArray
var _open: PackedByteArray
var _spawn_cell := Vector3i.ZERO
var _goal_cell := Vector3i.ZERO


func _ready() -> void:
	_make_materials()
	generate(_cli_seed())


func generate(seed_value: int = -1) -> void:
	if seed_value < 0:
		_rng.randomize()
		seed_value = int(_rng.randi())
	last_seed = seed_value
	_rng.seed = seed_value
	if _geo != null:
		_geo.free()
	_geo = Node3D.new()
	_geo.name = "Geometry"
	add_child(_geo)
	_lights = 0
	_occ = PackedByteArray()
	_occ.resize(NX * NY * NZ)
	_atrium = PackedByteArray()
	_atrium.resize(NX * NY * NZ)
	_open = PackedByteArray()
	_open.resize(NX * NY * NZ)
	loot_spots.clear()
	_grow_volume()
	_mark_atriums()
	_carve_openings()
	for iz in NZ:
		for iy in NY:
			for ix in NX:
				if _occupied(ix, iy, iz):
					_build_cell(ix, iy, iz)
	_long_pipes()
	_place_spawn_and_goal()
	_shell_masses()
	var reach := maxf(float(NX), float(NZ)) * CELL_W * 0.75 + 120.0
	limit_radius = reach
	limit_min_y = -80.0
	limit_max_y = float(NY) * CELL_H + 160.0
	map_end_x = reach
	_set_marker("Spawn", spawn_feet)
	_set_marker("LookTarget", look_target)
	_place_spawn_refuel()
	loot_spots.append(goal_center + Vector3(0.0, 1.3, 0.0))
	_mark(spawn_feet + Vector3(0.0, 8.0, -6.0), "SEED %s" % last_seed, 0.0, 0.018)


func add_refuel_station(center: Vector3, radius: float = 7.0):
	var station = FuelStationScript.new()
	station.center = center
	station.radius = radius
	refuel_stations.append(station)
	return station


func is_in_refuel(feet: Vector3) -> bool:
	for station in refuel_stations:
		if station.contains(feet):
			return true
	return false


func _cli_seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return int(arg.get_slice("=", 1))
	return -1


func _place_spawn_refuel() -> void:
	refuel_stations.clear()
	add_refuel_station(spawn_feet, 7.0)
	_cyl(spawn_feet + Vector3(0.0, 0.16, 0.0), 6.4, 0.12, _goal_mat, false)
	_cyl(spawn_feet + Vector3(0.0, 0.28, 0.0), 2.2, 0.18, _hazard, false)
	_mark(spawn_feet + Vector3(0.0, 2.4, 0.0), "ПОСЕЛЕНИЕ  ЭВАКУАЦИЯ", 0.0, 0.018)


func is_on_goal(feet: Vector3) -> bool:
	if feet.distance_to(goal_center) > goal_radius:
		return false
	return feet.y >= goal_center.y - 0.4 and feet.y <= goal_center.y + 3.4


func _grow_volume() -> void:
	_spawn_cell = Vector3i(NX / 2, 0, NZ / 2)
	_set_occ(_spawn_cell.x, _spawn_cell.y, _spawn_cell.z, true)
	var cells: Array[Vector3i] = [_spawn_cell]
	# Dense low core, then towers and wings so you can leave the floor.
	var core := _rng.randi_range(8, 12)
	while cells.size() < core:
		var base: Vector3i = cells[_rng.randi() % cells.size()]
		var n := base + _pick_dir(0.18, 0.55, 0.55)
		if _in_grid(n) and not _occupied(n.x, n.y, n.z):
			_set_occ(n.x, n.y, n.z, true)
			cells.append(n)
	var towers := _rng.randi_range(2, 4)
	for _t in towers:
		var foot: Vector3i = cells[_rng.randi() % cells.size()]
		foot.y = 0
		if not _occupied(foot.x, 0, foot.z):
			_set_occ(foot.x, 0, foot.z, true)
			cells.append(foot)
		var top := _rng.randi_range(NY - 2, NY - 1)
		for y in range(1, top + 1):
			var p := Vector3i(foot.x, y, foot.z)
			if _in_grid(p) and not _occupied(p.x, p.y, p.z):
				_set_occ(p.x, p.y, p.z, true)
				cells.append(p)
			if _rng.randf() < 0.45:
				var side := p + _pick_dir(0.0, 1.0, 1.0)
				side.y = p.y
				if _in_grid(side) and not _occupied(side.x, side.y, side.z):
					_set_occ(side.x, side.y, side.z, true)
					cells.append(side)
	var extra := _rng.randi_range(10, 16)
	var guard := 0
	while cells.size() < core + extra and guard < 80:
		guard += 1
		var base: Vector3i = cells[_rng.randi() % cells.size()]
		var n := base + _pick_dir(0.42, 0.5, 0.5)
		if _in_grid(n) and not _occupied(n.x, n.y, n.z):
			_set_occ(n.x, n.y, n.z, true)
			cells.append(n)


func _pick_dir(up_w: float, x_w: float, z_w: float) -> Vector3i:
	var roll := _rng.randf() * (up_w + up_w * 0.35 + x_w + z_w)
	if roll < up_w:
		return Vector3i(0, 1, 0)
	roll -= up_w
	if roll < up_w * 0.35:
		return Vector3i(0, -1, 0)
	roll -= up_w * 0.35
	if roll < x_w * 0.5:
		return Vector3i(1, 0, 0)
	if roll < x_w:
		return Vector3i(-1, 0, 0)
	if _rng.randf() < 0.5:
		return Vector3i(0, 0, 1)
	return Vector3i(0, 0, -1)


func _mark_atriums() -> void:
	for iz in NZ:
		for ix in NX:
			var y := 0
			while y < NY:
				if not _occupied(ix, y, iz):
					y += 1
					continue
				var y1 := y
				while y1 + 1 < NY and _occupied(ix, y1 + 1, iz):
					y1 += 1
				var span := y1 - y + 1
				if span >= 2 and _rng.randf() < 0.75:
					for yy in range(y, y1 + 1):
						_atrium[_index(ix, yy, iz)] = 1
				y = y1 + 1


func _carve_openings() -> void:
	for iz in NZ:
		for iy in NY:
			for ix in NX:
				if _occupied(ix, iy, iz):
					_open[_index(ix, iy, iz)] = 1 if _rng.randf() < 0.55 else 2


func _build_cell(ix: int, iy: int, iz: int) -> void:
	var minp := _cell_min(ix, iy, iz)
	var inner := Vector3(CELL_W - WALL * 2.0, CELL_H - 1.4, CELL_W - WALL * 2.0)
	var center := minp + Vector3(CELL_W, CELL_H, CELL_W) * 0.5
	var below := _occupied(ix, iy - 1, iz)
	var above := _occupied(ix, iy + 1, iz)
	var well := _atrium[_index(ix, iy, iz)] == 1
	_shell_faces(ix, iy, iz, minp, center)
	if iy == 0 or not below or not well:
		_cell_floor(ix, iy, iz, minp, well, below)
	else:
		_catwalks(minp, iy)
	if not above:
		_ceiling_ribs(minp, inner.y)
	_dress_cell(ix, iy, iz, minp, center, well)
	if _open[_index(ix, iy, iz)] == 2 and iy > 0:
		_narrow_fins(minp, center)


func _shell_faces(ix: int, iy: int, iz: int, minp: Vector3, center: Vector3) -> void:
	var h := CELL_H
	var w := CELL_W
	var faces := [
		{"n": Vector3i(1, 0, 0), "c": Vector3(minp.x + w, center.y, center.z), "s": Vector3(WALL, h, w)},
		{"n": Vector3i(-1, 0, 0), "c": Vector3(minp.x, center.y, center.z), "s": Vector3(WALL, h, w)},
		{"n": Vector3i(0, 0, 1), "c": Vector3(center.x, center.y, minp.z + w), "s": Vector3(w, h, WALL)},
		{"n": Vector3i(0, 0, -1), "c": Vector3(center.x, center.y, minp.z), "s": Vector3(w, h, WALL)},
	]
	for face in faces:
		var n: Vector3i = face["n"]
		var pos: Vector3 = face["c"]
		var size: Vector3 = face["s"]
		var nb := Vector3i(ix, iy, iz) + n
		var mat: Material = _concrete if (ix + iz) % 2 == 0 else _stone
		if not _in_grid(nb) or not _occupied(nb.x, nb.y, nb.z):
			if _rng.randf() < 0.22:
				_slotted_wall(pos, size, mat)
			else:
				_box(pos, size, 0.0, mat, true)
			continue
		var portal := int(_open[_index(ix, iy, iz)])
		if portal == 2 and _rng.randf() < 0.5:
			_portal(pos, size, n)
		elif _rng.randf() < 0.28:
			_portal(pos, size, n)


func _slotted_wall(center: Vector3, size: Vector3, mat: Material) -> void:
	var vertical := size.y >= size.x and size.y >= size.z
	var gap := 22.0
	if vertical and size.x < size.z:
		var leaf := (size.z - gap) * 0.5
		_box(center + Vector3(0.0, 0.0, -(gap * 0.5 + leaf * 0.5)), Vector3(size.x, size.y, leaf), 0.0, mat, true)
		_box(center + Vector3(0.0, 0.0, gap * 0.5 + leaf * 0.5), Vector3(size.x, size.y, leaf), 0.0, mat, true)
	elif vertical:
		var leaf := (size.x - gap) * 0.5
		_box(center + Vector3(-(gap * 0.5 + leaf * 0.5), 0.0, 0.0), Vector3(leaf, size.y, size.z), 0.0, mat, true)
		_box(center + Vector3(gap * 0.5 + leaf * 0.5, 0.0, 0.0), Vector3(leaf, size.y, size.z), 0.0, mat, true)
	else:
		_box(center, size, 0.0, mat, true)


func _portal(center: Vector3, size: Vector3, n: Vector3i) -> void:
	var hole := 88.0
	if abs(n.x) == 1:
		var leaf := (size.z - hole) * 0.5
		_box(center + Vector3(0.0, 0.0, -(hole * 0.5 + leaf * 0.5)), Vector3(size.x, size.y, leaf), 0.0, _dark, true)
		_box(center + Vector3(0.0, 0.0, hole * 0.5 + leaf * 0.5), Vector3(size.x, size.y, leaf), 0.0, _dark, true)
		_box(center + Vector3(0.0, size.y * 0.34, 0.0), Vector3(size.x, size.y * 0.32, hole + 2.0), 0.0, _dark, true)
	else:
		var leaf := (size.x - hole) * 0.5
		_box(center + Vector3(-(hole * 0.5 + leaf * 0.5), 0.0, 0.0), Vector3(leaf, size.y, size.z), 0.0, _dark, true)
		_box(center + Vector3(hole * 0.5 + leaf * 0.5, 0.0, 0.0), Vector3(leaf, size.y, size.z), 0.0, _dark, true)
		_box(center + Vector3(0.0, size.y * 0.34, 0.0), Vector3(hole + 2.0, size.y * 0.32, size.z), 0.0, _dark, true)


func _cell_floor(ix: int, iy: int, iz: int, minp: Vector3, well: bool, below: bool) -> void:
	var y := minp.y + 1.2
	var cx := minp.x + CELL_W * 0.5
	var cz := minp.z + CELL_W * 0.5
	if iy == 0 and not well:
		_box(Vector3(cx, y, cz), Vector3(CELL_W, 2.4, CELL_W), 0.0, _wet, true)
		return
	if well or below:
		var ring := 28.0
		_box(Vector3(cx, y, minp.z + ring * 0.5), Vector3(CELL_W, 2.0, ring), 0.0, _wet, true)
		_box(Vector3(cx, y, minp.z + CELL_W - ring * 0.5), Vector3(CELL_W, 2.0, ring), 0.0, _wet, true)
		_box(Vector3(minp.x + ring * 0.5, y, cz), Vector3(ring, 2.0, CELL_W - ring * 2.0), 0.0, _wet, true)
		_box(Vector3(minp.x + CELL_W - ring * 0.5, y, cz), Vector3(ring, 2.0, CELL_W - ring * 2.0), 0.0, _wet, true)
		_human_walk(Vector3(cx, y + 1.15, minp.z + 4.2), CELL_W - 20.0, true)
		return
	_box(Vector3(cx, y, cz), Vector3(CELL_W, 2.2, CELL_W), 0.0, _wet, true)


func _catwalks(minp: Vector3, iy: int) -> void:
	var y0 := minp.y + 28.0
	var y1 := minp.y + 96.0
	var cx := minp.x + CELL_W * 0.5
	_human_walk(Vector3(cx, y0, minp.z + 5.0), CELL_W - 24.0, true)
	_human_walk(Vector3(minp.x + 5.0, y1, minp.z + CELL_W * 0.5), CELL_W - 24.0, false)
	if iy % 2 == 0:
		_span(Vector3(minp.x + 18.0, y0, minp.z + 18.0), Vector3(minp.x + CELL_W - 18.0, y1, minp.z + CELL_W - 18.0), 8.0, 2.4, _rust, true)


func _ceiling_ribs(minp: Vector3, _inner_h: float) -> void:
	var y := minp.y + CELL_H - 4.0
	var i := 20.0
	while i < CELL_W:
		_box(Vector3(minp.x + i, y, minp.z + CELL_W * 0.5), Vector3(6.0, 8.0, CELL_W), 0.0, _dark, true)
		i += 40.0


func _dress_cell(ix: int, iy: int, iz: int, minp: Vector3, center: Vector3, well: bool) -> void:
	var is_spawn := ix == _spawn_cell.x and iy == _spawn_cell.y and iz == _spawn_cell.z
	var keep := Vector2(INF, INF)
	if is_spawn:
		keep = Vector2(minp.x + CELL_W * 0.5, minp.z + CELL_W * 0.5)
	var style := (ix * 13 + iy * 7 + iz * 29 + last_seed) % 5
	if is_spawn or style == 0 or style == 4:
		_column_forest(minp, keep, well)
	match style:
		0:
			if not is_spawn:
				_dress_arches(minp, center)
		1:
			_dress_pipes(minp, center)
		2:
			_dress_tanks(minp, center)
		3:
			_dress_ledges(minp, center)
		_:
			_dress_crossing(minp, center)
	if _rng.randf() < 0.28:
		_lamp(center + Vector3(0.0, CELL_H * 0.22, 0.0), _lamp_cold if well else _lamp_warm, Color(0.7, 0.8, 1.0) if well else Color(1.0, 0.72, 0.42), 1.8, true)


func _column_forest(minp: Vector3, keep: Vector2, well: bool) -> void:
	var h := CELL_H * (0.98 if well else 0.9)
	var x := minp.x + 36.0
	while x < minp.x + CELL_W - 28.0:
		var z := minp.z + 36.0
		while z < minp.z + CELL_W - 28.0:
			if Vector2(x, z).distance_to(keep) > 22.0:
				_square_column(Vector3(x, minp.y, z), COL, h)
			z += HOOK_STEP
		x += HOOK_STEP


func _dress_arches(minp: Vector3, center: Vector3) -> void:
	var x := minp.x + 24.0
	while x < minp.x + CELL_W - 16.0:
		_box(Vector3(x, center.y + CELL_H * 0.18, center.z), Vector3(8.0, CELL_H * 0.55, CELL_W * 0.72), 0.0, _dark, true)
		_box(Vector3(x, minp.y + CELL_H * 0.72, center.z), Vector3(10.0, 14.0, CELL_W * 0.8), 0.0, _concrete, true)
		x += 48.0
	_human_walk(Vector3(center.x, minp.y + 36.0, minp.z + 6.0), CELL_W - 40.0, true)


func _dress_pipes(minp: Vector3, center: Vector3) -> void:
	_pipe(Vector3(center.x, minp.y + 36.0, center.z), 18.0, CELL_W * 0.82, Vector3.RIGHT, _rust)
	_pipe(Vector3(center.x, minp.y + 92.0, center.z + 24.0), 11.0, CELL_W * 0.78, Vector3.FORWARD, _metal)
	_pipe(Vector3(minp.x + 28.0, minp.y + CELL_H * 0.5, center.z + 32.0), 6.0, CELL_H * 0.88, Vector3.UP, _dark)
	_pipe(Vector3(minp.x + CELL_W - 28.0, minp.y + CELL_H * 0.45, center.z - 22.0), 4.5, CELL_H * 0.8, Vector3.UP, _metal)
	_human_walk(Vector3(center.x, minp.y + 58.0, minp.z + 6.0), CELL_W * 0.7, true)


func _dress_tanks(minp: Vector3, center: Vector3) -> void:
	var r := _rng.randf_range(22.0, 34.0)
	_tank(Vector3(center.x + 48.0, minp.y, center.z - 36.0), r, CELL_H * 0.86)
	_tank(Vector3(center.x - 52.0, minp.y, center.z + 40.0), r * 0.78, CELL_H * 0.7)
	_pipe(Vector3(center.x, minp.y + 48.0, center.z), 7.0, 70.0, Vector3.RIGHT, _metal)


func _dress_ledges(minp: Vector3, center: Vector3) -> void:
	for i in 6:
		var y := minp.y + 18.0 + float(i) * 28.0
		var side := -1.0 if i % 2 == 0 else 1.0
		_box(Vector3(center.x, y, center.z + side * (CELL_W * 0.5 - 10.0)), Vector3(70.0, 6.0, 16.0), 0.0, _dark, true)
		var ledge := Vector3(center.x, y + 3.2, center.z + side * (CELL_W * 0.5 - 16.0))
		_human_walk(ledge, 64.0, true)
		loot_spots.append(ledge + Vector3(_rng.randf_range(-18.0, 18.0), 0.9, 0.0))
	_box(Vector3(center.x + CELL_W * 0.22, minp.y + CELL_H * 0.48, center.z), Vector3(10.0, CELL_H * 0.82, 48.0), 0.0, _stone, true)


func _dress_crossing(minp: Vector3, center: Vector3) -> void:
	_span(Vector3(minp.x + 16.0, minp.y + 48.0, center.z), Vector3(minp.x + CELL_W - 16.0, minp.y + 64.0, center.z), 14.0, 4.0, _concrete, true)
	_span(Vector3(center.x, minp.y + 110.0, minp.z + 16.0), Vector3(center.x, minp.y + 96.0, minp.z + CELL_W - 16.0), 12.0, 3.5, _metal, true)
	_span(Vector3(minp.x + 28.0, minp.y + 150.0, minp.z + 28.0), Vector3(minp.x + CELL_W - 28.0, minp.y + 138.0, minp.z + CELL_W - 28.0), 10.0, 3.0, _rust, true)
	_human_walk(Vector3(center.x, minp.y + 50.2, center.z), CELL_W * 0.55, true)


func _narrow_fins(minp: Vector3, center: Vector3) -> void:
	var gap := 18.0
	_box(Vector3(center.x - gap, minp.y + CELL_H * 0.48, center.z), Vector3(8.0, CELL_H * 0.88, CELL_W * 0.62), 0.0, _dark, true)
	_box(Vector3(center.x + gap, minp.y + CELL_H * 0.48, center.z), Vector3(8.0, CELL_H * 0.88, CELL_W * 0.62), 0.0, _dark, true)


func _human_walk(center: Vector3, length: float, along_x: bool) -> void:
	if along_x:
		_box(center, Vector3(length, 0.45, 3.2), 0.0, _metal, true)
		_box(center + Vector3(0.0, 0.7, 1.55), Vector3(length, 1.0, 0.1), 0.0, _hazard, true)
	else:
		_box(center, Vector3(3.2, 0.45, length), 0.0, _metal, true)
		_box(center + Vector3(1.55, 0.7, 0.0), Vector3(0.1, 1.0, length), 0.0, _hazard, true)
	loot_spots.append(center + Vector3(0.0, 0.85, 0.0))


func pick_loot_positions(count: int) -> Array[Vector3]:
	var filtered: Array[Vector3] = []
	for spot in loot_spots:
		if spot.distance_to(spawn_feet) < 40.0:
			continue
		filtered.append(spot)
	for i in filtered.size():
		var j := _rng.randi_range(i, filtered.size() - 1)
		var tmp: Vector3 = filtered[i]
		filtered[i] = filtered[j]
		filtered[j] = tmp
	var picked: Array[Vector3] = []
	for spot in filtered:
		var ok := true
		for other in picked:
			if spot.distance_to(other) < 16.0:
				ok = false
				break
		if ok:
			picked.append(spot)
		if picked.size() >= count:
			break
	return picked


func _long_pipes() -> void:
	var runs := _rng.randi_range(3, 5)
	for _i in runs:
		var axis_x := _rng.randf() < 0.5
		var iy := _rng.randi_range(1, NY - 2)
		var a := _rng.randi_range(0, NX - 1) if axis_x else _rng.randi_range(0, NZ - 1)
		var b := _rng.randi_range(0, NZ - 1) if axis_x else _rng.randi_range(0, NX - 1)
		var found: Array[Vector3] = []
		if axis_x:
			for ix in NX:
				if _occupied(ix, iy, b):
					found.append(_cell_min(ix, iy, b) + Vector3(CELL_W * 0.5, 48.0 + float(_i) * 22.0, CELL_W * 0.5))
		else:
			for iz in NZ:
				if _occupied(a, iy, iz):
					found.append(_cell_min(a, iy, iz) + Vector3(CELL_W * 0.5, 48.0 + float(_i) * 22.0, CELL_W * 0.5))
		if found.size() < 2:
			continue
		_span(found[0], found[found.size() - 1], 18.0, 18.0, _metal if _i % 2 == 0 else _rust, true)


func _place_spawn_and_goal() -> void:
	var spawn_min := _cell_min(_spawn_cell.x, _spawn_cell.y, _spawn_cell.z)
	spawn_feet = spawn_min + Vector3(CELL_W * 0.5, 2.5, CELL_W * 0.5)
	_box(spawn_feet + Vector3(0.0, -0.4, 0.0), Vector3(12.0, 0.8, 10.0), 0.0, _goal_mat, true)
	_visual_box(spawn_feet + Vector3(0.0, 0.08, -4.4), Vector3(12.0, 0.1, 0.16), _hazard)
	_lamp(spawn_feet + Vector3(0.0, 9.0, 0.0), _lamp_warm, Color(1.0, 0.74, 0.45), 1.6, true)
	var best := _spawn_cell
	var best_score := -9999.0
	for iz in NZ:
		for iy in NY:
			for ix in NX:
				if not _occupied(ix, iy, iz):
					continue
				if ix == _spawn_cell.x and iy == _spawn_cell.y and iz == _spawn_cell.z:
					continue
				var d := Vector3(float(ix - _spawn_cell.x), float(iy - _spawn_cell.y) * 1.6, float(iz - _spawn_cell.z)).length()
				var score := d + float(iy) * 2.4
				if score > best_score:
					best_score = score
					best = Vector3i(ix, iy, iz)
	_goal_cell = best
	var gmin := _cell_min(best.x, best.y, best.z)
	goal_center = gmin + Vector3(CELL_W * 0.5, CELL_H * 0.58, 14.0)
	_box(goal_center + Vector3(0.0, -0.2, 6.0), Vector3(18.0, 4.0, 16.0), 0.0, _dark, true)
	_box(goal_center, Vector3(10.0, 1.1, 10.0), 0.0, _goal_mat, true)
	_visual_box(goal_center + Vector3(0.0, 0.62, 0.0), Vector3(10.4, 0.08, 10.4), _goal_mat)
	_lamp(goal_center + Vector3(0.0, 8.0, 0.0), _goal_mat, Color(0.35, 1.0, 0.45), 2.1, true)
	_mark(goal_center + Vector3(0.0, 3.4, 0.0), "БАЛКОН", 0.0, 0.03)
	look_target = spawn_feet + Vector3(40.0, 90.0, 30.0)


func _first_neighbor(c: Vector3i) -> Vector3i:
	var dirs: Array[Vector3i] = [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for d in dirs:
		var n: Vector3i = c + d
		if _in_grid(n) and _occupied(n.x, n.y, n.z):
			return n
	return c


func _shell_masses() -> void:
	for i in 5:
		var ix := _rng.randi_range(0, NX - 1)
		var iz := _rng.randi_range(0, NZ - 1)
		if _occupied(ix, 0, iz):
			continue
		var p := _cell_min(ix, 0, iz) + Vector3(CELL_W * 0.5, 40.0 + float(i) * 8.0, CELL_W * 0.5)
		_box(p, Vector3(CELL_W * 0.85, 180.0, CELL_W * 0.7), _rng.randf_range(-0.08, 0.08), _dark, false)


func _square_column(base: Vector3, size: float, height: float) -> void:
	_box(base + Vector3(0.0, height * 0.5, 0.0), Vector3(size, height, size), 0.0, _concrete, true)
	_box(base + Vector3(0.0, 6.0, 0.0), Vector3(size + 6.0, 12.0, size + 6.0), 0.0, _dark, true)
	_box(base + Vector3(0.0, height - 5.0, 0.0), Vector3(size + 4.0, 10.0, size + 4.0), 0.0, _dark, true)


func _tank(base: Vector3, radius: float, height: float) -> void:
	_cyl(base + Vector3(0.0, height * 0.5, 0.0), radius, height, _concrete, true)
	_cyl(base + Vector3(0.0, 1.4, 0.0), radius + 0.6, 2.6, _dark, true)
	_pipe(base + Vector3(radius + 1.1, height * 0.5, 0.0), 0.45, height * 0.85, Vector3.UP, _metal)


func _cell_min(ix: int, iy: int, iz: int) -> Vector3:
	return Vector3((float(ix) - float(NX) * 0.5) * CELL_W, float(iy) * CELL_H, (float(iz) - float(NZ) * 0.5) * CELL_W)


func _index(ix: int, iy: int, iz: int) -> int:
	return ix + NX * (iy + NY * iz)


func _occupied(ix: int, iy: int, iz: int) -> bool:
	if not _in_grid(Vector3i(ix, iy, iz)):
		return false
	return _occ[_index(ix, iy, iz)] == 1


func _set_occ(ix: int, iy: int, iz: int, on: bool) -> void:
	_occ[_index(ix, iy, iz)] = 1 if on else 0


func _in_grid(c: Vector3i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.z >= 0 and c.x < NX and c.y < NY and c.z < NZ


func _set_marker(node_name: String, pos: Vector3) -> void:
	var node := get_node_or_null(node_name)
	if node == null:
		node = Marker3D.new()
		node.name = node_name
		add_child(node)
	(node as Node3D).position = pos


func _pipe(center: Vector3, radius: float, length: float, axis: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = center
	if absf(axis.x) > 0.5:
		body.rotation.z = PI * 0.5
	elif absf(axis.z) > 0.5:
		body.rotation.x = PI * 0.5
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = length
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(visual)
	body.add_child(collision)
	_geo.add_child(body)


func _cyl(center: Vector3, radius: float, height: float, material: Material, solid: bool) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	if not solid:
		visual.position = center
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_geo.add_child(visual)
		return
	var body := StaticBody3D.new()
	body.position = center
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(visual)
	body.add_child(collision)
	_geo.add_child(body)


func _span(a: Vector3, b: Vector3, width: float, thick: float, material: Material, solid: bool) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.2:
		return
	var up := Vector3.UP
	if absf(delta.normalized().dot(up)) > 0.92:
		up = Vector3.FORWARD
	var xform := Transform3D(Basis.looking_at(delta.normalized(), up), (a + b) * 0.5)
	var size := Vector3(width, thick, length)
	if solid:
		var body := StaticBody3D.new()
		body.transform = xform
		var mesh := BoxMesh.new()
		mesh.size = size
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = material
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(visual)
		body.add_child(collision)
		_geo.add_child(body)
		return
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material
	visual.transform = xform
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geo.add_child(visual)


func _box(pos: Vector3, size: Vector3, yaw: float, material: Material, solid: bool) -> void:
	if not solid:
		_visual_box(pos, size, material)
		return
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(visual)
	body.add_child(collision)
	_geo.add_child(body)


func _visual_box(pos: Vector3, size: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material
	visual.position = pos
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geo.add_child(visual)


func _lamp(pos: Vector3, material: Material, color: Color, energy: float, real_light: bool) -> void:
	_visual_box(pos, Vector3(0.55, 0.16, 0.9), material)
	if not real_light or _lights >= 14:
		return
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 28.0
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 0.8
	_geo.add_child(light)
	_lights += 1


func _mark(pos: Vector3, text: String, yaw: float, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 120
	label.pixel_size = pixel
	label.modulate = Color(0.86, 0.82, 0.74, 0.7)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.45)
	label.position = pos
	label.rotation.y = yaw
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geo.add_child(label)


func _make_materials() -> void:
	_shader = load("res://shaders/concrete.gdshader")
	_concrete = _surface(Color(0.36, 0.35, 0.33), Color(0.15, 0.14, 0.13), 0.07, 0.92, 0.04)
	_dark = _surface(Color(0.18, 0.19, 0.2), Color(0.07, 0.07, 0.08), 0.055, 0.88, 0.1)
	_stone = _surface(Color(0.42, 0.41, 0.39), Color(0.2, 0.19, 0.18), 0.06, 0.9, 0.03)
	_wet = _surface(Color(0.22, 0.23, 0.24), Color(0.1, 0.11, 0.12), 0.18, 0.28, 0.55)
	_metal = _surface(Color(0.3, 0.32, 0.34), Color(0.12, 0.13, 0.14), 0.5, 0.4, 0.78)
	_rust = _surface(Color(0.46, 0.28, 0.18), Color(0.22, 0.12, 0.08), 0.38, 0.7, 0.28)
	_hazard = _flat(Color(0.74, 0.56, 0.14), 0.55, 0.08)
	_bench = _flat(Color(0.42, 0.14, 0.14), 0.7, 0.05)
	_lamp_warm = _emit(Color(1.0, 0.72, 0.42), 4.0)
	_lamp_cold = _emit(Color(0.62, 0.78, 1.0), 3.2)
	_goal_mat = _emit(Color(0.28, 0.92, 0.38), 3.6)


func _surface(base: Color, line: Color, scale: float, rough: float, metal: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("line_color", line)
	material.set_shader_parameter("scale", scale)
	material.set_shader_parameter("roughness_v", rough)
	material.set_shader_parameter("metallic_v", metal)
	return material


func _flat(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = metal
	return material


func _emit(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
