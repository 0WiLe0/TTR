extends RefCounted
class_name FuelStation

## Stationary refuel volume. Spawn uses one; later map stations append more.

var center := Vector3.ZERO
var radius := 7.0
var height := 4.5


func contains(feet: Vector3) -> bool:
	if absf(feet.y - center.y) > height:
		return false
	return Vector2(feet.x - center.x, feet.z - center.z).length() <= radius
