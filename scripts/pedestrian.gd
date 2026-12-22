extends CharacterBody3D

@export var walk_speed := 1.65
@export var arrival_distance := 0.8
@export var patrol_points: Array[Vector3] = []
@export var resident_name := "Житель"
@export var district_name := "Вайс-Коста"
@export var occupation := "горожанин"
@export var resident_id := "resident_unknown"

var _target_index := 0
var _pause := 0.0
var _visual: Node3D
var _arm_nodes: Array[MeshInstance3D] = []
var _leg_nodes: Array[MeshInstance3D] = []
var _shoe_nodes: Array[MeshInstance3D] = []
var _conversation_index := 0
var _reaction_scan := 0.0
var _player_close := false
var _personal_speed := 1.0
var _rng := RandomNumberGenerator.new()
var _weather_check := 0.0
var _schedule_speed := 1.0
var _walk_clock := 0.0
var _weather_controller: Node
var _avoidance_refresh := 0.0
var _cached_avoidance := Vector3.ZERO
var _player_distance := 99999.0
var _visual_animation_accumulator := 0.0
var _head_node: MeshInstance3D
var _mouth_node: MeshInstance3D
var _eye_nodes: Array[MeshInstance3D] = []
var _blink_timer := 0.0
var _blink_remaining := 0.0
var _animation_state := "idle"
var _idle_clock := 0.0
var _horn_reaction_timer := 0.0
var _horn_reaction_source := Vector3.ZERO
var _vehicle_avoidance_timer := 0.0
var _player_avoidance_timer := 0.0
var _player_avoidance_direction := Vector3.ZERO
var _vehicle_avoidance_direction := Vector3.ZERO
var _emergency_yield_timer := 0.0
var _emergency_yield_direction := Vector3.ZERO
var _emergency_scan_timer := 0.0
var _emergency_scan_position := Vector3.ZERO
var _cached_emergency_direction := Vector3.ZERO
var _crossing_signal_scan_timer := 0.0
var _crossing_signal_scan_position := Vector3.ZERO
var _cached_crossing_signals: Array[Node3D] = []

func _ready() -> void:
	add_to_group("pedestrians")
	_rng.seed = int(get_instance_id()) ^ 2629
	_personal_speed = _rng.randf_range(0.88, 1.14)
	_blink_timer = _rng.randf_range(2.2, 5.8)
	# Spread periodic AI work across frames to avoid synchronized CPU spikes.
	_reaction_scan = _rng.randf_range(0.04, 0.48)
	_weather_check = _rng.randf_range(0.1, 8.0)
	_avoidance_refresh = _rng.randf_range(0.02, 0.18)
	_emergency_scan_timer = _rng.randf_range(0.01, 0.16)
	_build_visual()
	if patrol_points.size() > 1:
		_target_index = 1

func _physics_process(delta: float) -> void:
	_crossing_signal_scan_timer = maxf(0.0, _crossing_signal_scan_timer - delta)
	_emergency_scan_timer = maxf(0.0, _emergency_scan_timer - delta)
	_weather_check -= delta
	if _weather_check <= 0.0:
		_weather_check = 8.0
		_update_daily_schedule()
	_visual_animation_accumulator += delta
	var visual_interval := _get_visual_animation_interval_for_distance(_player_distance)
	if visual_interval <= 0.0 or _visual_animation_accumulator >= visual_interval:
		var visual_delta := _visual_animation_accumulator
		_visual_animation_accumulator = 0.0
		_update_face_animation(visual_delta)
		_update_mouth_animation(visual_delta)
	_reaction_scan -= delta
	if _reaction_scan <= 0.0:
		_reaction_scan = 0.48
		_check_player_proximity()
	if _update_vehicle_avoidance_reaction(delta):
		return
	if _update_player_avoidance_reaction(delta):
		return
	if _update_horn_reaction(delta):
		return
	if _update_emergency_yield(delta):
		return
	if _pause > 0.0:
		_animation_state = "talk" if _player_close else "idle"
		_update_idle_animation(delta)
		_pause = maxf(0.0, _pause - delta)
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed * 3.0 * delta)
		if _visual:
			_visual.position.y = move_toward(_visual.position.y, 0.0, delta * 0.12)
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		else:
			velocity.y = -0.15
		move_and_slide()
		return
	if patrol_points.size() < 2:
		return
	var target := patrol_points[_target_index]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() <= arrival_distance:
		_target_index = (_target_index + 1) % patrol_points.size()
		_pause = _rng.randf_range(0.7, 2.2) / maxf(0.65, _schedule_speed)
		return
	_animation_state = "walk"
	var direction := offset.normalized()
	if _is_crossing_signal_blocked(direction):
		_animation_state = "idle"
		var crossing_brake := _get_crossing_stop_deceleration()
		velocity.x = move_toward(velocity.x, 0.0, crossing_brake * delta)
		velocity.z = move_toward(velocity.z, 0.0, crossing_brake * delta)
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		else:
			velocity.y = -0.15
		_update_idle_animation(delta)
		move_and_slide()
		return
	_avoidance_refresh -= delta
	if _avoidance_refresh <= 0.0:
		_cached_avoidance = _calculate_crowd_avoidance()
		_avoidance_refresh = _get_avoidance_interval_for_distance(_player_distance)
	direction = (direction + _cached_avoidance).normalized()
	var current_speed := walk_speed * _personal_speed * _schedule_speed
	velocity.x = move_toward(velocity.x, direction.x * current_speed, 5.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * current_speed, 5.0 * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	_walk_clock += delta * current_speed * 4.0
	if _visual:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), delta * 5.0)
		_visual.position.y = absf(sin(_walk_clock)) * 0.035
		for limb_index in range(_leg_nodes.size()):
			var gait_phase := _walk_clock + float(limb_index) * PI
			_leg_nodes[limb_index].rotation.x = sin(gait_phase) * 0.34
			if limb_index < _shoe_nodes.size():
				_shoe_nodes[limb_index].rotation.x = sin(gait_phase) * 0.20
		for limb_index in range(_arm_nodes.size()):
			_arm_nodes[limb_index].rotation.x = sin(_walk_clock + float(limb_index + 1) * PI) * 0.22
	move_and_slide()

