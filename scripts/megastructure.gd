extends Node3D

## Builder kept only to regenerate scenes/megastructure.tscn.
## The game instances that scene. Run tests/bake_megastructure.gd after editing this.

var spawn_feet := Vector3(-10.0, 36.2, -36.0)
var look_target := Vector3(6.0, 58.0, 0.0)

var _shader: Shader
var _concrete: Material
var _dark: Material
var _metal: Material
var _rust: Material
var _hazard: Material
var _lamp_warm: Material
var _lamp_cold: Material
var _lights := 0


func _ready() -> void:
	_shader = load("res://shaders/concrete.gdshader")
	_concrete = _surface(Color(0.38, 0.36, 0.33), Color(0.16, 0.15, 0.14), 0.22, 0.9, 0.04)
	_dark = _surface(Color(0.2, 0.21, 0.22), Color(0.08, 0.08, 0.09), 0.16, 0.86, 0.12)
	_metal = _surface(Color(0.32, 0.34, 0.36), Color(0.12, 0.13, 0.14), 0.55, 0.42, 0.72)
	_rust = _surface(Color(0.45, 0.28, 0.18), Color(0.22, 0.12, 0.08), 0.4, 0.72, 0.28)
	_hazard = _flat(Color(0.72, 0.55, 0.16), 0.55, 0.05)
	_lamp_warm = _emit(Color(1.0, 0.72, 0.42), 4.0)
	_lamp_cold = _emit(Color(0.62, 0.78, 1.0), 3.2)
	_walls()
	_columns()
	_spans()
	_platforms()
	_fins_and_slot()
	_ring()
	_exterior()
	_floor_and_grate()
	_spawn_pad()
	_marks()


func _walls() -> void:
	for i in 8:
		if i == 1 or i == 2:
			continue
		var angle := float(i) * TAU / 8.0
		var radial := Vector3(sin(angle), 0.0, cos(angle))
		if i == 4:
			_wall_box(radial * 50.0 + Vector3(0, 38, 0), Vector3(24, 76, 3.4), angle, _concrete)
			_wall_box(radial * 50.0 + Vector3(0, 132, 0), Vector3(24, 56, 3.4), angle, _concrete)
			continue
		var height := 168.0 if i != 6 else 112.0
		_wall_box(radial * 50.0 + Vector3(0, height * 0.5, 0), Vector3(26, height, 3.4), angle, _concrete if i != 7 else _dark)
	_wall_box(Vector3(-48, 64, 18), Vector3(8, 40, 18), 0.4, _dark)


