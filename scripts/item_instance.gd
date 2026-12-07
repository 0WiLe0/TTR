extends RefCounted

var uid := ""
var type_id := ""
var rot := 0
var def


func footprint() -> Vector2i:
	return def.footprint(rot)
