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
@export var traffic_vehicle_type := "car"
@export var traffic_stop_indices: Array[int] = []
@export var patrol_points: Array[Vector3] = []
var _traffic_target := 1
var _traffic_stop_timer := 0.0
var driver: Node3D
var passenger: Node3D
var speed := 0.0
var entered := false
@export var durability := 100.0
@export_range(0.0, 100.0, 1.0) var fuel := 100.0
@export var fuel_consumption := 0.035
var _base_max_speed := 25.0
var _base_acceleration := 13.0
var _base_braking := 22.0
var _base_steering_speed := 1.8
var _engine_upgrade_level := 0
var _handling_upgrade_level := 0
var _brake_upgrade_level := 0
var _tire_upgrade_level := 0
var _collision_cooldown := 0.0
var _pedestrian_scan_timer := 0.0
var _pedestrian_reaction_scan_timer := 0.0
var _cached_pedestrian_ahead := false
var _cached_pedestrian_direction := Vector3.ZERO
var _cached_pedestrian_forward_distance := INF
var _vehicle_scan_timer := 0.0
var _cached_vehicle_ahead := false
var _cached_vehicle_ahead_node: Node3D = null
var _cached_vehicle_direction := Vector3.ZERO
var _traffic_signal_scan_timer := 0.0
var _cached_traffic_signal: Node = null
var _cached_traffic_signal_direction := Vector3.ZERO
var _cached_traffic_signal_position := Vector3.ZERO
var _horn_cooldown := 0.0
var nitro_charge := 100.0
var nitro_enabled := false
var nitro_active := false
var _paint_material: StandardMaterial3D
var _chassis_body: MeshInstance3D
var _chassis_cabin: MeshInstance3D
var _steering_wheel: MeshInstance3D
var _chassis_clock := 0.0
var paint_id := "factory_red"
var _wheel_nodes: Array[MeshInstance3D] = []
var _wheel_hub_nodes: Array[MeshInstance3D] = []
var _brake_caliper_nodes: Array[MeshInstance3D] = []
var _headlight_nodes: Array[SpotLight3D] = []
var _brake_lamp_nodes: Array[MeshInstance3D] = []
var _brake_lights_active := false
var _damage_scratch_nodes: Array[MeshInstance3D] = []
var _damage_zone_condition: Dictionary = {"front": 100.0, "rear": 100.0, "left": 100.0, "right": 100.0}
var _damage_zone_marks: Dictionary = {}
var _damage_smoke: CPUParticles3D
var _indicator_lamps_left: Array[MeshInstance3D] = []
var _indicator_lamps_right: Array[MeshInstance3D] = []
var _reverse_lamp_nodes: Array[MeshInstance3D] = []
var _indicator_clock := 0.0
var _left_indicator_active := false
var _right_indicator_active := false
var _manual_indicator_mode := 0
var _hazard_lights_active := false
var _reverse_lights_active := false
var _light_check_clock := 0.0
var _visual_lod_scan_timer := 0.0
var _visual_lod_player_distance := 99999.0
var _wheel_visual_accumulator := 0.0
var _audio_pitch_refresh_timer := 0.0
var _headlights_last_state := false
var _weather_controller: Node
var _engine_audio: AudioStreamPlayer3D
var _nitro_flame_nodes: Array[CPUParticles3D] = []
var _nitro_light: OmniLight3D
var _skid_mark_timer := 0.0
var _skid_mark_nodes: Array[Node3D] = []
var _skid_audio: AudioStreamPlayer3D
var _tire_spray_nodes: Array[CPUParticles3D] = []
var _impact_pitch := 0.0
var _impact_roll := 0.0

func _ready() -> void:
	_base_max_speed = max_speed
	_base_acceleration = acceleration
	_base_braking = braking
	_base_steering_speed = steering_speed
	_apply_condition_effects()
	add_to_group("vehicles")
	var weather_nodes := get_tree().get_nodes_in_group("weather_controller")
	if not weather_nodes.is_empty():
		_weather_controller = weather_nodes[0]
	_build_car()
	_apply_condition_effects()
	_build_tire_spray_effects()
	if has_node("/root/AudioSystem"):
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.name = "EngineAudio"
		_engine_audio.stream = AudioSystem.create_engine_stream()
		_engine_audio.bus = "SFX"
		_engine_audio.volume_db = -13.0
		_engine_audio.max_distance = 55.0
		_engine_audio.position = Vector3(0, 0.65, 0)
		add_child(_engine_audio)
		_skid_audio = AudioStreamPlayer3D.new()
		_skid_audio.name = "TireSquealAudio"
		_skid_audio.stream = AudioSystem.create_tire_squeal_stream()
		_skid_audio.bus = "SFX"
		_skid_audio.volume_db = -26.0
		_skid_audio.max_distance = 36.0
		_skid_audio.position = Vector3(0, 0.20, 0)
		add_child(_skid_audio)


func _build_tire_spray_effects() -> void:
	if traffic_mode or traffic_vehicle_type == "bus":
		return
	for side in [-1.0, 1.0]:
		for rear in [-1.0, 1.0]:
			var spray := CPUParticles3D.new()
			spray.name = "TireWaterSpray_%s_%s" % [str(side), str(rear)]
			spray.amount = 10
			spray.lifetime = 0.38
			spray.emitting = false
			spray.direction = Vector3(side * 0.48, 0.10, 1.0)
			spray.spread = 32.0
			spray.gravity = Vector3(0.0, -1.8, 0.0)
			spray.initial_velocity_min = 1.0
			spray.initial_velocity_max = 2.8
			spray.scale_amount_min = 0.025
			spray.scale_amount_max = 0.07
			spray.color = Color(0.58, 0.76, 0.86, 0.34)
			var mist_mesh := SphereMesh.new()
			mist_mesh.radius = 0.075
			mist_mesh.height = 0.15
			spray.mesh = mist_mesh
			spray.position = Vector3(side * 0.92, 0.32, rear * 1.35)
			add_child(spray)
			_tire_spray_nodes.append(spray)


func _should_emit_tire_spray(current_speed: float, weather_mode: String) -> bool:
	if traffic_mode or traffic_vehicle_type == "bus" or absf(current_speed) < 5.0:
		return false
	return weather_mode == "rain" or weather_mode == "storm"


func _update_tire_spray() -> void:
	var weather_mode := ""
	if is_instance_valid(_weather_controller) and _weather_controller.has_method("get_weather_mode"):
		weather_mode = str(_weather_controller.call("get_weather_mode"))
	var active := _should_emit_tire_spray(speed, weather_mode)
	for spray in _tire_spray_nodes:
		if is_instance_valid(spray):
			spray.emitting = active



func _process(delta: float) -> void:
	_light_check_clock += delta
	if _light_check_clock < 0.4:
		return
	_light_check_clock = 0.0
	refresh_headlights()

func refresh_headlights() -> void:
	var night := false
	if is_instance_valid(_weather_controller) and _weather_controller.has_method("is_night"):
		night = bool(_weather_controller.call("is_night"))
	var headlights_on := entered and night
	if headlights_on == _headlights_last_state:
		return
	_headlights_last_state = headlights_on
	for headlight in _headlight_nodes:
		if is_instance_valid(headlight):
			headlight.visible = headlights_on

