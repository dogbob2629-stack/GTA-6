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
	if get_tree().get_nodes_in_group("buildings").size() < 8:
		_fail("Enterable buildings and exit points were not created.")
		return
	print("WORLD SMOKE TEST: passed ocean, weather, beaches, pedestrians, vehicle lights and interiors.")
	get_tree().quit(0)
