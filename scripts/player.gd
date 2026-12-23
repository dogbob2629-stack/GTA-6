extends CharacterBody3D

@export var walk_speed := 5.2
@export var sprint_speed := 8.0
@export var acceleration := 18.0
@export var gravity := 19.6
@export var jump_velocity := 7.2
@export var look_sensitivity := 0.0035
@export var min_pitch_degrees := -48.0
@export var max_pitch_degrees := 24.0
@export var max_health := 100.0
@export var max_stamina := 100.0
@export var stamina_drain := 22.0
@export var stamina_regeneration := 15.0

var mobile_direction := Vector2.ZERO
var camera_pivot: Node3D
var camera: Camera3D
var visual: Node3D
var current_vehicle: Node3D
var status_message := "VICE COAST • Добро пожаловать"
var message_time := 0.0
var health := 100.0
var stamina := 100.0
var hunger := 100.0
var thirst := 100.0
var mobile_sprinting := false
var _stamina_recovery_timer := 0.0
var _sprint_exhausted := false
var _jump_requested := false
var _bus_passenger_mode := false
var _fall_speed := 0.0
var _footstep_timer := 0.0
var _animation_clock := 0.0
var _landing_blend := 0.0
var _body_mesh: MeshInstance3D
var _head_node: Node3D
var _collision_shape: CollisionShape3D
var mobile_crouching := false
var _crouch_blend := 0.0
var _arm_nodes: Array[Node3D] = []
var _leg_nodes: Array[Node3D] = []
var last_safe_position := Vector3(0, 1.2, 30)
var _base_look_sensitivity := 0.0035
var _camera_target_position := Vector3(0.0, 2.2, 6.8)
@export_range(0.05, 0.6, 0.01) var camera_collision_margin := 0.22

func _ready() -> void:
	add_to_group("player")
	_base_look_sensitivity = look_sensitivity
	if has_node("/root/GameSave"):
		set_camera_sensitivity(float(GameSave.settings.get("camera_sensitivity", 1.0)))
	_make_character()
	_make_camera()
	last_safe_position = global_position

func _physics_process(delta: float) -> void:
	if message_time > 0.0:
		message_time -= delta
	_update_needs(delta)
	if current_vehicle != null:
		_update_camera_obstruction(delta)
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mobile_direction.length() > 0.12:
		input_dir = mobile_direction
	var direction := Vector3(input_dir.x, 0, input_dir.y)
	if camera:
		var forward := -camera.global_basis.z
		var right := camera.global_basis.x
		direction = (right * direction.x + forward * direction.z)
		direction.y = 0
		direction = direction.normalized()
	var crouch_requested := mobile_crouching or (InputMap.has_action("crouch") and Input.is_action_pressed("crouch"))
	_update_crouch_state(delta, crouch_requested)
	var sprint_requested := Input.is_action_pressed("sprint") or mobile_sprinting
	var is_sprinting := _can_sprint(sprint_requested, direction.length() > 0.1, _is_crouching())
	_update_stamina(delta, sprint_requested, is_sprinting)
	var speed := sprint_speed if is_sprinting else walk_speed
	if _is_crouching():
		speed *= _get_crouch_speed_multiplier()
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	var jump_started := false
	if is_on_floor() and (_jump_requested or Input.is_action_just_pressed("jump")):
		velocity.y = jump_velocity
		jump_started = true
	_jump_requested = false
	if not is_on_floor() or jump_started:
		velocity.y -= gravity * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)
	else:
		if _fall_speed > 18.0:
			take_damage(clampf((_fall_speed - 18.0) * 2.2, 5.0, 40.0), "Неудачное приземление")
		_fall_speed = 0.0
		velocity.y = -0.2
	if direction.length() > 0.1 and visual:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)
		if is_on_floor():
			_footstep_timer -= delta
			if _footstep_timer <= 0.0 and has_node("/root/AudioSystem"):
				AudioSystem.play_footstep()
				_footstep_timer = 0.42 if speed == sprint_speed else 0.58
	else:
		_footstep_timer = 0.0
	move_and_slide()
	_update_character_animation(delta, is_sprinting)
	if is_on_floor() and global_position.y > -1.0 and global_position.y < 240.0 and absf(global_position.x) <= 145.0 and absf(global_position.z) <= 145.0:
		last_safe_position = global_position
	if global_position.y < -12.0:
		global_position = last_safe_position
		velocity = Vector3.ZERO
		_fall_speed = 0.0
		take_damage(10.0, "Возвращение с глубины")
		if health > 0.0:
			status_message = "Ты вернулся на ближайший безопасный участок берега."
			message_time = 4.0

	_update_camera_obstruction(delta)

