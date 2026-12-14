extends Area3D
## Persistent mission checkpoint. Only the currently active mission is visible.

@export var mission_id := "intro_city"
@export var next_mission_id := ""
@export var title := "Первая прогулка"
@export_multiline var description := "Доберись до отмеченного места."
@export var reward := 250

var completed := false
var marker: MeshInstance3D

func _ready() -> void:
	add_to_group("mission_points")
	monitoring = true
	body_entered.connect(_on_body_entered)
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
	set_deferred("monitoring", is_active)

func _on_body_entered(body: Node3D) -> void:
	if completed or not body.is_in_group("player"):
		return
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return
	var missions: Dictionary = state.get("mission_states", {})
	if str(missions.get(mission_id, "")) != "active":
		return
	missions[mission_id] = "completed"
	state["mission_states"] = missions
	state["money"] = int(state.get("money", 0)) + reward
	state["active_mission"] = next_mission_id
	if not next_mission_id.is_empty() and str(missions.get(next_mission_id, "")) != "completed":
		missions[next_mission_id] = "active"
		state["mission_states"] = missions
	if not GameSave.save_game_state(state):
		if body.has_method("notify_discovery"):
			body.notify_discovery("Ошибка сохранения", "Задание не засчитано: не удалось записать прогресс.")
		return
	completed = true
	if is_instance_valid(body) and body.has_method("notify_discovery"):
		body.notify_discovery("ЗАДАНИЕ ВЫПОЛНЕНО: " + title, description + " Награда: $" + str(reward))
		body.set("status_message", "ЗАДАНИЕ ВЫПОЛНЕНО: " + title + "  +$" + str(reward))
		body.set("message_time", 7.0)
	refresh_state()
	for point in get_tree().get_nodes_in_group("mission_points"):
		if point != self and is_instance_valid(point) and point.has_method("refresh_state"):
			point.refresh_state()
