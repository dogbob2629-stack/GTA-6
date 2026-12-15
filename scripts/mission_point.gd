extends Area3D
## Story objective that is completed only after an explicit player interaction.

@export var mission_id := "intro_city"
@export var next_mission_id := ""
@export var title := "Первая прогулка"
@export_multiline var description := "Доберись до отмеченного места."
@export var reward := 250
@export var action_label := "ОСМОТРЕТЬ"

var completed := false
var mission_steps: Array[Dictionary] = []
var mission_step_positions: Array[Vector3] = []
var player_in_range := false
var marker: MeshInstance3D
var prompt_label: Label3D


func _ready() -> void:
	add_to_group("mission_points")
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_marker()
	refresh_state()


func _build_marker() -> void:
	marker = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.15
	mesh.bottom_radius = 1.15
	mesh.height = 0.16
	marker.mesh = mesh
	marker.position.y = 0.18
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.10, 0.78, 0.92, 0.78)
	material.emission_enabled = true
	material.emission = Color(0.04, 0.42, 0.62)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.material_override = material
	add_child(marker)

	var beacon := MeshInstance3D.new()
	var beacon_mesh := CylinderMesh.new()
	beacon_mesh.top_radius = 0.10
	beacon_mesh.bottom_radius = 0.34
	beacon_mesh.height = 2.8
	beacon.mesh = beacon_mesh
	beacon.position.y = 1.55
	var beacon_material := StandardMaterial3D.new()
	beacon_material.albedo_color = Color(0.08, 0.72, 0.94, 0.20)
	beacon_material.emission_enabled = true
	beacon_material.emission = Color(0.02, 0.30, 0.48)
	beacon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.material_override = beacon_material
	marker.add_child(beacon)

	prompt_label = Label3D.new()
	prompt_label.text = title.to_upper() + "\n" + action_label
	prompt_label.position = Vector3(0, 3.25, 0)
	prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt_label.font_size = 30
	prompt_label.pixel_size = 0.008
	prompt_label.outline_size = 7
	prompt_label.modulate = Color(0.84, 0.97, 1.0)
	prompt_label.no_depth_test = true
	add_child(prompt_label)

	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 4.0
	collision.shape = shape
	add_child(collision)


func refresh_state() -> void:
	var state: Dictionary = GameSave.load_game_state()
	var missions: Dictionary = state.get("mission_states", {})
	var status := str(missions.get(mission_id, "locked"))
	completed = status == "completed"
	var is_active := status == "active"
	visible = is_active
	if is_active and not mission_steps.is_empty() and mission_step_positions.size() == mission_steps.size():
		var step_progress: Dictionary = state.get("mission_objective_steps", {})
		var active_step := clampi(int(step_progress.get(mission_id, 0)), 0, mission_step_positions.size() - 1)
		position = mission_step_positions[active_step]
	if is_instance_valid(marker):
		marker.visible = is_active
	if is_instance_valid(prompt_label):
		prompt_label.visible = is_active
		if is_active and not mission_steps.is_empty():
			var state_for_label: Dictionary = GameSave.load_game_state()
			var progress: Dictionary = state_for_label.get("mission_objective_steps", {})
			var current_step := clampi(int(progress.get(mission_id, 0)), 0, mission_steps.size() - 1)
			var step_title := str(mission_steps[current_step].get("title", "Этап %d" % (current_step + 1)))
			prompt_label.text = title.to_upper() + "\n" + step_title.to_upper() + "\n" + action_label
		else:
			prompt_label.text = title.to_upper() + "\n" + action_label
	set_deferred("monitoring", is_active)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or completed or not visible:
		return
	player_in_range = true
	if body.has_method("set"):
		body.set("status_message", "ЦЕЛЬ РЯДОМ: " + title + " • НАЖМИ «ДЕЙСТВИЕ»")
		body.set("message_time", 5.0)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_in_range = false


func interact(actor: Node3D) -> String:
	if completed:
		return "Это задание уже выполнено."
	if not is_instance_valid(actor) or actor.global_position.distance_to(global_position) > 6.0:
		return "Подойди ближе к цели задания."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Сначала начни прохождение."
	var missions: Dictionary = state.get("mission_states", {})
	if str(missions.get(mission_id, "")) != "active":
		return "Это задание сейчас не активно."
	var objective_progress: Dictionary = state.get("mission_objective_steps", {})
	var step_index := clampi(int(objective_progress.get(mission_id, 0)), 0, mission_steps.size())
	if step_index < mission_steps.size():
		var step: Dictionary = mission_steps[step_index]
		step_index += 1
		objective_progress[mission_id] = step_index
		state["mission_objective_steps"] = objective_progress
		if not GameSave.save_game_state(state):
			return "Не удалось сохранить этап задания. Попробуй ещё раз."
		var step_title := str(step.get("title", "Этап %d" % step_index))
		var step_message := str(step.get("description", "Продолжай расследование."))
		if step_index < mission_steps.size():
			if actor.has_method("notify_discovery"):
				actor.notify_discovery("ЭТАП ВЫПОЛНЕН: " + step_title, step_message)
			actor.set("status_message", "ЭТАП ВЫПОЛНЕН: " + step_title)
			actor.set("message_time", 5.0)
			refresh_state()
			return "Этап выполнен: " + step_title
	missions[mission_id] = "completed"
	if not next_mission_id.is_empty() and str(missions.get(next_mission_id, "")) != "completed":
		missions[next_mission_id] = "active"
	state["mission_states"] = missions
	var objective_progress_after: Dictionary = state.get("mission_objective_steps", {})
	objective_progress_after.erase(mission_id)
	state["mission_objective_steps"] = objective_progress_after
	state["money"] = int(state.get("money", 0)) + reward
	state["active_mission"] = next_mission_id
	var history: Array = state.get("mission_history", [])
	history.append({
		"id": mission_id,
		"title": title,
		"action": action_label,
		"reward": reward
	})
	while history.size() > 100:
		history.pop_front()
	state["mission_history"] = history
	var unlocked_achievements: Array[Dictionary] = AchievementManager.evaluate(state)
	if not GameSave.save_game_state(state):
		if actor.has_method("notify_discovery"):
			actor.notify_discovery("Ошибка сохранения", "Задание не засчитано: не удалось записать прогресс.")
		return "Не удалось сохранить задание. Попробуй ещё раз."
	for achievement in unlocked_achievements:
		actor.notify_discovery("ДОСТИЖЕНИЕ: " + str(achievement.get("title", "")), str(achievement.get("description", "")) + " Награда: $" + str(achievement.get("reward", 0)))
	completed = true
	player_in_range = false
	if actor.has_method("notify_discovery"):
		actor.notify_discovery("ЗАДАНИЕ ВЫПОЛНЕНО: " + title, description + " Награда: $" + str(reward))
	actor.set("status_message", "ЗАДАНИЕ ВЫПОЛНЕНО: " + title + "  +$" + str(reward))
	actor.set("message_time", 7.0)
	refresh_state()
	for point in get_tree().get_nodes_in_group("mission_points"):
		if point != self and is_instance_valid(point) and point.has_method("refresh_state"):
			point.refresh_state()
	return "Задание выполнено: %s • +$%d" % [title, reward]
