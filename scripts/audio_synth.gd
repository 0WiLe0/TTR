extends RefCounted
class_name AudioSynth

const RATE := 22050
const HALL_BUS := "Hall"
const FAR_BUS := "Far"


static func load_wav_file(path: String, looped: bool) -> AudioStreamWAV:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("wav missing: %s" % path)
		return null
	var bytes := file.get_buffer(file.get_length())
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		push_error("wav invalid: %s" % path)
		return null
	var offset := 12
	var channels := 1
	var rate := RATE
	var bits := 16
	var data := PackedByteArray()
	while offset + 8 <= bytes.size():
		var chunk := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var size := bytes.decode_u32(offset + 4)
		var start := offset + 8
		if chunk == "fmt ":
			channels = bytes.decode_u16(start + 2)
			rate = bytes.decode_u32(start + 4)
			bits = bytes.decode_u16(start + 14)
		elif chunk == "data":
			data = bytes.slice(start, start + size)
			break
		offset = start + size
		if size % 2 == 1:
			offset += 1
	if data.is_empty():
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = channels > 1
	stream.data = data
	if looped:
		var frame_bytes := channels * (bits / 8)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = data.size() / maxi(frame_bytes, 1)
	return stream


static func setup_world_bus() -> void:
	if AudioServer.get_bus_index(HALL_BUS) < 0:
		_make_hall_bus()
	if AudioServer.get_bus_index(FAR_BUS) < 0:
		_make_far_bus()


static func _make_hall_bus() -> void:
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, HALL_BUS)
	AudioServer.set_bus_send(idx, "Master")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.98
	reverb.damping = 0.18
	reverb.spread = 1.0
	reverb.hipass = 0.04
	reverb.dry = 0.78
	reverb.wet = 0.58
	reverb.predelay_msec = 120.0
	reverb.predelay_feedback = 0.22
	AudioServer.add_bus_effect(idx, reverb)
	var delay := AudioEffectDelay.new()
	delay.dry = 1.0
	delay.tap1_active = true
	delay.tap1_delay_ms = 260.0
	delay.tap1_level_db = -10.5
	delay.tap1_pan = -0.35
	delay.tap2_active = true
	delay.tap2_delay_ms = 580.0
	delay.tap2_level_db = -16.0
	delay.tap2_pan = 0.4
	delay.feedback_active = true
	delay.feedback_delay_ms = 860.0
	delay.feedback_level_db = -22.0
	delay.feedback_lowpass = 1200.0
	AudioServer.add_bus_effect(idx, delay)


static func _make_far_bus() -> void:
	AudioServer.add_bus()
	var far_idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(far_idx, FAR_BUS)
	AudioServer.set_bus_send(far_idx, "Master")
	var far_reverb := AudioEffectReverb.new()
	far_reverb.room_size = 1.0
	far_reverb.damping = 0.12
	far_reverb.spread = 1.0
	far_reverb.hipass = 0.08
	far_reverb.dry = 0.28
	far_reverb.wet = 0.82
	far_reverb.predelay_msec = 180.0
	far_reverb.predelay_feedback = 0.35
	AudioServer.add_bus_effect(far_idx, far_reverb)
	var far_delay := AudioEffectDelay.new()
	far_delay.dry = 0.7
	far_delay.tap1_active = true
	far_delay.tap1_delay_ms = 420.0
	far_delay.tap1_level_db = -8.0
	far_delay.tap1_pan = -0.45
	far_delay.tap2_active = true
	far_delay.tap2_delay_ms = 880.0
	far_delay.tap2_level_db = -14.0
	far_delay.tap2_pan = 0.5
	far_delay.feedback_active = true
	far_delay.feedback_delay_ms = 1100.0
	far_delay.feedback_level_db = -18.0
	far_delay.feedback_lowpass = 900.0
	AudioServer.add_bus_effect(far_idx, far_delay)


