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

func _ready() -> void:
	add_to_group("weather_controller")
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
	var weather_name := "Дождь" if _weather_mode == "rain" else ("Облачно" if _weather_mode == "cloudy" else "Ясно")
	var hour := int(_day_clock * 24.0)
	return "%s  •  %02d:00" % [weather_name, hour]

func _cycle_weather() -> void:
	var roll := randf()
	if _weather_mode == "rain":
		_weather_mode = "cloudy" if roll < 0.72 else "clear"
	elif roll < 0.18:
		_weather_mode = "rain"
	elif roll < 0.52:
		_weather_mode = "cloudy"
	else:
		_weather_mode = "clear"
	_apply_weather()

func _apply_weather() -> void:
	var raining := _weather_mode == "rain"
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
		env.fog_density = 0.0014 if _weather_mode == "cloudy" else (0.0028 if raining else 0.0007)
		env.ambient_light_energy = 0.58 if raining else (0.66 if _weather_mode == "cloudy" else 0.78)
	if _sky_material:
		if raining:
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
		sun.light_energy = intensity
		sun.light_color = Color(1.0, 0.78, 0.60) if daylight < 0.12 else Color(1.0, 0.96, 0.86)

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
