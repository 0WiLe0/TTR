extends CanvasLayer

var world: Node
var selected_uid := ""
var _grid: Control
var _info: Label
var _cell := 52.0
var _origin := Vector2(48, 120)
var _r_was := false
var _x_was := false


func _ready() -> void:
	layer = 30
	visible = false
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 70)
	panel.custom_minimum_size = Vector2(520, 420)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Рюкзак  Tab закрыть   ЛКМ — взять   R — поворот   X — выбросить"
	title.add_theme_font_size_override("font_size", 15)
	box.add_child(title)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 14)
	box.add_child(_info)
	_grid = Control.new()
	_grid.custom_minimum_size = Vector2(280, 230)
	_grid.gui_input.connect(_on_grid_input)
	box.add_child(_grid)
	add_child(panel)


func _process(_delta: float) -> void:
	if not visible or world == null:
		return
	var body: ReferenceBody = world.get_node("Player")
	_redraw(body)
	var r := Input.is_physical_key_pressed(KEY_R)
	var x := Input.is_physical_key_pressed(KEY_X)
	if r and not _r_was and selected_uid != "":
		body.backpack.try_rotate(selected_uid)
	if x and not _x_was and selected_uid != "":
		var item = body.backpack.remove_uid(selected_uid)
		if item:
			world.drop_item(item)
			selected_uid = ""
	_r_was = r
	_x_was = x


func _redraw(body: ReferenceBody) -> void:
	for child in _grid.get_children():
		child.queue_free()
	var pack = body.backpack
	_info.text = "вес %.1f кг    клетки %d / %d    стоимость %d" % [pack.total_mass(), pack.cells_used(), pack.cells_total(), pack.total_value()]
	for y in pack.rows:
		for x in pack.cols:
			var cell := ColorRect.new()
			cell.position = Vector2(x, y) * _cell
			cell.size = Vector2(_cell - 3, _cell - 3)
			cell.color = Color(0.12, 0.13, 0.14, 0.9)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_grid.add_child(cell)
	for p in pack.placements:
		var item = p["item"]
		var def = item.def
		var fp: Vector2i = item.footprint()
		var rect := ColorRect.new()
		rect.position = Vector2(p["x"], p["y"]) * _cell
		rect.size = Vector2(fp.x, fp.y) * _cell - Vector2(4, 4)
		rect.color = def.color
		if item.uid == selected_uid:
			rect.color = rect.color.lightened(0.25)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(rect)
		var label := Label.new()
		label.text = "%s\n%.1fкг" % [def.name, def.mass]
		label.position = rect.position + Vector2(4, 4)
		label.add_theme_font_size_override("font_size", 11)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grid.add_child(label)
		if item.uid == selected_uid:
			_info.text += "\n%s  %s  %dx%d  %.1f кг  %d" % [def.name, def.description, fp.x, fp.y, def.mass, def.value]


func _on_grid_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := Vector2i(int(event.position.x / _cell), int(event.position.y / _cell))
		_click_cell(cell)


func _click_cell(cell: Vector2i) -> void:
	var body: ReferenceBody = world.get_node("Player")
	var pack = body.backpack
	var hit := ""
	for p in pack.placements:
		var item = p["item"]
		var fp: Vector2i = item.footprint()
		var x: int = p["x"]
		var y: int = p["y"]
		if cell.x >= x and cell.x < x + fp.x and cell.y >= y and cell.y < y + fp.y:
			hit = item.uid
			break
	if selected_uid == "":
		selected_uid = hit
		return
	if hit == selected_uid:
		selected_uid = ""
		return
	if hit == "":
		var p: Dictionary = pack.find_uid(selected_uid)
		if p.is_empty():
			selected_uid = ""
			return
		var item = p["item"]
		pack.move_uid(selected_uid, cell.x, cell.y, item.rot)
		selected_uid = ""
		return
	selected_uid = hit
