extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/level_lab.tscn")
	var world: Node = packed.instantiate()
	root.add_child(world)
	for _i in 50:
		await process_frame
	var body: ReferenceBody = world.get_node("Player")
	var sun: DirectionalLight3D = world.get_node("Sun")
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var pad_query := PhysicsRayQueryParameters3D.create(Vector3(0, 3, 0), Vector3(0, -2, 0))
	pad_query.collision_mask = 1
	var pad_hit: Dictionary = space.intersect_ray(pad_query)
	var block: CyclopsBlock = CyclopsBlock.new()
	var volume: ConvexVolume = ConvexVolume.new()
	volume.init_block(AABB(Vector3.ZERO, Vector3(4, 2, 4)))
	block.mesh_vector_data = volume.to_mesh_vector_data()
	block.collision_layer = 1
	block.position = Vector3(20, 0, 0)
	world.get_node("Level").add_child(block)
	await physics_frame
	await physics_frame
	var block_query := PhysicsRayQueryParameters3D.create(Vector3(22, 6, 2), Vector3(22, -2, 2))
	block_query.collision_mask = 1
	var block_hit: Dictionary = space.intersect_ray(block_query)
	var eye := body.sim_pos + Vector3(0, 1.62, 0)
	var cable_query := PhysicsRayQueryParameters3D.create(eye, Vector3(22, 1, 2))
	cable_query.collision_mask = 1
	var cable_hit: Dictionary = space.intersect_ray(cable_query)
	print("LAB y=", body.sim_pos.y, " ground=", body.on_ground, " pad=", not pad_hit.is_empty(), " block=", not block_hit.is_empty(), " cable=", not cable_hit.is_empty())
	print("SUN ", sun.rotation_degrees)
	var ok := body.on_ground and body.sim_pos.y > -0.2 and body.sim_pos.y < 1.2
	ok = ok and not pad_hit.is_empty() and not block_hit.is_empty() and not cable_hit.is_empty()
	if not ok:
		quit(1)
		return
	quit(0)
