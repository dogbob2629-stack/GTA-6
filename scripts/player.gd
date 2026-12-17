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
var mobile_sprinting := false
var _jump_requested := false
var _bus_passenger_mode := false
var _fall_speed := 0.0
var _footstep_timer := 0.0
var last_safe_position := Vector3(0, 1.2, 30)

func _ready() -> void:
	add_to_group("player")
	if has_node("/root/GameSave"):
		look_sensitivity *= clampf(float(GameSave.settings.get("camera_sensitivity", 1.0)), 0.3, 2.0)
	_make_character()
	_make_camera()
	last_safe_position = global_position

func _physics_process(delta: float) -> void:
	if message_time > 0.0:
		message_time -= delta
	if current_vehicle != null:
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
	var wants_sprint := (Input.is_action_pressed("sprint") or mobile_sprinting) and direction.length() > 0.1 and stamina > 1.0
	var is_sprinting := wants_sprint
	if is_sprinting:
		stamina = maxf(0.0, stamina - stamina_drain * delta)
	else:
		stamina = minf(max_stamina, stamina + stamina_regeneration * delta)
	var speed := sprint_speed if is_sprinting else walk_speed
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

func _make_character() -> void:
	visual = Node3D.new()
	visual.name = "CharacterVisual"
	add_child(visual)
	var body_mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.65
	body_mesh.mesh = capsule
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
	head.position.y = 2.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.72, 0.52, 0.38)
	head.material_override = skin
	visual.add_child(head)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)

func _make_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 2.4, 0)
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.2, 6.8)
	camera.rotation_degrees.x = -12
	camera.current = true
	camera.fov = 72
	camera_pivot.add_child(camera)

func set_mobile_direction(value: Vector2) -> void:
	mobile_direction = value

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


func set_mobile_sprint(enabled: bool) -> void:
	mobile_sprinting = enabled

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
	var repair_vehicle := false
	var refuel_vehicle := false
	match item_id:
		"first_aid":
			health_gain = 45.0
		"water":
			stamina_gain = 30.0
		"snack":
			stamina_gain = 20.0
		"coffee":
			stamina_gain = 40.0
		"sandwich":
			health_gain = 8.0
			stamina_gain = 25.0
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
	if health_gain <= 0.0 and stamina_gain <= 0.0 and not repair_vehicle and not refuel_vehicle:
		return "Предмет нельзя использовать сейчас."
	if health_gain > 0.0 and health >= max_health and stamina_gain <= 0.0:
		return "Здоровье уже полностью восстановлено."
	if stamina_gain > 0.0 and stamina >= max_stamina and health_gain <= 0.0:
		return "Выносливость уже полностью восстановлена."
	if repair_vehicle and float(current_vehicle.get("durability")) >= 99.5:
		return "Транспорт не нуждается в ремонте."
	if refuel_vehicle and float(current_vehicle.get("fuel")) >= 99.5:
		return "Бак уже почти полный."
	inventory.remove_at(item_index)
	state["inventory"] = inventory
	var previous_health := health
	var previous_stamina := stamina
	var previous_durability := float(current_vehicle.get("durability")) if repair_vehicle else 100.0
	var previous_fuel := float(current_vehicle.get("fuel")) if refuel_vehicle else 100.0
	health = minf(max_health, health + health_gain)
	stamina = minf(max_stamina, stamina + stamina_gain)
	if repair_vehicle and current_vehicle.has_method("repair"):
		current_vehicle.repair()
	if refuel_vehicle:
		current_vehicle.set("fuel", minf(100.0, float(current_vehicle.get("fuel")) + 40.0))
	state["player_health"] = health
	state["player_stamina"] = stamina
	if is_instance_valid(current_vehicle) and current_vehicle.is_in_group("watercraft") and current_vehicle.has_method("get_save_data"):
		state["watercraft_state"] = current_vehicle.call("get_save_data")
	if not GameSave.save_game_state(state):
		health = previous_health
		stamina = previous_stamina
		if repair_vehicle and is_instance_valid(current_vehicle):
			if current_vehicle.has_method("set_durability"):
				current_vehicle.call("set_durability", previous_durability)
			else:
				current_vehicle.set("durability", previous_durability)
		if refuel_vehicle and is_instance_valid(current_vehicle):
			current_vehicle.set("fuel", previous_fuel)
		return "Не удалось сохранить использование предмета."
	status_message = "Использовано: " + str(item.get("name", "предмет"))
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
		camera.position = Vector3(0, 0.15, -2.8)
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
		camera.position = Vector3(0, 2.2, 6.8)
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
