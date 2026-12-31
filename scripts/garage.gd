extends Node3D
## Player-owned vehicle showroom and service garage.

const CAR_SCRIPT = preload("res://scripts/vehicle.gd")

@export var garage_name := "VICE AUTO GARAGE"
var paint_catalog: Array[Dictionary] = [
	{"id": "factory_red", "name": "Красный закат", "price": 0, "color": Color(0.72, 0.12, 0.09)},
	{"id": "ocean_blue", "name": "Океанский синий", "price": 380, "color": Color(0.035, 0.22, 0.62)},
	{"id": "midnight_black", "name": "Полночный чёрный", "price": 520, "color": Color(0.025, 0.035, 0.055)},
	{"id": "pearl_white", "name": "Жемчужный белый", "price": 650, "color": Color(0.86, 0.88, 0.86)},
	{"id": "sunset_gold", "name": "Золотой закат", "price": 780, "color": Color(0.92, 0.48, 0.12)},
	{"id": "coast_teal", "name": "Бирюза побережья", "price": 900, "color": Color(0.02, 0.56, 0.52)}
]

var catalog: Array[Dictionary] = [
	{"id": "coastal_coupe", "name": "Coastal Coupe", "price": 0, "speed": 25.0, "color": Color(0.72, 0.12, 0.09), "paint_id": "factory_red"},
	{"id": "sunset_gt", "name": "Sunset GT", "price": 1850, "speed": 30.0, "color": Color(0.92, 0.48, 0.12), "paint_id": "sunset_gold"},
	{"id": "ocean_runner", "name": "Ocean Runner", "price": 2650, "speed": 27.0, "color": Color(0.08, 0.38, 0.66), "paint_id": "ocean_blue"},
	{"id": "night_sedan", "name": "Night Sedan", "price": 3400, "speed": 24.0, "color": Color(0.12, 0.14, 0.19), "paint_id": "midnight_black"}
]

func _ready() -> void:
	add_to_group("garages")
	_build_visuals()

func interact(actor: Node3D) -> String:
	var hud := actor.get_parent().get_node_or_null("MobileHUD")
	if hud and hud.has_method("open_garage"):
		hud.open_garage(self)
		return "Открыт гараж: " + garage_name
	return "Гараж временно недоступен."

func get_catalog() -> Array[Dictionary]:
	return catalog


