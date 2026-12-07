extends SceneTree

class Probe extends SkeletonModifier3D:
	var log: Array[String] = []
	func _process_modification() -> void:
		log.append("plain")
	func _process_modification_with_delta(delta: float) -> void:
		log.append("delta:%s" % delta)

func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	var skel := Skeleton3D.new()
	skel.add_bone("Hips")
	skel.set_bone_rest(0, Transform3D(Basis(), Vector3(0, 1, 0)))
	var probe := Probe.new()
	skel.add_child(probe)
	root.add_child(skel)
	await process_frame
	await process_frame
	await process_frame
	print("LOG ", probe.log)
	quit()
