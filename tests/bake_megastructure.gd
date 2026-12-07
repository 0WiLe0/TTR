extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var builder: Node3D = load("res://scripts/megastructure.gd").new()
	builder.name = "Megastructure"
	root.add_child(builder)
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	spawn.position = builder.get("spawn_feet")
	builder.add_child(spawn)
	var look := Marker3D.new()
	look.name = "LookTarget"
	look.position = builder.get("look_target")
	builder.add_child(look)
	_claim(builder, builder)
	builder.set_script(null)
	var packed := PackedScene.new()
	var pack_err := packed.pack(builder)
	if pack_err != OK:
		push_error("pack failed %s" % pack_err)
		quit(1)
		return
	var save_err := ResourceSaver.save(packed, "res://scenes/megastructure.tscn")
	if save_err != OK:
		push_error("save failed %s" % save_err)
		quit(1)
		return
	print("SAVED nodes=", _count(builder), " children=", builder.get_child_count())
	quit(0)


func _claim(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		_claim(child, scene_root)


func _count(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _count(child)
	return total
