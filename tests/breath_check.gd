extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	AudioSynth.setup_world_bus()
	var packed: PackedScene = load("res://scenes/player.tscn")
	var body: Node = packed.instantiate()
	root.add_child(body)
	await process_frame
	await process_frame
	var breath: AudioStreamPlayer = body.get("_breath")
	print("breath_null=", breath == null)
	if breath:
		print("playing=", breath.playing, " vol=", breath.volume_db, " bus=", breath.bus, " stream=", breath.stream)
		if breath.stream:
			print("len=", breath.stream.get_length(), " class=", breath.stream.get_class())
			if breath.stream is AudioStreamWAV:
				var wav := breath.stream as AudioStreamWAV
				print("wav_loop=", wav.loop_mode, " end=", wav.loop_end, " rate=", wav.mix_rate)
	quit(0)
