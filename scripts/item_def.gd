extends RefCounted

var id := ""
var name := ""
var description := ""
var mass := 1.0
var width := 1
var height := 1
var value := 0
var color := Color.WHITE


func footprint(rot: int) -> Vector2i:
	if rot % 2 == 1:
		return Vector2i(height, width)
	return Vector2i(width, height)