func _physics_process(delta: float) -> void:
	_visual_lod_scan_timer -= delta
	_audio_pitch_refresh_timer = maxf(0.0, _audio_pitch_refresh_timer - delta)
	if _visual_lod_scan_timer <= 0.0:
		_visual_lod_scan_timer = 0.25
		_refresh_visual_lod_distance()
	_collision_cooldown = maxf(0.0, _collision_cooldown - delta)
	_pedestrian_scan_timer = maxf(0.0, _pedestrian_scan_timer - delta)
	_pedestrian_reaction_scan_timer = maxf(0.0, _pedestrian_reaction_scan_timer - delta)
	_vehicle_scan_timer = maxf(0.0, _vehicle_scan_timer - delta)
	_traffic_signal_scan_timer = maxf(0.0, _traffic_signal_scan_timer - delta)
	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	if is_instance_valid(passenger):
		passenger.global_position = global_position + Vector3(0, 0.85 if traffic_vehicle_type == "bus" else 1.4, 0)
	if not entered or not is_instance_valid(driver):
		nitro_active = false
		nitro_enabled = false
		nitro_charge = minf(100.0, nitro_charge + 10.0 * delta)
		if traffic_mode and patrol_points.size() > 1:
			_drive_traffic(delta)
			_update_chassis_dynamics(delta, 0.0, 0.0, _get_weather_grip())
			_update_engine_audio()
		else:
			_update_chassis_dynamics(delta, 0.0, 0.0, _get_weather_grip())
			if _hazard_lights_active:
				_update_turn_signals(true, true, delta)
			else:
				_manual_indicator_mode = 0
				_update_turn_signals(false, false, delta)
			_update_reverse_lights(false)
			_update_brake_lights(false)
			_update_nitro_visuals(false)
			_stop_engine_audio()
			_update_skid_audio(0.0)
			_update_tire_spray()
		return
	var drive := Vector2.ZERO
	if driver.has_method("get_drive_input"):
		drive = driver.get_drive_input()
	var previous_speed := speed
	var throttle := -drive.y
	var steering := drive.x
	var indicator_mode := _get_effective_indicator_mode(steering)
	_update_turn_signals(_hazard_lights_active or indicator_mode < 0, _hazard_lights_active or indicator_mode > 0, delta)
	if fuel <= 0.0 and throttle > 0.0:
		throttle = 0.0
	if throttle > 0.05:
		fuel = maxf(0.0, fuel - fuel_consumption * throttle * delta)
	var grip := _get_weather_grip()
	_update_chassis_dynamics(delta, throttle, steering, grip)
	nitro_active = nitro_enabled and nitro_charge > 0.0 and throttle > 0.35 and not traffic_mode and traffic_vehicle_type != "bus"
	if nitro_active:
		nitro_charge = maxf(0.0, nitro_charge - 34.0 * delta)
	else:
		nitro_charge = minf(100.0, nitro_charge + 11.0 * delta)
	_update_nitro_visuals(nitro_active)
	var nitro_multiplier := 1.28 if nitro_active else 1.0
	var target_speed := throttle * max_speed * nitro_multiplier * (0.92 if grip < 1.0 else 1.0)
	var rate := (braking if abs(throttle) < 0.05 else acceleration * (1.42 if nitro_active else 1.0)) * grip
	speed = move_toward(speed, target_speed, rate * delta)
	_update_brake_lights(absf(speed) < absf(previous_speed) - 0.08 and absf(previous_speed) > 0.45)
	_update_reverse_lights(speed < -0.35)
	if abs(speed) > 0.15:
		rotation.y -= steering * steering_speed * (0.78 if grip < 1.0 else 1.0) * delta * clamp(abs(speed) / max_speed, 0.18, 1.0) * sign(speed)
	velocity = -global_basis.z * speed
	velocity.y -= 18.0 * delta
	move_and_slide()
	_process_impact_damage()
	_notify_pedestrians_of_fast_approach()
	_rotate_wheels(delta)
	var braking_intensity := clampf((absf(previous_speed) - absf(speed)) / maxf(braking * delta, 0.001), 0.0, 1.0)
	_update_skid_marks(delta, steering, braking_intensity)
	_update_skid_audio(maxf(absf(steering), braking_intensity) if _should_emit_skid_marks(speed, steering, braking_intensity) else 0.0)
	_update_tire_spray()
	driver.global_position = global_position + Vector3(0, 1.4, 0)
	_update_engine_audio()

func _drive_traffic(delta: float) -> void:
	if _traffic_stop_timer > 0.0:
		_traffic_stop_timer = maxf(0.0, _traffic_stop_timer - delta)
		speed = move_toward(speed, 0.0, braking * delta)
		velocity = -global_basis.z * speed
		velocity.y = -0.15 if is_on_floor() else velocity.y - 18.0 * delta
		move_and_slide()
		_update_engine_audio()
		return

	var target: Vector3 = patrol_points[_traffic_target]
	var offset := target - global_position
	offset.y = 0.0
	var stop_target := _traffic_target in traffic_stop_indices
	var arrival_radius := _get_traffic_stop_arrival_radius() if stop_target else 3.2
	if offset.length() < arrival_radius:
		if stop_target:
			_traffic_stop_timer = _get_traffic_stop_dwell_duration()
			_traffic_target = (_traffic_target + 1) % patrol_points.size()
			_update_brake_lights(true)
			return
		_traffic_target = (_traffic_target + 1) % patrol_points.size()
		target = patrol_points[_traffic_target]
		offset = target - global_position
		offset.y = 0.0
	var direction := Vector3.ZERO
	if offset.length() > 0.1:
		direction = offset.normalized()
		var forward_direction := -global_basis.z
		var turn_amount := forward_direction.cross(direction).y
		_update_turn_signals(turn_amount > 0.12, turn_amount < -0.12, delta)
		var desired_yaw := atan2(-direction.x, -direction.z)
		rotation.y = rotate_toward(rotation.y, desired_yaw, steering_speed * delta)
	var red_light := _is_red_light_ahead(direction)
	var vehicle_ahead := _is_vehicle_ahead(direction)
	var pedestrian_ahead := _is_pedestrian_ahead(direction)
	var emergency_distance := _get_emergency_vehicle_behind_distance(direction)
	var emergency_behind := emergency_distance >= 0.0
	var should_stop := red_light
	var grip := _get_weather_grip()
	var emergency_speed := 0.0
	if emergency_behind:
		emergency_speed = _get_emergency_yield_speed(emergency_distance)
	var following_speed := _get_vehicle_follow_target_speed(direction) if vehicle_ahead else traffic_speed
	var stop_approach_speed := _get_traffic_stop_approach_speed(offset.length(), speed, traffic_speed) if stop_target else traffic_speed
	var signal_approach_speed := _get_traffic_signal_approach_speed(_get_cached_traffic_signal_distance(), speed, traffic_speed, grip) if red_light else traffic_speed
	var pedestrian_approach_speed := _get_pedestrian_approach_speed(_cached_pedestrian_forward_distance, speed, traffic_speed, grip) if pedestrian_ahead else traffic_speed
	var target_speed := 0.0 if should_stop else minf(minf(minf(minf(following_speed, stop_approach_speed), signal_approach_speed), pedestrian_approach_speed), emergency_speed if emergency_behind else traffic_speed) * (0.90 if grip < 1.0 else 1.0)
	if emergency_behind and not should_stop:
		_update_turn_signals(false, true, delta)
	var previous_speed := speed
	var approaching_pedestrian := pedestrian_ahead and pedestrian_approach_speed < speed - 0.05
	var response := (braking * 1.35 if should_stop else braking * 0.85 if approaching_pedestrian else acceleration * 0.55) * grip
	speed = move_toward(speed, target_speed, response * delta)
	_update_brake_lights(should_stop or (absf(speed) < absf(previous_speed) - 0.08 and absf(previous_speed) > 0.45))
	_update_reverse_lights(false)
	velocity = -global_basis.z * speed
	velocity.y -= 18.0 * delta
	move_and_slide()
	_process_impact_damage()
	_rotate_wheels(delta)
	_update_engine_audio()



func _get_cached_traffic_signal_distance() -> float:
	if not is_instance_valid(_cached_traffic_signal) or not _cached_traffic_signal is Node3D:
		return INF
	var offset: Vector3 = _cached_traffic_signal.global_position - global_position
	offset.y = 0.0
	return offset.length()


func _get_traffic_signal_approach_speed(distance: float, current_speed: float, speed_limit: float, grip: float = 1.0) -> float:
	var limit := maxf(0.0, speed_limit)
	var deceleration := maxf(0.1, braking * 0.85 * maxf(0.25, grip))
	var safety_buffer := 2.6
	var stopping_distance := maxf(0.0, current_speed) * maxf(0.0, current_speed) / (2.0 * deceleration) + safety_buffer
	if distance >= stopping_distance + 7.0:
		return limit
	return minf(limit, sqrt(2.0 * deceleration * maxf(0.0, distance - safety_buffer)))


func _get_pedestrian_approach_speed(distance: float, current_speed: float, speed_limit: float, grip: float = 1.0) -> float:
	var limit := maxf(0.0, speed_limit)
	var deceleration := maxf(0.1, braking * 0.85 * maxf(0.25, grip))
	var safety_buffer := 2.2
	var available_distance := maxf(0.0, distance - safety_buffer)
	return minf(limit, sqrt(2.0 * deceleration * available_distance))


func _get_traffic_stop_dwell_duration() -> float:
	return 7.0 if traffic_vehicle_type == "bus" else 4.5


func _get_traffic_stop_arrival_radius() -> float:
	return 2.2 if traffic_vehicle_type == "bus" else 2.6


func _get_traffic_stop_approach_speed(distance: float, current_speed: float, speed_limit: float) -> float:
	var limit := maxf(0.0, speed_limit)
	var deceleration := maxf(0.1, braking * (0.55 if traffic_vehicle_type == "bus" else 0.75))
	var safety_buffer := 3.0 if traffic_vehicle_type == "bus" else 1.8
	var stopping_distance := (maxf(0.0, current_speed) * maxf(0.0, current_speed)) / (2.0 * deceleration) + safety_buffer
	if distance >= stopping_distance + 7.0:
		return limit
	var available_distance := maxf(0.0, distance - safety_buffer)
	return minf(limit, sqrt(2.0 * deceleration * available_distance))


func _get_emergency_yield_speed(distance: float) -> float:
	var approach_factor := inverse_lerp(2.0, 18.0, clampf(distance, 2.0, 18.0))
	return lerpf(0.9, minf(traffic_speed, 3.2), approach_factor)