func _make_character() -> void:
	visual = Node3D.new()
	visual.name = "CharacterVisual"
	add_child(visual)
	var body_mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.65
	body_mesh.mesh = capsule
	_body_mesh = body_mesh
	body_mesh.position.y = 0.95
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.10, 0.22, 0.36)
	body_mat.roughness = 0.72
	body_mesh.material_override = body_mat
	visual.add_child(body_mesh)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	head.mesh = sphere
	_head_node = head
	head.position.y = 2.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.52, 0.38)
	head.material_override = skin
	visual.add_child(head)
	var outfit := StandardMaterial3D.new()
	outfit.albedo_color = Color(0.075, 0.13, 0.20)
	outfit.roughness = 0.82
	_arm_nodes.clear()
	_leg_nodes.clear()
	_arm_nodes.append(_make_limb("LeftArm", Vector3(-0.49, 1.52, 0.0), 0.14, 0.76, outfit))
	_arm_nodes.append(_make_limb("RightArm", Vector3(0.49, 1.52, 0.0), 0.14, 0.76, outfit))
	_leg_nodes.append(_make_limb("LeftLeg", Vector3(-0.22, 0.72, 0.0), 0.17, 0.82, outfit))
	_leg_nodes.append(_make_limb("RightLeg", Vector3(0.22, 0.72, 0.0), 0.17, 0.82, outfit))
	_collision_shape = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	_collision_shape.shape = shape
	_collision_shape.position.y = 0.9
	add_child(_collision_shape)


func _make_limb(limb_name: String, pivot_position: Vector3, radius: float, height: float, material: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = limb_name
	pivot.position = pivot_position
	var mesh_node := MeshInstance3D.new()
	var limb_mesh := CapsuleMesh.new()
	limb_mesh.radius = radius
	limb_mesh.height = height
	mesh_node.mesh = limb_mesh
	mesh_node.position.y = -height * 0.40
	mesh_node.material_override = material
	pivot.add_child(mesh_node)
	visual.add_child(pivot)
	return pivot

func _update_character_animation(delta: float, is_sprinting: bool) -> void:
	if visual == null or current_vehicle != null:
		return
	_animation_clock += delta
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var moving := horizontal_speed > 0.45 and is_on_floor()
	var gait_speed := 10.5 if is_sprinting and moving else 7.0
	var gait_amount := clampf(horizontal_speed / maxf(sprint_speed, 0.1), 0.0, 1.0) if moving else 0.0
	var gait := sin(_animation_clock * gait_speed)
	var airborne := not is_on_floor()
	_landing_blend = move_toward(_landing_blend, 1.0 if airborne else 0.0, delta * (5.0 if airborne else 8.0))
	if _body_mesh:
		var breathing := sin(_animation_clock * 2.1) * 0.018
		_body_mesh.position.y = 0.95 + breathing + absf(gait) * gait_amount * 0.025
		_body_mesh.rotation.x = (-0.08 if is_sprinting and moving else 0.0) + 0.16 * _crouch_blend + clampf(-velocity.y * 0.008, -0.12, 0.12) * _landing_blend
	if _head_node:
		_head_node.rotation.z = sin(_animation_clock * 1.4) * 0.018
		_head_node.rotation.x = lerpf(_head_node.rotation.x, -0.08 if airborne and velocity.y < 0.0 else 0.0, delta * 5.0)
	for index in range(_arm_nodes.size()):
		var side := -1.0 if index == 0 else 1.0
		var target_arm := gait * 0.62 * gait_amount * -side
		if not moving:
			target_arm = sin(_animation_clock * 1.7 + float(index)) * 0.025
		if airborne:
			target_arm = -0.42 if side < 0.0 else -0.30
		if _crouch_blend > 0.05:
			target_arm = lerpf(target_arm, 0.48, _crouch_blend)
		_arm_nodes[index].rotation.x = lerpf(_arm_nodes[index].rotation.x, target_arm, delta * 11.0)
	for index in range(_leg_nodes.size()):
		var target_leg := gait * 0.72 * gait_amount * (-1.0 if index == 0 else 1.0)
		if airborne:
			target_leg = 0.22 if index == 0 else -0.18
		if _crouch_blend > 0.05:
			target_leg = lerpf(target_leg, 0.62, _crouch_blend)
		_leg_nodes[index].rotation.x = lerpf(_leg_nodes[index].rotation.x, target_leg, delta * 12.0)

func _make_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 2.4, 0)
	add_child(camera_pivot)
	camera = Camera3D.new()
	_camera_target_position = Vector3(0, 2.2, 6.8)
	camera.position = _camera_target_position
	camera.rotation_degrees.x = -12
	camera.current = true
	camera.fov = 72
	camera_pivot.add_child(camera)

