extends Node3D

var item
var _mesh: MeshInstance3D


func _ready() -> void:
	if item == null:
		return
	var def = item.def
	var fp: Vector2i = def.footprint(0)
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28 * float(fp.x), 0.22 + 0.08 * float(fp.y), 0.28 * float(fp.y))
	_mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = def.color
	mat.emission_enabled = true
	mat.emission = def.color
	mat.emission_energy_multiplier = 1.6
	_mesh.material_override = mat
	_mesh.position.y = box.size.y * 0.5
	add_child(_mesh)
	var label := Label3D.new()
	label.text = def.name
	label.font_size = 42
	label.pixel_size = 0.012
	label.position.y = box.size.y + 0.35
	label.modulate = Color(0.95, 0.93, 0.86, 0.85)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func _process(delta: float) -> void:
	rotate_y(delta * 0.7)
