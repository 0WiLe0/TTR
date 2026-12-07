extends SceneTree
func _init() -> void:
	for p in Environment.new().get_property_list():
		if str(p["name"]).contains("tonemap"):
			print("PROP ", p["name"], " ", p["hint_string"])
	var names = ["TONE_MAP_LINEAR", "TONE_MAP_REINHARDT", "TONE_MAP_FILMIC", "TONE_MAP_ACES", "TONE_MAP_AGX"]
	for n in names:
		print(n, " ", n in Environment)
	quit()