func _update_camera_obstruction(delta: float) -> void:
	if camera == null or camera_pivot == null or not is_inside_tree():
		return
	var ray_origin := camera_pivot.global_position
	var desired_position := camera_pivot.to_global(_camera_target_position)
	if ray_origin.distance_squared_to(desired_position) < 0.01:
		return
	var query := PhysicsRayQueryParameters3D.create(ray_origin, desired_position)
	query.collision_mask = 1
	query.collide_with_areas = false
	var excluded: Array[RID] = [get_rid()]
	if is_instance_valid(current_vehicle) and current_vehicle is CollisionObject3D:
		excluded.append((current_vehicle as CollisionObject3D).get_rid())
	query.exclude = excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var target_global := desired_position
	if not hit.is_empty():
		var hit_position: Vector3 = hit.get("position", desired_position)
		var hit_normal: Vector3 = hit.get("normal", Vector3.ZERO)
		var away_from_surface := hit_normal.normalized()
		if away_from_surface.length_squared() < 0.01:
			away_from_surface = (ray_origin - hit_position).normalized()
		target_global = hit_position + away_from_surface * camera_collision_margin
		var target_offset := target_global - ray_origin
		if target_offset.length() < 0.65:
			target_global = ray_origin + (desired_position - ray_origin).normalized() * 0.65
	var target_local := camera_pivot.to_local(target_global)
	var blend_speed := 24.0 if not hit.is_empty() else 10.0
	camera.position = camera.position.lerp(target_local, clampf(delta * blend_speed, 0.0, 1.0))

func set_mobile_direction(value: Vector2) -> void:
	mobile_direction = value

func set_camera_sensitivity(value: float) -> void:
	look_sensitivity = _base_look_sensitivity * clampf(value, 0.3, 2.0)

func add_camera_drag(relative: Vector2) -> void:
	if camera_pivot == null:
		return
	camera_pivot.rotation.y -= relative.x * look_sensitivity
	camera.rotation.x = clampf(
		camera.rotation.x - relative.y * look_sensitivity,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)

func interact_nearby() -> void:
	if current_vehicle != null:
		status_message = current_vehicle.interact(self)
		message_time = 4.0
		if has_node("/root/AudioSystem"):
			AudioSystem.play_ui()
		return
	var nearest: Node3D = null
	var nearest_distance := 4.5
	for group_name in ["mission_points", "vehicles", "pedestrians", "shops", "garages", "activities", "buildings", "city_events"]:
		for item in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(item):
				continue
			var distance := global_position.distance_to(item.global_position)
			if distance < nearest_distance:
				nearest = item
				nearest_distance = distance
	if nearest and nearest.has_method("interact"):
		status_message = nearest.interact(self)
		if has_node("/root/AudioSystem"):
			AudioSystem.play_ui()
	else:
		status_message = "Подойди ближе к сюжетной цели, жителю, машине, магазину, зданию, доске работ или городскому событию."
	message_time = 4.0


func _update_needs(delta: float) -> void:
	var elapsed := maxf(delta, 0.0)
	if elapsed <= 0.0:
		return
	hunger = clampf(hunger - _get_hunger_decay_per_second() * elapsed, 0.0, 100.0)
	thirst = clampf(thirst - _get_thirst_decay_per_second() * elapsed, 0.0, 100.0)


func _get_hunger_decay_per_second() -> float:
	return 0.018


func _get_thirst_decay_per_second() -> float:
	return 0.024


func _get_needs_stamina_regeneration_multiplier() -> float:
	if hunger <= 15.0 or thirst <= 15.0:
		return 0.65
	if hunger <= 30.0 or thirst <= 30.0:
		return 0.85
	return 1.0