func _get_crossing_stop_deceleration() -> float:
	# Smoothly bring walkers to a stop at a red crossing without changing their route speed.
	return maxf(walk_speed * 2.4, 2.0)


func get_emergency_yield_direction() -> Vector3:
	var best_direction := Vector3.ZERO
	var best_distance := 13.0
	for police_unit in get_tree().get_nodes_in_group("police_units"):
		if not is_instance_valid(police_unit) or not police_unit is Node3D:
			continue
		if not police_unit.has_method("get_response_state") or str(police_unit.call("get_response_state")) != "PURSUIT":
			continue
		var offset: Vector3 = global_position - police_unit.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < 3.0 or distance > best_distance or distance < 0.05:
			continue
		var forward: Vector3 = -police_unit.global_basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.01:
			continue
		forward = forward.normalized()
		if forward.dot(offset.normalized()) < 0.30:
			continue
		var side := Vector3(forward.z, 0.0, -forward.x)
		if side.dot(offset) < 0.0:
			side = -side
		best_direction = side.normalized()
		best_distance = distance
	return best_direction


func _update_emergency_yield(delta: float) -> bool:
	if _emergency_scan_timer <= 0.0 or global_position.distance_to(_emergency_scan_position) > 1.0:
		_emergency_scan_timer = 0.14
		_emergency_scan_position = global_position
		_cached_emergency_direction = get_emergency_yield_direction()
	var detected_direction := _cached_emergency_direction
	if detected_direction.length_squared() > 0.01:
		_emergency_yield_direction = detected_direction
		_emergency_yield_timer = maxf(_emergency_yield_timer, 1.0)
	if _emergency_yield_timer <= 0.0:
		return false
	_emergency_yield_timer = maxf(0.0, _emergency_yield_timer - delta)
	_animation_state = "walk"
	var yield_speed := walk_speed * 0.82
	velocity.x = move_toward(velocity.x, _emergency_yield_direction.x * yield_speed, 4.5 * delta)
	velocity.z = move_toward(velocity.z, _emergency_yield_direction.z * yield_speed, 4.5 * delta)
	if _visual:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-_emergency_yield_direction.x, -_emergency_yield_direction.z), delta * 4.0)
		_walk_clock += delta * yield_speed * 4.0
		_visual.position.y = absf(sin(_walk_clock)) * 0.025
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	move_and_slide()
	return true


func get_animation_state() -> String:
	return _animation_state


func react_to_vehicle_approach(vehicle_position: Vector3, travel_direction: Vector3, vehicle_speed: float) -> bool:
	if absf(vehicle_speed) < 8.0:
		return false
	var forward := travel_direction
	forward.y = 0.0
	if forward.length_squared() < 0.01:
		return false
	forward = forward.normalized()
	var offset := global_position - vehicle_position
	offset.y = 0.0
	var forward_distance := offset.dot(forward)
	if forward_distance < 0.5 or forward_distance > 9.0:
		return false
	var lateral := offset - forward * forward_distance
	if lateral.length() > 3.8:
		return false
	if lateral.length_squared() < 0.04:
		lateral = Vector3(forward.z, 0.0, -forward.x)
	_vehicle_avoidance_direction = lateral.normalized()
	_vehicle_avoidance_timer = 0.85
	_horn_reaction_source = vehicle_position
	_animation_state = "startled"
	return true


func react_to_player_approach(player_position: Vector3, player_velocity: Vector3) -> bool:
	var forward := player_velocity
	forward.y = 0.0
	var player_speed := forward.length()
	if player_speed < 3.2:
		return false
	forward /= player_speed
	var offset := global_position - player_position
	offset.y = 0.0
	var forward_distance := offset.dot(forward)
	if forward_distance < 0.4 or forward_distance > 5.0:
		return false
	var lateral := offset - forward * forward_distance
	if lateral.length() > 2.6:
		return false
	if lateral.length_squared() < 0.04:
		lateral = Vector3(forward.z, 0.0, -forward.x)
	_player_avoidance_direction = lateral.normalized()
	_player_avoidance_timer = 0.62
	_animation_state = "startled"
	return true


