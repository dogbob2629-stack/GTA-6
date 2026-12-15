extends Node3D
## Repeatable-free side contracts: accept at a city board, finish at a world checkpoint.

@export var activity_id := "coast_delivery"
@export var title := "Доставка"
@export_multiline var description := "Доставь посылку в указанное место."
@export var reward := 180
@export var destination := Vector3(35, 0, -72)

var board_color := Color(0.12, 0.62, 0.72)
var _destination_area: Area3D
var _destination_marker: MeshInstance3D
var _player: Node3D

const ACTIVITY_STAGE_COUNT := 2

func configure(new_id: String, new_title: String, new_description: String, new_reward: int, board_position: Vector3, target_position: Vector3, color: Color) -> void:
	activity_id = new_id
	title = new_title
	description = new_description
	reward = new_reward
	position = board_position
	destination = target_position
	board_color = color

func _ready() -> void:
	add_to_group("activities")
	add_to_group("side_activities")
	_build_board()
	_build_destination()
	refresh_state()

func _build_board() -> void:
	var stand := MeshInstance3D.new()
	var stand_mesh := BoxMesh.new()
	stand_mesh.size = Vector3(1.7, 1.15, 0.22)
	stand.mesh = stand_mesh
	stand.position.y = 1.15
	var material := StandardMaterial3D.new()
	material.albedo_color = board_color
	material.roughness = 0.58
	stand.material_override = material
	add_child(stand)
	var header := Label3D.new()
	header.text = "РАБОТА\n" + title.to_upper()
	header.font_size = 30
	header.pixel_size = 0.008
	header.position = Vector3(0, 1.18, -0.13)
	header.modulate = Color(1.0, 0.94, 0.78)
	header.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(header)
	var collision := StaticBody3D.new()
	collision.position.y = 0.58
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.2, 0.5)
	shape.shape = box
	collision.add_child(shape)
	add_child(collision)

func _build_destination() -> void:
	_destination_area = Area3D.new()
	_destination_area.name = "DeliveryCheckpoint"
	_destination_area.position = _checkpoint_position_for_stage(0)
	_destination_area.monitoring = true
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 4.5
	collision.shape = sphere
	_destination_area.add_child(collision)
	_destination_marker = MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 2.0
	ring.bottom_radius = 2.0
	ring.height = 0.18
	_destination_marker.mesh = ring
	_destination_marker.position.y = 0.18
	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color(0.10, 0.82, 0.94, 0.78)
	marker_material.emission_enabled = true
	marker_material.emission = Color(0.04, 0.55, 0.75)
	marker_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_destination_marker.material_override = marker_material
	_destination_area.add_child(_destination_marker)
	_destination_area.body_entered.connect(_on_destination_entered)
	add_child(_destination_area)

func interact(actor: Node) -> String:
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Сначала начни новое прохождение."
	var completed: Array = state.get("completed_activities", [])
	if activity_id in completed:
		return "Эта работа уже выполнена. Спасибо!"
	var active_city_event: Dictionary = state.get("active_city_event", {})
	if not active_city_event.is_empty():
		return "Сначала заверши текущее городское событие."
	var active: Dictionary = state.get("active_activity", {})
	if not active.is_empty():
		if str(active.get("id", "")) == activity_id:
			return "Работа уже принята. Найди голубой маркер доставки."
		return "Сначала заверши текущую работу."
	state["active_activity"] = {
		"id": activity_id,
		"title": title,
		"reward": reward,
		"destination": destination,
		"checkpoint": (position + destination) * 0.5,
		"stage": 0
	}
	if not GameSave.save_game_state(state):
		return "Не удалось сохранить работу. Попробуй ещё раз."
	refresh_all()
	if actor and actor.has_method("notify_discovery"):
		actor.notify_discovery("РАБОТА ПРИНЯТА: " + title, description + " Награда: $" + str(reward))
	return "Работа принята: " + title + ". Следуй к голубому маркеру."

func refresh_state() -> void:
	if not is_inside_tree() or _destination_area == null:
		return
	var state: Dictionary = GameSave.load_game_state()
	var active: Dictionary = state.get("active_activity", {})
	var completed: Array = state.get("completed_activities", [])
	var is_active := str(active.get("id", "")) == activity_id
	if is_active:
		_destination_area.position = _checkpoint_position_for_stage(clampi(int(active.get("stage", 0)), 0, ACTIVITY_STAGE_COUNT - 1))
	var is_completed := activity_id in completed
	_destination_area.monitoring = is_active
	if is_instance_valid(_destination_marker):
		_destination_marker.visible = is_active and not is_completed

func _checkpoint_position_for_stage(stage: int) -> Vector3:
	if stage <= 0:
		return (position + destination) * 0.5 - position
	return destination - position

func refresh_all() -> void:
	for item in get_tree().get_nodes_in_group("side_activities"):
		if is_instance_valid(item) and item.has_method("refresh_state"):
			item.refresh_state()

func _on_destination_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	var state: Dictionary = GameSave.load_game_state()
	var active: Dictionary = state.get("active_activity", {})
	if str(active.get("id", "")) != activity_id:
		return
	var completed: Array = state.get("completed_activities", [])
	if activity_id in completed:
		return
	var stage := clampi(int(active.get("stage", 0)), 0, ACTIVITY_STAGE_COUNT - 1)
	if stage < ACTIVITY_STAGE_COUNT - 1:
		active["stage"] = stage + 1
		state["active_activity"] = active
		if not GameSave.save_game_state(state):
			body.set("status_message", "ОШИБКА СОХРАНЕНИЯ ЭТАПА")
			body.set("message_time", 5.0)
			return
		body.set("status_message", "ЭТАП 1/2 ВЫПОЛНЕН — НАПРАВЛЯЙСЯ К ФИНАЛЬНОЙ ТОЧКЕ")
		body.set("message_time", 5.0)
		refresh_all()
		if has_node("/root/AudioSystem"):
			AudioSystem.play_ui()
		return
	state["money"] = int(state.get("money", 0)) + reward
	completed.append(activity_id)
	state["completed_activities"] = completed
	state["active_activity"] = {}
	var unlocked_achievements: Array[Dictionary] = AchievementManager.evaluate(state)
	if not GameSave.save_game_state(state):
		if body.has_method("notify_discovery"):
			body.notify_discovery("ОШИБКА СОХРАНЕНИЯ", "Работа не засчитана: не удалось записать прогресс.")
		return
	for achievement in unlocked_achievements:
		body.notify_discovery("ДОСТИЖЕНИЕ: " + str(achievement.get("title", "")), str(achievement.get("description", "")) + " Награда: $" + str(achievement.get("reward", 0)))
	if body.has_method("notify_discovery"):
		body.notify_discovery("РАБОТА ВЫПОЛНЕНА: " + title, "Награда получена: $" + str(reward))
	body.set("status_message", "РАБОТА ВЫПОЛНЕНА  +$" + str(reward))
	body.set("message_time", 6.0)
	refresh_all()
	if has_node("/root/AudioSystem"):
		AudioSystem.play_ui()