func get_needs_status_text() -> String:
	if hunger <= 15.0 and thirst <= 15.0:
		return " • ГОЛОД И ЖАЖДА"
	if hunger <= 15.0:
		return " • НУЖНО ПОЕСТЬ"
	if thirst <= 15.0:
		return " • НУЖНО ПОПИТЬ"
	if hunger <= 30.0 or thirst <= 30.0:
		return " • ЗАПАСЫ НИЗКИЕ"
	return ""


func _get_stamina_recovery_delay() -> float:
	return 1.15


func _can_sprint(sprint_requested: bool, is_moving: bool, is_crouching: bool) -> bool:
	if not sprint_requested:
		_sprint_exhausted = false
	elif stamina <= 1.0:
		_sprint_exhausted = true
	return sprint_requested and not _sprint_exhausted and is_moving and not is_crouching and stamina > 1.0


func _update_stamina(delta: float, _sprint_requested: bool, is_sprinting: bool) -> void:
	var elapsed := maxf(delta, 0.0)
	if elapsed <= 0.0:
		return
	if is_sprinting:
		stamina = maxf(0.0, stamina - stamina_drain * elapsed)
		_stamina_recovery_timer = _get_stamina_recovery_delay()
		if stamina <= 1.0:
			_sprint_exhausted = true
		return
	if _stamina_recovery_timer > 0.0:
		var cooldown_elapsed := minf(_stamina_recovery_timer, elapsed)
		_stamina_recovery_timer = maxf(0.0, _stamina_recovery_timer - cooldown_elapsed)
		elapsed -= cooldown_elapsed
	if elapsed <= 0.0:
		return
	var recovery_multiplier := _get_needs_stamina_regeneration_multiplier()
	stamina = minf(max_stamina, stamina + stamina_regeneration * recovery_multiplier * elapsed)


func get_stamina_status_text() -> String:
	if _sprint_exhausted:
		return " • ПЕРЕДЫШКА"
	if _stamina_recovery_timer > 0.0:
		return " • ВОССТАНОВЛЕНИЕ"
	return ""


func set_mobile_sprint(enabled: bool) -> void:
	mobile_sprinting = enabled

func set_mobile_crouch(enabled: bool) -> void:
	mobile_crouching = enabled
	if enabled:
		mobile_sprinting = false

func _is_crouching() -> bool:
	return _crouch_blend > 0.5

func _get_crouch_speed_multiplier() -> float:
	return 0.52

func _get_crouch_capsule_height() -> float:
	return 1.15

func _has_standing_clearance() -> bool:
	if _collision_shape == null or not (_collision_shape.shape is CapsuleShape3D):
		return true
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var current_capsule := _collision_shape.shape as CapsuleShape3D
	var standing_capsule := CapsuleShape3D.new()
	standing_capsule.radius = current_capsule.radius
	standing_capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing_capsule
	query.transform = global_transform * Transform3D(Basis(), Vector3(0.0, 0.9, 0.0))
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_crouch_state(delta: float, requested: bool) -> void:
	var target_blend := 1.0 if requested else 0.0
	if not requested and _crouch_blend > 0.0 and not _has_standing_clearance():
		target_blend = 1.0
	_crouch_blend = move_toward(_crouch_blend, target_blend, maxf(delta, 0.0) * 7.0)
	if _collision_shape and _collision_shape.shape is CapsuleShape3D:
		var capsule := _collision_shape.shape as CapsuleShape3D
		capsule.height = lerpf(1.8, _get_crouch_capsule_height(), _crouch_blend)
		_collision_shape.position.y = capsule.height * 0.5
	if visual:
		visual.position.y = lerpf(0.0, -0.30, _crouch_blend)
	if camera_pivot:
		camera_pivot.position.y = lerpf(2.4, 1.65, _crouch_blend)

func request_jump() -> void:
	if current_vehicle == null:
		_jump_requested = true

func take_damage(amount: float, reason: String = "Повреждение") -> void:
	if amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	status_message = "%s • ЗДОРОВЬЕ %d%%" % [reason, int(round(health))]
	message_time = 3.5
	if health <= 0.0:
		health = max_health
		stamina = max_stamina
		global_position = Vector3(0, 1.2, 30)
		velocity = Vector3.ZERO
		status_message = "Ты восстановился в безопасной точке."
		message_time = 6.0

