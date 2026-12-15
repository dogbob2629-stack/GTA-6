extends Area3D

@export var discovery_id := "coastal_secret"
@export var title := "Секрет"
@export_multiline var description := "Ты нашёл скрытое место."
@export_range(0, 5000, 25) var reward := 100

var found := false
var visual: MeshInstance3D
const LEGACY_SAVE_PATH := "user://discoveries.cfg"


func _ready() -> void:
	add_to_group("discoveries")
	var state: Dictionary = GameSave.load_game_state()
	var discoveries: Dictionary = state.get("discoveries", {})
	var legacy := ConfigFile.new()
	if legacy.load(LEGACY_SAVE_PATH) == OK and bool(legacy.get_value("discoveries", discovery_id, false)):
		discoveries[discovery_id] = true
		state["discoveries"] = discoveries
		GameSave.save_game_state(state)
	if bool(discoveries.get(discovery_id, false)):
		found = true
		monitoring = false
		return
	monitoring = true
	monitorable = true
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.4
	collision.shape = sphere
	add_child(collision)
	visual = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.65
	mesh.height = 1.3
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.72, 0.2)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.38, 0.08)
	material.emission_energy_multiplier = 1.8
	visual.material_override = material
	visual.position.y = 1.0
	add_child(visual)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if visual and not found:
		visual.rotate_y(delta * 1.1)


func _on_body_entered(body: Node3D) -> void:
	if found or not body.is_in_group("player"):
		return
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return
	var discoveries: Dictionary = state.get("discoveries", {})
	if bool(discoveries.get(discovery_id, false)):
		found = true
		monitoring = false
		if visual:
			visual.visible = false
		return
	discoveries[discovery_id] = true
	state["discoveries"] = discoveries
	state["money"] = int(state.get("money", 0)) + reward
	var history: Array = state.get("discovery_history", [])
	history.append({"id": discovery_id, "title": title, "reward": reward})
	while history.size() > 100:
		history.pop_front()
	state["discovery_history"] = history
	var unlocked_achievements: Array[Dictionary] = AchievementManager.evaluate(state)
	if not GameSave.save_game_state(state):
		return
	found = true
	if body.has_method("notify_discovery"):
		body.notify_discovery(title, description + " Награда: $" + str(reward))
		for achievement in unlocked_achievements:
			body.notify_discovery("ДОСТИЖЕНИЕ: " + str(achievement.get("title", "")), str(achievement.get("description", "")) + " Награда: $" + str(achievement.get("reward", 0)))
		body.set("status_message", "СЕКРЕТ НАЙДЕН: " + title + "  +$" + str(reward))
		body.set("message_time", 6.0)
	if visual:
		visual.visible = false
	monitoring = false
