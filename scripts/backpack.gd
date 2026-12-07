extends RefCounted

var cols := 5
var rows := 4
var placements: Array[Dictionary] = []


func clear() -> void:
	placements.clear()


func take_all() -> Array:
	var items: Array = []
	for p in placements:
		items.append(p["item"])
	placements.clear()
	return items


func item_count() -> int:
	return placements.size()


func cells_used() -> int:
	var n := 0
	for p in placements:
		var fp: Vector2i = p["item"].footprint()
		n += fp.x * fp.y
	return n


func cells_total() -> int:
	return cols * rows


func total_mass() -> float:
	var m := 0.0
	for p in placements:
		m += p["item"].def.mass
	return m


func total_value() -> int:
	var v := 0
	for p in placements:
		v += p["item"].def.value
	return v


func find_uid(uid: String) -> Dictionary:
	for p in placements:
		if p["item"].uid == uid:
			return p
	return {}


func can_place(item, x: int, y: int, rot: int, ignore_uid: String = "") -> bool:
	var saved: int = item.rot
	item.rot = rot
	var fp: Vector2i = item.footprint()
	item.rot = saved
	if x < 0 or y < 0 or x + fp.x > cols or y + fp.y > rows:
		return false
	var grid := _grid(ignore_uid)
	for iy in fp.y:
		for ix in fp.x:
			if grid[x + ix + (y + iy) * cols]:
				return false
	return true


func place(item, x: int, y: int, rot: int) -> bool:
	if not can_place(item, x, y, rot):
		return false
	item.rot = rot
	placements.append({"item": item, "x": x, "y": y})
	return true


func auto_add(item) -> bool:
	for rot in 2:
		for y in rows:
			for x in cols:
				if can_place(item, x, y, rot):
					return place(item, x, y, rot)
	return false


func remove_uid(uid: String):
	for i in placements.size():
		var item = placements[i]["item"]
		if item.uid == uid:
			placements.remove_at(i)
			return item
	return null


func move_uid(uid: String, x: int, y: int, rot: int) -> bool:
	var item = remove_uid(uid)
	if item == null:
		return false
	if place(item, x, y, rot):
		return true
	auto_add(item)
	return false


func try_rotate(uid: String) -> bool:
	var p := find_uid(uid)
	if p.is_empty():
		return false
	var item = p["item"]
	var x: int = p["x"]
	var y: int = p["y"]
	var next: int = (item.rot + 1) % 2
	remove_uid(uid)
	if place(item, x, y, next):
		return true
	for yy in rows:
		for xx in cols:
			if place(item, xx, yy, next):
				return true
	place(item, x, y, item.rot)
	return false


func _grid(ignore_uid: String = "") -> PackedByteArray:
	var grid := PackedByteArray()
	grid.resize(cols * rows)
	for p in placements:
		var item = p["item"]
		if item.uid == ignore_uid:
			continue
		var fp: Vector2i = item.footprint()
		var x: int = p["x"]
		var y: int = p["y"]
		for iy in fp.y:
			for ix in fp.x:
				grid[x + ix + (y + iy) * cols] = 1
	return grid
