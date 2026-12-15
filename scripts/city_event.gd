extends Node3D
## Repeatable, cooldown-based city events with a saved active objective and reward.

@export var event_id := "tourist_help"
@export var event_title := "Помощь жителю"
@export_multiline var event_description := "Помоги жителю добраться до нужного места."
@export var reward := 240
@export var destination := Vector3.ZERO
@export var cooldown_seconds := 300

var event_color := Color(0.18, 0.72, 0.88)
var _checkpoint: Area3D
var _marker: MeshInstance3D
var _ready_to_use := false

const EVENT_STAGE_COUNT := 2

func configure(new_id: String, new_title: String, new_description: String, new_reward: int, start_position: Vector3, target_position: Vector3, color: Color, cooldown: int = 300) -> void:
	event_id = new_id
	event_title = new_title
	event_description = new_description
	reward = new_reward
	position = start_position
	destination = target_position
	event_color = color
	cooldown_seconds = cooldown

func _ready() -> void:
	add_to_group("city_events")
	_build_start_marker()
	_build_checkpoint()
	_ready_to_use = true
	refresh_state()

func interact(actor: Node3D) -> String:
	if not has_node("/root/GameSave"):
		return "Сохранения сейчас недоступны."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Сначала начни новое прохождение."
	var active_activity: Dictionary = state.get("active_activity", {})
	if not active_activity.is_empty():
		return "Сначала заверши текущую работу."
	var active: Dictionary = state.get("active_city_event", {})
	if not active.is_empty():
		if str(active.get("id", "")) == event_id:
			return "Событие уже принято. Следуй к голубому маркеру."
		return "Сначала заверши текущее городское событие."
	var cooldowns: Dictionary = state.get("city_event_cooldowns", {})
	var available_at := int(cooldowns.get(event_id, 0))
	var now := int(Time.get_unix_time_from_system())
	if available_at > now:
		var remaining := available_at - now
		return "Это событие скоро вернётся. Осталось: %d мин." % int(ceil(float(remaining) / 60.0))
	state["active_city_event"] = {
		"id": event_id,
		"title": event_title,
		"description": event_description,
		"reward": reward,
		"destination": destination,
		"checkpoint": (position + destination) * 0.5,
		"stage": 0
	}
	if not GameSave.save_game_state(state):
		return "Не удалось сохранить событие. Попробуй ещё раз."
	refresh_all()
	if actor:
		actor.set("status_message", "ГОРОДСКОЕ СОБЫТИЕ: " + event_title)
		actor.set("message_time", 5.0)
	return event_description + " Награда: $" + str(reward) + "."

func refresh_state() -> void:
	if not _ready_to_use or not is_instance_valid(_checkpoint):
		return
	var state: Dictionary = GameSave.load_game_state()
	var active: Dictionary = state.get("active_city_event", {})
	var is_active := str(active.get("id", "")) == event_id
	if is_active:
		_checkpoint.position = _checkpoint_position_for_stage(clampi(int(active.get("stage", 0)), 0, EVENT_STAGE_COUNT - 1))
	_checkpoint.monitoring = is_active
	if is_instance_valid(_marker):
		_marker.visible = is_active

func refresh_all() -> void:
	for item in get_tree().get_nodes_in_group("city_events"):
		if is_instance_valid(item) and item.has_method("refresh_state"):
			item.refresh_state()

func _checkpoint_position_for_stage(stage: int) -> Vector3:
	if stage <= 0:
		return (position + destination) * 0.5 - position
	return destination - position

func _on_checkpoint_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or not has_node("/root/GameSave"):
		return
	var state: Dictionary = GameSave.load_game_state()
	var active: Dictionary = state.get("active_city_event", {})
	if str(active.get("id", "")) != event_id:
		return
	var stage := clampi(int(active.get("stage", 0)), 0, EVENT_STAGE_COUNT - 1)
	if stage < EVENT_STAGE_COUNT - 1:
		active["stage"] = stage + 1
		state["active_city_event"] = active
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
	state["active_city_event"] = {}
	var cooldowns: Dictionary = state.get("city_event_cooldowns", {})
	cooldowns[event_id] = int(Time.get_unix_time_from_system()) + cooldown_seconds
	state["city_event_cooldowns"] = cooldowns
	var stats: Dictionary = state.get("city_event_stats", {})
	stats["completed"] = int(stats.get("completed", 0)) + 1
	stats["earned"] = int(stats.get("earned", 0)) + reward
	state["city_event_stats"] = stats
	var unlocked_achievements: Array[Dictionary] = AchievementManager.evaluate(state)
	if not GameSave.save_game_state(state):
		body.set("status_message", "ОШИБКА СОХРАНЕНИЯ СОБЫТИЯ")
		body.set("message_time", 5.0)
		return
	for achievement in unlocked_achievements:
		body.notify_discovery("ДОСТИЖЕНИЕ: " + str(achievement.get("title", "")), str(achievement.get("description", "")) + " Награда: $" + str(achievement.get("reward", 0)))
	body.set("status_message", "ГОРОДСКОЕ СОБЫТИЕ ВЫПОЛНЕНО  +$%d" % reward)
	body.set("message_time", 6.0)
	refresh_all()
	if has_node("/root/AudioSystem"):
		AudioSystem.play_ui()

func _build_start_marker() -> void:
	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.10
	post_mesh.bottom_radius = 0.14
	post_mesh.height = 1.8
	post.mesh = post_mesh
	post.position.y = 0.9
	var post_material := StandardMaterial3D.new()
	post_material.albedo_color = Color(0.13, 0.17, 0.20)
	post.material_override = post_material
	add_child(post)
	var beacon := MeshInstance3D.new()
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.48
	beacon_mesh.height = 0.96
	beacon.mesh = beacon_mesh
	beacon.position.y = 2.0
	var beacon_material := StandardMaterial3D.new()
	beacon_material.albedo_color = event_color
	beacon_material.emission_enabled = true
	beacon_material.emission = event_color * 1.5
	beacon.material_override = beacon_material
	add_child(beacon)
	var label := Label3D.new()
	label.text = "СОБЫТИЕ\n" + event_title.to_upper()
	label.font_size = 27
	label.pixel_size = 0.008
	label.position = Vector3(0, 2.8, 0)
	label.modulate = Color(0.90, 0.97, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func _build_checkpoint() -> void:
	_checkpoint = Area3D.new()
	_checkpoint.name = "CityEventCheckpoint"
	_checkpoint.position = destination - position
	_checkpoint.monitoring = false
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 4.0
	collision.shape = sphere
	_checkpoint.add_child(collision)
	_marker = MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 2.2
	ring.bottom_radius = 2.2
	ring.height = 0.16
	_marker.mesh = ring
	_marker.position.y = 0.18
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(event_color.r, event_color.g, event_color.b, 0.78)
	material.emission_enabled = true
	material.emission = event_color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.material_override = material
	_checkpoint.add_child(_marker)
	_checkpoint.body_entered.connect(_on_checkpoint_entered)
	add_child(_checkpoint)