func _get_weather_grip() -> float:
	if is_instance_valid(_weather_controller) and _weather_controller.has_method("get_weather_mode"):
		var weather_mode := str(_weather_controller.call("get_weather_mode"))
		if weather_mode == "storm":
			return 0.58 * (1.0 + float(_handling_upgrade_level) * 0.04 + float(_tire_upgrade_level) * 0.035)
		if weather_mode == "rain":
			return 0.72 * (1.0 + float(_handling_upgrade_level) * 0.04 + float(_tire_upgrade_level) * 0.035)
	return 1.0 + float(_handling_upgrade_level) * 0.04 + float(_tire_upgrade_level) * 0.035

func _is_vehicle_ahead(direction: Vector3) -> bool:
	if direction.length_squared() < 0.01:
		return false
	var normalized_direction := direction.normalized()
	if _vehicle_scan_timer > 0.0 and _cached_vehicle_direction.length_squared() > 0.01 and normalized_direction.dot(_cached_vehicle_direction) > 0.985:
		if not _cached_vehicle_ahead:
			return false
		if _is_cached_vehicle_still_ahead(normalized_direction):
			return true
		# The cached lead vehicle moved away; rescan immediately for a new lead vehicle.
		_vehicle_scan_timer = 0.0
	_vehicle_scan_timer = 0.12
	_cached_vehicle_direction = normalized_direction
	_cached_vehicle_ahead = false
	_cached_vehicle_ahead_node = null
	for candidate in get_tree().get_nodes_in_group("vehicles"):
		if candidate == self or not is_instance_valid(candidate):
			continue
		if not candidate is Node3D:
			continue
		var offset: Vector3 = candidate.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < 0.5 or distance > 7.0:
			continue
		var forward_distance := normalized_direction.dot(offset)
		if forward_distance > 3.0 and absf(normalized_direction.cross(offset.normalized()).y) < 0.42:
			_cached_vehicle_ahead_node = candidate
			_cached_vehicle_ahead = true
			return true
	return false


func _get_vehicle_follow_target_speed(direction: Vector3) -> float:
	if not is_instance_valid(_cached_vehicle_ahead_node) or not _cached_vehicle_ahead_node is Node3D:
		return minf(traffic_speed, 2.0)
	var offset: Vector3 = _cached_vehicle_ahead_node.global_position - global_position
	offset.y = 0.0
	var gap := maxf(0.0, direction.normalized().dot(offset))
	var lead_speed := float(_cached_vehicle_ahead_node.get("speed"))
	return _calculate_vehicle_follow_speed(gap, lead_speed, speed, traffic_speed, _get_weather_grip())


func _calculate_vehicle_follow_speed(gap: float, lead_speed: float, current_speed: float, speed_limit: float, grip: float = 1.0) -> float:
	var limit := maxf(0.0, speed_limit)
	var lead := clampf(lead_speed, 0.0, limit)
	# Extend the following buffer when wet-road grip is reduced.
	var safe_grip := clampf(grip, 0.25, 1.25)
	var speed := maxf(0.0, current_speed)
	var desired_gap := 3.2 + speed * 0.42 + speed * (1.0 - minf(1.0, safe_grip)) * 0.55
	var gap_factor := clampf((maxf(0.0, gap) - 1.8) / maxf(1.0, desired_gap - 1.8), 0.12, 1.0)
	var catch_up_speed := minf(limit, maxf(0.8, lead + (gap - desired_gap) * 0.55))
	return clampf(lerpf(lead, catch_up_speed, gap_factor), 0.0, limit)


func _is_cached_vehicle_still_ahead(direction: Vector3) -> bool:
	if not is_instance_valid(_cached_vehicle_ahead_node):
		_cached_vehicle_ahead_node = null
		return false
	if not _cached_vehicle_ahead_node is Node3D or not _cached_vehicle_ahead_node.is_in_group("vehicles"):
		_cached_vehicle_ahead_node = null
		return false
	var offset: Vector3 = _cached_vehicle_ahead_node.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.5 or distance > 7.0:
		_cached_vehicle_ahead_node = null
		return false
	var forward_distance := direction.dot(offset)
	if forward_distance <= 3.0 or absf(direction.cross(offset.normalized()).y) >= 0.42:
		_cached_vehicle_ahead_node = null
		return false
	return true


func _is_emergency_vehicle_behind(direction: Vector3) -> bool:
	return _get_emergency_vehicle_behind_distance(direction) >= 0.0


func _get_emergency_vehicle_behind_distance(direction: Vector3) -> float:
	if not traffic_mode or direction.length_squared() < 0.01:
		return -1.0
	var nearest_distance := -1.0
	for police_unit in get_tree().get_nodes_in_group("police_units"):
		if not is_instance_valid(police_unit) or not police_unit is Node3D:
			continue
		if not police_unit.has_method("get_response_state") or str(police_unit.call("get_response_state")) != "PURSUIT":
			continue
		var offset: Vector3 = police_unit.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < 2.0 or distance > 18.0:
			continue
		var behind_amount := direction.normalized().dot(offset.normalized())
		if behind_amount < -0.55:
			var police_forward: Vector3 = -police_unit.global_basis.z
			police_forward.y = 0.0
			if police_forward.length_squared() > 0.01 and police_forward.normalized().dot(direction.normalized()) > 0.35:
				if nearest_distance < 0.0 or distance < nearest_distance:
					nearest_distance = distance
	return nearest_distance


func _is_pedestrian_ahead(direction: Vector3) -> bool:
	if direction.length_squared() < 0.01:
		return false
	var normalized_direction := direction.normalized()
	if _pedestrian_scan_timer > 0.0 and _cached_pedestrian_direction.length_squared() > 0.01 and normalized_direction.dot(_cached_pedestrian_direction) > 0.985:
		return _cached_pedestrian_ahead
	_pedestrian_scan_timer = 0.22
	_cached_pedestrian_direction = normalized_direction
	_cached_pedestrian_ahead = false
	_cached_pedestrian_forward_distance = INF
	for pedestrian in get_tree().get_nodes_in_group("pedestrians"):
		if not is_instance_valid(pedestrian) or not pedestrian is Node3D:
			continue
		var offset: Vector3 = pedestrian.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < 0.8 or distance > 8.5:
			continue
		var pedestrian_velocity := Vector3.ZERO
		if pedestrian is CharacterBody3D:
			pedestrian_velocity = (pedestrian as CharacterBody3D).velocity
		if _is_pedestrian_in_vehicle_path(offset, normalized_direction, pedestrian_velocity):
			_cached_pedestrian_ahead = true
			_cached_pedestrian_forward_distance = minf(_cached_pedestrian_forward_distance, normalized_direction.dot(offset))
	return _cached_pedestrian_ahead


func _is_pedestrian_in_vehicle_path(offset: Vector3, vehicle_direction: Vector3, pedestrian_velocity: Vector3) -> bool:
	var direction := vehicle_direction
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		return false
	direction = direction.normalized()
	var flat_offset := offset
	flat_offset.y = 0.0
	var distance := flat_offset.length()
	if distance < 0.8 or distance > 8.5:
		return false
	var forward_distance := direction.dot(flat_offset)
	if forward_distance < 0.0:
		return false
	var lateral_distance := absf(direction.cross(flat_offset.normalized()).y) * distance
	if lateral_distance > 1.75:
		return false
	var flat_velocity := pedestrian_velocity
	flat_velocity.y = 0.0
	if flat_velocity.length() > 0.2 and flat_velocity.normalized().dot(direction) > 0.72 and lateral_distance > 0.95:
		return false
	return true


func _is_red_light_ahead(direction: Vector3) -> bool:
	if direction.length_squared() < 0.01:
		return false
	var normalized_direction := direction.normalized()
	var moved_distance := global_position.distance_to(_cached_traffic_signal_position)
	var cache_valid := _traffic_signal_scan_timer > 0.0 and normalized_direction.dot(_cached_traffic_signal_direction) > 0.985 and moved_distance < 1.5
	if cache_valid and is_instance_valid(_cached_traffic_signal):
		if not _cached_traffic_signal is Node3D or not _cached_traffic_signal.is_in_group("traffic_signals"):
			cache_valid = false
		else:
			var cached_offset: Vector3 = _cached_traffic_signal.global_position - global_position
			cached_offset.y = 0.0
			var cached_distance := cached_offset.length()
			if cached_distance < 0.1 or cached_distance >= 28.0 or normalized_direction.dot(cached_offset.normalized()) < 0.45:
				cache_valid = false
	if not cache_valid or (_cached_traffic_signal != null and not is_instance_valid(_cached_traffic_signal)):
		_traffic_signal_scan_timer = 0.12
		_cached_traffic_signal_direction = normalized_direction
		_cached_traffic_signal_position = global_position
		_cached_traffic_signal = null
		var nearest_distance := 28.0
		for signal_node in get_tree().get_nodes_in_group("traffic_signals"):
			if not is_instance_valid(signal_node) or not signal_node is Node3D:
				continue
			var to_signal: Vector3 = signal_node.global_position - global_position
			to_signal.y = 0.0
			var distance := to_signal.length()
			if distance >= nearest_distance or distance < 0.1:
				continue
			if normalized_direction.dot(to_signal.normalized()) < 0.45:
				continue
			nearest_distance = distance
			_cached_traffic_signal = signal_node
	if is_instance_valid(_cached_traffic_signal) and _cached_traffic_signal.has_method("is_red_for_direction"):
		return bool(_cached_traffic_signal.call("is_red_for_direction", direction))
	return false

