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
var _red_beacon_light: OmniLight3D
var _blue_beacon_light: OmniLight3D
var _lamp_clock := 0.0
var _last_known_player_position := Vector3.ZERO
var _search_clock := 0.0
var _search_angle := 0.0
var _response_state := "PURSUIT"
var _state_message_clock := 0.0
var _spawn_position := Vector3.ZERO
var _last_seen_timer := 0.0
var _returning := false
var _previous_siren_distance := -1.0
var _search_elapsed := 0.0

func _ready() -> void:
	_spawn_position = global_position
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
		_set_response_state("RETURN")
		return

	var wanted := int(WantedSystem.wanted_level) if has_node("/root/WantedSystem") else 0
	var player_position := target_player.global_position
	var offset := player_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	_update_siren_mix(distance, delta)

	if wanted <= 0:
		_set_response_state("RETURN")
	elif distance <= 64.0:
		_last_known_player_position = player_position
		_last_seen_timer = 0.0
		_set_response_state("PURSUIT")
	else:
		_last_seen_timer += delta
		if _last_seen_timer < 16.0:
			_set_response_state("SEARCH")
		else:
			_set_response_state("RETURN")

	var destination := _last_known_player_position
	var desired_speed := cruise_speed
	match _response_state:
		"PURSUIT":
			desired_speed += float(maxi(0, wanted - 1)) * 1.45
			destination = player_position
		"SEARCH":
			_search_clock += delta
			_search_elapsed += delta
			_search_angle += delta * 0.58
			var search_radius := _get_search_radius(_search_elapsed)
			destination += Vector3(cos(_search_angle) * search_radius, 0.0, sin(_search_angle) * search_radius)
			desired_speed *= 0.58
		"RETURN":
			destination = _spawn_position
			desired_speed *= 0.72

	var destination_offset := destination - global_position
	destination_offset.y = 0.0
	var destination_distance := destination_offset.length()
	if destination_distance > 3.2:
		var direction := destination_offset.normalized()
		var desired_yaw := atan2(-direction.x, -direction.z)
		rotation.y = rotate_toward(rotation.y, desired_yaw, steering_rate * delta)
		var forward := -global_basis.z
		var target_speed := desired_speed if destination_distance > 12.0 else desired_speed * 0.42
		velocity.x = move_toward(velocity.x, forward.x * target_speed, 8.5 * delta)
		velocity.z = move_toward(velocity.z, forward.z * target_speed, 8.5 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		if _response_state == "RETURN":
			_set_response_state("PATROL")

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	move_and_slide()
	_update_lights(delta)
	_try_safe_stop(distance, delta)


func _get_search_radius(elapsed: float) -> float:
	return lerpf(7.0, 22.0, clampf(maxf(0.0, elapsed) / 16.0, 0.0, 1.0))


func _get_siren_mix(distance: float, closing_rate: float) -> Vector2:
	var proximity := 1.0 - clampf(distance / 85.0, 0.0, 1.0)
	var volume_db := lerpf(-19.0, -7.0, proximity * proximity * (3.0 - 2.0 * proximity))
	var pitch := clampf(1.0 + closing_rate * 0.006, 0.88, 1.12)
	return Vector2(volume_db, pitch)


func _update_siren_mix(distance: float, delta: float) -> void:
	if not is_instance_valid(_siren):
		return
	if _response_state != "PURSUIT":
		_siren.volume_db = move_toward(_siren.volume_db, -30.0, 24.0 * delta)
		_siren.pitch_scale = move_toward(_siren.pitch_scale, 1.0, 0.8 * delta)
		_previous_siren_distance = -1.0
		return
	var closing_rate := 0.0
	if _previous_siren_distance >= 0.0 and delta > 0.0001:
		closing_rate = (_previous_siren_distance - distance) / delta
	_previous_siren_distance = distance
	var mix := _get_siren_mix(distance, closing_rate)
	_siren.volume_db = move_toward(_siren.volume_db, mix.x, 24.0 * delta)
	_siren.pitch_scale = move_toward(_siren.pitch_scale, mix.y, 0.8 * delta)


func _set_response_state(next_state: String) -> void:
	if _response_state == next_state:
		return
	_response_state = next_state
	if next_state == "SEARCH":
		_search_elapsed = 0.0
		_search_clock = 0.0
	if _siren and is_instance_valid(_siren):
		if next_state == "PURSUIT":
			if not _siren.playing:
				_siren.play()
		else:
			_siren.stop()
	if is_instance_valid(target_player):
		var messages := {
			"PURSUIT": "ПОЛИЦИЯ: патруль приблизился. Остановись для проверки.",
			"SEARCH": "ПОЛИЦИЯ: патруль проверяет последний известный район.",
			"RETURN": "ПОЛИЦИЯ: активная погоня завершена, патруль возвращается.",
			"PATROL": "ПОЛИЦИЯ: патруль вернулся на маршрут."
		}
		if messages.has(next_state):
			target_player.set("status_message", str(messages[next_state]))
			target_player.set("message_time", 4.0)


func get_response_state() -> String:
	return _response_state

func _try_safe_stop(distance: float, delta: float) -> void:
	if _capture_done or distance > 4.0 or _response_state != "PURSUIT":
		_capture_timer = 0.0
		return
	var current_vehicle: Variant = target_player.get("current_vehicle")
	if current_vehicle != null:
		if not is_instance_valid(current_vehicle):
			_capture_timer = 0.0
			return
		var vehicle_speed := absf(float(current_vehicle.get("speed"))) if current_vehicle.get("speed") != null else 99.0
		if vehicle_speed > 1.0:
			_capture_timer = 0.0
			return
	_capture_timer += delta
	var required_stop_time := 3.2 if current_vehicle != null else 2.5
	if _capture_timer >= required_stop_time:
		_capture_done = true
		if target_player.has_method("set_mobile_direction"):
			target_player.set_mobile_direction(Vector2.ZERO)
		target_player.set("status_message", "Полиция завершила проверку после безопасной остановки. Розыск прекращён.")
		target_player.set("message_time", 5.0)
		if has_node("/root/WantedSystem"):
			WantedSystem.clear_wanted()

func _update_lights(delta: float) -> void:
	if _response_state != "PURSUIT":
		_set_lamp(_red_lamp, false)
		_set_lamp(_blue_lamp, false)
		_set_beacon_light(_red_beacon_light, false)
		_set_beacon_light(_blue_beacon_light, false)
		return
	_lamp_clock += delta
	var red_on := fposmod(_lamp_clock, 0.8) < 0.4
	_set_lamp(_red_lamp, red_on)
	_set_lamp(_blue_lamp, not red_on)
	_set_beacon_light(_red_beacon_light, red_on)
	_set_beacon_light(_blue_beacon_light, not red_on)


func _set_beacon_light(beacon: OmniLight3D, enabled: bool) -> void:
	if is_instance_valid(beacon):
		beacon.light_energy = 1.7 if enabled else 0.0


func are_emergency_lights_active() -> bool:
	return _response_state == "PURSUIT"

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
	_red_beacon_light = _make_beacon_light("RedBeaconGlow", Vector3(-0.38, 2.0, 0.0), Color(1.0, 0.025, 0.015))
	_blue_beacon_light = _make_beacon_light("BlueBeaconGlow", Vector3(0.38, 2.0, 0.0), Color(0.025, 0.12, 1.0))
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

func _make_beacon_light(light_name: String, pos: Vector3, color: Color) -> OmniLight3D:
	var beacon := OmniLight3D.new()
	beacon.name = light_name
	beacon.position = pos
	beacon.light_color = color
	beacon.light_energy = 0.0
	beacon.omni_range = 7.5
	beacon.shadow_enabled = false
	add_child(beacon)
	return beacon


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
