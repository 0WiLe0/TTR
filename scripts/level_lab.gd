extends Node3D

## Imported test map. Movement stays in scenes/player.tscn.

var _map_bounds := AABB()
var _has_bounds := false


func _ready() -> void:
	_add_collisions($Map)
	var body: ReferenceBody = $Player
	_fit_play_area(body)
	body.spawn_point = $Spawn.global_position
	body.look_target = $LookTarget.global_position
	body.reset_to_spawn()
	body._aim_at_target()
	$HUD.player = body
	$HUD.load_settings(body)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _fit_play_area(body: ReferenceBody) -> void:
	if not _has_bounds:
		return
	var far := 0.0
	var origin := _map_bounds.position
	var size := _map_bounds.size
	var corners: Array[Vector3] = [
		origin,
		origin + size,
		origin + Vector3(size.x, 0.0, 0.0),
		origin + Vector3(0.0, 0.0, size.z),
		origin + Vector3(size.x, size.y, 0.0),
		origin + Vector3(0.0, size.y, size.z),
		origin + Vector3(size.x, 0.0, size.z),
		origin + Vector3(0.0, size.y, 0.0),
	]
	for corner in corners:
		far = maxf(far, Vector2(corner.x, corner.z).length())
	body.limit_radius = far + 80.0
	body.limit_min_y = origin.y - 80.0
	body.limit_max_y = origin.y + size.y + 80.0


func _add_collisions(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node: MeshInstance3D = node
		if mesh_node.mesh != null and mesh_node.get_node_or_null("CollisionBody") == null:
			var piece: AABB = mesh_node.global_transform * mesh_node.mesh.get_aabb()
			if not _has_bounds:
				_map_bounds = piece
				_has_bounds = true
			else:
				_map_bounds = _map_bounds.merge(piece)
			var body := StaticBody3D.new()
			body.name = "CollisionBody"
			body.collision_layer = 1
			body.collision_mask = 1
			var shape := CollisionShape3D.new()
			shape.shape = mesh_node.mesh.create_trimesh_shape()
			body.add_child(shape)
			mesh_node.add_child(body)
	for child in node.get_children():
		_add_collisions(child)
