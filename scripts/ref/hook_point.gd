extends RefCounted
class_name RefHook

var active := false
var extending := false
var retracting := false
var position := Vector3.ZERO
var start_position := Vector3.ZERO
var shoot_ms := 0.0
var retract_ms := 0.0
var player_velocity := Vector3.ZERO
var smoothed_bend := Vector3.ZERO
var max_rope_length := 0.0


func ready() -> bool:
	return active and not extending and not retracting


func set_hook(target: Vector3, start: Vector3, now_ms: float) -> void:
	position = target
	start_position = start
	active = true
	extending = true
	retracting = false
	shoot_ms = now_ms
	max_rope_length = start.distance_to(target)


func start_retract(leg: Vector3, now_ms: float) -> void:
	retracting = true
	extending = false
	retract_ms = now_ms
	start_position = leg


func release() -> void:
	active = false
	extending = false
	retracting = false
	player_velocity = Vector3.ZERO
	max_rope_length = 0.0


func _now() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func extension_progress() -> float:
	var t := minf(1.0, (_now() - shoot_ms) / 150.0)
	if t >= 1.0:
		extending = false
	return t


func retraction_progress() -> float:
	var t := minf(1.0, (_now() - retract_ms) / 200.0)
	if t >= 1.0:
		release()
	return t


func current_position() -> Vector3:
	if retracting:
		var t := retraction_progress()
		return position.lerp(start_position, t)
	if extending:
		var t := extension_progress()
		return start_position.lerp(position, t)
	return position


func state_name() -> String:
	if not active:
		return "нет"
	if extending:
		return "выстрел"
	if retracting:
		return "возврат"
	return "закреплён"
