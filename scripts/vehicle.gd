extends CharacterBody3D

@export var acceleration := 13.0
@export var braking := 22.0
@export var max_speed := 25.0
@export var vehicle_name := "Coastal Coupe"
@export var vehicle_color := Color(0.72, 0.12, 0.09)
var owner_vehicle_id := ""
@export var steering_speed := 1.8
@export var traffic_mode := false
@export var traffic_speed := 9.0
@export var patrol_points: Array[Vector3] = []
var _traffic_target := 1
var driver: Node3D
var speed := 0.0
var entered := false
@export var durability := 100.0
@export_range(0.0, 100.0, 1.0) var fuel := 100.0
@export var fuel_consumption := 0.035
var _base_max_speed := 25.0
var _collision_cooldown := 0.0
var _paint_material: StandardMaterial3D
var _wheel_nodes: Array[MeshInstance3D] = []
var _engine_audio: AudioStreamPlayer3D

func _ready() -> void:
	_base_max_speed = max_speed
	_apply_condition_effects()
	add_to_group("vehicles")
	_build_car()
	if has_node("/root/AudioSystem"):
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.name = "EngineAudio"
		_engine_audio.stream = AudioSystem.create_engine_stream()
		_engine_audio.bus = "SFX"
		_engine_audio.volume_db = -13.0
		_engine_audio.max_distance = 55.0
		_engine_audio.position = Vector3(0, 0.65, 0)
		add_child(_engine_audio)

func _physics_process(delta: float) -> void:
	_collision_cooldown = maxf(0.0, _collision_cooldown - delta)
	if not entered or not is_instance_valid(driver):
		if traffic_mode and patrol_points.size() > 1:
			_drive_traffic(delta)
			_update_engine_audio()
		else:
			_stop_engine_audio()
		return
	var drive := Vector2.ZERO
	if driver.has_method("get_drive_input"):
		drive = driver.get_drive_input()
	var throttle := -drive.y
	var steering := drive.x
	if fuel <= 0.0 and throttle > 0.0:
		throttle = 0.0
	if throttle > 0.05:
		fuel = maxf(0.0, fuel - fuel_consumption * throttle * delta)
	var target_speed := throttle * max_speed
	var rate := braking if abs(throttle) < 0.05 else acceleration
	speed = move_toward(speed, target_speed, rate * delta)
	if abs(speed) > 0.15:
		rotation.y -= steering * steering_speed * delta * clamp(abs(speed) / max_speed, 0.18, 1.0) * sign(speed)
	velocity = -global_basis.z * speed
	velocity.y -= 18.0 * delta
	move_and_slide()
	_process_impact_damage()
	_rotate_wheels(delta)
	driver.global_position = global_position + Vector3(0, 1.4, 0)
	_update_engine_audio()

func _drive_traffic(delta: float) -> void:
	var target: Vector3 = patrol_points[_traffic_target]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() < 3.0:
		_traffic_target = (_traffic_target + 1) % patrol_points.size()
		target = patrol_points[_traffic_target]
		offset = target - global_position
		offset.y = 0.0
	var direction := Vector3.ZERO
	if offset.length() > 0.1:
		direction = offset.normalized()
		var desired_yaw := atan2(-direction.x, -direction.z)
		rotation.y = rotate_toward(rotation.y, desired_yaw, steering_speed * delta)
	var red_light := _is_red_light_ahead(direction)
	var target_speed := 0.0 if red_light else traffic_speed
	var response := braking * 1.35 if red_light else acceleration * 0.55
	speed = move_toward(speed, target_speed, response * delta)
	velocity = -global_basis.z * speed
	velocity.y -= 18.0 * delta
	move_and_slide()
	_process_impact_damage()
	_rotate_wheels(delta)
	_update_engine_audio()

func _is_red_light_ahead(direction: Vector3) -> bool:
	if direction.length_squared() < 0.01:
		return false
	var nearest_distance := 12.0
	var nearest_signal: Node = null
	for signal_node in get_tree().get_nodes_in_group("traffic_signals"):
		if not is_instance_valid(signal_node):
			continue
		var to_signal: Vector3 = signal_node.global_position - global_position
		to_signal.y = 0.0
		var distance := to_signal.length()
		if distance >= nearest_distance or distance < 0.1:
			continue
		if direction.dot(to_signal.normalized()) < 0.45:
			continue
		nearest_distance = distance
		nearest_signal = signal_node
	if nearest_signal and nearest_signal.has_method("is_red_for_direction"):
		return bool(nearest_signal.call("is_red_for_direction", direction))
	return false

func _update_engine_audio() -> void:
	if _engine_audio and not _engine_audio.playing:
		_engine_audio.play()
	if _engine_audio:
		_engine_audio.pitch_scale = clampf(0.82 + absf(speed) * 0.018, 0.82, 1.38)

