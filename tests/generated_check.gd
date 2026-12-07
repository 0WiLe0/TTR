extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/generated.tscn")
	if packed == null:
		push_error("generated scene missing")
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	for _i in 8:
		await process_frame
	var level: Node = world.get_node("Megastructure")
	var body: ReferenceBody = world.get_node("Player")
	var spawn: Node3D = level.get_node("Spawn")
	var geo: Node = level.get_node("Geometry")
	var seed_a: int = level.last_seed
	var count_a := geo.get_child_count()
	var on_spawn := body.sim_pos.distance_to(spawn.position) < 0.2
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var pad_query := PhysicsRayQueryParameters3D.create(spawn.position + Vector3(0, 3, 0), spawn.position + Vector3(0, -3, 0))
	pad_query.collision_mask = 1
	var pad_hit: Dictionary = space.intersect_ray(pad_query)
	var goal_a: Vector3 = level.goal_center
	if not level.is_on_goal(goal_a + Vector3(0, 0.2, 0)):
		push_error("goal detector failed")
		quit(1)
		return
	level.generate()
	await process_frame
	var seed_b: int = level.last_seed
	var count_b: int = level.get_node("Geometry").get_child_count()
	var rise: float = level.goal_center.y - spawn.position.y
	var xz: float = Vector2(level.goal_center.x - spawn.position.x, level.goal_center.z - spawn.position.z).length()
	print("GEN spawn=", spawn.position, " goal=", level.goal_center, " rise=", rise, " xz=", xz, " children_a=", count_a, " children_b=", count_b, " seed_a=", seed_a, " seed_b=", seed_b, " on_spawn=", on_spawn, " pad=", not pad_hit.is_empty())
	var ok: bool = count_a > 40 and count_b > 40 and seed_a != seed_b
	ok = ok and rise > 30.0 and xz > 20.0
	ok = ok and level.get_node_or_null("LookTarget") != null and not pad_hit.is_empty()
	if not ok:
		quit(1)
		return
	quit(0)
