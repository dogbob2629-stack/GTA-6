extends Node

func _ready() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("Could not load the open-world scene.")
		return
	var world := packed.instantiate()
	add_child(world)
	call_deferred("_verify_world")

func _fail(message: String) -> void:
	push_error("WORLD SMOKE TEST: " + message)
	get_tree().quit(1)

func _verify_world() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var ocean := get_node_or_null("Main/AnimatedOcean") as MeshInstance3D
	if ocean == null or not ocean.material_override is ShaderMaterial:
		_fail("Animated ocean surface or shader material is missing.")
		return
	if get_tree().get_nodes_in_group("weather_controller").size() != 1:
		_fail("Weather controller is not registered.")
		return
	if get_tree().get_nodes_in_group("beach_amenities").size() < 12:
		_fail("Beach amenity clusters were not built.")
		return
	if get_tree().get_nodes_in_group("pedestrians").size() < 20:
		_fail("Expected pedestrian routes were not populated.")
		return
	var has_player_headlights := false
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(vehicle) and not bool(vehicle.get("traffic_mode")) and vehicle.has_node("FunctionalHeadlight"):
			has_player_headlights = true
			break
	if not has_player_headlights:
		_fail("Player-driven vehicle headlights were not created.")
		return
	var test_car: Node3D
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(vehicle) and not bool(vehicle.get("traffic_mode")):
			test_car = vehicle
			break
	var weather_controller := get_tree().get_nodes_in_group("weather_controller")[0]
	weather_controller.set("_day_clock", 0.9)
	test_car.set("entered", true)
	test_car.call("refresh_headlights")
	var headlight_nodes: Array = test_car.get("_headlight_nodes")
	var visible_headlight_count := 0
	for headlight in headlight_nodes:
		if headlight.visible:
			visible_headlight_count += 1
	if visible_headlight_count < 2:
		_fail("Headlights did not switch on during the night.")
		return
	weather_controller.set("_weather_mode", "rain")
	if float(test_car.call("_get_weather_grip")) >= 1.0:
		_fail("Rain did not reduce vehicle grip.")
		return
	weather_controller.set("_weather_mode", "clear")
	if not is_equal_approx(float(test_car.call("_get_weather_grip")), 1.0):
		_fail("Dry weather did not restore normal vehicle grip.")
		return
	test_car.set("entered", false)
	test_car.call("_process", 0.5)
	for headlight in headlight_nodes:
		if headlight.visible:
			_fail("Headlights remained on after leaving the driver's seat.")
			return
	var player := get_node_or_null("Main/Player") as CharacterBody3D
	if player == null:
		_fail("Player character is missing from the world.")
		return
	player.global_position = Vector3(0, -13, 30)
	player.call("_physics_process", 0.016)
	if player.global_position.y < -12.0:
		_fail("Falling below the world did not recover the player.")
		return
	if get_tree().get_nodes_in_group("buildings").size() < 8:
		_fail("Enterable buildings and exit points were not created.")
		return
	print("WORLD SMOKE TEST: passed ocean, weather, beaches, pedestrians, vehicle lights and interiors.")
	get_tree().quit(0)