func _stop_engine_audio() -> void:
	if _engine_audio and _engine_audio.playing:
		_engine_audio.stop()

func _rotate_wheels(delta: float) -> void:
	for wheel in _wheel_nodes:
		wheel.rotate_object_local(Vector3.RIGHT, speed * delta / 0.38)

func _process_impact_damage() -> void:
	if _collision_cooldown > 0.0 or get_slide_collision_count() == 0:
		return
	var collision := get_slide_collision(0)
	if collision.get_normal().dot(Vector3.UP) > 0.65:
		return
	var impact_speed := absf(speed)
	if impact_speed < 5.0:
		return
	var damage := clampf((impact_speed - 4.0) * 1.15, 1.0, 24.0)
	durability = maxf(0.0, durability - damage)
	if has_node("/root/AudioSystem"):
		AudioSystem.play_impact(global_position, clampf(impact_speed / 18.0, 0.35, 1.8))
	_collision_cooldown = 0.65
	_apply_condition_effects()
	if entered and is_instance_valid(driver):
		var other := collision.get_collider()
		if other is Node and other.is_in_group("vehicles") and has_node("/root/WantedSystem"):
			WantedSystem.report_incident(clampf(impact_speed * 1.4, 12.0, 38.0), "ДТП с другим автомобилем")
	if is_instance_valid(driver) and driver.has_method("show_vehicle_damage"):
		driver.show_vehicle_damage(int(round(damage)), int(round(durability)))

func set_durability(value: float) -> void:
	durability = clampf(value, 0.0, 100.0)
	_apply_condition_effects()

func _apply_condition_effects() -> void:
	max_speed = minf(_base_max_speed, 12.0) if durability < 30.0 else _base_max_speed
	if _paint_material:
		_paint_material.albedo_color = vehicle_color if durability >= 65.0 else vehicle_color.darkened(0.48)

func repair() -> void:
	durability = 100.0
	max_speed = _base_max_speed
	if _paint_material:
		_paint_material.albedo_color = vehicle_color

func interact(actor: Node3D) -> String:
	if entered and driver == actor:
		entered = false
		speed = 0.0
		if actor.has_method("exit_vehicle"):
			actor.exit_vehicle(global_position + global_basis.x * 2.0)
		driver = null
		return "Ты вышел из машины."
	if driver == null:
		if traffic_mode and has_node("/root/WantedSystem"):
			WantedSystem.report_incident(22.0, "Угон автомобиля")
			if has_node("/root/AudioSystem"):
				AudioSystem.play_alert()
		driver = actor
		entered = true
		if actor.has_method("enter_vehicle"):
			actor.enter_vehicle(self)
		return "Ты сел за руль. Используй джойстик или WASD."
	return "Машина занята."

func _build_car() -> void:
	var body := MeshInstance3D.new()
	body.name = "VehicleBody"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.0, 0.72, 4.2)
	body.mesh = mesh
	_paint_material = StandardMaterial3D.new()
	_paint_material.albedo_color = vehicle_color
	_paint_material.metallic = 0.55
	_paint_material.roughness = 0.28
	body.material_override = _paint_material
	body.position.y = 0.8
	add_child(body)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.65, 0.68, 1.8)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0, 1.45, -0.25)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.22, 0.29, 0.78)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cabin.material_override = glass
	add_child(cabin)
	for x in [-0.92, 0.92]:
		for z in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.38
			wheel_mesh.bottom_radius = 0.38
			wheel_mesh.height = 0.22
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.42, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.025, 0.03, 0.035)
			wheel.material_override = rubber
			add_child(wheel)
			_wheel_nodes.append(wheel)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.5, 4.2)
	collision.shape = shape
	collision.position.y = 0.8
	add_child(collision)

	_add_lamp(Vector3(-0.66, 0.91, -2.105), Color(1.0, 0.91, 0.68))
	_add_lamp(Vector3(0.66, 0.91, -2.105), Color(1.0, 0.91, 0.68))
	_add_lamp(Vector3(-0.66, 0.91, 2.105), Color(0.8, 0.025, 0.018))
	_add_lamp(Vector3(0.66, 0.91, 2.105), Color(0.8, 0.025, 0.018))
	var grille := MeshInstance3D.new()
	var grille_mesh := BoxMesh.new()
	grille_mesh.size = Vector3(0.72, 0.18, 0.035)
	grille.mesh = grille_mesh
	grille.position = Vector3(0, 0.72, -2.12)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.025, 0.035, 0.04)
	grille.material_override = dark
	add_child(grille)

func _add_lamp(pos: Vector3, color: Color) -> void:
	var lamp := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.34, 0.16, 0.055)
	lamp.mesh = shape
	lamp.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color * 0.65
	lamp.material_override = material
	add_child(lamp)