func _update_player_avoidance_reaction(delta: float) -> bool:
	if _player_avoidance_timer <= 0.0:
		return false
	# A startled sidestep must never override a red pedestrian crossing signal.
	# Cancel the lateral reaction and let the normal patrol path check decide whether to move.
	if _is_crossing_signal_blocked(_player_avoidance_direction):
		_player_avoidance_timer = 0.0
		_player_avoidance_direction = Vector3.ZERO
		return false
	_player_avoidance_timer = maxf(0.0, _player_avoidance_timer - delta)
	_animation_state = "startled"
	var sidestep_speed := 1.35
	velocity.x = move_toward(velocity.x, _player_avoidance_direction.x * sidestep_speed, 6.0 * delta)
	velocity.z = move_toward(velocity.z, _player_avoidance_direction.z * sidestep_speed, 6.0 * delta)
	if is_instance_valid(_visual):
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-_player_avoidance_direction.x, -_player_avoidance_direction.z), delta * 5.0)
		_walk_clock += delta * sidestep_speed * 4.0
		_visual.position.y = absf(sin(_walk_clock)) * 0.025
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	move_and_slide()
	return true


func _update_vehicle_avoidance_reaction(delta: float) -> bool:
	if _vehicle_avoidance_timer <= 0.0:
		return false
	_vehicle_avoidance_timer = maxf(0.0, _vehicle_avoidance_timer - delta)
	_animation_state = "startled"
	var sidestep_speed := 2.25
	velocity.x = move_toward(velocity.x, _vehicle_avoidance_direction.x * sidestep_speed, 8.0 * delta)
	velocity.z = move_toward(velocity.z, _vehicle_avoidance_direction.z * sidestep_speed, 8.0 * delta)
	if is_instance_valid(_visual):
		var toward_vehicle := _horn_reaction_source - global_position
		toward_vehicle.y = 0.0
		if toward_vehicle.length_squared() > 0.01:
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-toward_vehicle.x, -toward_vehicle.z), delta * 6.0)
		_walk_clock += delta * sidestep_speed * 4.0
		_visual.position.y = absf(sin(_walk_clock)) * 0.025
	_update_idle_animation(delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	move_and_slide()
	return true


func react_to_vehicle_horn(source_position: Vector3) -> bool:
	var offset := global_position - source_position
	offset.y = 0.0
	if offset.length() > 18.0 or offset.length() < 0.1:
		return false
	_horn_reaction_source = source_position
	_horn_reaction_timer = 1.15
	_animation_state = "startled"
	return true


func _update_horn_reaction(delta: float) -> bool:
	if _horn_reaction_timer <= 0.0:
		return false
	_horn_reaction_timer = maxf(0.0, _horn_reaction_timer - delta)
	_animation_state = "startled"
	var away := global_position - _horn_reaction_source
	away.y = 0.0
	if away.length_squared() > 0.01 and is_instance_valid(_visual):
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-away.x, -away.z), delta * 7.0)
	velocity.x = move_toward(velocity.x, 0.0, walk_speed * 5.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, walk_speed * 5.0 * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	_update_idle_animation(delta)
	move_and_slide()
	return true


func _get_horn_startle_arm_pose(clock: float, side: float) -> float:
	return side * (0.62 + sin(clock * 10.0) * 0.08)

func _update_idle_animation(delta: float) -> void:
	_idle_clock += delta
	if not is_instance_valid(_visual):
		return
	_visual.position.y = move_toward(_visual.position.y, 0.0, delta * 0.12)
	if is_instance_valid(_head_node):
		var look_sway := sin(_idle_clock * 1.15 + float(get_instance_id() % 17)) * 0.025
		var head_tilt := _get_startled_head_tilt(_idle_clock) if _animation_state == "startled" else 0.0
		_head_node.rotation.y = lerp_angle(_head_node.rotation.y, look_sway, delta * 2.0)
		_head_node.rotation.z = lerpf(_head_node.rotation.z, head_tilt, delta * 5.0)
	for index in range(_arm_nodes.size()):
		var arm := _arm_nodes[index]
		var side := -1.0 if index == 0 else 1.0
		var target_rotation := side * 0.12
		if _animation_state == "startled":
			target_rotation = _get_horn_startle_arm_pose(_idle_clock, side)
		if _animation_state == "talk":
			target_rotation += sin(_idle_clock * 4.2 + float(index) * PI) * 0.10
		arm.rotation.x = lerpf(arm.rotation.x, target_rotation, delta * 3.0)
		arm.rotation.z = lerpf(arm.rotation.z, side * -0.10, delta * 3.0)
		var greeting_swing := _get_greeting_arm_swing(_idle_clock) if _animation_state == "talk" and index == 1 else 0.0
		arm.rotation.y = lerpf(arm.rotation.y, greeting_swing, delta * 5.0)

func _get_greeting_arm_swing(clock: float) -> float:
	return sin(clock * 7.0) * 0.38


func _get_startled_head_tilt(clock: float) -> float:
	return sin(clock * 11.0) * 0.055

func _add_face_details(skin_material: StandardMaterial3D) -> void:
	var eye_material := StandardMaterial3D.new()
	eye_material.albedo_color = Color(0.055, 0.045, 0.04)
	eye_material.roughness = 0.42
	var eye_glint_material := StandardMaterial3D.new()
	eye_glint_material.albedo_color = Color(0.92, 0.94, 0.88)
	var nose_material := skin_material.duplicate() as StandardMaterial3D
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.name = "PedestrianEye_L" if side < 0.0 else "PedestrianEye_R"
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.027
		eye_mesh.height = 0.045
		eye.mesh = eye_mesh
		eye.position = Vector3(side * 0.072, 1.645, -0.166)
		eye.material_override = eye_material
		_visual.add_child(eye)
		_eye_nodes.append(eye)
		var glint := MeshInstance3D.new()
		glint.name = "PedestrianEyeGlint_L" if side < 0.0 else "PedestrianEyeGlint_R"
		var glint_mesh := SphereMesh.new()
		glint_mesh.radius = 0.008
		glint_mesh.height = 0.014
		glint.mesh = glint_mesh
		glint.position = eye.position + Vector3(-0.006, 0.009, -0.021)
		glint.material_override = eye_glint_material
		_visual.add_child(glint)
	var nose := MeshInstance3D.new()
	nose.name = "PedestrianNose"
	var nose_mesh := SphereMesh.new()
	nose_mesh.radius = 0.035
	nose_mesh.height = 0.055
	nose.mesh = nose_mesh
	nose.position = Vector3(0, 1.59, -0.185)
	nose.scale = Vector3(0.78, 0.78, 0.92)
	nose.material_override = nose_material
	_visual.add_child(nose)
	var mouth := MeshInstance3D.new()
	mouth.name = "PedestrianMouth"
	_mouth_node = mouth
	var mouth_mesh := BoxMesh.new()
	mouth_mesh.size = Vector3(0.075, 0.014, 0.012)
	mouth.mesh = mouth_mesh
	mouth.position = Vector3(0, 1.535, -0.181)
	var mouth_material := StandardMaterial3D.new()
	mouth_material.albedo_color = Color(0.20, 0.075, 0.065)
	mouth.material_override = mouth_material
	_visual.add_child(mouth)
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.name = "PedestrianEar_L" if side < 0.0 else "PedestrianEar_R"
		var ear_mesh := SphereMesh.new()
		ear_mesh.radius = 0.052
		ear_mesh.height = 0.085
		ear.mesh = ear_mesh
		ear.position = Vector3(side * 0.178, 1.615, -0.005)
		ear.material_override = skin_material
		_visual.add_child(ear)
		var brow := MeshInstance3D.new()
		brow.name = "PedestrianEyebrow_L" if side < 0.0 else "PedestrianEyebrow_R"
		var brow_mesh := BoxMesh.new()
		brow_mesh.size = Vector3(0.075, 0.018, 0.025)
		brow.mesh = brow_mesh
		brow.position = Vector3(side * 0.072, 1.70, -0.169)
		brow.material_override = eye_material
		_visual.add_child(brow)

func _update_face_animation(delta: float) -> void:
	if _eye_nodes.is_empty():
		return
	if _blink_remaining > 0.0:
		_blink_remaining = maxf(0.0, _blink_remaining - delta)
		for eye in _eye_nodes:
			if is_instance_valid(eye):
				eye.scale.y = 0.12 if _blink_remaining > 0.0 else 1.0
		if _blink_remaining <= 0.0:
			_blink_timer = _rng.randf_range(2.2, 5.8)
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_remaining = 0.12
		for eye in _eye_nodes:
			if is_instance_valid(eye):
				eye.scale.y = 0.12

func _update_mouth_animation(delta: float) -> void:
	if not is_instance_valid(_mouth_node):
		return
	var target_opening := 1.0
	if _animation_state == "talk":
		target_opening = 1.0 + absf(sin(_idle_clock * 8.5)) * 1.8
	elif _animation_state == "startled":
		target_opening = _get_startled_mouth_opening(_idle_clock)
	_mouth_node.scale.y = lerpf(_mouth_node.scale.y, target_opening, minf(1.0, delta * 14.0))


func _get_startled_mouth_opening(clock: float) -> float:
	return 1.7 + absf(sin(clock * 9.0)) * 0.9

func _update_daily_schedule() -> void:
	if _weather_controller == null and get_parent():
		_weather_controller = get_parent().get_node_or_null("WeatherController")
	_schedule_speed = 1.0
	if _weather_controller:
		if _weather_controller.has_method("get_day_progress"):
			_schedule_speed = _get_daily_schedule_speed(float(_weather_controller.call("get_day_progress")))
		if _weather_controller.has_method("is_night") and bool(_weather_controller.call("is_night")):
			_schedule_speed *= 0.76
		if _weather_controller.has_method("get_weather_text"):
			var weather_text := str(_weather_controller.call("get_weather_text"))
			if weather_text.begins_with("Гроза"):
				_schedule_speed *= 0.68
			elif weather_text.begins_with("Дождь"):
				_schedule_speed *= 0.88


func _get_daily_schedule_speed(day_progress: float) -> float:
	# Small role-based pace changes make the same routes feel less synchronized.
	var hour := fposmod(day_progress, 1.0) * 24.0
	var role := occupation.to_lower()
	if role.contains("курьер"):
		if hour >= 7.0 and hour < 10.0:
			return 1.12
		if hour >= 13.0 and hour < 16.0:
			return 0.94
		if hour >= 17.0 and hour < 20.0:
			return 1.08
		if hour < 6.0 or hour >= 22.0:
			return 0.82
	elif role.contains("студент"):
		if hour >= 7.0 and hour < 9.0:
			return 1.10
		if hour >= 10.0 and hour < 15.0:
			return 0.88
		if hour >= 16.0 and hour < 19.0:
			return 1.05
	elif role.contains("продавец") or role.contains("сотрудник кафе"):
		if hour >= 6.0 and hour < 9.0:
			return 0.92
		if hour >= 9.0 and hour < 18.0:
			return 1.08
		if hour >= 18.0 and hour < 22.0:
			return 0.94
	elif role.contains("турист"):
		if hour >= 9.0 and hour < 18.0:
			return 1.12
		if hour < 7.0 or hour >= 21.0:
			return 0.82
	elif hour < 6.0 or hour >= 23.0:
		return 0.86
	return 1.0

func _is_crossing_signal_blocked(direction: Vector3) -> bool:
	var horizontal_direction := direction
	horizontal_direction.y = 0.0
	if horizontal_direction.length_squared() < 0.01:
		return false
	if _crossing_signal_scan_timer <= 0.0 or global_position.distance_to(_crossing_signal_scan_position) > 1.0:
		_cached_crossing_signals.clear()
		for signal_node in get_tree().get_nodes_in_group("traffic_signals"):
			if not is_instance_valid(signal_node) or not signal_node is Node3D:
				continue
			if global_position.distance_to(signal_node.global_position) <= 8.5:
				_cached_crossing_signals.append(signal_node as Node3D)
		_crossing_signal_scan_position = global_position
		_crossing_signal_scan_timer = 0.18
	for signal_node in _cached_crossing_signals:
		if not is_instance_valid(signal_node) or not signal_node.is_inside_tree():
			continue
		if not _is_crossing_signal_in_path(signal_node.global_position, horizontal_direction):
			continue
		if signal_node.has_method("is_pedestrian_crossing_allowed"):
			if not bool(signal_node.call("is_pedestrian_crossing_allowed", horizontal_direction.normalized())):
				return true
		elif signal_node.has_method("is_red_for_direction"):
			# Legacy traffic signals report true when the direction is red.
			if bool(signal_node.call("is_red_for_direction", horizontal_direction.normalized())):
				return true
	return false


func _is_crossing_signal_in_path(signal_position: Vector3, direction: Vector3) -> bool:
	var flat_direction := direction
	flat_direction.y = 0.0
	if flat_direction.length_squared() < 0.01:
		return false
	flat_direction = flat_direction.normalized()
	var offset := signal_position - global_position
	offset.y = 0.0
	var forward_distance := offset.dot(flat_direction)
	if forward_distance < -0.5 or forward_distance > 8.5:
		return false
	var lateral_offset := offset - flat_direction * forward_distance
	return lateral_offset.length() <= 5.5


func _get_crowd_avoidance() -> Vector3:
	return _cached_avoidance

func _calculate_crowd_avoidance() -> Vector3:
	var avoidance := Vector3.ZERO
	for other in get_tree().get_nodes_in_group("pedestrians"):
		if other == self or not is_instance_valid(other) or not other is Node3D:
			continue
		var offset: Vector3 = global_position - other.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > 1.35 or distance < 0.05:
			continue
		avoidance += offset.normalized() * (1.35 - distance) * 0.85
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(vehicle) or not vehicle is Node3D:
			continue
		var vehicle_offset: Vector3 = global_position - vehicle.global_position
		vehicle_offset.y = 0.0
		var vehicle_distance := vehicle_offset.length()
		var vehicle_speed := absf(float(vehicle.get("speed"))) if vehicle.get("speed") != null else 0.0
		var safety_radius := 3.6 if vehicle_speed > 1.0 else 2.1
		if vehicle_distance > safety_radius or vehicle_distance < 0.05:
			continue
		var urgency := (safety_radius - vehicle_distance) / safety_radius
		avoidance += vehicle_offset.normalized() * urgency * (1.25 if vehicle_speed > 1.0 else 0.65)
	return avoidance

func _get_visual_animation_interval_for_distance(distance: float) -> float:
	# Keep close-up facial animation smooth and reduce distant decorative updates.
	if distance <= 28.0:
		return 0.0
	if distance <= 60.0:
		return 0.08
	return 0.16


func _get_avoidance_interval_for_distance(distance: float) -> float:
	# Keep full crowd avoidance near the player; distant crowds can refresh less often.
	if distance <= 28.0:
		return 0.18
	if distance <= 60.0:
		return 0.34
	return 0.62


func _check_player_proximity() -> void:
	var nearest_player: Node3D = null
	var nearest_distance := 4.0
	for candidate in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(candidate):
			continue
		var distance := global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_player = candidate
	_player_distance = nearest_distance if nearest_player else 99999.0
	if nearest_player and nearest_distance <= 4.5 and nearest_player is CharacterBody3D:
		react_to_player_approach(nearest_player.global_position, (nearest_player as CharacterBody3D).velocity)
	if nearest_player and nearest_distance <= 2.8:
		if not _player_close:
			_player_close = true
			_pause = maxf(_pause, 1.15)
		var look := nearest_player.global_position - global_position
		look.y = 0.0
		if look.length_squared() > 0.05 and _visual:
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-look.x, -look.z), 0.22)
	elif nearest_distance >= 3.8:
		_player_close = false

