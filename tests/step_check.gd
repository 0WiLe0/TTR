extends SceneTree
func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var n := 0
	for path in ["res://audio/steps/step_01.wav","res://audio/steps/step_02.wav","res://audio/steps/step_03.wav","res://audio/steps/step_04.wav","res://audio/steps/step_06.wav"]:
		var s := AudioSynth.load_wav_file(path, false)
		if s:
			n += 1
			print(path, " len=", s.get_length())
		else:
			print("FAIL ", path)
	print("loaded=", n)
	quit(0)