func get_owned_vehicle_collection() -> Array[Dictionary]:
	var collection: Array[Dictionary] = []
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return collection
	var owned: Array = state.get("owned_vehicles", [])
	var saved_states: Array = state.get("owned_vehicle_states", [])
	var saved_by_id: Dictionary = {}
	for saved in saved_states:
		if saved is Dictionary:
			saved_by_id[str(saved.get("id", ""))] = saved
	for raw_id in owned:
		var vehicle_id := str(raw_id)
		var item := _find_catalog_item(vehicle_id)
		if item.is_empty():
			continue
		var spawned_vehicle := _find_spawned_vehicle(vehicle_id)
		var summary: Dictionary = {
			"id": vehicle_id,
			"name": str(item.get("name", vehicle_id)),
			"spawned": spawned_vehicle != null,
			"durability": 100.0,
			"fuel": 100.0,
			"paint_id": str(item.get("paint_id", "factory_red")),
			"damage_zones": {"front": 100.0, "rear": 100.0, "left": 100.0, "right": 100.0},
			"nitro_charge": 100.0,
			"upgrades": {"engine": 0, "handling": 0, "brakes": 0, "tires": 0}
		}
		var saved: Variant = saved_by_id.get(vehicle_id, {})
		if saved is Dictionary:
			summary["durability"] = clampf(float(saved.get("durability", 100.0)), 0.0, 100.0)
			summary["fuel"] = clampf(float(saved.get("fuel", 100.0)), 0.0, 100.0)
			summary["paint_id"] = str(saved.get("paint_id", summary["paint_id"]))
			var saved_damage_zones: Variant = saved.get("damage_zones", {})
			if saved_damage_zones is Dictionary:
				for zone in ["front", "rear", "left", "right"]:
					summary["damage_zones"][zone] = clampf(float(saved_damage_zones.get(zone, 100.0)), 0.0, 100.0)
			summary["nitro_charge"] = clampf(float(saved.get("nitro_charge", 100.0)), 0.0, 100.0)
			var upgrades: Variant = saved.get("upgrades", {})
			if upgrades is Dictionary:
				for upgrade_type in ["engine", "handling", "brakes", "tires"]:
					summary["upgrades"][upgrade_type] = clampi(int(upgrades.get(upgrade_type, 0)), 0, 3)
		if is_instance_valid(spawned_vehicle):
			summary["durability"] = clampf(float(spawned_vehicle.get("durability")), 0.0, 100.0)
			summary["fuel"] = clampf(float(spawned_vehicle.get("fuel")), 0.0, 100.0)
			if spawned_vehicle.has_method("get_damage_zone_data"):
				var live_damage_zones: Dictionary = spawned_vehicle.call("get_damage_zone_data")
				for zone in ["front", "rear", "left", "right"]:
					summary["damage_zones"][zone] = clampf(float(live_damage_zones.get(zone, 100.0)), 0.0, 100.0)
			if spawned_vehicle.has_method("get_nitro_charge"):
				summary["nitro_charge"] = clampf(float(spawned_vehicle.call("get_nitro_charge")), 0.0, 100.0)
			if spawned_vehicle.has_method("get_paint_id"):
				summary["paint_id"] = str(spawned_vehicle.call("get_paint_id"))
			if spawned_vehicle.has_method("get_upgrade_data"):
				var live_upgrades: Dictionary = spawned_vehicle.call("get_upgrade_data")
				for upgrade_type in ["engine", "handling", "brakes", "tires"]:
					summary["upgrades"][upgrade_type] = clampi(int(live_upgrades.get(upgrade_type, 0)), 0, 3)
		collection.append(summary)
	return collection

func buy_vehicle(index: int) -> String:
	if index < 0 or index >= catalog.size():
		return "Эта модель недоступна."
	var item: Dictionary = catalog[index]
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Сначала начни новое прохождение."
	var owned: Array = state.get("owned_vehicles", [])
	var id := str(item.id)
	if id in owned:
		return "Этот автомобиль уже принадлежит тебе."
	var price := int(item.price)
	if int(state.get("money", 0)) < price:
		return "Не хватает денег. Нужно: $%d." % price
	state["money"] = int(state.get("money", 0)) - price
	owned.append(id)
	state["owned_vehicles"] = owned
	var unlocked_achievements: Array[Dictionary] = AchievementManager.evaluate(state)
	if not GameSave.save_game_state(state):
		return "Не удалось сохранить покупку."
	_spawn_owned_vehicle(item)
	for achievement in unlocked_achievements:
		if has_node("/root/AudioSystem"):
			AudioSystem.play_ui()
	return "Куплен %s. Автомобиль доставлен к гаражу." % str(item.name)

func spawn_owned_vehicles() -> void:
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return
	var owned: Array = state.get("owned_vehicles", [])
	var saved_states: Array = state.get("owned_vehicle_states", [])
	for index in range(owned.size()):
		var id := str(owned[index])
		var item := _find_catalog_item(id)
		if item.is_empty() or _find_spawned_vehicle(id) != null:
			continue
		_spawn_owned_vehicle(item, index)
		var spawned := _find_spawned_vehicle(id)
		if spawned == null:
			continue
		for saved in saved_states:
			if str(saved.get("id", "")) != id:
				continue
			var saved_position: Variant = saved.get("position", spawned.global_position)
			var saved_rotation: Variant = saved.get("rotation", spawned.global_rotation)
			if saved_position is Vector3:
				spawned.global_position = saved_position
			if saved_rotation is Vector3:
				spawned.global_rotation = saved_rotation
			if spawned.has_method("set_durability"):
				spawned.set_durability(float(saved.get("durability", 100.0)))
			else:
				spawned.set("durability", clampf(float(saved.get("durability", 100.0)), 0.0, 100.0))
			var saved_damage_zones: Variant = saved.get("damage_zones", {})
			if saved_damage_zones is Dictionary and spawned.has_method("set_damage_zone_data"):
				spawned.call("set_damage_zone_data", saved_damage_zones)
			spawned.set("fuel", clampf(float(saved.get("fuel", 100.0)), 0.0, 100.0))
			var saved_upgrades: Variant = saved.get("upgrades", {})
			if saved_upgrades is Dictionary and spawned.has_method("apply_upgrades"):
				spawned.call("apply_upgrades", saved_upgrades)
			if spawned.has_method("set_nitro_charge"):
				spawned.call("set_nitro_charge", float(saved.get("nitro_charge", 100.0)))
			var saved_paint := str(saved.get("paint_id", "factory_red"))
			var paint_item := _find_paint_item(saved_paint)
			if not paint_item.is_empty() and spawned.has_method("apply_paint"):
				spawned.call("apply_paint", saved_paint, paint_item.color)
			break

