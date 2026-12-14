extends Node
## Procedural audio system. All effects are synthesized locally; no external assets required.

const MIX_RATE := 22050
const FOOTSTEP_DURATION := 0.13
const UI_DURATION := 0.10
const IMPACT_DURATION := 0.24
const ALERT_DURATION := 0.72

func _make_tone(frequency: float, duration: float, volume: float, waveform: String = "sine", noise_amount: float = 0.0, looped: bool = false) -> AudioStreamWAV:
	var count := maxi(1, int(MIX_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var sample := 0.0
		match waveform:
			"square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				sample = 2.0 * fposmod(phase / TAU, 1.0) - 1.0
			"noise":
				sample = rng.randf_range(-1.0, 1.0)
			_:
				sample = sin(phase)
		sample = lerpf(sample, rng.randf_range(-1.0, 1.0), clampf(noise_amount, 0.0, 1.0))
		var envelope := 1.0
		if not looped:
			var fade_in := minf(1.0, t / 0.012)
			var fade_out := minf(1.0, (duration - t) / minf(0.055, duration * 0.45))
			envelope = fade_in * fade_out
		var value := clampf(sample * volume * envelope, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(round(value * 32767.0)))
		phase += TAU * frequency / float(MIX_RATE)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = count
	return stream

func _play_2d(stream: AudioStream, volume_db: float = 0.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func play_ui() -> void:
	_play_2d(_make_tone(720.0, UI_DURATION, 0.18), -7.0)

func play_footstep() -> void:
	_play_2d(_make_tone(95.0, FOOTSTEP_DURATION, 0.34, "noise", 0.72), -5.0)

func play_alert() -> void:
	_play_2d(_make_tone(880.0, ALERT_DURATION, 0.24, "square", 0.0), -8.0)

func play_impact(position: Vector3, strength: float = 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = _make_tone(72.0, IMPACT_DURATION, clampf(0.22 * strength, 0.05, 0.55), "noise", 0.82)
	player.position = position
	player.max_distance = 42.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func create_engine_stream() -> AudioStreamWAV:
	return _make_tone(62.0, 1.2, 0.12, "saw", 0.12, true)
