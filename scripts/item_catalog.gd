extends RefCounted

const ItemDefScript := preload("res://scripts/item_def.gd")
const ItemInstanceScript := preload("res://scripts/item_instance.gd")

static var _defs: Dictionary = {}
static var _uid := 0


static func ensure() -> void:
	if not _defs.is_empty():
		return
	_add("board", "Электронная плата", "Печатный узел с контроллерами приводов.", 0.5, 1, 1, 100, Color(0.35, 0.82, 0.9))
	_add("motor", "Электродвигатель", "Сервисный мотор лебёдки. Тяжёлый, но ценный.", 5.0, 2, 2, 350, Color(0.92, 0.55, 0.22))
	_add("module", "Промышленный модуль", "Силовой блок распределительной клетки.", 12.0, 3, 2, 900, Color(0.72, 0.42, 0.92))


static func _add(id: String, name: String, description: String, mass: float, w: int, h: int, value: int, color: Color) -> void:
	var def = ItemDefScript.new()
	def.id = id
	def.name = name
	def.description = description
	def.mass = mass
	def.width = w
	def.height = h
	def.value = value
	def.color = color
	_defs[id] = def


static func get_def(id: String):
	ensure()
	return _defs.get(id)


static func all_ids() -> PackedStringArray:
	ensure()
	return PackedStringArray(_defs.keys())


static func make(type_id: String, uid: String = ""):
	ensure()
	var item = ItemInstanceScript.new()
	item.type_id = type_id
	item.def = get_def(type_id)
	_uid += 1
	item.uid = uid if uid != "" else "%s-%d" % [type_id, _uid]
	return item


static func weighted_id(rng: RandomNumberGenerator) -> String:
	ensure()
	var roll := rng.randf()
	if roll < 0.5:
		return "board"
	if roll < 0.82:
		return "motor"
	return "module"