func repair_nearby(actor: Node3D) -> String:
	var target: Node3D
	if actor.get("current_vehicle") is Node3D:
		target = actor.get("current_vehicle")
	else:
		var nearest := 12.0
		for vehicle in get_tree().get_nodes_in_group("vehicles"):
			if not is_instance_valid(vehicle) or str(vehicle.get("owner_vehicle_id")) == "":
				continue
			var distance := actor.global_position.distance_to(vehicle.global_position)
			if distance < nearest:
				nearest = distance
				target = vehicle
	if target == null:
		return "Подгони свой автомобиль к сервисной зоне."
	if not _is_owned_vehicle(target):
		return "Сервис доступен только для личных автомобилей."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Не удалось загрузить сохранение."
	var condition := float(target.get("durability"))
	if condition >= 99.5:
		return "Автомобиль уже в отличном состоянии."
	var cost := int(ceil((100.0 - condition) * 4.0))
	if int(state.get("money", 0)) < cost:
		return "Ремонт стоит $%d. Не хватает денег." % cost
	var previous_condition := condition
	if target.has_method("repair"):
		target.repair()
	state["money"] = int(state.get("money", 0)) - cost
	_store_vehicle_state(state, target)
	if not GameSave.save_game_state(state):
		if target.has_method("set_durability"):
			target.set_durability(previous_condition)
		return "Не удалось сохранить ремонт."
	return "Автомобиль отремонтирован за $%d." % cost

func refuel_nearby(actor: Node3D) -> String:
	var target: Node3D
	if actor.get("current_vehicle") is Node3D:
		target = actor.get("current_vehicle")
	else:
		var nearest := 12.0
		for vehicle in get_tree().get_nodes_in_group("vehicles"):
			if not is_instance_valid(vehicle) or str(vehicle.get("owner_vehicle_id")) == "":
				continue
			var distance := actor.global_position.distance_to(vehicle.global_position)
			if distance < nearest:
				nearest = distance
				target = vehicle
	if target == null:
		return "Подгони свой автомобиль к сервисной зоне."
	if not _is_owned_vehicle(target):
		return "Заправлять через этот сервис можно только личный автомобиль."
	var fuel_level := clampf(float(target.get("fuel")), 0.0, 100.0)
	var missing := 100.0 - fuel_level
	if missing < 0.5:
		return "Бак уже полный."
	var cost := int(ceil(missing * 1.2))
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Не удалось загрузить сохранение."
	if int(state.get("money", 0)) < cost:
		return "Заправка стоит $%d. Не хватает денег." % cost
	target.set("fuel", 100.0)
	state["money"] = int(state.get("money", 0)) - cost
	_store_vehicle_state(state, target)
	if not GameSave.save_game_state(state):
		target.set("fuel", fuel_level)
		return "Не удалось сохранить заправку."
	return "Полный бак за $%d." % cost

