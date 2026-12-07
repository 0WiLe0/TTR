extends Node3D

var body: ReferenceBody
var _mesh: ImmediateMesh
var _instance: MeshInstance3D


func _ready() -> void:
	_instance = MeshInstance3D.new()
	_mesh = ImmediateMesh.new()
	_instance.mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0, 0, 0, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instance.material_override = mat
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_instance.top_level = true
	add_child(_instance)


func _process(_delta: float) -> void:
	if body == null:
		return
	_mesh.clear_surfaces()
	_draw_side(body.left, true)
	_draw_side(body.right, false)


func _draw_side(hook: RefHook, is_left: bool) -> void:
	if not hook.active:
		hook.smoothed_bend = Vector3.ZERO
		return
	var was_extending := hook.extending
	var was_retracting := hook.retracting
	var tip := hook.current_position()
	var target := OdmKernel.clamp_length(hook.player_velocity * -0.5, 0.1)
	hook.smoothed_bend = hook.smoothed_bend.lerp(target, 0.15)
	var origin := body.visual_origin(is_left)
	var points := PackedVector3Array()
	if was_extending or was_retracting:
		var progress := hook.extension_progress() if was_extending else hook.retraction_progress()
		points = _wave_points(origin, tip, progress)
	elif hook.active:
		points = _sag_points(origin, tip, hook.smoothed_bend)
	else:
		points = _wave_points(origin, tip, 1.0)
	_strip(points)


func _sag_points(start: Vector3, end: Vector3, bend: Vector3) -> PackedVector3Array:
	var distance := start.distance_to(end)
	var points := PackedVector3Array()
	for i in 31:
		var s := float(i) / 30.0
		var point := start.lerp(end, s)
		point += Vector3(0.0, -0.2 * sin(PI * s) * distance / 10.0, 0.0)
		point += bend * sin(PI * s) * distance / 10.0
		points.append(point)
	return points


func _wave_points(start: Vector3, end: Vector3, progress: float) -> PackedVector3Array:
	var distance := start.distance_to(end)
	var points := PackedVector3Array()
	if distance < 0.1:
		points.append(start)
		points.append(end)
		return points
	var direction := end - start
	var side := OdmKernel.mc_normalize(direction.cross(Vector3.UP))
	if side.length_squared() < 0.01:
		side = OdmKernel.mc_normalize(direction.cross(Vector3.RIGHT))
	var freq := OdmKernel.wave_frequency(distance)
	for i in 31:
		var s := float(i) / 30.0
		var point := start.lerp(end, s)
		point += side * sin(s * PI * freq * 2.0) * 0.3 * (1.0 - progress)
		points.append(point)
	return points


func _strip(points: PackedVector3Array) -> void:
	if points.size() < 2 or body == null:
		return
	var cam := body.camera_position()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var point: Vector3 = points[i]
		var prev: Vector3 = points[max(i - 1, 0)]
		var next: Vector3 = points[min(i + 1, points.size() - 1)]
		var tangent := next - prev
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		tangent = tangent.normalized()
		var to_cam := cam - point
		if to_cam.length_squared() < 0.0001:
			to_cam = Vector3.BACK
		var side := tangent.cross(to_cam.normalized())
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		side = side.normalized() * 0.025
		_mesh.surface_set_color(Color.BLACK)
		_mesh.surface_add_vertex(point + side)
		_mesh.surface_add_vertex(point - side)
	_mesh.surface_end()
