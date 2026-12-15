extends CharacterBody3D
## Lightweight drivable speedboat. It floats on the animated ocean and returns passengers to shore.

@export var max_speed := 19.0
@export var acceleration := 7.5
@export var braking := 9.5
@export var steering_speed := 1.15
@export_range(0.0, 100.0, 1.0) var fuel := 100.0
@export var fuel_consumption := 0.045
@export var durability := 100.0

var speed := 0.0
var driver: Node3D
var entered := false
var _engine_audio: AudioStreamPlayer3D
var _weather_controller: Node
var _base_max_speed := 19.0
var _impact_cooldown := 0.0
var _horn_cooldown := 0.0

func _ready() -> void:
	add_to_group("vehicles")
	add_to_group("watercraft")
	var weather_nodes := get_tree().get_nodes_in_group("weather_controller")
	if not weather_nodes.is_empty():
		_weather_controller = weather_nodes[0]
	_base_max_speed = max_speed
	_build_boat()
	if has_node("/root/AudioSystem"):
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.name = "BoatEngineAudio"
		_engine_audio.stream = AudioSystem.create_engine_stream()
		_engine_audio.bus = "SFX"
		_engine_audio.volume_db = -12.0
		_engine_audio.max_distance = 48.0
		add_child(_engine_audio)

func _physics_process(delta: float) -> void:
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	if not entered or not is_instance_valid(driver):
		if _engine_audio and _engine_audio.playing:
			_engine_audio.stop()
		return
	var input_value: Vector2 = driver.get_drive_input() if driver.has_method("get_drive_input") else Vector2.ZERO
	var throttle: float = -input_value.y
	var steering: float = input_value.x
	if fuel <= 0.0 and throttle > 0.0:
		throttle = 0.0
	if throttle > 0.05:
		fuel = maxf(0.0, fuel - fuel_consumption * throttle * delta)
	var grip := _get_weather_grip()
	var condition_factor := lerpf(0.45, 1.0, clampf(durability / 100.0, 0.0, 1.0))
	var target_speed: float = throttle * max_speed * condition_factor
	var response := braking if absf(throttle) < 0.05 else acceleration
	speed = move_toward(speed, target_speed, response * grip * delta)
	if absf(speed) > 0.12:
		rotation.y -= steering * steering_speed * delta * clampf(absf(speed) / max_speed, 0.18, 1.0) * signf(speed)
	velocity = -global_basis.z * speed
	velocity.y = clampf((0.16 - global_position.y) * 3.2, -0.9, 0.9)
	move_and_slide()
	_process_impact_damage()
	driver.global_position = global_position + Vector3(0, 1.25, 0)
	if _engine_audio:
		if not _engine_audio.playing:
			_engine_audio.play()
		_engine_audio.pitch_scale = clampf(0.82 + absf(speed) * 0.02, 0.82, 1.35)

func honk() -> bool:
	if _horn_cooldown > 0.0 or not has_node("/root/AudioSystem"):
		return false
	_horn_cooldown = 1.5
	var horn := AudioStreamPlayer3D.new()
	horn.name = "SpeedboatHorn"
	horn.stream = AudioSystem.create_boat_horn_stream()
	horn.bus = "SFX"
	horn.volume_db = -2.0
	horn.max_distance = 100.0
	horn.unit_size = 26.0
	horn.position = Vector3(0.0, 0.85, -1.0)
	add_child(horn)
	horn.finished.connect(horn.queue_free)
	horn.play()
	return true


func _get_weather_grip() -> float:
	if is_instance_valid(_weather_controller) and _weather_controller.has_method("get_weather_mode"):
		var weather_mode := str(_weather_controller.call("get_weather_mode"))
		if weather_mode == "storm":
			return 0.78
		if weather_mode == "rain":
			return 0.9
	return 1.0


func _process_impact_damage() -> void:
	if _impact_cooldown > 0.0 or get_slide_collision_count() == 0:
		return
	var impact_speed := velocity.length()
	if impact_speed < 5.0:
		return
	var collision := get_slide_collision(0)
	var damage := clampf((impact_speed - 4.0) * 1.05, 1.0, 28.0)
	durability = maxf(0.0, durability - damage)
	_impact_cooldown = 0.8
	speed *= 0.55
	if is_instance_valid(driver) and driver.has_method("show_vehicle_damage"):
		driver.show_vehicle_damage(int(round(damage)), int(round(durability)))


func repair() -> void:
	durability = 100.0
	max_speed = _base_max_speed


