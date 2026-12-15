extends Node3D
## Lightweight day/night and weather controller tuned for mobile rendering.

var world_environment: WorldEnvironment
var sun: DirectionalLight3D
var follow_target: Node3D
var _day_clock := 0.28
var _weather_clock := 0.0
var _weather_duration := 105.0
var _weather_mode := "clear"
var _rain: CPUParticles3D
var _rain_audio: AudioStreamPlayer3D
var _sky_material: ProceduralSkyMaterial
var _lightning_clock := 18.0
var _lightning_flash_timer := 0.0
var _thunder_delay := -1.0
var _thunder_rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("weather_controller")
	_thunder_rng.randomize()
	_lightning_clock = _thunder_rng.randf_range(8.0, 16.0)
	_build_rain()
	_apply_weather()

func _process(delta: float) -> void:
	_day_clock = fposmod(_day_clock + delta / 1500.0, 1.0)
	_update_sun()
	_weather_clock += delta
	if _weather_clock >= _weather_duration:
		_weather_clock = 0.0
		_weather_duration = randf_range(85.0, 145.0)
		_cycle_weather()
	_update_storm_effects(delta)
	if is_instance_valid(follow_target) and _rain:
		_rain.global_position = follow_target.global_position + Vector3(0, 22, 0)

func setup(environment_node: WorldEnvironment, sun_node: DirectionalLight3D, target: Node3D = null) -> void:
	world_environment = environment_node
	sun = sun_node
	if target != null:
		follow_target = target
	if world_environment and world_environment.environment and world_environment.environment.sky:
		_sky_material = world_environment.environment.sky.sky_material as ProceduralSkyMaterial
	_update_sun()
	_apply_weather()

func is_night() -> bool:
	return _day_clock < 0.22 or _day_clock > 0.76

func get_day_progress() -> float:
	return _day_clock

func get_weather_mode() -> String:
	return _weather_mode

func get_weather_text() -> String:
	var weather_name := "Гроза" if _weather_mode == "storm" else ("Дождь" if _weather_mode == "rain" else ("Облачно" if _weather_mode == "cloudy" else "Ясно"))
	var hour := int(_day_clock * 24.0)
	return "%s  •  %02d:00" % [weather_name, hour]

func _cycle_weather() -> void:
	var roll := randf()
	if _weather_mode == "storm":
		_weather_mode = "rain" if roll < 0.48 else ("cloudy" if roll < 0.86 else "clear")
	elif _weather_mode == "rain":
		_weather_mode = "storm" if roll < 0.12 else ("cloudy" if roll < 0.76 else "clear")
	elif roll < 0.10:
		_weather_mode = "storm"
	elif roll < 0.30:
		_weather_mode = "rain"
	elif roll < 0.62:
		_weather_mode = "cloudy"
	else:
		_weather_mode = "clear"
	_apply_weather()

func _apply_weather() -> void:
	var raining := _weather_mode == "rain" or _weather_mode == "storm"
	if _rain:
		_rain.emitting = raining
	if _rain_audio:
		if raining and not _rain_audio.playing:
			_rain_audio.play()
		elif not raining and _rain_audio.playing:
			_rain_audio.stop()
	if world_environment and world_environment.environment:
		var env := world_environment.environment
		env.fog_enabled = _weather_mode != "clear"
		env.fog_density = 0.0038 if _weather_mode == "storm" else (0.0014 if _weather_mode == "cloudy" else (0.0028 if raining else 0.0007))
		env.ambient_light_energy = 0.42 if _weather_mode == "storm" else (0.58 if raining else (0.66 if _weather_mode == "cloudy" else 0.78))
	if _sky_material:
		if _weather_mode == "storm":
			_sky_material.sky_top_color = Color(0.018, 0.028, 0.045)
			_sky_material.sky_horizon_color = Color(0.12, 0.16, 0.20)
		elif raining:
			_sky_material.sky_top_color = Color(0.055, 0.085, 0.13)
			_sky_material.sky_horizon_color = Color(0.27, 0.32, 0.36)
		elif _weather_mode == "cloudy":
			_sky_material.sky_top_color = Color(0.13, 0.20, 0.27)
			_sky_material.sky_horizon_color = Color(0.48, 0.48, 0.46)
		else:
			_sky_material.sky_top_color = Color(0.035, 0.12, 0.27)
			_sky_material.sky_horizon_color = Color(0.88, 0.55, 0.39)