static func shot() -> AudioStreamWAV:
	return _oneshot(0.09, func(t: float) -> float:
		var env := exp(-t * 42.0)
		var noise := _noise(int(t * RATE) + 3)
		var tick := sin(TAU * (680.0 - t * 2400.0) * t) * exp(-t * 55.0)
		return (noise * 0.55 + tick * 0.5) * env
	)


static func attach() -> AudioStreamWAV:
	return _oneshot(0.46, func(t: float) -> float:
		var thud := sin(TAU * 68.0 * t) * exp(-t * 9.0) + sin(TAU * 42.0 * t) * exp(-t * 7.0) * 0.65
		var crack := _noise(int(t * RATE) + 41) * exp(-t * 38.0)
		var grit := _noise(int(t * RATE) + 73) * exp(-t * 16.0)
		var clang := sin(TAU * 212.0 * t) * exp(-t * 11.0)
		clang += sin(TAU * 318.0 * t) * exp(-t * 14.0) * 0.55
		clang += sin(TAU * 507.0 * t) * exp(-t * 22.0) * 0.28
		var scrape := sin(TAU * (140.0 + t * 90.0) * t) * exp(-t * 8.0) * 0.18
		return thud * 0.72 + crack * 0.42 + grit * 0.22 + clang * 0.38 + scrape
	)


static func structure_boom() -> AudioStreamWAV:
	return _oneshot(2.4, func(t: float) -> float:
		var env := exp(-t * 1.6) * (1.0 - exp(-t * 18.0))
		var low := sin(TAU * (38.0 - t * 8.0) * t) * 0.85
		var mid := sin(TAU * (72.0 - t * 10.0) * t) * 0.28
		return (low + mid) * env
	)


static func structure_groan() -> AudioStreamWAV:
	return _oneshot(3.6, func(t: float) -> float:
		var env := sin(clampf(t / 3.6, 0.0, 1.0) * PI)
		var drop := 92.0 - t * 18.0
		var tone := sin(TAU * drop * t) * 0.55 + sin(TAU * drop * 1.5 * t) * 0.18
		var scrape := sin(TAU * (48.0 + sin(t * 7.0) * 6.0) * t) * 0.12
		return (tone + scrape) * env * 0.9
	)


static func timer_beep() -> AudioStreamWAV:
	return _oneshot(0.35, func(t: float) -> float:
		var env := exp(-t * 6.0)
		return sin(TAU * 880.0 * t) * env * 0.7 + sin(TAU * 440.0 * t) * env * 0.25
	)


static func dry_fire() -> AudioStreamWAV:
	return _oneshot(0.04, func(t: float) -> float:
		return _noise(int(t * RATE) + 9) * exp(-t * 90.0) * 0.45
	)


static func land() -> AudioStreamWAV:
	return _oneshot(0.18, func(t: float) -> float:
		var thud := sin(TAU * 62.0 * t) * exp(-t * 10.0)
		var noise := _noise(int(t * RATE) + 4) * exp(-t * 22.0)
		return thud * 0.7 + noise * 0.35
	)


static func wall() -> AudioStreamWAV:
	return _oneshot(0.11, func(t: float) -> float:
		var knock := sin(TAU * 140.0 * t) * exp(-t * 18.0)
		var noise := _noise(int(t * RATE) + 27) * exp(-t * 32.0)
		return knock * 0.4 + noise * 0.55
	)


static func wind() -> AudioStreamWAV:
	return _loop(2.0, 0.12, func(i: int, _n: int) -> float:
		return _noise(i + 11)
	, 0.045, 40.0)


static func thrust() -> AudioStreamWAV:
	return _loop(1.4, 0.08, func(i: int, _n: int) -> float:
		var t := float(i) / float(RATE)
		var rumble := sin(TAU * 58.0 * t) * 0.45 + sin(TAU * 116.0 * t) * 0.18
		return _noise(i + 90) * 0.85 + rumble
	, 0.18, 0.0)