func _wall_box(center: Vector3, size: Vector3, yaw: float, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = center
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
	add_child(body)


func _columns() -> void:
	for point in [Vector2(-16, -16), Vector2(16, -16), Vector2(-16, 16), Vector2(16, 16)]:
		_pillar(Vector3(point.x, 0.0, point.y), 2.7, 0.0, 172.0, _concrete)
		_pillar(Vector3(point.x, 0.0, point.y), 3.6, 0.0, 6.0, _dark)
		_pillar(Vector3(point.x, 0.0, point.y), 3.3, 166.0, 174.0, _dark)
		for band_y in [24.0, 48.0, 72.0, 96.0, 120.0, 144.0]:
			_visual_box(Vector3(point.x, band_y, point.y), Vector3(6.2, 0.45, 6.2), _rust)
		_visual_cylinder(Vector3(point.x + 2.2, 86.0, point.y), 0.18, 172.0, _metal)
	_pillar(Vector3.ZERO, 3.1, 0.0, 62.0, _dark)
	_pillar(Vector3.ZERO, 2.4, 108.0, 176.0, _dark)
	_visual_box(Vector3(0, 84, 0), Vector3(1.2, 46, 1.2), _rust)


func _pillar(pos: Vector3, radius: float, y0: float, y1: float, material: Material) -> void:
	var height := y1 - y0
	var body := StaticBody3D.new()
	body.position = Vector3(pos.x, y0 + height * 0.5, pos.z)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(visual)
	body.add_child(collision)
	add_child(body)


func _spans() -> void:
	_span(Vector3(-16, 24, -16), Vector3(16, 24, -16), 4.6, 0.55, _concrete, true)
	_span(Vector3(-16, 24, -16), Vector3(-16, 24, 16), 3.6, 0.5, _metal, true)
	_span(Vector3(-16, 46, 16), Vector3(-3, 46, 16), 3.2, 0.5, _concrete, true)
	_span(Vector3(7, 48, 16), Vector3(16, 46, 16), 3.2, 0.5, _concrete, true)
	_span(Vector3(-28, 64, -6), Vector3(18, 70, 14), 3.4, 0.5, _metal, true)
	_span(Vector3(18, 70, 14), Vector3(58, 62, 8), 3.2, 0.55, _rust, true)
	_span(Vector3(-16, 102, -16), Vector3(16, 108, 16), 2.4, 0.45, _metal, true)
	_span(Vector3(-16, 128, 16), Vector3(16, 122, -8), 3.8, 0.6, _concrete, true)
	_span(Vector3(0, 154, -18), Vector3(0, 156, 18), 5.0, 0.7, _dark, true)
	for i in 12:
		var a0 := TAU * float(i) / 12.0
		var a1 := a0 + TAU / 12.0 * 0.62
		var p0 := Vector3(sin(a0) * 27.0, 96.0, cos(a0) * 27.0)
		var p1 := Vector3(sin(a1) * 27.0, 96.0, cos(a1) * 27.0)
		_span(p0, p1, 3.2, 0.45, _dark, true)
		if i % 3 == 0:
			_lamp((p0 + p1) * 0.5 + Vector3(0, 1.4, 0), _lamp_warm, Color(1, 0.74, 0.45), 1.6, true)
	_hangers(Vector3(-16, 24, -16), Vector3(16, 24, -16))
	_hangers(Vector3(-28, 64, -6), Vector3(18, 70, 14))


func _platforms() -> void:
	var pads := [
		Vector3(-30, 18, -18),
		Vector3(-24, 52, -8),
		Vector3(-34, 70, 10),
		Vector3(-22, 90, 22),
		Vector3(-32, 112, 2),
		Vector3(-18, 134, -12),
		Vector3(10, 148, -6),
		Vector3(20, 126, 18),
		Vector3(12, 104, -22),
		Vector3(24, 78, -16),
		Vector3(8, 58, 26),
		Vector3(-4, 16, 22),
		Vector3(30, 40, -28),
		Vector3(-40, 100, -24),
	]
	for pad in pads:
		_box(pad, Vector3(10, 0.7, 8), 0.0, _concrete, true)
		_visual_box(pad + Vector3(0, 0.45, -3.6), Vector3(10, 0.12, 0.18), _hazard)


func _fins_and_slot() -> void:
	_box(Vector3(27.2, 78, 8), Vector3(1.7, 112, 20), 0.0, _dark, true)
	_box(Vector3(34.6, 74, 8), Vector3(1.7, 100, 16), 0.0, _dark, true)
	_visual_box(Vector3(30.9, 78, 8), Vector3(0.25, 90, 0.25), _rust)
	for y in [40.0, 70.0, 100.0]:
		_lamp(Vector3(30.9, y, 8), _lamp_cold, Color(0.65, 0.8, 1.0), 1.1, false)


func _ring() -> void:
	for i in 14:
		var a0 := TAU * float(i) / 14.0
		var a1 := a0 + TAU / 14.0 * 0.72
		var p0 := Vector3(sin(a0) * 13.5, 86.0, cos(a0) * 13.5)
		var p1 := Vector3(sin(a1) * 13.5, 86.0, cos(a1) * 13.5)
		_span(p0, p1, 1.6, 0.55, _metal, true)
		_span(p0 + Vector3(0, 0.15, 0), p1 + Vector3(0, 0.15, 0), 0.18, 0.12, _lamp_cold, false)


func _exterior() -> void:
	_box(Vector3(66, 48, 6), Vector3(16, 78, 18), 0.2, _concrete, true)
	_box(Vector3(88, 86, -18), Vector3(12, 46, 20), -0.3, _dark, true)
	_box(Vector3(74, 118, 22), Vector3(18, 4.5, 14), 0.15, _rust, true)
	_span(Vector3(58, 62, 8), Vector3(66, 58, 6), 3.0, 0.5, _metal, true)
	_span(Vector3(70, 78, 4), Vector3(86, 84, -12), 2.6, 0.45, _concrete, true)
	_lamp(Vector3(66, 78, 6), _lamp_warm, Color(1, 0.7, 0.4), 1.8, true)
	_visual_box(Vector3(104, 70, 24), Vector3(22, 90, 8), _dark)
	_visual_box(Vector3(96, 40, -40), Vector3(10, 60, 26), _concrete)


func _floor_and_grate() -> void:
	for i in 8:
		var angle := float(i) * TAU / 8.0
		var pos := Vector3(sin(angle) * 28.0, 0.7, cos(angle) * 28.0)
		_wall_box(pos, Vector3(16, 1.3, 12), angle, _concrete)
	for z in [-12.0, -4.0, 4.0, 12.0]:
		_box(Vector3(0, -8.2, z), Vector3(36, 0.35, 1.1), 0.0, _metal, true)
	_lamp(Vector3(0, -6.2, 0), _lamp_warm, Color(1, 0.6, 0.35), 1.2, true)


func _spawn_pad() -> void:
	var top := spawn_feet.y - 0.04
	_box(Vector3(spawn_feet.x, top - 0.4, spawn_feet.z + 1.6), Vector3(11, 0.8, 6.5), 0.0, _concrete, true)
	_visual_box(Vector3(spawn_feet.x, top + 0.08, spawn_feet.z + 4.5), Vector3(11, 0.12, 0.18), _hazard)
	_span(Vector3(spawn_feet.x, spawn_feet.y - 0.2, spawn_feet.z + 4.0), Vector3(-16, 30, -18), 3.4, 0.5, _metal, true)
	_span(Vector3(-16, 30, -18), Vector3(-16, 24, -16), 3.2, 0.45, _concrete, true)
	_lamp(spawn_feet + Vector3(4.6, 3.2, 1.4), _lamp_warm, Color(1, 0.75, 0.45), 1.8, true)
	_lamp(Vector3(-16, 33, -18), _lamp_cold, Color(0.7, 0.82, 1), 1.0, false)


func _marks() -> void:
	_mark(Vector3(sin(PI) * 46.6, 48, cos(PI) * 46.6), "07", PI, 0.055)
	_mark(Vector3(sin(PI) * 46.6, 28, cos(PI) * 46.6), "SHAFT", PI, 0.02)
	for item in [[40.0, "40"], [80.0, "80"], [120.0, "120"], [156.0, "160"]]:
		var angle := PI * 0.5
		# Keep marks on the intact -X / -Z mass, not in the open cut.
		angle = PI
		_mark(Vector3(sin(angle) * 46.4, float(item[0]), cos(angle) * 46.4), str(item[1]), angle, 0.028)


func _mark(pos: Vector3, text: String, yaw: float, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 140
	label.pixel_size = pixel
	label.modulate = Color(0.86, 0.82, 0.74, 0.55)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.4)
	label.position = pos
	label.rotation.y = yaw
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)


func _hangers(a: Vector3, b: Vector3) -> void:
	for t in [0.2, 0.5, 0.8]:
		var p: Vector3 = a.lerp(b, t)
		_visual_cylinder(p + Vector3(0, 7, 0), 0.06, 14.0, _metal)


func _lamp(pos: Vector3, material: Material, color: Color, energy: float, real_light: bool) -> void:
	_visual_box(pos, Vector3(0.55, 0.16, 0.9), material)
	if not real_light or _lights >= 12:
		return
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 16.0
	light.shadow_enabled = false
	light.light_specular = 0.25
	add_child(light)
	_lights += 1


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
		add_child(body)
	else:
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		visual.mesh = mesh
		visual.material_override = material
		visual.transform = xform
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(visual)


func _box(pos: Vector3, size: Vector3, yaw: float, material: Material, solid: bool) -> void:
	if solid:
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
		add_child(body)
	else:
		_visual_box(pos, size, material)


func _visual_box(pos: Vector3, size: Vector3, material: Material) -> void:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material
	visual.position = pos
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _visual_cylinder(pos: Vector3, radius: float, height: float, material: Material) -> void:
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	visual.mesh = mesh
	visual.material_override = material
	visual.position = pos
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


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
