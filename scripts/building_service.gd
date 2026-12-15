extends Node3D
## Small interactive service points placed inside public buildings.

@export var service_type := "rest"
@export var service_title := "Отдых"
@export var service_price := 75
@export var service_color := Color(0.18, 0.72, 0.82)

func _ready() -> void:
	add_to_group("buildings")
	add_to_group("building_services")
	_build_marker()

func _build_marker() -> void:
	var marker := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.62
	mesh.bottom_radius = 0.62
	mesh.height = 0.12
	marker.mesh = mesh
	marker.position.y = 0.08
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(service_color.r, service_color.g, service_color.b, 0.72)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = service_color * 0.55
	marker.material_override = material
	add_child(marker)
	var label := Label3D.new()
	label.text = service_title.to_upper() + "\nДЕЙСТВИЕ"
	label.font_size = 24
	label.pixel_size = 0.008
	label.position.y = 1.65
	label.modulate = Color(0.92, 0.97, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func interact(actor: Node3D) -> String:
	if not has_node("/root/GameSave"):
		return "Сервис сейчас недоступен."
	if not is_instance_valid(actor):
		return "Подойди к стойке обслуживания."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Сначала начни новое прохождение."
	var price := service_price
	var health_gain := 0.0
	var stamina_gain := 0.0
	var clear_wanted := false
	match service_type:
		"rest":
			health_gain = 100.0
			stamina_gain = 100.0
		"meal":
			health_gain = 10.0
			stamina_gain = 42.0
		"coffee":
			stamina_gain = 38.0
		"police_fine":
			if not has_node("/root/WantedSystem") or WantedSystem.wanted_level <= 0:
				return "У тебя нет активного розыска. Здесь спокойно."
			price = WantedSystem.wanted_level * 250
			clear_wanted = true
		"boat_repair", "boat_refuel":
			var boat := _find_nearby_boat(actor)
			if boat == null:
				return "Подгони катер к причалу обслуживания."
			var durability_before := float(boat.get("durability"))
			var fuel_before := float(boat.get("fuel"))
			if service_type == "boat_repair":
				if durability_before >= 99.5:
					return "Корпус катера уже в отличном состоянии."
				price = int(ceil((100.0 - durability_before) * 3.0))
				boat.call("repair")
			else:
				var missing_fuel := 100.0 - fuel_before
				if missing_fuel < 0.5:
					return "Бак катера уже полный."
				price = int(ceil(missing_fuel * 1.1))
				boat.set("fuel", 100.0)
			if int(state.get("money", 0)) < price:
				boat.call("set_durability", durability_before) if service_type == "boat_repair" else boat.set("fuel", fuel_before)
				return "Недостаточно денег. Нужно: $%d." % price
			state["money"] = int(state.get("money", 0)) - price
			state["watercraft_state"] = boat.call("get_save_data")
			if not GameSave.save_game_state(state):
				if service_type == "boat_repair":
					boat.call("set_durability", durability_before)
				else:
					boat.set("fuel", fuel_before)
				return "Не удалось сохранить обслуживание катера. Деньги не списаны."
			actor.set("status_message", "%s  •  -$%d" % [service_title.to_upper(), price])
			actor.set("message_time", 4.0)
			if has_node("/root/AudioSystem"):
				AudioSystem.play_ui()
			return "%s выполнено. Списано $%d." % [service_title, price]
		_:
			return "Этот сервис пока недоступен."
	if int(state.get("money", 0)) < price:
		return "Недостаточно денег. Нужно: $%d." % price
	var current_health := float(actor.get("health")) if actor.get("health") != null else 100.0
	var current_stamina := float(actor.get("stamina")) if actor.get("stamina") != null else 100.0
	var max_health := float(actor.get("max_health")) if actor.get("max_health") != null else 100.0
	var max_stamina := float(actor.get("max_stamina")) if actor.get("max_stamina") != null else 100.0
	var new_health := minf(max_health, current_health + health_gain)
	var new_stamina := minf(max_stamina, current_stamina + stamina_gain)
	if not clear_wanted and is_equal_approx(new_health, current_health) and is_equal_approx(new_stamina, current_stamina):
		return "Сейчас тебе не требуется обслуживание."
	state["money"] = int(state.get("money", 0)) - price
	state["player_health"] = new_health
	state["player_stamina"] = new_stamina
	if clear_wanted:
		state["wanted_state"] = {
			"wanted_level": 0,
			"heat": 0.0,
			"cooldown_time": 0.0,
			"last_reason": ""
		}
	if not GameSave.save_game_state(state):
		return "Не удалось сохранить обслуживание. Деньги не списаны."
	actor.set("health", new_health)
	actor.set("stamina", new_stamina)
	if clear_wanted:
		WantedSystem.clear_wanted()
	if actor.has_method("notify_discovery"):
		actor.notify_discovery(service_title, "Обслуживание оплачено: $%d." % price)
	actor.set("status_message", "%s  •  -$%d" % [service_title.to_upper(), price])
	actor.set("message_time", 4.0)
	if has_node("/root/AudioSystem"):
		AudioSystem.play_ui()
	return "%s выполнено. Списано $%d." % [service_title, price]

func _find_nearby_boat(actor: Node3D) -> Node3D:
	var nearest: Node3D
	var nearest_distance := 18.0
	for candidate in get_tree().get_nodes_in_group("watercraft"):
		if not is_instance_valid(candidate) or not candidate.has_method("get_save_data"):
			continue
		var distance := actor.global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = candidate
	return nearest
