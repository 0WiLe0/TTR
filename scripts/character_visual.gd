extends Node3D

## Plays the Mixamo clips from the movement state and exposes the hand bones for the ropes.

const _LOOP := {
	"idle": true,
	"walk": true,
	"run": true,
	"fall": true,
	"land": false,
	"cable_left": true,
	"cable_right": true,
	"cable_both": true,
	"cable_flight": true,
}

var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _clips: Dictionary = {}
var _current := ""
var _land_left := 0.0
var _air_time := 0.0
var _was_air := false
var _left_bone := -1
var _right_bone := -1
var _head_bones: Array[int] = []


func _ready() -> void:
	# After AnimationPlayer, so the head stays collapsed for the first-person camera.
	process_priority = -20
	_player = _find_type(self, "AnimationPlayer") as AnimationPlayer
	_skeleton = _find_type(self, "Skeleton3D") as Skeleton3D
	if _player == null:
		push_error("У персонажа нет AnimationPlayer")
		return
	for anim_name in _LOOP:
		var resolved := _resolve(anim_name)
		if resolved == "":
			push_warning("Нет клипа %s" % anim_name)
			continue
		_clips[anim_name] = resolved
		var anim := _player.get_animation(resolved)
		anim.loop_mode = Animation.LOOP_LINEAR if _LOOP[anim_name] else Animation.LOOP_NONE
	_cache_hands()
	_play("idle", 0.0)


func _process(_delta: float) -> void:
	if _skeleton == null:
		return
	for index in _head_bones:
		_skeleton.set_bone_pose_scale(index, Vector3(0.001, 0.001, 0.001))


func follow(body: ReferenceBody, delta: float) -> void:
	global_position = body.visual_feet()
	# Rest pose faces +Z. The camera looks along -basis.z, which is opposite a plain yaw, so add half a turn.
	global_rotation = Vector3(0.0, OdmKernel.godot_yaw(body.mc_yaw) + PI, 0.0)
	if _player == null:
		return
	_update_anim(body, delta)


func hand_position(is_left: bool) -> Variant:
	if _skeleton == null:
		return null
	var index := _left_bone if is_left else _right_bone
	if index < 0:
		return null
	return _skeleton.to_global(_skeleton.get_bone_global_pose(index).origin)


func _update_anim(body: ReferenceBody, delta: float) -> void:
	var horiz := Vector2(body.velocity.x, body.velocity.z).length()
	var left_on := body.left.active
	var right_on := body.right.active
	var hooked := left_on or right_on
	if not body.on_ground and not hooked:
		_air_time += delta
		_was_air = true
	elif body.on_ground and _was_air:
		_was_air = false
		if _air_time > 0.28 and not hooked:
			_land_left = 0.58
		_air_time = 0.0
	if hooked:
		_land_left = 0.0
		_was_air = false
		_air_time = 0.0
	if _land_left > 0.0:
		_land_left -= delta
		_play("land", 0.06)
		_player.speed_scale = 1.0
		return

	var clip := "idle"
	var scale := 1.0
	if left_on and right_on:
		if horiz > 0.3 or absf(body.velocity.y) > 0.25:
			clip = "cable_flight"
			scale = clampf(horiz / 0.45, 0.85, 1.35)
		else:
			clip = "cable_both"
	elif left_on:
		clip = "cable_left"
	elif right_on:
		clip = "cable_right"
	elif not body.on_ground:
		clip = "fall"
	elif horiz > 0.03 and body._key_sprint:
		clip = "run"
		scale = clampf(horiz / 0.22, 0.75, 1.55)
	elif horiz > 0.03:
		clip = "walk"
		scale = clampf(horiz / 0.16, 0.55, 1.45)
		if body._key_sneak:
			scale *= 0.65
	_play(clip, 0.16)
	_player.speed_scale = scale


func _play(clip: String, blend: float) -> void:
	if _current == clip:
		return
	var resolved: String = _clips.get(clip, "")
	if resolved == "":
		return
	_current = clip
	_player.play(resolved, blend)


func _cache_hands() -> void:
	if _skeleton == null:
		return
	for index in _skeleton.get_bone_count():
		var bone_name := _skeleton.get_bone_name(index)
		if bone_name.ends_with("LeftHand") and "Index" not in bone_name:
			_left_bone = index
		elif bone_name.ends_with("RightHand") and "Index" not in bone_name:
			_right_bone = index
		elif bone_name.ends_with("Head") or bone_name.ends_with("HeadTop_End"):
			_head_bones.append(index)


func _resolve(anim_name: String) -> String:
	if _player.has_animation(anim_name):
		return anim_name
	for existing in _player.get_animation_list():
		if existing == anim_name or existing.ends_with(anim_name):
			return existing
	return ""


func _find_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found := _find_type(child, type_name)
		if found:
			return found
	return null
