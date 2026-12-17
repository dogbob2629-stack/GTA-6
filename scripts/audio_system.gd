extends Node
## Procedural audio system. All effects are synthesized locally; no external assets required.

const MIX_RATE := 22050
const FOOTSTEP_DURATION := 0.13
const UI_DURATION := 0.10
const IMPACT_DURATION := 0.24
const ALERT_DURATION := 0.72
const MAX_CACHED_STREAMS := 48
var _ambience_parent: Node3D
var _stream_cache: Dictionary = {}
var _stream_cache_order: Array[String] = []
var _sfx_rng := RandomNumberGenerator.new()
var _footstep_variant := 0

func _ready() -> void:
	_sfx_rng.randomize()
	_ensure_bus("Music")
	_ensure_bus("Ambience")
	_ensure_bus("SFX")
	_ensure_bus("UI")
	apply_settings()

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func apply_settings() -> void:
	if not has_node("/root/GameSave"):
		return
	var values: Dictionary = GameSave.settings
	var master := clampf(float(values.get("master_volume", 0.9)), 0.0, 1.0)
	var music := clampf(float(values.get("music_volume", 0.8)), 0.0, 1.0)
	var ambience := clampf(float(values.get("ambience_volume", 0.65)), 0.0, 1.0)
	var effects := clampf(float(values.get("effects_volume", 1.0)), 0.0, 1.0)
	var ui := clampf(float(values.get("ui_volume", 1.0)), 0.0, 1.0)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Master"), master)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), music)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Ambience"), ambience)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("SFX"), effects)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("UI"), ui)

func start_ambience(parent: Node3D) -> void:
	if not is_instance_valid(parent):
		return
	if is_instance_valid(_ambience_parent) and _ambience_parent == parent:
		return
	_ambience_parent = parent
	_add_ambient_emitter(parent, "OceanAmbience", Vector3(0, 0, 92), _make_tone(52.0, 2.0, 0.20, "noise", 0.78, true), -8.0, 190.0)
	_add_ambient_emitter(parent, "CityAmbience", Vector3(0, 3, -18), _make_tone(78.0, 2.0, 0.11, "noise", 0.42, true), -17.0, 125.0)
	_add_ambient_emitter(parent, "CoastalWind", Vector3(0, 12, 0), _make_tone(115.0, 2.0, 0.10, "noise", 0.88, true), -19.0, 150.0)

func _add_ambient_emitter(parent: Node3D, node_name: String, emitter_position: Vector3, stream: AudioStream, volume: float, distance: float) -> void:
	var emitter := AudioStreamPlayer3D.new()
	emitter.name = node_name
	emitter.position = emitter_position
	emitter.stream = stream
	emitter.bus = "Ambience"
	emitter.volume_db = volume
	emitter.max_distance = distance
	emitter.unit_size = 24.0
	parent.add_child(emitter)
	emitter.play()

func _make_tone(frequency: float, duration: float, volume: float, waveform: String = "sine", noise_amount: float = 0.0, looped: bool = false) -> AudioStreamWAV:
	var cache_key := "tone|%s|%s|%s|%s|%s|%s" % [str(frequency), str(duration), str(volume), waveform, str(noise_amount), str(looped)]
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key] as AudioStreamWAV
	var stream := _build_tone(frequency, duration, volume, waveform, noise_amount, looped)
	_remember_stream(cache_key, stream)
	return stream

func _remember_stream(cache_key: String, stream: AudioStreamWAV) -> void:
	if not _stream_cache.has(cache_key):
		_stream_cache_order.append(cache_key)
	_stream_cache[cache_key] = stream
	while _stream_cache_order.size() > MAX_CACHED_STREAMS:
		var expired_key: String = _stream_cache_order.pop_front()
		_stream_cache.erase(expired_key)

func get_cached_stream_count() -> int:
	return _stream_cache.size()

func _build_tone(frequency: float, duration: float, volume: float, waveform: String = "sine", noise_amount: float = 0.0, looped: bool = false) -> AudioStreamWAV:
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