func _update_resident_relationship(state: Dictionary, now: int) -> Dictionary:
	var known_value: Variant = state.get("known_residents", [])
	var known: Array = known_value if known_value is Array else []
	var contacts_value: Variant = state.get("resident_contacts", [])
	var contacts: Array = contacts_value if contacts_value is Array else []
	var contact_index := -1
	for index in range(contacts.size()):
		if contacts[index] is Dictionary and str(contacts[index].get("id", "")) == resident_id:
			contact_index = index
			break
	var is_new := not known.has(resident_id) or contact_index < 0
	var reputation_gain := 0
	var rapport_gained := false
	var contact: Dictionary
	if is_new:
		if not known.has(resident_id):
			known.append(resident_id)
		state["known_residents"] = known
		contact = {
			"id": resident_id,
			"name": resident_name,
			"occupation": occupation,
			"district": district_name,
			"rapport": 1,
			"conversations": 1,
			"first_met_unix": now,
			"last_rapport_unix": now
		}
		reputation_gain = 1
	else:
		contact = contacts[contact_index].duplicate(true)
		var current_rapport := clampi(int(contact.get("rapport", 1)), 1, 5)
		var conversations := clampi(int(contact.get("conversations", 1)), 1, 2147483646)
		contact["rapport"] = current_rapport
		contact["conversations"] = conversations + 1
		var last_rapport_unix := maxi(0, int(contact.get("last_rapport_unix", now)))
		if now >= last_rapport_unix + 120 and current_rapport < 5:
			contact["rapport"] = current_rapport + 1
			contact["last_rapport_unix"] = now
			rapport_gained = true
			reputation_gain = 1
	contact["name"] = resident_name
	contact["occupation"] = occupation
	contact["district"] = district_name
	if contact_index >= 0:
		contacts[contact_index] = contact
	else:
		contacts.append(contact)
	while contacts.size() > 120:
		contacts.pop_front()
	state["resident_contacts"] = contacts
	if reputation_gain > 0:
		state["reputation"] = mini(100, int(state.get("reputation", 0)) + reputation_gain)
	return {
		"is_new": is_new,
		"rapport_gained": rapport_gained,
		"rapport": int(contact.get("rapport", 1)),
		"reputation_gain": reputation_gain,
		"conversations": int(contact.get("conversations", 1))
	}