static func breath() -> AudioStreamWAV:
	return _loop(3.8, 0.22, func(i: int, _n: int) -> float:
		var t := float(i) / float(RATE)
		var cycle := fmod(t, 3.8)
		var env := 0.0
		var chest := 96.0
		var air := _noise(i + 911)
		if cycle < 1.35:
			var u := cycle / 1.35
			env = sin(u * PI) * 0.62
			chest = 150.0 + u * 36.0
			air *= 0.9 + u * 0.2
		elif cycle < 1.55:
			env = 0.02
		elif cycle < 3.45:
			var u := (cycle - 1.55) / 1.9
			env = sin(u * PI) * 1.0
			chest = 108.0 - u * 22.0
			air *= 0.75
		var glottal := sin(TAU * chest * t) * 0.16 + sin(TAU * chest * 0.5 * t) * 0.1
		return (air * 0.82 + glottal) * env
	, 0.16, 0.0)


static func retract() -> AudioStreamWAV:
	return _oneshot(0.16, func(t: float) -> float:
		var zip := _noise(int(t * RATE) + 70) * exp(-t * 14.0)
		var tone := sin(TAU * (420.0 + t * 900.0) * t) * exp(-t * 18.0)
		return zip * 0.55 + tone * 0.25
	)


static func flight() -> AudioStreamWAV:
	return _loop(1.8, 0.1, func(i: int, _n: int) -> float:
		var t := float(i) / float(RATE)
		var air := _noise(i + 400)
		var rush := sin(TAU * 90.0 * t) * 0.15
		return air * 0.7 + rush
	, 0.08, 30.0)


static func boost_loop() -> AudioStreamWAV:
	return _loop(1.2, 0.06, func(i: int, _n: int) -> float:
		var t := float(i) / float(RATE)
		var roar := _noise(i + 800) * 0.8
		var tone := sin(TAU * 70.0 * t) * 0.35 + sin(TAU * 140.0 * t) * 0.12
		return roar + tone
	, 0.22, 0.0)


static func tension() -> AudioStreamWAV:
	return _loop(1.6, 0.1, func(i: int, _n: int) -> float:
		var t := float(i) / float(RATE)
		var creak := 0.55 + 0.45 * sin(TAU * 7.0 * t)
		return _noise(i + 240) * creak
	, 0.03, 90.0)


static func _oneshot(duration: float, fn: Callable) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		samples[i] = fn.call(float(i) / float(RATE))
	return _to_wav(samples, false)


static func _loop(duration: float, fade_sec: float, source: Callable, lowpass: float, tone: float) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp := 0.0
	for i in count:
		var white: float = source.call(i, count)
		lp += (white - lp) * lowpass
		var sample := lp
		if tone > 1.0:
			var t := float(i) / float(RATE)
			sample = sample * 0.75 + sin(TAU * tone * t) * 0.08
		samples[i] = sample
	_overlap_loop(samples, int(fade_sec * RATE))
	var peak := 0.001
	for i in samples.size():
		peak = maxf(peak, absf(samples[i]))
	var gain := 0.8 / peak
	for i in samples.size():
		samples[i] *= gain
	return _to_wav(samples, true)


static func _overlap_loop(samples: PackedFloat32Array, fade: int) -> void:
	if fade < 8 or fade * 2 >= samples.size():
		return
	var original := samples.duplicate()
	var keep := samples.size() - fade
	for i in keep:
		samples[i] = original[i]
	for i in fade:
		var w := float(i) / float(fade)
		samples[i] = lerpf(original[keep + i], original[i], w)
	samples.resize(keep)


static func _to_wav(samples: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var value := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = value & 255
		bytes[i * 2 + 1] = (value >> 8) & 255
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream


static func _noise(i: int) -> float:
	var x := i * 1103515245 + 12345
	return float((x >> 16) & 65535) / 32768.0 - 1.0