func _play_2d(stream: AudioStream, volume_db: float = 0.0, bus_name: String = "SFX", pitch_scale: float = 1.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.75, 1.3)
	player.bus = bus_name
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func release_world(parent: Node3D) -> void:
	if _ambience_parent == parent or not is_instance_valid(_ambience_parent):
		_ambience_parent = null
	stop_transient_players()

func stop_transient_players() -> void:
	## Stop and release one-shot SFX/UI players before controlled shutdown (e.g. CI smoke tests).
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			if child is AudioStreamPlayer:
				var player := child as AudioStreamPlayer
				player.stop()
				player.stream = null
			elif child is AudioStreamPlayer3D:
				var player_3d := child as AudioStreamPlayer3D
				player_3d.stop()
				player_3d.stream = null
			child.free()

func play_ui() -> void:
	_play_2d(_make_tone(720.0, UI_DURATION, 0.18), -7.0, "UI")

func play_footstep() -> void:
	# Rotate through original procedural footstep textures so repeated steps do not sound identical.
	_footstep_variant = (_footstep_variant + 1) % 4
	var frequencies := [82.0, 94.0, 108.0, 88.0]
	var noise_amounts := [0.88, 0.72, 0.80, 0.94]
	var volumes := [0.30, 0.34, 0.29, 0.32]
	var stream := _make_tone(frequencies[_footstep_variant], FOOTSTEP_DURATION, volumes[_footstep_variant], "noise", noise_amounts[_footstep_variant])
	_play_2d(stream, -5.0 + _sfx_rng.randf_range(-2.0, 1.0), "SFX", _sfx_rng.randf_range(0.90, 1.10))

func play_alert() -> void:
	_play_2d(_make_tone(880.0, ALERT_DURATION, 0.24, "square", 0.0), -8.0, "SFX")

func play_impact(position: Vector3, strength: float = 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = _make_tone(72.0, IMPACT_DURATION, clampf(0.22 * strength, 0.05, 0.55), "noise", 0.82)
	player.position = position
	player.max_distance = 42.0
	player.bus = "SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func create_horn_stream() -> AudioStreamWAV:
	return _make_tone(245.0, 0.42, 0.58, "square", 0.12, false)


func create_boat_horn_stream() -> AudioStreamWAV:
	return _make_tone(155.0, 0.72, 0.62, "saw", 0.08, false)


func create_thunder_stream() -> AudioStreamWAV:
	return _make_tone(34.0, 2.8, 0.72, "noise", 0.92, false)


func create_rain_stream() -> AudioStreamWAV:
	return _make_tone(118.0, 3.0, 0.16, "noise", 0.94, true)

func create_siren_stream() -> AudioStreamWAV:
	const CACHE_KEY := "siren|layered-loop-v1"
	if _stream_cache.has(CACHE_KEY):
		return _stream_cache[CACHE_KEY] as AudioStreamWAV
	var duration := 1.6
	var count := int(MIX_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var overtone_phase := 0.0
	for i in range(count):
		var t := float(i) / float(MIX_RATE)
		var cycle := fposmod(t, 0.8) / 0.8
		var frequency := lerpf(610.0, 980.0, cycle) if cycle < 0.5 else lerpf(980.0, 610.0, (cycle - 0.5) * 2.0)
		var slow_pulse := 0.88 + 0.12 * sin(TAU * t * 2.5)
		var fundamental := sin(phase) * 0.125
		var overtone := sin(overtone_phase) * 0.035
		var sample := (fundamental + overtone) * slow_pulse
		bytes.encode_s16(i * 2, int(round(sample * 32767.0)))
		phase += TAU * frequency / float(MIX_RATE)
		overtone_phase += TAU * frequency * 2.0 / float(MIX_RATE)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	_remember_stream(CACHE_KEY, stream)
	return stream

func create_engine_stream() -> AudioStreamWAV:
	return _make_tone(62.0, 1.2, 0.12, "saw", 0.12, true)


func create_tire_squeal_stream() -> AudioStreamWAV:
	return _make_tone(520.0, 1.0, 0.18, "saw", 0.62, true)