func interact(actor: Node3D) -> String:
	_pause = maxf(_pause, 4.0)
	_player_close = actor != null
	if actor:
		var look := actor.global_position - global_position
		look.y = 0.0
		if look.length_squared() > 0.05 and _visual:
			_visual.rotation.y = atan2(-look.x, -look.z)
	var contact_note := ""
	var relationship: Dictionary = {}
	var unlocked_achievements: Array[Dictionary] = []
	if has_node("/root/GameSave"):
		var state: Dictionary = GameSave.load_game_state()
		if not state.is_empty():
			relationship = _update_resident_relationship(state, int(Time.get_unix_time_from_system()))
			unlocked_achievements = AchievementManager.evaluate(state)
			if GameSave.save_game_state(state):
				if bool(relationship.get("is_new", false)):
					contact_note = " Новый контакт: +1 репутация."
				elif bool(relationship.get("rapport_gained", false)):
					contact_note = " Доверие жителя выросло: %d/5. +1 репутация." % int(relationship.get("rapport", 1))
				else:
					contact_note = " Доверие жителя: %d/5." % int(relationship.get("rapport", 1))
			else:
				contact_note = " Не удалось сохранить запись контакта."
	for achievement in unlocked_achievements:
		if actor and actor.has_method("notify_discovery"):
			actor.notify_discovery("ДОСТИЖЕНИЕ: " + str(achievement.get("title", "")), str(achievement.get("description", "")) + " Награда: $" + str(achievement.get("reward", 0)))
	var lines: Array[String] = get_dialogue_lines(actor)
	var line: String = lines[_conversation_index % lines.size()]
	_conversation_index += 1
	if actor:
		_set_actor_feedback(actor, "РАЗГОВОР: " + resident_name + contact_note, 5.0)
	return "%s • %s, %s: %s%s" % [resident_name, occupation, district_name, line, contact_note]


