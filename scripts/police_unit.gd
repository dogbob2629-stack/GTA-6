extends CharacterBody3D
## Non-lethal police response unit: follows the player and ends a pursuit through a safe stop.

var target_player: Node3D
var cruise_speed := 12.5
var steering_rate := 2.2
var _capture_timer := 0.0
var _capture_done := false
var _siren: AudioStreamPlayer3D
var _red_lamp: MeshInstance3D
var _blue_lamp: MeshInstance3D
var _lamp_clock := 0.0
var _last_known_player_position := Vector3.ZERO
var _search_clock := 0.0
var _search_angle := 0.0
var _response_state := "PURSUIT"
var _state_message_clock := 0.0

func _ready() -> void:
	add_to_group("police_units")
	_build_vehicle()
	if has_node("/root/AudioSystem"):
		_siren = AudioStreamPlayer3D.new()
		_siren.name = "PoliceSiren"
		_siren.stream = AudioSystem.create_siren_stream()
		_siren.bus = "SFX"
		_siren.volume_db = -10.0
		_siren.max_distance = 85.0
		add_child(_siren)
		_siren.play()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target_player):
		velocity = Vector3.ZERO
		return

	var player_position := target_player.global_position
	var offset := player_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance <= 72.0:
		_last_known_player_position = player_position
		_search_clock = 0.0
		_response_state = "PURSUIT"
	else:
		_search_clock += delta
		_response_state = "SEARCH"
		if _search_clock >= 24.0:
			_search_clock = 0.0
			_last_known_player_position = player_position

	var destination := _last_known_player_position
	var desired_speed := cruise_speed
	if _response_state == "SEARCH":
		_search_angle += delta * 0.42
		destination += Vector3(cos(_search_angle) * 11.0, 0.0, sin(_search_angle) * 11.0)
		desired_speed *= 0.62
	else:
		var wanted := int(WantedSystem.wanted_level) if has_node("/root/WantedSystem") else 1
		desired_speed += float(maxi(0, wanted - 1)) * 1.45

	var destination_offset := destination - global_position
	destination_offset.y = 0.0
	var destination_distance := destination_offset.length()
	if destination_distance > 4.8:
		var direction := destination_offset.normalized()
		var desired_yaw := atan2(-direction.x, -direction.z)
		rotation.y = rotate_toward(rotation.y, desired_yaw, steering_rate * delta)
		var forward := -global_basis.z
		var target_speed := desired_speed if destination_distance > 12.0 else desired_speed * 0.48
		velocity.x = move_toward(velocity.x, forward.x * target_speed, 8.5 * delta)
		velocity.z = move_toward(velocity.z, forward.z * target_speed, 8.5 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	move_and_slide()
	_update_lights(delta)
	_try_safe_stop(distance, delta)


func _try_safe_stop(distance: float, delta: float) -> void:
	if _capture_done or distance > 4.0:
		_capture_timer = 0.0
		return
	var current_vehicle: Variant = target_player.get("current_vehicle")
	if current_vehicle != null:
		_capture_timer = 0.0
		return
	_capture_timer += delta
	if _capture_timer >= 2.5:
		_capture_done = true
		if target_player.has_method("set_mobile_direction"):
			target_player.set_mobile_direction(Vector2.ZERO)
		target_player.set("status_message", "Полиция остановила тебя. Розыск прекращён.")
		target_player.set("message_time", 5.0)
		if has_node("/root/WantedSystem"):
			WantedSystem.clear_wanted()

func _update_lights(delta: float) -> void:
	_lamp_clock += delta
	var red_on := fposmod(_lamp_clock, 0.8) < 0.4
	_set_lamp(_red_lamp, red_on)
	_set_lamp(_blue_lamp, not red_on)

func _set_lamp(lamp: MeshInstance3D, enabled: bool) -> void:
	if lamp == null:
		return
	var material := lamp.material_override as StandardMaterial3D
	if material:
		material.emission_energy_multiplier = 2.2 if enabled else 0.08
		material.albedo_color = Color(1.0, 0.035, 0.025) if lamp == _red_lamp else Color(0.025, 0.16, 1.0)

func _build_vehicle() -> void:
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(2.05, 0.78, 4.35)
	body.mesh = body_mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.045, 0.075, 0.105)
	paint.metallic = 0.48
	paint.roughness = 0.32
	body.material_override = paint
	body.position.y = 0.82
	add_child(body)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(1.72, 0.68, 1.95)
	roof.mesh = roof_mesh
	roof.position = Vector3(0, 1.5, 0.0)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.18, 0.24)
	glass.metallic = 0.25
	roof.material_override = glass
	add_child(roof)
	_red_lamp = _make_lightbar(Vector3(-0.38, 1.94, 0.0), Color(1.0, 0.035, 0.025))
	_blue_lamp = _make_lightbar(Vector3(0.38, 1.94, 0.0), Color(0.025, 0.16, 1.0))
	for x in [-0.95, 0.95]:
		for z in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.36
			wheel_mesh.bottom_radius = 0.36
			wheel_mesh.height = 0.22
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.4, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.018, 0.02, 0.025)
			wheel.material_override = rubber
			add_child(wheel)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.05, 1.55, 4.35)
	collision.shape = shape
	collision.position.y = 0.82
	add_child(collision)

func _make_lightbar(pos: Vector3, color: Color) -> MeshInstance3D:
	var lamp := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.58, 0.18, 0.34)
	lamp.mesh = mesh
	lamp.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.08
	lamp.material_override = material
	add_child(lamp)
	return lamp