func use_inventory_item(item_index: int) -> String:
	if not has_node("/root/GameSave"):
		return "Инвентарь недоступен."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Сначала начни прохождение."
	var inventory: Array = state.get("inventory", [])
	if item_index < 0 or item_index >= inventory.size():
		return "Предмет больше не найден."
	var item: Dictionary = inventory[item_index]
	var item_id := str(item.get("id", ""))
	var health_gain := 0.0
	var stamina_gain := 0.0
	var hunger_gain := 0.0
	var thirst_gain := 0.0
	var repair_vehicle := false
	var refuel_vehicle := false
	match item_id:
		"first_aid":
			health_gain = 45.0
		"water":
			stamina_gain = 30.0
			thirst_gain = 45.0
		"snack":
			stamina_gain = 20.0
			hunger_gain = 25.0
		"coffee":
			stamina_gain = 40.0
			thirst_gain = 12.0
		"sandwich":
			health_gain = 8.0
			stamina_gain = 25.0
			hunger_gain = 35.0
			thirst_gain = 10.0
		"beach_kit":
			stamina_gain = 15.0
		"repair_kit":
			if current_vehicle == null:
				return "Сначала сядь в автомобиль или катер."
			repair_vehicle = true
		"premium_fuel":
			if current_vehicle == null:
				return "Сначала сядь в автомобиль или катер."
			refuel_vehicle = true
		_:
			return "Этот предмет нельзя использовать."
	if health_gain <= 0.0 and stamina_gain <= 0.0 and hunger_gain <= 0.0 and thirst_gain <= 0.0 and not repair_vehicle and not refuel_vehicle:
		return "Предмет нельзя использовать сейчас."
	if health_gain > 0.0 and health >= max_health and stamina_gain <= 0.0 and hunger_gain <= 0.0 and thirst_gain <= 0.0:
		return "Здоровье уже полностью восстановлено."
	if stamina_gain > 0.0 and stamina >= max_stamina and health_gain <= 0.0 and hunger_gain <= 0.0 and thirst_gain <= 0.0:
		return "Выносливость уже полностью восстановлена."
	if hunger_gain > 0.0 and hunger >= 99.5 and health_gain <= 0.0 and stamina_gain <= 0.0 and thirst_gain <= 0.0:
		return "Ты сейчас не голоден."
	if thirst_gain > 0.0 and thirst >= 99.5 and health_gain <= 0.0 and stamina_gain <= 0.0 and hunger_gain <= 0.0:
		return "Жажда уже утолена."
	if repair_vehicle and float(current_vehicle.get("durability")) >= 99.5:
		return "Транспорт не нуждается в ремонте."
	if refuel_vehicle and float(current_vehicle.get("fuel")) >= 99.5:
		return "Бак уже почти полный."
	inventory.remove_at(item_index)
	state["inventory"] = inventory
	var previous_health := health
	var previous_stamina := stamina
	var previous_hunger := hunger
	var previous_thirst := thirst
	var previous_durability := float(current_vehicle.get("durability")) if repair_vehicle else 100.0
	var previous_damage_zones: Dictionary = current_vehicle.call("get_damage_zone_data") if repair_vehicle and current_vehicle.has_method("get_damage_zone_data") else {}
	var previous_fuel := float(current_vehicle.get("fuel")) if refuel_vehicle else 100.0
	health = minf(max_health, health + health_gain)
	stamina = minf(max_stamina, stamina + stamina_gain)
	hunger = minf(100.0, hunger + hunger_gain)
	thirst = minf(100.0, thirst + thirst_gain)
	if repair_vehicle and current_vehicle.has_method("repair"):
		current_vehicle.repair()
	if refuel_vehicle:
		current_vehicle.set("fuel", minf(100.0, float(current_vehicle.get("fuel")) + 40.0))
	state["player_health"] = health
	state["player_stamina"] = stamina
	state["player_hunger"] = hunger
	state["player_thirst"] = thirst
	if is_instance_valid(current_vehicle):
		if current_vehicle.is_in_group("watercraft") and current_vehicle.has_method("get_save_data"):
			state["watercraft_state"] = current_vehicle.call("get_save_data")
		var owned_vehicle_id := ""
		for property_info in current_vehicle.get_property_list():
			if str(property_info.get("name", "")) == "owner_vehicle_id":
				owned_vehicle_id = str(current_vehicle.get("owner_vehicle_id"))
				break
		if not owned_vehicle_id.is_empty():
			var owned_vehicle_states: Array = state.get("owned_vehicle_states", [])
			var vehicle_record := {
				"id": owned_vehicle_id,
				"position": current_vehicle.global_position,
				"rotation": current_vehicle.global_rotation,
				"durability": float(current_vehicle.get("durability")),
				"damage_zones": current_vehicle.call("get_damage_zone_data") if current_vehicle.has_method("get_damage_zone_data") else {},
				"fuel": float(current_vehicle.get("fuel")),
				"upgrades": current_vehicle.call("get_upgrade_data") if current_vehicle.has_method("get_upgrade_data") else {},
				"paint_id": str(current_vehicle.call("get_paint_id")) if current_vehicle.has_method("get_paint_id") else "factory_red",
				"nitro_charge": float(current_vehicle.call("get_nitro_charge")) if current_vehicle.has_method("get_nitro_charge") else 100.0
			}
			var vehicle_record_updated := false
			for vehicle_index in range(owned_vehicle_states.size()):
				if owned_vehicle_states[vehicle_index] is Dictionary and str(owned_vehicle_states[vehicle_index].get("id", "")) == owned_vehicle_id:
					owned_vehicle_states[vehicle_index] = vehicle_record
					vehicle_record_updated = true
					break
			if not vehicle_record_updated:
				owned_vehicle_states.append(vehicle_record)
			state["owned_vehicle_states"] = owned_vehicle_states
	if not GameSave.save_game_state(state):
		health = previous_health
		stamina = previous_stamina
		hunger = previous_hunger
		thirst = previous_thirst
		if repair_vehicle and is_instance_valid(current_vehicle):
			if current_vehicle.has_method("set_durability"):
				current_vehicle.call("set_durability", previous_durability)
			else:
				current_vehicle.set("durability", previous_durability)
			if current_vehicle.has_method("set_damage_zone_data") and not previous_damage_zones.is_empty():
				current_vehicle.call("set_damage_zone_data", previous_damage_zones)
		if refuel_vehicle and is_instance_valid(current_vehicle):
			current_vehicle.set("fuel", previous_fuel)
		return "Не удалось сохранить использование предмета."
	status_message = "Использовано: " + str(item.get("name", "предмет"))
	if hunger_gain > 0.0:
		status_message += " • СЫТОСТЬ %d%%" % int(round(hunger))
	if thirst_gain > 0.0:
		status_message += " • ВОДА %d%%" % int(round(thirst))
	message_time = 3.5
	return status_message