func _set_actor_feedback(actor: Object, message: String, duration: float) -> void:
	if not is_instance_valid(actor):
		return
	if _has_player_status_property(actor, "status_message"):
		actor.set("status_message", message)
	if _has_player_status_property(actor, "message_time"):
		actor.set("message_time", maxf(0.0, duration))


func get_dialogue_lines(actor: Node3D = null) -> Array[String]:
	var lines: Array[String] = [
		"Привет! Хороший день, чтобы прогуляться по городу.",
		"Я живу в районе %s. Тут всегда найдётся что-нибудь интересное." % district_name,
		"Хочешь сменить обстановку? Посмотри задания на городской доске.",
		"Я работаю %s. Город всё время меняется." % occupation
	]
	var district := district_name.to_lower()
	if district.contains("palm"):
		lines.append("В Palm Grove лучше гулять по тенистым дорожкам, особенно днём.")
		lines.append("В пальмовой роще есть тихие места, о которых туристы часто не знают.")
	elif district.contains("east coast"):
		lines.append("На East Coast Promenade вечером красиво отражаются огни набережной.")
		lines.append("Вдоль променада можно дойти до марины и посмотреть на катера.")
	else:
		lines.append("Старый маяк хранит немало историй о первых днях Vice Coast.")
		lines.append("Центр оживляется ближе к вечеру, когда открываются кафе.")
	var job := occupation.to_lower()
	if job.contains("курьер"):
		lines.append("Для курьеров часто появляются новые заказы у доски работ.")
	elif job.contains("продавец"):
		lines.append("В магазине сегодня пополнили запасы. Загляни, если что-то нужно.")
	elif job.contains("кафе"):
		lines.append("После прогулки загляни в кафе — там можно немного передохнуть.")
	elif job.contains("турист"):
		lines.append("Я приехал посмотреть остров. Больше всего мне понравилось побережье.")
	elif job.contains("студент"):
		lines.append("После занятий люблю исследовать новые уголки острова.")
	if has_node("/root/GameSave"):
		var relationship_state: Dictionary = GameSave.load_game_state()
		for contact in relationship_state.get("resident_contacts", []):
			if contact is Dictionary and str(contact.get("id", "")) == resident_id:
				var rapport := clampi(int(contact.get("rapport", 1)), 1, 5)
				if rapport >= 2:
					lines.append("Мы уже знакомы. Если нужна помощь, спрашивай — я подскажу, что интересного есть в районе.")
				if rapport >= 3:
					lines.append("Слышал, что у побережья есть забытые места. Ищи старые ориентиры, а не только большие дороги.")
				if rapport >= 4:
					lines.append("Я здесь давно. В разное время суток город открывается по-новому — попробуй вернуться сюда вечером.")
				if rapport >= 5:
					lines.append("Рад снова тебя видеть. Ты уже стал своим в этом районе.")
				break
	var player_context_line := _get_player_contextual_line(actor)
	if not player_context_line.is_empty():
		lines.append(player_context_line)
	if is_instance_valid(_weather_controller):
		var is_night := _weather_controller.has_method("is_night") and bool(_weather_controller.call("is_night"))
		var weather_text := str(_weather_controller.call("get_weather_text")) if _weather_controller.has_method("get_weather_text") else ""
		var contextual_line := _get_contextual_greeting(is_night, weather_text)
		if not contextual_line.is_empty():
			lines.append(contextual_line)
	return lines


