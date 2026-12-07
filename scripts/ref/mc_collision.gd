extends RefCounted
class_name McCollision

## Minecraft axis order against Godot shape casts.
## Y first, then the larger horizontal axis, then the other.
## The contact solver is Godot's, not voxel VoxelShapes.

var _shape: BoxShape3D
var space: PhysicsDirectSpaceState3D


func setup(space_state: PhysicsDirectSpaceState3D) -> void:
	space = space_state
	_shape = BoxShape3D.new()
	_shape.size = Vector3(OdmKernel.WIDTH, OdmKernel.HEIGHT, OdmKernel.WIDTH)


func sweep(feet: Vector3, motion: Vector3) -> Vector3:
	var pos := feet
	var y := _axis(pos, Vector3(0.0, motion.y, 0.0))
	pos.y += y
	var x := 0.0
	var z := 0.0
	if absf(motion.x) < absf(motion.z):
		z = _axis(pos, Vector3(0.0, 0.0, motion.z))
		pos.z += z
		x = _axis(pos, Vector3(motion.x, 0.0, 0.0))
	else:
		x = _axis(pos, Vector3(motion.x, 0.0, 0.0))
		pos.x += x
		z = _axis(pos, Vector3(0.0, 0.0, motion.z))
	return Vector3(x, y, z)


func has_support(feet: Vector3) -> bool:
	var drop := _axis(feet, Vector3(0.0, -0.08, 0.0))
	return drop > -0.075


## Keeps speed along a surface. Removes only the component aimed into it.
## Up to six contacts per tick, so a corner does not eat the whole move.
func slide_move(feet: Vector3, velocity: Vector3) -> Dictionary:
	var pos := _separate(feet)
	var vel := velocity
	var left := velocity
	var grounded := false
	for _step in 6:
		if left.length_squared() < 1e-8 or space == null:
			break
		var hit: PackedFloat32Array = space.cast_motion(_query(pos, left))
		var safe := 1.0
		if not hit.is_empty():
			safe = clampf(float(hit[0]), 0.0, 1.0)
		if safe >= 0.999:
			pos += left
			break
		var length := left.length()
		var advance := maxf(safe * length - 0.02, 0.0)
		if advance > 0.0:
			pos += left * (advance / length)
		var normal := _normal_at(pos + left.normalized() * 0.08)
		if normal.length_squared() < 0.25:
			normal = _normal_at(pos)
		if normal.length_squared() < 0.25:
			vel = _reject_into(vel, -left.normalized())
			break
		normal = normal.normalized()
		if normal.y > 0.55:
			grounded = true
		pos += normal * 0.02
		vel = _reject_into(vel, normal)
		var unused := left * maxf(1.0 - advance / length, 0.0)
		left = _reject_into(unused, normal)
	return {"position": pos, "velocity": vel, "grounded": grounded}


func _query(feet: Vector3, motion: Vector3) -> PhysicsShapeQueryParameters3D:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, OdmKernel.HEIGHT * 0.5, 0.0))
	query.motion = motion
	query.margin = 0.001
	query.collision_mask = 1
	return query


func _separate(feet: Vector3) -> Vector3:
	var pos := feet
	for _step in 4:
		var normal := _normal_at(pos)
		if normal.length_squared() < 0.25:
			return pos
		pos += normal.normalized() * 0.02
	return pos


func _normal_at(feet: Vector3) -> Vector3:
	if space == null:
		return Vector3.ZERO
	var info: Dictionary = space.get_rest_info(_query(feet, Vector3.ZERO))
	if not info.has("normal"):
		return Vector3.ZERO
	var normal: Vector3 = info["normal"]
	return normal


func _reject_into(vector: Vector3, normal: Vector3) -> Vector3:
	var into := vector.dot(normal)
	if into < 0.0:
		return vector - normal * into
	return vector


func _axis(feet: Vector3, motion: Vector3) -> float:
	if motion.length_squared() < 1e-16 or space == null:
		return 0.0
	var hit: PackedFloat32Array = space.cast_motion(_query(feet, motion))
	if hit.is_empty():
		return _component(motion)
	var safe := clampf(float(hit[0]), 0.0, 1.0)
	return _component(motion) * safe


func _component(motion: Vector3) -> float:
	if absf(motion.y) >= absf(motion.x) and absf(motion.y) >= absf(motion.z):
		return motion.y
	if absf(motion.x) >= absf(motion.z):
		return motion.x
	return motion.z