func _get_vehicle_visual_interval_for_distance(distance: float) -> float:
	if distance <= 35.0:
		return 0.0
	if distance <= 80.0:
		return 0.08
	return 0.16


func _refresh_visual_lod_distance() -> void:
	var nearest_distance := 99999.0
	for candidate in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(candidate) and candidate is Node3D:
			nearest_distance = minf(nearest_distance, global_position.distance_to(candidate.global_position))
	_visual_lod_player_distance = nearest_distance


func _update_engine_audio() -> void:
	if not _engine_audio:
		return
	# Distant traffic does not need a continuously running engine playback.
	if traffic_mode and _visual_lod_player_distance > 70.0:
		if _engine_audio.playing:
			_engine_audio.stop()
		return
	if _engine_audio and not _engine_audio.playing:
		_engine_audio.play()
	if _audio_pitch_refresh_timer > 0.0:
		return
	_audio_pitch_refresh_timer = 0.08 if _visual_lod_player_distance <= 80.0 else 0.18
	_engine_audio.pitch_scale = clampf(0.82 + absf(speed) * 0.018, 0.82, 1.38)

func _stop_engine_audio() -> void:
	if _engine_audio and _engine_audio.playing:
		_engine_audio.stop()

func _rotate_wheels(delta: float) -> void:
	_wheel_visual_accumulator += delta
	var interval := _get_vehicle_visual_interval_for_distance(_visual_lod_player_distance)
	if interval > 0.0 and _wheel_visual_accumulator < interval:
		return
	var visual_delta := _wheel_visual_accumulator
	_wheel_visual_accumulator = 0.0
	for wheel in _wheel_nodes:
		if is_instance_valid(wheel):
			wheel.rotate_object_local(Vector3.RIGHT, speed * visual_delta / 0.38)


func _should_emit_skid_marks(current_speed: float, steering: float, braking_intensity: float) -> bool:
	if traffic_mode or traffic_vehicle_type == "bus" or absf(current_speed) < 8.0:
		return false
	return absf(steering) >= 0.72 or braking_intensity >= 0.62



func _update_skid_audio(intensity: float) -> void:
	if not is_instance_valid(_skid_audio):
		return
	var strength := clampf(intensity, 0.0, 1.0)
	if strength <= 0.0:
		if _skid_audio.playing:
			_skid_audio.stop()
		return
	if not _skid_audio.playing:
		_skid_audio.play()
	_skid_audio.volume_db = lerpf(-26.0, -9.0, strength)
	_skid_audio.pitch_scale = lerpf(0.88, 1.18, strength)


func _should_emit_impact_sparks(impact_speed: float) -> bool:
	return impact_speed >= 8.0


func _spawn_impact_sparks(impact_position: Vector3, impact_normal: Vector3, strength: float) -> void:
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if not is_instance_valid(parent):
		return
	var sparks := CPUParticles3D.new()
	sparks.name = "VehicleImpactSparks"
	sparks.amount = 18
	sparks.lifetime = 0.42
	sparks.one_shot = true
	sparks.explosiveness = 0.94
	sparks.direction = impact_normal.normalized()
	sparks.spread = 58.0
	sparks.gravity = Vector3(0.0, -5.5, 0.0)
	sparks.initial_velocity_min = 2.0 * strength
	sparks.initial_velocity_max = 6.0 * strength
	sparks.scale_amount_min = 0.025
	sparks.scale_amount_max = 0.075
	sparks.color = Color(1.0, 0.56, 0.16, 0.95)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.045
	spark_mesh.height = 0.09
	sparks.mesh = spark_mesh
	parent.add_child(sparks)
	sparks.global_position = impact_position + impact_normal.normalized() * 0.035
	sparks.emitting = true
	var cleanup := sparks.create_tween()
	cleanup.tween_interval(0.9)
	cleanup.tween_callback(sparks.queue_free)



func _update_skid_marks(delta: float, steering: float, braking_intensity: float) -> void:
	_skid_mark_timer = maxf(0.0, _skid_mark_timer - delta)
	if not _should_emit_skid_marks(speed, steering, braking_intensity) or _skid_mark_timer > 0.0:
		return
	_skid_mark_timer = 0.16
	for side in [-1.0, 1.0]:
		_spawn_skid_mark(side)


func _spawn_skid_mark(side: float) -> void:
	var mark := Node3D.new()
	mark.name = "TireSkidMark"
	var parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if not is_instance_valid(parent):
		return
	parent.add_child(mark)
	mark.global_position = global_position + global_basis.x * side * 0.76 + global_basis.z * 1.30
	mark.global_position.y = maxf(0.035, global_position.y + 0.035)
	mark.global_rotation = Vector3(0.0, global_rotation.y, 0.0)
	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.14, 0.012, 0.72)
	stripe.mesh = stripe_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.018, 0.020, 0.022, 0.42)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	stripe.material_override = material
	mark.add_child(stripe)
	_skid_mark_nodes.append(mark)
	while _skid_mark_nodes.size() > 80:
		var oldest: Node3D = _skid_mark_nodes.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var fade := mark.create_tween()
	fade.tween_interval(7.0)
	fade.tween_property(material, "albedo_color", Color(0.018, 0.020, 0.022, 0.0), 2.0)
	fade.tween_callback(mark.queue_free)


func _get_collision_relative_speed(own_velocity: Vector3, other_velocity: Vector3, collision_normal: Vector3) -> float:
	if collision_normal.length_squared() < 0.0001:
		return 0.0
	var closing_velocity := own_velocity - other_velocity
	return maxf(0.0, -closing_velocity.dot(collision_normal.normalized()))


func _process_impact_damage() -> void:
	if _collision_cooldown > 0.0 or get_slide_collision_count() == 0:
		return
	var collision := get_slide_collision(0)
	if collision.get_normal().dot(Vector3.UP) > 0.65:
		return
	var impact_collider := collision.get_collider()
	var collider_velocity := Vector3.ZERO
	if impact_collider is CharacterBody3D:
		collider_velocity = (impact_collider as CharacterBody3D).velocity
	elif impact_collider is RigidBody3D:
		collider_velocity = (impact_collider as RigidBody3D).linear_velocity
	var own_velocity := -global_basis.z * speed
	var impact_speed := _get_collision_relative_speed(own_velocity, collider_velocity, collision.get_normal())
	if impact_speed < 5.0:
		return
	if _should_emit_impact_sparks(impact_speed):
		_spawn_impact_sparks(collision.get_position(), collision.get_normal(), clampf(impact_speed / 20.0, 0.45, 1.8))
	var local_impact_normal := global_basis.inverse() * collision.get_normal()
	_apply_impact_visual_kick(local_impact_normal, impact_speed)
	var damage := clampf((impact_speed - 4.0) * 1.15, 1.0, 24.0)
	var local_impact_position := to_local(collision.get_position())
	_apply_impact_zone_damage(local_impact_position, damage)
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

func set_nitro_enabled(enabled: bool) -> void:
	nitro_enabled = enabled and not traffic_mode and traffic_vehicle_type != "bus" and nitro_charge > 0.5


func get_nitro_charge() -> float:
	return nitro_charge


func is_nitro_active() -> bool:
	return nitro_active


func set_nitro_charge(value: float) -> void:
	nitro_charge = clampf(value, 0.0, 100.0)
	if nitro_charge <= 0.0:
		nitro_active = false
		nitro_enabled = false


func _notify_pedestrians_of_fast_approach() -> void:
	if _pedestrian_reaction_scan_timer > 0.0 or absf(speed) < 8.0:
		return
	_pedestrian_reaction_scan_timer = 0.24
	var travel_direction := -global_basis.z * signf(speed)
	for pedestrian in get_tree().get_nodes_in_group("pedestrians"):
		if not _is_pedestrian_near_fast_vehicle(pedestrian):
			continue
		if not pedestrian.has_method("react_to_vehicle_approach"):
			continue
		pedestrian.call("react_to_vehicle_approach", global_position, travel_direction, absf(speed))