func _get_player_contextual_line(actor: Node3D) -> String:
	if not is_instance_valid(actor):
		return ""
	# Dialogue may be queried by tools or non-player actors; only read a complete
	# needs profile so generic Node3D callers never trigger invalid-property errors.
	if not _has_player_status_property(actor, "hunger") or not _has_player_status_property(actor, "thirst") or not _has_player_status_property(actor, "health"):
		return ""
	var hunger_value := clampf(float(actor.get("hunger")), 0.0, 100.0)
	var thirst_value := clampf(float(actor.get("thirst")), 0.0, 100.0)
	var health_value := clampf(float(actor.get("health")), 0.0, 100.0)
	if thirst_value <= 15.0:
		return "Ты выглядишь уставшим. Загляни в магазин или кафе и возьми воды."
	if hunger_value <= 15.0:
		return "Давно не ел? В кафе неподалёку можно перекусить."
	if health_value <= 30.0:
		return "Побереги себя. После такой прогулки стоит найти безопасное место и восстановиться."
	if has_node("/root/WantedSystem") and int(WantedSystem.wanted_level) > 0:
		return "По городу говорят о недавнем происшествии. Лучше пока не привлекать лишнего внимания."
	return ""


func _has_player_status_property(actor: Object, property_name: String) -> bool:
	for property_info in actor.get_property_list():
		if str(property_info.get("name", "")) == property_name:
			return true
	return false