func set_durability(value: float) -> void:
	durability = clampf(value, 0.0, 100.0)


func interact(actor: Node3D) -> String:
	if entered and driver == actor:
		entered = false
		speed = 0.0
		var shore_position := global_position - global_basis.x * 2.5
		shore_position.x = clampf(shore_position.x, -142.0, 142.0)
		shore_position.z = clampf(shore_position.z, -142.0, 142.0)
		shore_position.y = 1.2
		if actor.has_method("exit_vehicle"):
			actor.exit_vehicle(shore_position)
		driver = null
		return "Ты сошёл с катера на ближайший берег."
	if driver == null:
		driver = actor
		entered = true
		if actor.has_method("enter_vehicle"):
			actor.enter_vehicle(self)
		return "Ты за штурвалом катера. Используй джойстик или WASD."
	return "Катер уже занят."

func get_save_data() -> Dictionary:
	return {
		"position": global_position,
		"rotation": global_rotation,
		"fuel": clampf(fuel, 0.0, 100.0),
		"durability": clampf(durability, 0.0, 100.0)
	}


func apply_save_data(data: Dictionary) -> void:
	if entered:
		return
	var saved_position: Variant = data.get("position", global_position)
	var saved_rotation: Variant = data.get("rotation", global_rotation)
	if saved_position is Vector3:
		global_position = Vector3(
			clampf(saved_position.x, -180.0, 180.0),
			clampf(saved_position.y, -0.5, 4.0),
			clampf(saved_position.z, -180.0, 180.0)
		)
	if saved_rotation is Vector3:
		global_rotation = saved_rotation
	fuel = clampf(float(data.get("fuel", fuel)), 0.0, 100.0)
	durability = clampf(float(data.get("durability", durability)), 0.0, 100.0)
	speed = 0.0
	velocity = Vector3.ZERO


func _build_boat() -> void:
	var hull := MeshInstance3D.new()
	hull.name = "SpeedboatHull"
	var hull_mesh := BoxMesh.new()
	hull_mesh.size = Vector3(2.25, 0.68, 5.6)
	hull.mesh = hull_mesh
	hull.position.y = 0.38
	var hull_material := StandardMaterial3D.new()
	hull_material.albedo_color = Color(0.035, 0.22, 0.28)
	hull_material.metallic = 0.42
	hull_material.roughness = 0.28
	hull.material_override = hull_material
	add_child(hull)
	var deck := MeshInstance3D.new()
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(1.82, 0.16, 3.8)
	deck.mesh = deck_mesh
	deck.position = Vector3(0, 0.78, 0.1)
	var deck_material := StandardMaterial3D.new()
	deck_material.albedo_color = Color(0.86, 0.84, 0.75)
	deck_material.roughness = 0.55
	deck.material_override = deck_material
	add_child(deck)
	var windshield := MeshInstance3D.new()
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(1.35, 0.62, 0.10)
	windshield.mesh = glass_mesh
	windshield.position = Vector3(0, 1.22, -0.95)
	windshield.rotation_degrees.x = -12.0
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.25, 0.32, 0.82)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	windshield.material_override = glass
	add_child(windshield)
	var seat := MeshInstance3D.new()
	var seat_mesh := BoxMesh.new()
	seat_mesh.size = Vector3(0.82, 0.42, 0.7)
	seat.mesh = seat_mesh
	seat.position = Vector3(0, 1.0, 0.65)
	var seat_material := StandardMaterial3D.new()
	seat_material.albedo_color = Color(0.12, 0.15, 0.18)
	seat.material_override = seat_material
	add_child(seat)
	var motor := MeshInstance3D.new()
	var motor_mesh := BoxMesh.new()
	motor_mesh.size = Vector3(0.68, 0.68, 0.62)
	motor.mesh = motor_mesh
	motor.position = Vector3(0, 0.72, 2.75)
	var motor_material := StandardMaterial3D.new()
	motor_material.albedo_color = Color(0.10, 0.13, 0.16)
	motor.material_override = motor_material
	add_child(motor)
	var label := Label3D.new()
	label.text = "VICE COAST • SPEEDBOAT"
	label.font_size = 22
	label.pixel_size = 0.006
	label.position = Vector3(0, 0.92, 1.55)
	label.modulate = Color(1.0, 0.88, 0.56)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(label)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.3, 1.3, 5.7)
	collision.shape = shape
	collision.position.y = 0.55
	add_child(collision)