func _is_pedestrian_near_fast_vehicle(pedestrian: Node, max_distance: float = 10.0) -> bool:
	if not is_instance_valid(pedestrian) or not pedestrian is Node3D:
		return false
	var vehicle_position := global_position if is_inside_tree() else position
	var pedestrian_node := pedestrian as Node3D
	var pedestrian_position := pedestrian_node.global_position if pedestrian_node.is_inside_tree() else pedestrian_node.position
	var distance_squared := vehicle_position.distance_squared_to(pedestrian_position)
	var safe_radius := maxf(0.0, max_distance)
	return distance_squared <= safe_radius * safe_radius


func _notify_nearby_pedestrians_of_honk() -> void:
	for pedestrian in get_tree().get_nodes_in_group("pedestrians"):
		if not is_instance_valid(pedestrian) or not pedestrian.has_method("react_to_vehicle_horn"):
			continue
		pedestrian.call("react_to_vehicle_horn", global_position)


func honk() -> bool:
	if _horn_cooldown > 0.0 or not has_node("/root/AudioSystem"):
		return false
	_horn_cooldown = 1.0
	_notify_nearby_pedestrians_of_honk()
	var horn := AudioStreamPlayer3D.new()
	horn.name = "VehicleHorn"
	horn.stream = AudioSystem.create_horn_stream()
	horn.bus = "SFX"
	horn.volume_db = -3.0
	horn.max_distance = 68.0
	horn.unit_size = 18.0
	horn.position = Vector3(0.0, 0.75, -1.65)
	add_child(horn)
	horn.finished.connect(horn.queue_free)
	horn.play()
	return true


func get_upgrade_data() -> Dictionary:
	return {
		"engine": _engine_upgrade_level,
		"handling": _handling_upgrade_level,
		"brakes": _brake_upgrade_level,
		"tires": _tire_upgrade_level
	}


func apply_upgrades(levels: Dictionary) -> void:
	_engine_upgrade_level = clampi(int(levels.get("engine", 0)), 0, 3)
	_handling_upgrade_level = clampi(int(levels.get("handling", 0)), 0, 3)
	_brake_upgrade_level = clampi(int(levels.get("brakes", 0)), 0, 3)
	_tire_upgrade_level = clampi(int(levels.get("tires", 0)), 0, 3)
	acceleration = _base_acceleration + float(_engine_upgrade_level) * 1.6
	braking = _base_braking + float(_brake_upgrade_level) * 3.0
	steering_speed = _base_steering_speed + float(_handling_upgrade_level) * 0.15
	_apply_condition_effects()
	_apply_tire_visuals()
	_apply_brake_visuals()


func _apply_brake_visuals() -> void:
	for caliper in _brake_caliper_nodes:
		if is_instance_valid(caliper):
			caliper.visible = _brake_upgrade_level > 0


func _apply_tire_visuals() -> void:
	var width_scale := 1.0 + float(_tire_upgrade_level) * 0.055
	for wheel in _wheel_nodes:
		if is_instance_valid(wheel):
			wheel.scale.y = width_scale
	for hub in _wheel_hub_nodes:
		if is_instance_valid(hub):
			hub.scale.y = width_scale


func get_tire_visual_width() -> float:
	if _wheel_nodes.is_empty():
		return 1.0
	return _wheel_nodes[0].scale.y


func apply_paint(new_paint_id: String, paint_color: Color) -> void:
	paint_id = new_paint_id
	vehicle_color = paint_color
	if _paint_material:
		_paint_material.albedo_color = vehicle_color if durability >= 65.0 else vehicle_color.darkened(0.48)


func get_paint_id() -> String:
	return paint_id


func set_durability(value: float) -> void:
	durability = clampf(value, 0.0, 100.0)
	_apply_condition_effects()


func _get_impact_damage_zone(local_position: Vector3) -> String:
	if absf(local_position.x) > absf(local_position.z):
		return "left" if local_position.x < 0.0 else "right"
	return "front" if local_position.z < 0.0 else "rear"


func _apply_impact_zone_damage(local_position: Vector3, damage: float) -> String:
	var zone := _get_impact_damage_zone(local_position)
	var current_condition := clampf(float(_damage_zone_condition.get(zone, 100.0)), 0.0, 100.0)
	_damage_zone_condition[zone] = maxf(0.0, current_condition - maxf(0.0, damage))
	return zone


func get_damage_zone_data() -> Dictionary:
	return _damage_zone_condition.duplicate(true)


func set_damage_zone_data(zones: Dictionary) -> void:
	for zone in ["front", "rear", "left", "right"]:
		_damage_zone_condition[zone] = clampf(float(zones.get(zone, 100.0)), 0.0, 100.0)
	_apply_condition_effects()


func _get_damage_visual_intensity(condition: float) -> float:
	return clampf((100.0 - clampf(condition, 0.0, 100.0)) / 100.0, 0.0, 1.0)


func _get_impact_visual_kick(local_normal: Vector3, impact_speed: float) -> Vector2:
	var strength := clampf(inverse_lerp(5.0, 24.0, impact_speed), 0.0, 1.0)
	if strength <= 0.0:
		return Vector2.ZERO
	var normal := local_normal.normalized()
	return Vector2(clampf(normal.z * 0.085 * strength, -0.085, 0.085), clampf(-normal.x * 0.12 * strength, -0.12, 0.12))


func _apply_impact_visual_kick(local_normal: Vector3, impact_speed: float) -> void:
	var kick := _get_impact_visual_kick(local_normal, impact_speed)
	_impact_pitch = clampf(_impact_pitch + kick.x, -0.16, 0.16)
	_impact_roll = clampf(_impact_roll + kick.y, -0.20, 0.20)


func _decay_impact_visual_kick(delta: float) -> void:
	var safe_delta := maxf(0.0, delta)
	_impact_pitch = move_toward(_impact_pitch, 0.0, safe_delta * 0.72)
	_impact_roll = move_toward(_impact_roll, 0.0, safe_delta * 0.88)


func _get_chassis_tilt(throttle: float, steering: float, grip: float, condition: float, speed_ratio: float = 1.0, clock: float = 0.0) -> Vector2:
	var safe_grip := clampf(grip, 0.35, 1.25)
	var speed_factor := clampf(absf(speed_ratio), 0.0, 1.4)
	var damage_wobble := (1.0 - clampf(condition, 0.0, 100.0) / 100.0) * speed_factor
	var pitch := clampf(-throttle * 0.052, -0.075, 0.075)
	var roll := clampf(-steering * speed_factor * (0.062 / safe_grip), -0.12, 0.12)
	roll += sin(clock * 5.2) * damage_wobble * 0.018
	pitch += sin(clock * 3.7) * damage_wobble * 0.009
	return Vector2(pitch, roll)


func _get_steering_wheel_angle(steering: float) -> float:
	return clampf(steering, -1.0, 1.0) * 2.35


func _update_chassis_dynamics(delta: float, throttle: float, steering: float, grip: float) -> void:
	if not is_instance_valid(_chassis_body):
		return
	_chassis_clock += delta
	var speed_ratio := absf(speed) / maxf(1.0, max_speed)
	var tilt := _get_chassis_tilt(throttle, steering, grip, durability, speed_ratio, _chassis_clock)
	_decay_impact_visual_kick(delta)
	tilt.x = clampf(tilt.x + _impact_pitch, -0.16, 0.16)
	tilt.y = clampf(tilt.y + _impact_roll, -0.20, 0.20)
	var blend := 1.0 - exp(-7.5 * delta)
	_chassis_body.rotation.x = lerpf(_chassis_body.rotation.x, tilt.x, blend)
	_chassis_body.rotation.z = lerpf(_chassis_body.rotation.z, tilt.y, blend)
	if is_instance_valid(_steering_wheel):
		var steering_angle := _get_steering_wheel_angle(steering) if entered else 0.0
		_steering_wheel.rotation.z = lerpf(_steering_wheel.rotation.z, steering_angle, 1.0 - exp(-10.0 * delta))
	if is_instance_valid(_chassis_cabin):
		_chassis_cabin.rotation.x = lerpf(_chassis_cabin.rotation.x, tilt.x * 0.82, blend)
		_chassis_cabin.rotation.z = lerpf(_chassis_cabin.rotation.z, tilt.y * 0.82, blend)


func _get_damage_performance_factor(condition: float) -> float:
	return lerpf(0.55, 1.0, clampf(condition, 0.0, 100.0) / 100.0)