func get_nearby_owned_vehicle(actor: Node3D) -> Node3D:
	if actor == null:
		return null
	var current: Variant = actor.get("current_vehicle")
	if current is Node3D and _is_owned_vehicle(current):
		return current
	var nearest_distance := 12.0
	var nearest: Node3D
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(vehicle) or not _is_owned_vehicle(vehicle):
			continue
		var distance := actor.global_position.distance_to(vehicle.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = vehicle
	return nearest


func get_paint_catalog() -> Array[Dictionary]:
	return paint_catalog


func paint_nearby(actor: Node3D, paint_index: int) -> String:
	if paint_index < 0 or paint_index >= paint_catalog.size():
		return "Этот цвет недоступен."
	var target := get_nearby_owned_vehicle(actor)
	if target == null:
		return "Подгони личный автомобиль к гаражу или сядь в него."
	if not target.has_method("apply_paint"):
		return "Эта модель не поддерживает покраску."
	var paint: Dictionary = paint_catalog[paint_index]
	var previous_paint := str(target.call("get_paint_id")) if target.has_method("get_paint_id") else "factory_red"
	var previous_color: Color = target.get("vehicle_color")
	if previous_paint == str(paint.id):
		return "Этот цвет уже установлен."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Не удалось загрузить сохранение."
	var price := int(paint.price)
	if int(state.get("money", 0)) < price:
		return "Покраска стоит $%d. Не хватает денег." % price
	target.call("apply_paint", str(paint.id), paint.color)
	state["money"] = int(state.get("money", 0)) - price
	_store_vehicle_state(state, target)
	if not GameSave.save_game_state(state):
		target.call("apply_paint", previous_paint, previous_color)
		return "Не удалось сохранить покраску. Изменения отменены."
	return "Новый цвет «%s» нанесён за $%d." % [str(paint.name), price]


func _find_paint_item(id: String) -> Dictionary:
	for item in paint_catalog:
		if str(item.id) == id:
			return item
	return {}


func get_upgrade_levels(actor: Node3D) -> Dictionary:
	var target := get_nearby_owned_vehicle(actor)
	if target == null or not target.has_method("get_upgrade_data"):
		return {}
	return target.call("get_upgrade_data")


func upgrade_nearby(actor: Node3D, upgrade_type: String) -> String:
	var costs: Dictionary = {
		"engine": [750, 1300, 2100],
		"handling": [600, 1100, 1800],
		"brakes": [500, 950, 1600],
		"tires": [450, 850, 1450]
	}
	if not costs.has(upgrade_type):
		return "Такое улучшение недоступно."
	var target := get_nearby_owned_vehicle(actor)
	if target == null:
		return "Подгони личный автомобиль к гаражу или сядь в него."
	if not target.has_method("get_upgrade_data") or not target.has_method("apply_upgrades"):
		return "Эта модель не поддерживает тюнинг."
	var levels: Dictionary = target.call("get_upgrade_data")
	var current_level := clampi(int(levels.get(upgrade_type, 0)), 0, 3)
	if current_level >= 3:
		return "Это улучшение уже максимального уровня."
	var price := int(costs[upgrade_type][current_level])
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Не удалось загрузить сохранение."
	if int(state.get("money", 0)) < price:
		return "Улучшение стоит $%d. Не хватает денег." % price
	var updated_levels := levels.duplicate(true)
	updated_levels[upgrade_type] = current_level + 1
	target.call("apply_upgrades", updated_levels)
	state["money"] = int(state.get("money", 0)) - price
	_store_vehicle_state(state, target)
	var unlocked_achievements: Array[Dictionary] = AchievementManager.evaluate(state)
	if not GameSave.save_game_state(state):
		target.call("apply_upgrades", levels)
		return "Не удалось сохранить тюнинг. Изменения отменены."
	for achievement in unlocked_achievements:
		if is_instance_valid(actor) and actor.has_method("notify_discovery"):
			actor.notify_discovery("ДОСТИЖЕНИЕ: " + str(achievement.get("title", "")), str(achievement.get("description", "")) + " Награда: $" + str(achievement.get("reward", 0)))
	var upgrade_names := {"engine": "двигатель", "handling": "управляемость", "brakes": "тормоза", "tires": "шины"}
	return "Улучшение «%s» установлено: уровень %d/3. Списано $%d." % [str(upgrade_names[upgrade_type]), current_level + 1, price]


func _is_owned_vehicle(vehicle: Node3D) -> bool:
	if not is_instance_valid(vehicle):
		return false
	var vehicle_id := str(vehicle.get("owner_vehicle_id"))
	if vehicle_id.is_empty():
		return false
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return false
	var owned: Array = state.get("owned_vehicles", [])
	return vehicle_id in owned

func _store_vehicle_state(state: Dictionary, vehicle: Node3D) -> void:
	var saved_states: Array = state.get("owned_vehicle_states", [])
	var vehicle_id := str(vehicle.get("owner_vehicle_id"))
	var record := {
		"id": vehicle_id,
		"position": vehicle.global_position,
		"rotation": vehicle.global_rotation,
		"durability": float(vehicle.get("durability")),
		"damage_zones": vehicle.call("get_damage_zone_data") if vehicle.has_method("get_damage_zone_data") else {},
		"fuel": float(vehicle.get("fuel")),
		"upgrades": vehicle.call("get_upgrade_data") if vehicle.has_method("get_upgrade_data") else {},
		"paint_id": str(vehicle.call("get_paint_id")) if vehicle.has_method("get_paint_id") else "factory_red",
		"nitro_charge": float(vehicle.call("get_nitro_charge")) if vehicle.has_method("get_nitro_charge") else 100.0
	}
	var replaced := false
	for index in range(saved_states.size()):
		if str(saved_states[index].get("id", "")) == vehicle_id:
			saved_states[index] = record
			replaced = true
			break
	if not replaced:
		saved_states.append(record)
	state["owned_vehicle_states"] = saved_states

func _find_catalog_item(id: String) -> Dictionary:
	for item in catalog:
		if str(item.id) == id:
			return item
	return {}

func _find_spawned_vehicle(id: String) -> Node3D:
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(vehicle) and str(vehicle.get("owner_vehicle_id")) == id:
			return vehicle
	return null

func _spawn_owned_vehicle(item: Dictionary, ordinal: int = -1) -> void:
	var car := CharacterBody3D.new()
	car.name = str(item.name).replace(" ", "") + "_Owned"
	car.set_script(CAR_SCRIPT)
	car.set("vehicle_name", str(item.name))
	car.set("vehicle_color", item.color)
	car.set("max_speed", float(item.speed))
	car.set("owner_vehicle_id", str(item.id))
	if car.has_method("apply_paint"):
		car.call("apply_paint", str(item.get("paint_id", "factory_red")), item.color)
	var offset := Vector3(9.0 + float(maxi(ordinal, 0)) * 3.2, 0.1, 4.0)
	car.position = global_position + global_basis * offset
	get_parent().add_child(car)

func _build_visuals() -> void:
	var floor := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(17.0, 0.25, 13.0)
	floor.mesh = slab
	floor.position.y = 0.12
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.23, 0.25, 0.27)
	concrete.roughness = 0.9
	floor.material_override = concrete
	add_child(floor)
	var canopy := MeshInstance3D.new()
	var roof := BoxMesh.new()
	roof.size = Vector3(17.0, 0.45, 5.2)
	canopy.mesh = roof
	canopy.position = Vector3(0, 4.2, -3.4)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.08, 0.25, 0.31)
	paint.metallic = 0.25
	canopy.material_override = paint
	add_child(canopy)
	var sign := Label3D.new()
	sign.text = "VICE AUTO\nGARAGE & CUSTOM"
	sign.font_size = 42
	sign.pixel_size = 0.006
	sign.position = Vector3(0, 4.9, -3.0)
	sign.modulate = Color(0.95, 0.82, 0.55)
	add_child(sign)
	for x in [-7.5, 7.5]:
		var post := MeshInstance3D.new()
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.35, 4.1, 0.35)
		post.mesh = pillar
		post.position = Vector3(x, 2.05, -3.4)
		post.material_override = paint
		add_child(post)
