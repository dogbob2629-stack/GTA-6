extends Node3D
## Lightweight procedural seagull flock. No textures, imported assets or physics bodies.

@export_range(1, 12, 1) var bird_count := 7
@export var flight_center := Vector3.ZERO
@export var flight_radius := Vector2(62.0, 94.0)
@export var flight_height := Vector2(15.0, 23.0)

var _elapsed := 0.0
var _birds: Array[Dictionary] = []
var _wing_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("ambient_wildlife")
	_wing_material = StandardMaterial3D.new()
	_wing_material.albedo_color = Color(0.82, 0.84, 0.80)
	_wing_material.roughness = 0.92
	_spawn_flock()


func _process(delta: float) -> void:
	_elapsed += delta
	var activity := _get_current_activity_factor()
	for bird in _birds:
		var root: Node3D = bird["root"]
		root.visible = activity >= 0.08
		var phase := float(bird["phase"])
		var speed := float(bird["speed"]) * lerpf(0.35, 1.0, activity)
		var radius_x := float(bird["radius_x"])
		var radius_z := float(bird["radius_z"])
		var angle := phase + _elapsed * speed
		var bob_strength := lerpf(0.12, 0.7, activity)
		var bob := sin(_elapsed * 1.7 + phase) * bob_strength
		root.position = flight_center + Vector3(cos(angle) * radius_x, float(bird["height"]) + bob, sin(angle) * radius_z)
		root.rotation.y = -angle + PI * 0.5
		var flap_strength := lerpf(0.08, 0.48, activity)
		var flap := sin(_elapsed * 7.2 + phase) * flap_strength
		(bird["left"] as Node3D).rotation.z = flap
		(bird["right"] as Node3D).rotation.z = -flap


func _get_current_activity_factor() -> float:
	var day_progress := 0.5
	var weather_mode := "clear"
	var weather := get_tree().get_first_node_in_group("weather_controller")
	if is_instance_valid(weather):
		if weather.has_method("get_day_progress"):
			day_progress = float(weather.call("get_day_progress"))
		if weather.has_method("get_weather_mode"):
			weather_mode = str(weather.call("get_weather_mode"))
	return _get_activity_factor(day_progress, weather_mode)


func _get_activity_factor(day_progress: float, weather_mode: String) -> float:
	var daylight := sin((fposmod(day_progress, 1.0) - 0.25) * TAU)
	var daylight_factor := clampf((daylight + 0.15) / 0.5, 0.0, 1.0)
	daylight_factor = daylight_factor * daylight_factor * (3.0 - 2.0 * daylight_factor)
	var weather_factor := 1.0
	match weather_mode:
		"cloudy":
			weather_factor = 0.82
		"rain":
			weather_factor = 0.42
		"storm":
			weather_factor = 0.18
	return daylight_factor * weather_factor


func _spawn_flock() -> void:
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.91, 0.91, 0.86)
	body_material.roughness = 0.88
	for index in range(bird_count):
		var phase := TAU * float(index) / float(maxi(1, bird_count))
		var root := Node3D.new()
		root.name = "CoastalGull_%02d" % (index + 1)
		add_child(root)
		var body := MeshInstance3D.new()
		var body_mesh := SphereMesh.new()
		body_mesh.radius = 0.24
		body_mesh.height = 0.42
		body.mesh = body_mesh
		body.scale = Vector3(1.0, 0.62, 1.65)
		body.material_override = body_material
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)
		var left := _make_wing()
		left.position = Vector3(-0.20, 0.035, 0.02)
		root.add_child(left)
		var right := _make_wing()
		right.position = Vector3(0.20, 0.035, 0.02)
		right.scale.x = -1.0
		root.add_child(right)
		_birds.append({
			"root": root,
			"left": left,
			"right": right,
			"phase": phase,
			"speed": 0.075 + float(index % 3) * 0.012,
			"radius_x": flight_radius.x + float(index % 4) * 5.0,
			"radius_z": flight_radius.y - float(index % 3) * 6.0,
			"height": lerpf(flight_height.x, flight_height.y, float(index % 5) / 4.0)
		})


func _make_wing() -> MeshInstance3D:
	var wing := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.58, 0.055, 0.18)
	wing.mesh = mesh
	wing.material_override = _wing_material
	wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return wing