func _apply_condition_effects() -> void:
	var damage_factor := _get_damage_performance_factor(durability)
	var upgraded_speed := _base_max_speed + float(_engine_upgrade_level) * 2.2
	max_speed = minf(upgraded_speed * damage_factor, 12.0) if durability < 30.0 else upgraded_speed * damage_factor
	acceleration = (_base_acceleration + float(_engine_upgrade_level) * 1.6) * damage_factor
	braking = (_base_braking + float(_brake_upgrade_level) * 3.0) * lerpf(0.68, 1.0, clampf(durability, 0.0, 100.0) / 100.0)
	steering_speed = (_base_steering_speed + float(_handling_upgrade_level) * 0.15) * lerpf(0.72, 1.0, clampf(durability, 0.0, 100.0) / 100.0)
	var damage_intensity := _get_damage_visual_intensity(durability)
	if _paint_material:
		_paint_material.albedo_color = vehicle_color.darkened(damage_intensity * 0.48)
	for index in range(_damage_scratch_nodes.size()):
		var scratch := _damage_scratch_nodes[index]
		if is_instance_valid(scratch):
			scratch.visible = damage_intensity >= 0.24 + float(index % 3) * 0.12
	for zone in ["front", "rear", "left", "right"]:
		var zone_mark: MeshInstance3D = _damage_zone_marks.get(zone) as MeshInstance3D
		if is_instance_valid(zone_mark):
			zone_mark.visible = float(_damage_zone_condition.get(zone, 100.0)) <= 82.0
	if is_instance_valid(_damage_smoke):
		_damage_smoke.emitting = durability <= 28.0

func repair() -> void:
	durability = 100.0
	_damage_zone_condition = {"front": 100.0, "rear": 100.0, "left": 100.0, "right": 100.0}
	_apply_condition_effects()

func interact(actor: Node3D) -> String:
	if traffic_vehicle_type == "bus":
		if passenger != null and not is_instance_valid(passenger):
			passenger = null
		if passenger == actor:
			passenger = null
			if actor.has_method("exit_vehicle"):
				actor.exit_vehicle(global_position + global_basis.x * 2.0)
			return "Ты вышел из городского автобуса."
		if passenger == null:
			passenger = actor
			if actor.has_method("enter_vehicle"):
				actor.call("enter_vehicle", self, true)
			return "Ты едешь пассажиром городского автобуса. Нажми ДЕЙСТВИЕ, чтобы выйти."
		return "В автобусе уже занят пассажирский слот."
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

func _build_registration_plates(is_bus: bool) -> void:
	if is_bus:
		return
	var identity := owner_vehicle_id
	if identity.is_empty():
		identity = "%d_%d" % [int(round(global_position.x * 10.0)), int(round(global_position.z * 10.0))]
	var plate_number: int = absi(hash(identity)) % 10000
	var plate_text := "VC • %04d" % plate_number
	for is_front in [true, false]:
		var plate := MeshInstance3D.new()
		plate.name = "RegistrationPlate_Front" if is_front else "RegistrationPlate_Rear"
		var plate_mesh := BoxMesh.new()
		plate_mesh.size = Vector3(0.76, 0.22, 0.035)
		plate.mesh = plate_mesh
		plate.add_to_group("vehicle_registration_plates")
		plate.position = Vector3(0.0, 0.79, -2.135 if is_front else 2.135)
		var plate_material := StandardMaterial3D.new()
		plate_material.albedo_color = Color(0.88, 0.90, 0.84)
		plate_material.metallic = 0.12
		plate_material.roughness = 0.52
		plate.material_override = plate_material
		add_child(plate)
		var lettering := Label3D.new()
		lettering.name = "RegistrationText_Front" if is_front else "RegistrationText_Rear"
		lettering.add_to_group("vehicle_registration_plates")
		lettering.text = plate_text
		lettering.font_size = 30
		lettering.pixel_size = 0.0038
		lettering.modulate = Color(0.035, 0.055, 0.065)
		lettering.outline_size = 0
		lettering.position = Vector3(0.0, 0.79, -2.158 if is_front else 2.158)
		if is_front:
			lettering.rotation.y = PI
		add_child(lettering)


func _should_use_coastal_sport_model(is_bus: bool, is_traffic: bool, vehicle_node_name: String) -> bool:
	return not is_bus and not is_traffic and vehicle_node_name == "Coastal Coupe"


func _apply_external_paint_materials(node: Node) -> void:
	if node is MeshInstance3D and str(node.name).begins_with("Paint_"):
		(node as MeshInstance3D).material_override = _paint_material
	for child in node.get_children():
		_apply_external_paint_materials(child)


