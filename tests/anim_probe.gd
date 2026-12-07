extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/character.tscn")
	if packed == null:
		print("PROBE fail: scene did not load")
		quit(1)
		return
	var node := packed.instantiate()
	root.add_child(node)
	var player := _find(node, "AnimationPlayer") as AnimationPlayer
	var skeleton := _find(node, "Skeleton3D") as Skeleton3D
	if player == null or skeleton == null:
		print("PROBE fail player=", player, " skeleton=", skeleton)
		quit(1)
		return
	print("ANIMS ", player.get_animation_list())
	print("BONES ", skeleton.get_bone_count())
	var hands: Array[String] = []
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i)
		if bone_name.ends_with("Hand") and "Index" not in bone_name:
			hands.append(bone_name)
	print("HANDS ", hands)
	print("SKEL_XFORM ", skeleton.transform)
	print("SKEL_PARENT ", skeleton.get_parent().name, " ", skeleton.get_parent().transform)
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i)
		if bone_name.ends_with("LeftHand") or bone_name.ends_with("RightHand") or bone_name.ends_with("Head") or bone_name.ends_with("Hips"):
			if "Index" in bone_name or "Toe" in bone_name:
				continue
			var origin: Vector3 = skeleton.get_bone_global_rest(i).origin
			print("WORLD ", bone_name, " ", skeleton.to_global(origin))
	var mesh := _find(node, "MeshInstance3D") as MeshInstance3D
	if mesh:
		print("MESH_AABB ", mesh.get_aabb())
	var body_scene: PackedScene = load("res://scenes/player.tscn")
	var body: Node = body_scene.instantiate()
	root.add_child(body)
	var visual := body.get_node("CharacterVisual")
	var left_hand: Variant = visual.call("hand_position", true)
	var right_hand: Variant = visual.call("hand_position", false)
	print("PLAYER_HANDS ", left_hand, " ", right_hand)
	print("PLAYER_YAW ", body.mc_yaw, " VISUAL_Y ", visual.global_rotation.y)
	await process_frame
	await process_frame
	var body_skeleton := _find(visual, "Skeleton3D") as Skeleton3D
	for i in body_skeleton.get_bone_count():
		var bone_name := body_skeleton.get_bone_name(i)
		if "Head" in bone_name:
			print("HEAD ", bone_name, " ", body_skeleton.get_bone_pose_scale(i))
	var camera := _find(body, "Camera3D") as Camera3D
	print("CAM ", camera.global_position, " EYE ", body.visual_feet() + Vector3(0.0, OdmKernel.EYE_HEIGHT, 0.0))
	quit(0)


func _find(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found := _find(child, type_name)
		if found:
			return found
	return null
