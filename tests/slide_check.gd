extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	_box(world, Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0), 0.0)
	_box(world, Vector3(4.5, 3.0, 0.0), Vector3(1.0, 6.0, 8.0), 0.0)
	_box(world, Vector3(0.0, 3.0, 24.0), Vector3(20.0, 6.0, 0.4), PI * 0.25)
	for _frame in 3:
		await physics_frame
	var collision := McCollision.new()
	collision.setup(world.get_world_3d().direct_space_state)
	var glance: Dictionary = collision.slide_move(Vector3(1.2, 0.2, 0.0), Vector3(3.0, 0.0, 2.0))
	var glance_vel: Vector3 = glance["velocity"]
	print("GLANCE vel=", glance_vel, " pos=", glance["position"])
	if glance_vel.z < 1.5 or absf(glance_vel.x) > 0.2:
		push_error("axis wall did not keep the along-wall speed")
		quit(1)
		return
	var head: Dictionary = collision.slide_move(Vector3(1.2, 0.2, 4.0), Vector3(4.0, 0.0, 0.0))
	var head_vel: Vector3 = head["velocity"]
	print("HEAD vel=", head_vel, " pos=", head["position"])
	if head_vel.length() > 0.25:
		push_error("head-on hit kept speed")
		quit(1)
		return
	var probe_from := Vector3(0.0, 0.2, 20.0)
	var probe_motion := Vector3(0.0, 0.0, 8.0)
	var probe_hit: PackedFloat32Array = collision.space.cast_motion(collision._query(probe_from, probe_motion))
	if probe_hit.is_empty() or float(probe_hit[0]) >= 0.999:
		push_error("diagonal probe missed the wall")
		quit(1)
		return
	var contact: Vector3 = probe_from + probe_motion * float(probe_hit[0])
	var normal: Vector3 = collision._normal_at(contact + probe_motion.normalized() * 0.08)
	if normal.length_squared() < 0.25:
		normal = collision._normal_at(contact)
	normal = normal.normalized()
	var tangent: Vector3 = normal.cross(Vector3.UP)
	if tangent.length_squared() < 0.01:
		push_error("diagonal normal was vertical")
		quit(1)
		return
	tangent = tangent.normalized()
	var approach := contact + normal * 0.35
	approach.y = 0.2
	var diagonal_motion := tangent * 4.0 - normal * 1.5
	var diagonal: Dictionary = collision.slide_move(approach, diagonal_motion)
	var diagonal_vel: Vector3 = diagonal["velocity"]
	var old := _axis_stop(collision, approach, diagonal_motion)
	print("DIAGONAL normal=", normal, " slide=", diagonal_vel, " axis_stop=", old)
	if diagonal_vel.length() < 3.2:
		push_error("diagonal wall ate the slide speed")
		quit(1)
		return
	if old.length() > diagonal_vel.length() * 0.55:
		push_error("axis stop was expected to eat the diagonal hit")
		quit(1)
		return
	var drop: Dictionary = collision.slide_move(Vector3(0.0, 2.0, -8.0), Vector3(1.2, -3.0, 0.0))
	var drop_vel: Vector3 = drop["velocity"]
	print("DROP vel=", drop_vel, " grounded=", drop["grounded"], " pos=", drop["position"])
	if not drop["grounded"] or drop_vel.y < -0.05 or drop_vel.x < 0.8:
		push_error("floor landing did not keep horizontal speed")
		quit(1)
		return
	print("SLIDE OK")
	quit(0)


func _box(parent: Node3D, center: Vector3, size: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = center
	body.rotation.y = yaw
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	body.add_child(shape_node)
	parent.add_child(body)


func _axis_stop(collision: McCollision, feet: Vector3, motion: Vector3) -> Vector3:
	var moved := collision.sweep(feet, motion)
	var vel := motion
	if absf(moved.x - motion.x) > 1e-5:
		vel.x = 0.0
	if absf(moved.z - motion.z) > 1e-5:
		vel.z = 0.0
	if motion.y < 0.0 and moved.y > motion.y + 1e-5:
		vel.y = 0.0
	return vel