func _build_car() -> void:
	var is_bus := traffic_vehicle_type == "bus"
	var body := MeshInstance3D.new()
	body.name = "VehicleBody"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.35, 1.15, 7.0) if is_bus else Vector3(2.0, 0.72, 4.2)
	body.mesh = mesh
	_chassis_body = body
	_paint_material = StandardMaterial3D.new()
	_paint_material.albedo_color = vehicle_color
	_paint_material.metallic = 0.38 if is_bus else 0.55
	_paint_material.roughness = 0.34 if is_bus else 0.28
	body.material_override = _paint_material
	body.position.y = 1.12 if is_bus else 0.8
	add_child(body)

	if not is_bus:
		var scratch_material := StandardMaterial3D.new()
		scratch_material.albedo_color = Color(0.055, 0.060, 0.065, 0.88)
		scratch_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		scratch_material.roughness = 0.94
		for scratch_index in range(4):
			var scratch_mark := MeshInstance3D.new()
			scratch_mark.name = "VehicleDamageScratch_%02d" % scratch_index
			var scratch_mesh := BoxMesh.new()
			scratch_mesh.size = Vector3(0.012, 0.035 + float(scratch_index % 2) * 0.025, 0.42 + float(scratch_index % 3) * 0.13)
			scratch_mark.mesh = scratch_mesh
			scratch_mark.material_override = scratch_material
			var side := -1.0 if scratch_index % 2 == 0 else 1.0
			scratch_mark.position = Vector3(side * 1.006, 0.78 + float(scratch_index % 2) * 0.12, -0.95 + float(scratch_index) * 0.53)
			scratch_mark.rotation.y = float(scratch_index % 2) * 0.12
			scratch_mark.visible = false
			add_child(scratch_mark)
			_damage_scratch_nodes.append(scratch_mark)
		var zone_mark_specs := {
			"front": {"position": Vector3(0.0, 0.82, -2.105), "size": Vector3(0.56, 0.055, 0.014), "rotation": 0.0},
			"rear": {"position": Vector3(0.0, 0.82, 2.105), "size": Vector3(0.56, 0.055, 0.014), "rotation": 0.0},
			"left": {"position": Vector3(-1.006, 0.82, 0.0), "size": Vector3(0.014, 0.055, 0.56), "rotation": 0.0},
			"right": {"position": Vector3(1.006, 0.82, 0.0), "size": Vector3(0.014, 0.055, 0.56), "rotation": 0.0}
		}
		for zone in zone_mark_specs:
			var zone_spec: Dictionary = zone_mark_specs[zone]
			var zone_mark := MeshInstance3D.new()
			zone_mark.name = "VehicleDamageZone_%s" % zone.capitalize()
			var zone_mesh := BoxMesh.new()
			zone_mesh.size = zone_spec["size"]
			zone_mark.mesh = zone_mesh
			zone_mark.material_override = scratch_material
			zone_mark.position = zone_spec["position"]
			zone_mark.visible = false
			add_child(zone_mark)
			_damage_zone_marks[zone] = zone_mark
		_damage_smoke = CPUParticles3D.new()
		_damage_smoke.name = "CriticalVehicleDamageSmoke"
		_damage_smoke.amount = 14
		_damage_smoke.lifetime = 1.35
		_damage_smoke.emitting = false
		_damage_smoke.direction = Vector3(0.0, 1.0, 0.0)
		_damage_smoke.spread = 18.0
		_damage_smoke.gravity = Vector3(0.0, 0.35, 0.0)
		_damage_smoke.initial_velocity_min = 0.25
		_damage_smoke.initial_velocity_max = 0.85
		_damage_smoke.scale_amount_min = 0.06
		_damage_smoke.scale_amount_max = 0.18
		_damage_smoke.color = Color(0.20, 0.21, 0.22, 0.42)
		var smoke_mesh := SphereMesh.new()
		smoke_mesh.radius = 0.12
		smoke_mesh.height = 0.24
		_damage_smoke.mesh = smoke_mesh
		_damage_smoke.position = Vector3(0.0, 1.22, 2.15)
		add_child(_damage_smoke)


	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(2.18, 1.0, 6.45) if is_bus else Vector3(1.65, 0.68, 1.8)
	cabin.mesh = cabin_mesh
	_chassis_cabin = cabin
	cabin.position = Vector3(0, 2.15, -0.05) if is_bus else Vector3(0, 1.45, -0.25)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.07, 0.20, 0.26, 0.82)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cabin.material_override = glass
	add_child(cabin)

	if _should_use_coastal_sport_model(is_bus, traffic_mode, name):
		var model_scene := load("res://scenes/vehicles/coastal_sport_coupe.tscn") as PackedScene
		if model_scene != null:
			var sport_model := model_scene.instantiate() as Node3D
			sport_model.name = "CoastalSportCoupe"
			sport_model.position.y = -body.position.y
			body.mesh = null
			cabin.visible = false
			body.add_child(sport_model)
			_apply_external_paint_materials(sport_model)
		else:
			push_warning("Vice Coast: original Coastal Sport Coupe scene could not be loaded; using fallback vehicle geometry.")

	if is_bus:
		for side in [-1.0, 1.0]:
			for window_index in range(5):
				var window := MeshInstance3D.new()
				var window_mesh := BoxMesh.new()
				window_mesh.size = Vector3(0.045, 0.58, 0.86)
				window.mesh = window_mesh
				window.position = Vector3(side * 1.19, 2.18, -2.35 + float(window_index) * 1.05)
				window.material_override = glass
				add_child(window)
		var destination_sign := Label3D.new()
		destination_sign.text = "VICE COAST • CITY LINE"
		destination_sign.font_size = 24
		destination_sign.pixel_size = 0.006
		destination_sign.position = Vector3(0, 2.62, -3.53)
		destination_sign.modulate = Color(1.0, 0.88, 0.42)
		destination_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		add_child(destination_sign)

	var wheel_z_positions: Array[float] = []
	if is_bus:
		wheel_z_positions.append(-2.45)
		wheel_z_positions.append(2.45)
	else:
		wheel_z_positions.append(-1.35)
		wheel_z_positions.append(1.35)
	for x in ([-1.08, 1.08] if is_bus else [-0.92, 0.92]):
		for z in wheel_z_positions:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.40 if is_bus else 0.38
			wheel_mesh.bottom_radius = 0.40 if is_bus else 0.38
			wheel_mesh.height = 0.24 if is_bus else 0.22
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.42, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.025, 0.03, 0.035)
			wheel.material_override = rubber
			add_child(wheel)
			_wheel_nodes.append(wheel)
			if not is_bus and not traffic_mode:
				var caliper := MeshInstance3D.new()
				caliper.name = "BrakeCaliper_%s_%s" % [str(x), str(z)]
				var caliper_mesh := BoxMesh.new()
				caliper_mesh.size = Vector3(0.12, 0.25, 0.30)
				caliper.mesh = caliper_mesh
				caliper.position = Vector3(x + signf(x) * 0.14, 0.48, z)
				var caliper_material := StandardMaterial3D.new()
				caliper_material.albedo_color = Color(0.72, 0.055, 0.035)
				caliper_material.metallic = 0.42
				caliper_material.roughness = 0.38
				caliper.material_override = caliper_material
				caliper.visible = false
				add_child(caliper)
				_brake_caliper_nodes.append(caliper)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.35, 2.25, 7.0) if is_bus else Vector3(2.0, 1.5, 4.2)
	collision.shape = shape
	collision.position.y = 1.12 if is_bus else 0.8
	add_child(collision)
	_build_registration_plates(is_bus)

	var front_z := -3.52 if is_bus else -2.105
	_add_lamp(Vector3(-0.72, 1.02 if is_bus else 0.91, front_z), Color(1.0, 0.91, 0.68))
	_add_lamp(Vector3(0.72, 1.02 if is_bus else 0.91, front_z), Color(1.0, 0.91, 0.68))
	var rear_z := 3.52 if is_bus else 2.105
	_brake_lamp_nodes.append(_add_lamp(Vector3(-0.72, 1.02 if is_bus else 0.91, rear_z), Color(0.8, 0.025, 0.018)))
	_brake_lamp_nodes.append(_add_lamp(Vector3(0.72, 1.02 if is_bus else 0.91, rear_z), Color(0.8, 0.025, 0.018)))
	_reverse_lamp_nodes.append(_add_lamp(Vector3(-0.48, 0.72 if is_bus else 0.72, rear_z + 0.025), Color(0.88, 0.92, 1.0)))
	_reverse_lamp_nodes.append(_add_lamp(Vector3(0.48, 0.72 if is_bus else 0.72, rear_z + 0.025), Color(0.88, 0.92, 1.0)))
	for side in [-1.0, 1.0]:
		var front_indicator := _add_lamp(Vector3(side * 0.82, 1.02 if is_bus else 0.91, front_z - 0.025), Color(1.0, 0.42, 0.025))
		var rear_indicator := _add_lamp(Vector3(side * 0.82, 1.02 if is_bus else 0.91, rear_z + 0.025), Color(1.0, 0.42, 0.025))
		front_indicator.visible = false
		rear_indicator.visible = false
		if side < 0.0:
			_indicator_lamps_left.append(front_indicator)
			_indicator_lamps_left.append(rear_indicator)
		else:
			_indicator_lamps_right.append(front_indicator)
			_indicator_lamps_right.append(rear_indicator)
		for signal_lamp in [front_indicator, rear_indicator]:
			var signal_material := signal_lamp.material_override as StandardMaterial3D
			if signal_material:
				signal_material.emission = Color(1.0, 0.32, 0.015)
				signal_material.emission_energy_multiplier = 0.7
	if not is_bus and not traffic_mode:
		for headlight_x in [-0.62, 0.62]:
			var headlight := SpotLight3D.new()
			headlight.name = "FunctionalHeadlight"
			headlight.position = Vector3(headlight_x, 1.02, -2.0)
			headlight.rotation_degrees.x = -3.0
			headlight.light_color = Color(1.0, 0.88, 0.68)
			headlight.light_energy = 2.0
			headlight.spot_range = 28.0
			headlight.spot_angle = 31.0
			headlight.shadow_enabled = false
			headlight.visible = false
			add_child(headlight)
			_headlight_nodes.append(headlight)
	if not is_bus:
		_build_exhaust_details()
		var grille := MeshInstance3D.new()
		var grille_mesh := BoxMesh.new()
		grille_mesh.size = Vector3(0.72, 0.18, 0.035)
		grille.mesh = grille_mesh
		grille.position = Vector3(0, 0.72, -2.12)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.025, 0.035, 0.04)
		grille.material_override = dark
		add_child(grille)
		_build_coupe_details()
		if not traffic_mode:
			_build_coupe_cockpit()

func _build_coupe_cockpit() -> void:
	var dashboard := StandardMaterial3D.new()
	dashboard.albedo_color = Color(0.055, 0.065, 0.07)
	dashboard.roughness = 0.82
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.095, 0.065, 0.048)
	leather.roughness = 0.92
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.32, 0.36, 0.38)
	trim.metallic = 0.72
	trim.roughness = 0.28
	_add_detail_box("CockpitDashboard", Vector3(1.48, 0.22, 0.42), Vector3(0, 1.24, -0.78), dashboard)
	_add_detail_box("CockpitInstrumentPanel", Vector3(0.58, 0.17, 0.055), Vector3(-0.43, 1.39, -0.56), trim)
	_add_detail_box("CockpitCenterConsole", Vector3(0.34, 0.18, 0.78), Vector3(0.28, 0.98, 0.02), dashboard)
	_add_detail_box("CockpitRearViewMirror", Vector3(0.42, 0.075, 0.08), Vector3(0, 1.91, -0.78), trim)
	_add_detail_box("CockpitDriverSeat", Vector3(0.62, 0.22, 0.72), Vector3(-0.48, 0.92, 0.58), leather)
	_add_detail_box("CockpitDriverSeatBack", Vector3(0.62, 0.76, 0.18), Vector3(-0.48, 1.30, 0.88), leather)
	_add_detail_box("CockpitPassengerSeat", Vector3(0.62, 0.22, 0.72), Vector3(0.48, 0.92, 0.58), leather)
	_add_detail_box("CockpitPassengerSeatBack", Vector3(0.62, 0.76, 0.18), Vector3(0.48, 1.30, 0.88), leather)
	_add_detail_box("CockpitGearLever", Vector3(0.08, 0.28, 0.08), Vector3(0.28, 1.15, 0.22), trim)
	var steering_wheel := MeshInstance3D.new()
	steering_wheel.name = "CockpitSteeringWheel"
	_steering_wheel = steering_wheel
	var steering_mesh := TorusMesh.new()
	steering_mesh.inner_radius = 0.16
	steering_mesh.outer_radius = 0.205
	steering_wheel.mesh = steering_mesh
	steering_wheel.position = Vector3(-0.48, 1.43, -0.43)
	steering_wheel.rotation_degrees.x = 90.0
	steering_wheel.material_override = trim
	add_child(steering_wheel)
	_add_detail_box("CockpitSteeringColumn", Vector3(0.09, 0.10, 0.30), Vector3(-0.48, 1.30, -0.30), dashboard, Vector3(-22, 0, 0))

func _update_nitro_visuals(active: bool) -> void:
	for flame in _nitro_flame_nodes:
		if is_instance_valid(flame):
			flame.emitting = active
	if is_instance_valid(_nitro_light):
		_nitro_light.visible = active