func _get_contextual_greeting(is_night: bool, weather_text: String) -> String:
	var weather := weather_text.to_lower()
	if weather.contains("гроза") or weather.contains("шторм"):
		return "Небо сегодня разыгралось. Лучше не подходить близко к открытому побережью."
	if weather.contains("дожд"):
		return "После дождя огни красиво отражаются на набережной. Только осторожнее: дорога скользкая."
	if weather.contains("туман"):
		return "Из-за тумана почти не видно дальних огней. Будь внимательнее на улицах и у воды."
	if is_night:
		return "К вечеру город становится тише. В кафе ещё людно, а у воды спокойно."
	return "Хороший день для прогулки. Вдоль берега есть несколько красивых маршрутов."


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var body := MeshInstance3D.new()
	body.name = "PedestrianTorso"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.25
	capsule.height = 0.92
	body.mesh = capsule
	body.position.y = 1.02
	var coat := StandardMaterial3D.new()
	var palette := [
		Color(0.12, 0.25, 0.42),
		Color(0.48, 0.20, 0.13),
		Color(0.18, 0.34, 0.25),
		Color(0.42, 0.38, 0.28),
		Color(0.26, 0.22, 0.38),
		Color(0.62, 0.42, 0.18)
	]
	coat.albedo_color = palette[_rng.randi_range(0, palette.size() - 1)]
	coat.roughness = 0.82
	body.material_override = coat
	_visual.add_child(body)
	var trousers := StandardMaterial3D.new()
	trousers.albedo_color = Color(0.10, 0.13, 0.18) if _rng.randf() > 0.35 else Color(0.28, 0.25, 0.20)
	trousers.roughness = 0.9
	var footwear := StandardMaterial3D.new()
	footwear.albedo_color = Color(0.035, 0.04, 0.045)
	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		leg.name = "PedestrianLeg_L" if side < 0.0 else "PedestrianLeg_R"
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.105
		leg_mesh.height = 0.62
		leg.mesh = leg_mesh
		leg.position = Vector3(side * 0.13, 0.48, 0.0)
		leg.material_override = trousers
		_visual.add_child(leg)
		_leg_nodes.append(leg)
		var shoe := MeshInstance3D.new()
		shoe.name = "PedestrianShoe_L" if side < 0.0 else "PedestrianShoe_R"
		var shoe_mesh := BoxMesh.new()
		shoe_mesh.size = Vector3(0.20, 0.12, 0.32)
		shoe.mesh = shoe_mesh
		shoe.position = Vector3(side * 0.13, 0.16, -0.055)
		shoe.material_override = footwear
		_visual.add_child(shoe)
		_shoe_nodes.append(shoe)
		var arm := MeshInstance3D.new()
		arm.name = "PedestrianArm_L" if side < 0.0 else "PedestrianArm_R"
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.095
		arm_mesh.height = 0.66
		arm.mesh = arm_mesh
		arm.position = Vector3(side * 0.31, 1.04, 0.0)
		arm.rotation.z = side * -0.10
		arm.material_override = coat
		_visual.add_child(arm)
		_arm_nodes.append(arm)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.19
	sphere.height = 0.38
	head.mesh = sphere
	head.position.y = 1.62
	var skin := StandardMaterial3D.new()
	var skin_palette := [Color(0.68, 0.48, 0.35), Color(0.42, 0.27, 0.19), Color(0.82, 0.65, 0.50), Color(0.57, 0.38, 0.28)]
	skin.albedo_color = skin_palette[_rng.randi_range(0, skin_palette.size() - 1)]
	head.material_override = skin
	_visual.add_child(head)
	_head_node = head
	_add_face_details(skin)
	var hair := MeshInstance3D.new()
	hair.name = "PedestrianHair"
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.195
	hair_mesh.height = 0.22
	hair.mesh = hair_mesh
	hair.position = Vector3(0, 1.77, 0.015)
	var hair_material := StandardMaterial3D.new()
	var hair_palette := [Color(0.10, 0.075, 0.055), Color(0.24, 0.15, 0.09), Color(0.42, 0.32, 0.20), Color(0.68, 0.58, 0.38)]
	hair_material.albedo_color = hair_palette[_rng.randi_range(0, hair_palette.size() - 1)]
	hair.material_override = hair_material
	_visual.add_child(hair)
	var collar := MeshInstance3D.new()
	collar.name = "PedestrianCollar"
	var collar_mesh := BoxMesh.new()
	collar_mesh.size = Vector3(0.30, 0.12, 0.27)
	collar.mesh = collar_mesh
	collar.position = Vector3(0, 1.40, -0.015)
	var collar_material := StandardMaterial3D.new()
	collar_material.albedo_color = coat.albedo_color.darkened(0.22)
	collar.material_override = collar_material
	_visual.add_child(collar)
	if _rng.randf() < 0.42:
		var backpack := MeshInstance3D.new()
		backpack.name = "PedestrianBackpack"
		var backpack_mesh := BoxMesh.new()
		backpack_mesh.size = Vector3(0.42, 0.52, 0.20)
		backpack.mesh = backpack_mesh
		backpack.position = Vector3(0, 1.02, 0.27)
		var backpack_material := StandardMaterial3D.new()
		backpack_material.albedo_color = palette[_rng.randi_range(0, palette.size() - 1)].darkened(0.12)
		backpack_material.roughness = 0.88
		backpack.material_override = backpack_material
		_visual.add_child(backpack)
	if _rng.randf() < 0.28:
		var cap := MeshInstance3D.new()
		cap.name = "PedestrianCap"
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.17
		cap_mesh.bottom_radius = 0.21
		cap_mesh.height = 0.10
		cap.mesh = cap_mesh
		cap.position = Vector3(0, 1.78, -0.015)
		var cap_material := StandardMaterial3D.new()
		cap_material.albedo_color = palette[_rng.randi_range(0, palette.size() - 1)].darkened(0.28)
		cap.material_override = cap_material
		_visual.add_child(cap)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = 1.65
	collision.shape = shape
	collision.position.y = 0.83
	add_child(collision)