func enter_vehicle(vehicle: Node3D, passenger_mode: bool = false) -> void:
	current_vehicle = vehicle
	_bus_passenger_mode = passenger_mode
	visual.visible = false
	for child in get_children():
		if child is CollisionShape3D:
			child.disabled = true
	if passenger_mode and camera_pivot and camera:
		camera_pivot.position = Vector3(0, 1.5, 0)
		_camera_target_position = Vector3(0, 0.15, -2.8)
		camera.position = _camera_target_position
		camera.rotation = Vector3.ZERO
		camera.fov = 75.0
	status_message = "Ты едешь пассажиром. Нажми ДЕЙСТВИЕ, чтобы выйти." if passenger_mode else "Ты за рулём. Управляй джойстиком."
	message_time = 5.0

func exit_vehicle(exit_position: Vector3) -> void:
	current_vehicle = null
	global_position = exit_position
	visual.visible = true
	for child in get_children():
		if child is CollisionShape3D:
			child.disabled = false
	if _bus_passenger_mode and camera_pivot and camera:
		camera_pivot.position = Vector3(0, 2.4, 0)
		_camera_target_position = Vector3(0, 2.2, 6.8)
		camera.position = _camera_target_position
		camera.rotation_degrees.x = -12.0
		camera.fov = 72.0
	_bus_passenger_mode = false
	status_message = "Ты вышел из транспорта."
	message_time = 4.0

func get_drive_input() -> Vector2:
	if mobile_direction.length() > 0.12:
		return mobile_direction
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")

func set_vehicle_camera(_position: Vector3) -> void:
	if camera_pivot:
		camera_pivot.global_position = _position

func show_vehicle_damage(amount: int, remaining: int) -> void:
	status_message = "ПОВРЕЖДЕНИЕ: -%d • Состояние машины: %d%%" % [amount, remaining]
	message_time = 3.0

func notify_discovery(title: String, description: String) -> void:
	status_message = "ПАСХАЛКА: " + title + " — " + description
	message_time = 8.0