func _build_nitro_effects() -> void:
	for side in [-1.0, 1.0]:
		var flame := CPUParticles3D.new()
		flame.name = "NitroFlame_%s" % str(side)
		flame.amount = 12
		flame.lifetime = 0.22
		flame.emitting = false
		flame.one_shot = false
		flame.direction = Vector3(0, 0.02, 1)
		flame.spread = 9.0
		flame.gravity = Vector3.ZERO
		flame.initial_velocity_min = 3.5
		flame.initial_velocity_max = 6.5
		flame.scale_amount_min = 0.045
		flame.scale_amount_max = 0.11
		flame.color = Color(1.0, 0.48, 0.08, 0.92)
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.10
		flame_mesh.height = 0.22
		flame.mesh = flame_mesh
		flame.position = Vector3(side * 0.58, 0.48, 2.30)
		add_child(flame)
		flame.add_to_group("vehicle_nitro_effects")
		_nitro_flame_nodes.append(flame)
	_nitro_light = OmniLight3D.new()
	_nitro_light.name = "NitroGlow"
	_nitro_light.light_color = Color(1.0, 0.34, 0.07)
	_nitro_light.light_energy = 1.8
	_nitro_light.omni_range = 4.0
	_nitro_light.position = Vector3(0, 0.7, 2.35)
	_nitro_light.visible = false
	add_child(_nitro_light)
	_nitro_light.add_to_group("vehicle_nitro_effects")


func _build_exhaust_details() -> void:
	_build_nitro_effects()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.28, 0.31, 0.33)
	metal.metallic = 0.86
	metal.roughness = 0.28
	for side in [-1.0, 1.0]:
		var side_name := "Left" if side < 0.0 else "Right"
		var exhaust := MeshInstance3D.new()
		exhaust.name = "ExhaustPipe_%s" % side_name
		var pipe_mesh := CylinderMesh.new()
		pipe_mesh.top_radius = 0.085
		pipe_mesh.bottom_radius = 0.11
		pipe_mesh.height = 0.32
		exhaust.mesh = pipe_mesh
		exhaust.rotation_degrees.x = 90.0
		exhaust.position = Vector3(side * 0.58, 0.48, 2.12)
		exhaust.material_override = metal
		add_child(exhaust)
	var exhaust_particles := CPUParticles3D.new()
	exhaust_particles.name = "VehicleExhaust"
	exhaust_particles.amount = 10
	exhaust_particles.lifetime = 1.1
	exhaust_particles.emitting = true
	exhaust_particles.direction = Vector3(0, 0, 1)
	exhaust_particles.spread = 12.0
	exhaust_particles.gravity = Vector3(0, 0.35, 0)
	exhaust_particles.initial_velocity_min = 0.25
	exhaust_particles.initial_velocity_max = 0.65
	exhaust_particles.scale_amount_min = 0.035
	exhaust_particles.scale_amount_max = 0.075
	exhaust_particles.color = Color(0.58, 0.64, 0.68, 0.22)
	var puff := SphereMesh.new()
	puff.radius = 0.12
	puff.height = 0.24
	exhaust_particles.mesh = puff
	exhaust_particles.position = Vector3(0, 0.55, 2.22)
	add_child(exhaust_particles)
	exhaust_particles.add_to_group("vehicle_exhaust")


func _build_coupe_details() -> void:
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.035, 0.045, 0.052)
	trim.metallic = 0.62
	trim.roughness = 0.34
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.035, 0.105, 0.14, 0.88)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.22
	glass.roughness = 0.16
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.62, 0.68, 0.70)
	chrome.metallic = 0.82
	chrome.roughness = 0.22
	_add_detail_box("FrontWindshield", Vector3(1.48, 0.48, 0.055), Vector3(0, 1.72, -0.91), glass, Vector3(-13, 0, 0))
	_add_detail_box("RearWindow", Vector3(1.40, 0.38, 0.055), Vector3(0, 1.68, 0.64), glass, Vector3(12, 0, 0))
	for side in [-1.0, 1.0]:
		var side_name := "Left" if side < 0.0 else "Right"
		_add_detail_box("SideWindow_%s" % side_name, Vector3(0.055, 0.40, 0.88), Vector3(side * 0.835, 1.64, -0.18), glass)
		_add_detail_box("WindowPillar_%s" % side_name, Vector3(0.075, 0.57, 0.08), Vector3(side * 0.82, 1.55, -0.70), trim, Vector3(0, 0, -8.0 * side))
		_add_detail_box("SideMirrorArm_%s" % side_name, Vector3(0.22, 0.055, 0.055), Vector3(side * 0.98, 1.48, -0.78), trim)
		_add_detail_box("SideMirror_%s" % side_name, Vector3(0.16, 0.13, 0.22), Vector3(side * 1.08, 1.53, -0.78), chrome)
		_add_detail_box("DoorHandle_%s" % side_name, Vector3(0.045, 0.055, 0.22), Vector3(side * 1.01, 1.08, 0.18), chrome)
		_add_detail_box("SideSkirt_%s" % side_name, Vector3(0.10, 0.16, 2.45), Vector3(side * 0.94, 0.49, 0.0), trim)
	_add_detail_box("FrontBumper", Vector3(1.92, 0.18, 0.16), Vector3(0, 0.48, -2.13), trim)
	_add_detail_box("RearBumper", Vector3(1.92, 0.18, 0.16), Vector3(0, 0.48, 2.13), trim)
	_add_detail_box("HoodAccent", Vector3(1.30, 0.035, 0.78), Vector3(0, 1.17, -1.45), _paint_material)
	_add_detail_box("RoofPanel", Vector3(1.22, 0.045, 0.88), Vector3(0, 1.81, -0.04), trim)
	for wheel_index in range(_wheel_nodes.size()):
		var wheel := _wheel_nodes[wheel_index]
		var hub := MeshInstance3D.new()
		hub.name = "WheelHub_%02d" % wheel_index
		var hub_mesh := CylinderMesh.new()
		hub_mesh.top_radius = 0.19
		hub_mesh.bottom_radius = 0.19
		hub_mesh.height = 0.245
		hub.mesh = hub_mesh
		hub.rotation_degrees.z = 90.0
		hub.position = wheel.position
		var hub_material := StandardMaterial3D.new()
		hub_material.albedo_color = Color(0.48, 0.53, 0.56)
		hub_material.metallic = 0.88
		hub_material.roughness = 0.25
		hub.material_override = hub_material
		add_child(hub)
		_wheel_hub_nodes.append(hub)

func _add_detail_box(node_name: String, box_size: Vector3, local_position: Vector3, material: Material, rotation_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var detail := MeshInstance3D.new()
	detail.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	detail.mesh = mesh
	detail.position = local_position
	detail.rotation_degrees = rotation_degrees
	detail.material_override = material
	add_child(detail)
	return detail

func set_turn_indicator(mode: int) -> bool:
	if traffic_mode or mode < -1 or mode > 1:
		return false
	_manual_indicator_mode = 0 if _manual_indicator_mode == mode else mode
	if _manual_indicator_mode != 0:
		_hazard_lights_active = false
	return true


func set_hazard_lights(enabled: bool) -> bool:
	if traffic_mode:
		return false
	_hazard_lights_active = enabled
	if enabled:
		_manual_indicator_mode = 0
	return true


func get_hazard_lights_enabled() -> bool:
	return _hazard_lights_active


func get_turn_indicator_mode() -> int:
	return _manual_indicator_mode


func _get_effective_indicator_mode(steering: float) -> int:
	if _manual_indicator_mode != 0:
		return _manual_indicator_mode
	if steering < -0.18:
		return -1
	if steering > 0.18:
		return 1
	return 0


func _update_turn_signals(left_active: bool, right_active: bool, delta: float) -> void:
	_left_indicator_active = left_active
	_right_indicator_active = right_active
	_indicator_clock = fposmod(_indicator_clock + delta, 0.84)
	var blink_on := _indicator_clock < 0.42
	for lamp in _indicator_lamps_left:
		if is_instance_valid(lamp):
			lamp.visible = left_active and blink_on
	for lamp in _indicator_lamps_right:
		if is_instance_valid(lamp):
			lamp.visible = right_active and blink_on


func _update_reverse_lights(active: bool) -> void:
	_reverse_lights_active = active
	for lamp in _reverse_lamp_nodes:
		if is_instance_valid(lamp):
			lamp.visible = active


func get_lighting_state() -> Dictionary:
	return {
		"brake": _brake_lights_active,
		"left_indicator": _left_indicator_active,
		"right_indicator": _right_indicator_active,
		"reverse": _reverse_lights_active
	}


func _update_brake_lights(active: bool) -> void:
	_brake_lights_active = active
	for lamp in _brake_lamp_nodes:
		if not is_instance_valid(lamp):
			continue
		var material := lamp.material_override as StandardMaterial3D
		if material:
			material.emission_energy_multiplier = 2.8 if active else 0.65
			material.albedo_color = Color(1.0, 0.035, 0.02) if active else Color(0.8, 0.025, 0.018)


func are_brake_lights_on() -> bool:
	return _brake_lights_active


func _add_lamp(pos: Vector3, color: Color) -> MeshInstance3D:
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
	return lamp