func _update_sun() -> void:
	if sun:
		var daylight := sin((_day_clock - 0.25) * TAU)
		sun.rotation_degrees = Vector3(-12.0 - daylight * 52.0, -28.0, 0.0)
		var intensity := clampf(0.18 + maxf(0.0, daylight) * 1.2, 0.12, 1.35)
		if _weather_mode == "cloudy":
			intensity *= 0.72
		elif _weather_mode == "rain":
			intensity *= 0.48
		elif _weather_mode == "storm":
			intensity *= 0.28
		sun.light_energy = intensity
		sun.light_color = Color(1.0, 0.78, 0.60) if daylight < 0.12 else Color(1.0, 0.96, 0.86)

func is_storming() -> bool:
	return _weather_mode == "storm"


func is_lightning_flash_active() -> bool:
	return _lightning_flash_timer > 0.0


func _update_storm_effects(delta: float) -> void:
	if _weather_mode != "storm":
		_lightning_flash_timer = 0.0
		_thunder_delay = -1.0
		return
	_lightning_clock -= delta
	if _lightning_clock <= 0.0:
		_lightning_clock = _thunder_rng.randf_range(14.0, 26.0)
		_lightning_flash_timer = 0.18
		_thunder_delay = _thunder_rng.randf_range(0.8, 2.2)
	_lightning_flash_timer = maxf(0.0, _lightning_flash_timer - delta)
	if _lightning_flash_timer > 0.0:
		if sun:
			sun.light_energy = maxf(sun.light_energy, 3.2)
		if world_environment and world_environment.environment:
			world_environment.environment.ambient_light_energy = maxf(world_environment.environment.ambient_light_energy, 1.25)
	if _thunder_delay >= 0.0:
		_thunder_delay -= delta
		if _thunder_delay <= 0.0:
			_play_thunder()
			_thunder_delay = -1.0


func _play_thunder() -> void:
	if not has_node("/root/AudioSystem"):
		return
	var thunder := AudioStreamPlayer3D.new()
	thunder.name = "DistantThunder"
	thunder.stream = AudioSystem.create_thunder_stream()
	thunder.bus = "Ambience"
	thunder.volume_db = -5.0
	thunder.max_distance = 220.0
	thunder.unit_size = 30.0
	if is_instance_valid(follow_target):
		var angle := _thunder_rng.randf_range(0.0, TAU)
		var distance := _thunder_rng.randf_range(35.0, 90.0)
		thunder.global_position = follow_target.global_position + Vector3(cos(angle) * distance, 14.0, sin(angle) * distance)
	add_child(thunder)
	thunder.finished.connect(thunder.queue_free)
	thunder.play()


func _build_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.name = "RainParticles"
	_rain.amount = 190
	_rain.lifetime = 1.35
	_rain.preprocess = 1.35
	_rain.emitting = false
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(42, 18, 42)
	_rain.direction = Vector3(0.04, -1.0, 0.02)
	_rain.spread = 4.0
	_rain.gravity = Vector3(0, -24, 0)
	_rain.initial_velocity_min = 22.0
	_rain.initial_velocity_max = 29.0
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.025, 0.62)
	var rain_material := StandardMaterial3D.new()
	rain_material.albedo_color = Color(0.55, 0.70, 0.82, 0.58)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	rain_mesh.material = rain_material
	_rain.mesh = rain_mesh
	add_child(_rain)
	if has_node("/root/AudioSystem"):
		_rain_audio = AudioStreamPlayer3D.new()
		_rain_audio.name = "RainAmbience"
		_rain_audio.stream = AudioSystem.create_rain_stream()
		_rain_audio.bus = "Ambience"
		_rain_audio.volume_db = -13.0
		_rain_audio.max_distance = 110.0
		add_child(_rain_audio)
