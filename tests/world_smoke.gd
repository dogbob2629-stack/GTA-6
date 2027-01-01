extends Node

class LegacyTrafficSignal:
	extends Node3D

	var red := true

	func is_red_for_direction(_direction: Vector3) -> bool:
		return red

const CITY_EVENT_SCRIPT = preload("res://scripts/city_event.gd")
const SIDE_ACTIVITY_SCRIPT = preload("res://scripts/side_activity.gd")
const MOBILE_HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")
const MENU_SCRIPT = preload("res://scripts/menu.gd")
const PEDESTRIAN_SCRIPT = preload("res://scripts/pedestrian.gd")
const VEHICLE_SCRIPT = preload("res://scripts/vehicle.gd")
const POLICE_SCRIPT = preload("res://scripts/police_unit.gd")
const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const MINIMAP_SCRIPT = preload("res://scripts/minimap.gd")
const DISCOVERY_SCRIPT = preload("res://scripts/discovery.gd")

var world: Node3D


func _as_bool(value: Variant) -> bool:
	return value == true


func _contains_label_text(node: Node, fragment: String) -> bool:
	if node is Label and str((node as Label).text).contains(fragment):
		return true
	for child in node.get_children():
		if _contains_label_text(child, fragment):
			return true
	return false

func _ready() -> void:
	print("CI CHECKPOINT: loading open-world scene")
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("Could not load the open-world scene.")
		return
	world = packed.instantiate() as Node3D
	add_child(world)
	print("CI CHECKPOINT: open-world scene instantiated")
	call_deferred("_verify_world")

func _fail(message: String) -> void:
	push_error("WORLD SMOKE TEST: " + message)
	if is_instance_valid(world):
		world.free()
		world = null
	if has_node("/root/AudioSystem"):
		AudioSystem.stop_transient_players()
	call_deferred("_quit_with_code", 1)

func _quit_with_code(exit_code: int) -> void:
	# Give the audio mixer several frames to retire playback handles after teardown.
	for frame_index in range(8):
		await get_tree().process_frame
	get_tree().quit(exit_code)

func _verify_world() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	print("CI CHECKPOINT: world initialization frames complete")
	var mission_map_probe := Control.new()
	mission_map_probe.set_script(MINIMAP_SCRIPT)
	mission_map_probe.set("player_ref", world.get("player"))
	world.add_child(mission_map_probe)
	var active_map_mission := Node3D.new()
	active_map_mission.add_to_group("mission_points")
	world.add_child(active_map_mission)
	var inactive_map_mission := Node3D.new()
	inactive_map_mission.add_to_group("mission_points")
	inactive_map_mission.visible = false
	world.add_child(inactive_map_mission)
	await get_tree().process_frame
	var active_map_points: Array = mission_map_probe.call("_get_active_mission_points")
	if not active_map_points.has(active_map_mission) or active_map_points.has(inactive_map_mission):
		_fail("Map mission markers must include active objectives and hide inactive objectives.")
		return
	var map_shop_probe := Node3D.new()
	map_shop_probe.add_to_group("shops")
	world.add_child(map_shop_probe)
	map_shop_probe.global_position = Vector3(123.0, 0.0, 124.0)
	var map_garage_probe := Node3D.new()
	map_garage_probe.add_to_group("garages")
	world.add_child(map_garage_probe)
	map_garage_probe.global_position = Vector3(122.0, 0.0, 124.0)
	var map_activity_probe := Node3D.new()
	map_activity_probe.add_to_group("side_activities")
	world.add_child(map_activity_probe)
	map_activity_probe.global_position = Vector3(121.0, 0.0, 124.0)
	var hidden_activity_probe := Node3D.new()
	hidden_activity_probe.add_to_group("side_activities")
	hidden_activity_probe.visible = false
	world.add_child(hidden_activity_probe)
	hidden_activity_probe.global_position = Vector3(120.0, 0.0, 124.0)
	var map_event_probe := Node3D.new()
	map_event_probe.add_to_group("city_events")
	world.add_child(map_event_probe)
	map_event_probe.global_position = Vector3(119.0, 0.0, 124.0)
	var found_secret_probe := Area3D.new()
	found_secret_probe.set_script(DISCOVERY_SCRIPT)
	world.add_child(found_secret_probe)
	found_secret_probe.global_position = Vector3(118.0, 0.0, 124.0)
	found_secret_probe.set("found", true)
	var hidden_secret_probe := Area3D.new()
	hidden_secret_probe.set_script(DISCOVERY_SCRIPT)
	world.add_child(hidden_secret_probe)
	hidden_secret_probe.global_position = Vector3(117.0, 0.0, 124.0)
	var map_boat_probe := Node3D.new()
	map_boat_probe.add_to_group("watercraft")
	world.add_child(map_boat_probe)
	map_boat_probe.global_position = Vector3(116.0, 0.0, 124.0)
	var map_service_probe := Node3D.new()
	map_service_probe.add_to_group("marina_services")
	world.add_child(map_service_probe)
	map_service_probe.global_position = Vector3(115.0, 0.0, 124.0)
	await get_tree().process_frame
	mission_map_probe.call("_refresh_poi_cache")
	var cached_map_pois: Array = mission_map_probe.get("_cached_pois")
	var cached_map_labels: Dictionary = {}
	var cached_hidden_markers := false
	for cached_poi in cached_map_pois:
		cached_map_labels[str(cached_poi.get("label", ""))] = true
		var cached_position: Vector2 = cached_poi.get("position", Vector2.ZERO)
		if cached_position.distance_to(Vector2(120.0, 124.0)) < 0.1 or cached_position.distance_to(Vector2(117.0, 124.0)) < 0.1:
			cached_hidden_markers = true
	for required_label in ["МИССИЯ", "МАГАЗИН", "ГАРАЖ", "РАБОТА", "СОБЫТИЕ", "СЕКРЕТ", "КАТЕР", "СЕРВИС КАТЕРА"]:
		if not cached_map_labels.has(required_label):
			_fail("Map POI cache is missing the expected marker category: " + required_label)
			return
	if cached_hidden_markers:
		_fail("Map POI cache must omit hidden activity boards and undiscovered secrets.")
		return
	map_shop_probe.global_position = Vector3(124.0, 0.0, 125.0)
	var cached_before_refresh := false
	for cached_poi in cached_map_pois:
		var cached_position: Vector2 = cached_poi.get("position", Vector2.ZERO)
		if cached_position.distance_to(Vector2(123.0, 124.0)) < 0.1:
			cached_before_refresh = true
	if not cached_before_refresh:
		_fail("Map POI cache should remain stable between scheduled refreshes.")
		return
	mission_map_probe.call("_refresh_poi_cache")
	var cached_after_refresh := false
	for cached_poi in mission_map_probe.get("_cached_pois"):
		var cached_position: Vector2 = cached_poi.get("position", Vector2.ZERO)
		if cached_position.distance_to(Vector2(124.0, 125.0)) < 0.1:
			cached_after_refresh = true
	if not cached_after_refresh:
		_fail("Map POI cache did not pick up a moved point after refresh.")
		return
	mission_map_probe.free()
	active_map_mission.free()
	inactive_map_mission.free()
	for map_probe_node in [map_shop_probe, map_garage_probe, map_activity_probe, hidden_activity_probe, map_event_probe, found_secret_probe, hidden_secret_probe, map_boat_probe, map_service_probe]:
		map_probe_node.free()
	var needs_probe := PLAYER_SCRIPT.new() as CharacterBody3D
	needs_probe.hunger = 100.0
	needs_probe.thirst = 100.0
	needs_probe.call("_update_needs", 60.0)
	if float(needs_probe.get("hunger")) >= 100.0 or float(needs_probe.get("thirst")) >= 100.0:
		_fail("Player hunger and thirst must decrease during active gameplay.")
		needs_probe.free()
		return
	if not is_equal_approx(float(needs_probe.call("_get_needs_stamina_regeneration_multiplier")), 1.0):
		_fail("Normal nutrition and hydration must preserve full stamina recovery.")
		needs_probe.free()
		return
	needs_probe.hunger = 10.0
	if not is_equal_approx(float(needs_probe.call("_get_needs_stamina_regeneration_multiplier")), 0.65) or not str(needs_probe.call("get_needs_status_text")).contains("ПОЕСТЬ"):
		_fail("Critical hunger must show a clear warning and reduce stamina recovery.")
		needs_probe.free()
		return
	needs_probe.hunger = 100.0
	needs_probe.thirst = 25.0
	if not is_equal_approx(float(needs_probe.call("_get_needs_stamina_regeneration_multiplier")), 0.85) or not str(needs_probe.call("get_needs_status_text")).contains("НИЗКИЕ"):
		_fail("Low hydration must show a warning and mildly reduce stamina recovery.")
		needs_probe.free()
		return
	needs_probe.free()
	var normalized_needs: Dictionary = GameSave.call("_normalize_state", {"player_hunger": -20.0, "player_thirst": 140.0})
	if float(normalized_needs.get("player_hunger", -1.0)) != 0.0 or float(normalized_needs.get("player_thirst", -1.0)) != 100.0:
		_fail("Save migration must clamp hunger and thirst to valid ranges.")
		return
	var player_vehicle := world.get_node_or_null("Coastal Coupe") as CharacterBody3D
	if player_vehicle == null:
		_fail("The main player vehicle is missing from the world.")
		return
	var sport_model := player_vehicle.get_node_or_null("VehicleBody/CoastalSportCoupe") as Node3D
	if sport_model == null or sport_model.get_child_count() < 30:
		_fail("The original detailed Coastal Sport Coupe scene was not integrated into the player vehicle.")
		return
	var paint_probe := sport_model.get_node_or_null("Paint_MainBody") as MeshInstance3D
	if paint_probe == null or paint_probe.material_override != player_vehicle.get("_paint_material"):
		_fail("The imported coupe paint does not use the vehicle condition and paint material.")
		return
	var traffic_model_probe := CharacterBody3D.new()
	traffic_model_probe.set_script(VEHICLE_SCRIPT)
	if _as_bool(traffic_model_probe.call("_should_use_coastal_sport_model", false, true, "Coastal Coupe")) or _as_bool(traffic_model_probe.call("_should_use_coastal_sport_model", true, false, "Coastal Coupe")) or _as_bool(traffic_model_probe.call("_should_use_coastal_sport_model", false, false, "GarageVehicle_01")):
		_fail("The detailed player coupe model must not replace traffic, buses or unrelated garage vehicles.")
		traffic_model_probe.free()
		return
	traffic_model_probe.free()
	var ocean := get_node_or_null("Main/AnimatedOcean") as MeshInstance3D
	if ocean == null or not ocean.material_override is ShaderMaterial:
		_fail("Animated ocean surface or shader material is missing.")
		return
	if get_tree().get_nodes_in_group("weather_controller").size() != 1:
		_fail("Weather controller is not registered.")
		return
	var graphics_environment_node := world.get("world_environment_node") as WorldEnvironment
	var graphics_sun := world.get("sun_light") as DirectionalLight3D
	if graphics_environment_node == null or graphics_environment_node.environment == null or graphics_sun == null:
		_fail("World graphics profile targets are missing.")
		return
	var previous_graphics_mode := str(GameSave.settings.get("graphics_mode", "realistic"))
	GameSave.settings["graphics_mode"] = "standard"
	world.call("_apply_graphics_profile", graphics_environment_node.environment, graphics_sun)
	if graphics_environment_node.environment.glow_enabled or graphics_sun.directional_shadow_max_distance > 80.0:
		_fail("Standard graphics profile did not apply its selected settings.")
		return
	GameSave.settings["graphics_mode"] = "realistic"
	world.call("_apply_graphics_profile", graphics_environment_node.environment, graphics_sun)
	if not graphics_environment_node.environment.glow_enabled or graphics_sun.directional_shadow_max_distance < 100.0:
		_fail("Realistic graphics profile did not restore the selected quality.")
		return
	GameSave.settings["graphics_mode"] = previous_graphics_mode
	GameSave.save_settings()
	var menu_probe := MENU_SCRIPT.new() as Control
	add_child(menu_probe)
	menu_probe.call("_show_settings")
	var graphics_selector := menu_probe.find_child("GraphicsProfileSelector", true, false) as OptionButton
	var graphics_warning := menu_probe.find_child("RealisticGraphicsWarning", true, false) as Label
	if graphics_selector == null or graphics_selector.item_count != 2 or graphics_selector.get_item_text(0) != "Обычная графика" or graphics_selector.get_item_text(1) != "Реалистичная графика":
		_fail("Settings must expose exactly the Standard and Realistic graphics profiles.")
		return
	if graphics_warning == null or not graphics_warning.text.contains("FPS") or not graphics_warning.text.contains("батареи"):
		_fail("Realistic graphics settings must warn about performance, heat and battery impact.")
		return
	menu_probe.call("_show_first_launch")
	var first_lesson := menu_probe.get("onboarding_body") as Label
	if first_lesson == null or not first_lesson.text.contains("джойстиком"):
		_fail("First-launch onboarding must explain touch movement and camera controls.")
		return
	menu_probe.call("_advance_onboarding")
	var second_lesson := menu_probe.get("onboarding_body") as Label
	if second_lesson == null or not second_lesson.text.contains("ПРЫЖОК") or not second_lesson.text.contains("ПРИСЕСТЬ") or not second_lesson.text.contains("C, чтобы присесть"):
		_fail("Onboarding progression failed. step=%s body=%s" % [str(menu_probe.get("onboarding_step")), second_lesson.text if second_lesson != null else "NULL"])
		return
	menu_probe.call("_advance_onboarding")
	var third_lesson := menu_probe.get("onboarding_body") as Label
	if third_lesson == null or not third_lesson.text.contains("аварийки"):
		_fail("Onboarding did not explain vehicle controls.")
		return
	menu_probe.call("_advance_onboarding")
	var fourth_lesson := menu_probe.get("onboarding_body") as Label
	if fourth_lesson == null or not fourth_lesson.text.contains("КАРТУ"):
		_fail("Onboarding did not explain navigation and saving.")
		return
	menu_probe.call("_show_statistics")
	if not _contains_label_text(menu_probe, "СТАТИСТИКА ПРОХОЖДЕНИЯ"):
		_fail("Main menu statistics screen is missing its title.")
		return
	for statistic_name in ["ВРЕМЯ В ИГРЕ", "ПЕШКОМ", "ЗА РУЛЁМ", "ВСЕГО ПРОЙДЕНО", "ЗАРАБОТАНО", "ПОТРАЧЕНО", "ТРАНЗАКЦИЙ", "ЗАДАНИЙ ВЫПОЛНЕНО", "ОТКРЫТИЙ", "ДОСТИЖЕНИЙ", "ПОБОЧНЫХ ДЕЛ"]:
		if not _contains_label_text(menu_probe, statistic_name):
			_fail("Statistics screen is missing metric: " + statistic_name)
			return
	var play_time_value := menu_probe.find_child("Stat_ВРЕМЯ_В_ИГРЕ", true, false) as Label
	if play_time_value == null or play_time_value.text.is_empty():
		_fail("Statistics screen did not format the saved play-time value.")
		return
	if menu_probe.call("_saved_entry_count", ["mission_a", "mission_b"]) != 2 or menu_probe.call("_saved_entry_count", {"a": true, "b": false, "c": "completed"}) != 2:
		_fail("Statistics progress counters did not count saved entries correctly.")
		return
	var impact_probe := CharacterBody3D.new()
	impact_probe.set_script(VEHICLE_SCRIPT)
	if not bool(impact_probe.call("_should_emit_impact_sparks", 8.0)) or bool(impact_probe.call("_should_emit_impact_sparks", 7.9)):
		_fail("Vehicle impact sparks threshold is inconsistent.")
		return
	var wall_impact := float(impact_probe.call("_get_collision_relative_speed", Vector3(0.0, 0.0, -12.0), Vector3.ZERO, Vector3(0.0, 0.0, 1.0)))
	var head_on_impact := float(impact_probe.call("_get_collision_relative_speed", Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, 10.0), Vector3(0.0, 0.0, 1.0)))
	var same_direction_impact := float(impact_probe.call("_get_collision_relative_speed", Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, -10.0), Vector3(0.0, 0.0, 1.0)))
	var glancing_impact := float(impact_probe.call("_get_collision_relative_speed", Vector3(12.0, 0.0, 0.0), Vector3.ZERO, Vector3(0.0, 0.0, 1.0)))
	var separating_impact := float(impact_probe.call("_get_collision_relative_speed", Vector3(0.0, 0.0, 12.0), Vector3.ZERO, Vector3(0.0, 0.0, 1.0)))
	var invalid_normal_impact := float(impact_probe.call("_get_collision_relative_speed", Vector3(0.0, 0.0, -12.0), Vector3.ZERO, Vector3.ZERO))
	if not is_equal_approx(wall_impact, 12.0) or not is_equal_approx(head_on_impact, 22.0) or not is_equal_approx(same_direction_impact, 2.0) or glancing_impact > 0.001 or separating_impact > 0.001 or invalid_normal_impact > 0.001:
		_fail("Vehicle collision damage speed did not use closing velocity along the contact normal.")
		return
	if str(impact_probe.call("_get_impact_damage_zone", Vector3(0.0, 0.0, -1.8))) != "front" or str(impact_probe.call("_get_impact_damage_zone", Vector3(0.0, 0.0, 1.8))) != "rear" or str(impact_probe.call("_get_impact_damage_zone", Vector3(-1.1, 0.0, 0.0))) != "left" or str(impact_probe.call("_get_impact_damage_zone", Vector3(1.1, 0.0, 0.0))) != "right":
		_fail("Vehicle impact contact points were not assigned to the correct damage zones.")
		return
	if str(impact_probe.call("_apply_impact_zone_damage", Vector3(0.0, 0.0, -1.8), 25.0)) != "front":
		_fail("Vehicle front impact was not assigned to the front damage zone.")
		return
	var probe_damage_zones: Dictionary = impact_probe.call("get_damage_zone_data")
	if not is_equal_approx(float(probe_damage_zones.get("front", 100.0)), 75.0) or not is_equal_approx(float(probe_damage_zones.get("rear", 0.0)), 100.0):
		_fail("Localized vehicle impact damage changed the wrong zone or lost its condition value.")
		return
	impact_probe.call("set_damage_zone_data", {"front": 62.0, "right": 84.0})
	probe_damage_zones = impact_probe.call("get_damage_zone_data")
	if not is_equal_approx(float(probe_damage_zones.get("front", 0.0)), 62.0) or not is_equal_approx(float(probe_damage_zones.get("right", 0.0)), 84.0) or not is_equal_approx(float(probe_damage_zones.get("left", 0.0)), 100.0):
		_fail("Vehicle damage zone restoration did not clamp and default missing zones safely.")
		return
	impact_probe.call("repair")
	probe_damage_zones = impact_probe.call("get_damage_zone_data")
	if not is_equal_approx(float(probe_damage_zones.get("front", 0.0)), 100.0) or not is_equal_approx(float(probe_damage_zones.get("right", 0.0)), 100.0):
		_fail("Vehicle repair did not restore all localized damage zones.")
		return
	impact_probe.free()
	if not InputMap.has_action("crouch") or InputMap.action_get_events("crouch").is_empty():
		_fail("Keyboard crouch action is missing from the project input map.")
		return
	var crouch_key_found := false
	for crouch_event in InputMap.action_get_events("crouch"):
		if crouch_event is InputEventKey and crouch_event.physical_keycode == KEY_C:
			crouch_key_found = true
	if not crouch_key_found:
		_fail("Keyboard crouch action is not bound to the C key.")
		return
	var stamina_probe := CharacterBody3D.new()
	stamina_probe.set_script(load("res://scripts/player.gd"))
	if not is_equal_approx(float(stamina_probe.call("_get_stamina_recovery_delay")), 1.15):
		_fail("Sprint stamina recovery delay is not configured correctly.")
		return
	stamina_probe.set("stamina", 100.0)
	stamina_probe.call("_update_stamina", 0.5, true, true)
	if str(stamina_probe.call("get_stamina_status_text")) != " • ВОССТАНОВЛЕНИЕ":
		_fail("HUD stamina state did not report the recovery cooldown.")
		return
	if not is_equal_approx(float(stamina_probe.get("stamina")), 89.0):
		_fail("Sprint did not drain stamina at the configured rate.")
		return
	var stamina_after_sprint := float(stamina_probe.get("stamina"))
	stamina_probe.call("_update_stamina", 0.5, false, false)
	if not is_equal_approx(float(stamina_probe.get("stamina")), stamina_after_sprint):
		_fail("Stamina regenerated before the post-sprint recovery delay.")
		return
	stamina_probe.call("_update_stamina", 0.7, false, false)
	stamina_probe.call("_update_stamina", 0.1, false, false)
	if float(stamina_probe.get("stamina")) <= stamina_after_sprint:
		_fail("Stamina did not regenerate after the recovery delay.")
		return
	# Carry the frame time left after the recovery cooldown into regeneration.
	stamina_probe.set("stamina", 40.0)
	stamina_probe.set("hunger", 100.0)
	stamina_probe.set("thirst", 100.0)
	stamina_probe.set("_stamina_recovery_timer", 0.25)
	stamina_probe.call("_update_stamina", 0.5, false, false)
	if not is_equal_approx(float(stamina_probe.get("stamina")), 43.75) or not is_equal_approx(float(stamina_probe.get("_stamina_recovery_timer")), 0.0):
		_fail("Stamina regeneration discarded the frame time remaining after its cooldown.")
		return
	# Hunger and thirst penalties must still apply to the carried-over frame time.
	stamina_probe.set("stamina", 40.0)
	stamina_probe.set("hunger", 10.0)
	stamina_probe.set("thirst", 100.0)
	stamina_probe.set("_stamina_recovery_timer", 0.25)
	stamina_probe.call("_update_stamina", 0.5, false, false)
	if not is_equal_approx(float(stamina_probe.get("stamina")), 42.4375):
		_fail("Low-needs stamina recovery multiplier was not applied after the cooldown.")
		return
	stamina_probe.set("stamina", 0.0)
	stamina_probe.set("_sprint_exhausted", true)
	if str(stamina_probe.call("get_stamina_status_text")) != " • ПЕРЕДЫШКА":
		_fail("HUD stamina state did not report sprint exhaustion.")
		return
	if bool(stamina_probe.call("_can_sprint", true, true, false)):
		_fail("An exhausted player was allowed to sprint.")
		return
	stamina_probe.set("stamina", 35.0)
	if bool(stamina_probe.call("_can_sprint", true, true, false)):
		_fail("Sprint exhaustion lockout ended without releasing the sprint input.")
		return
	stamina_probe.call("_can_sprint", false, true, false)
	if not bool(stamina_probe.call("_can_sprint", true, true, false)):
		_fail("Sprint did not become available after releasing the input.")
		return
	if bool(stamina_probe.call("_can_sprint", true, true, true)) or bool(stamina_probe.call("_can_sprint", true, false, false)):
		_fail("Sprint was allowed while crouching or standing still.")
		return
	stamina_probe.free()
	var camera_sensitivity_probe := CharacterBody3D.new()
	camera_sensitivity_probe.set_script(PLAYER_SCRIPT)
	camera_sensitivity_probe.set("_base_look_sensitivity", 0.004)
	camera_sensitivity_probe.call("set_camera_sensitivity", 1.5)
	if not is_equal_approx(float(camera_sensitivity_probe.get("look_sensitivity")), 0.006):
		_fail("Camera sensitivity setting did not update the active player's look speed immediately.")
		camera_sensitivity_probe.free()
		return
	camera_sensitivity_probe.call("set_camera_sensitivity", 3.0)
	if not is_equal_approx(float(camera_sensitivity_probe.get("look_sensitivity")), 0.008):
		_fail("Camera sensitivity setting did not clamp values above its supported maximum.")
		camera_sensitivity_probe.free()
		return
	camera_sensitivity_probe.call("set_camera_sensitivity", 0.1)
	if not is_equal_approx(float(camera_sensitivity_probe.get("look_sensitivity")), 0.0012):
		_fail("Camera sensitivity setting did not clamp values below its supported minimum.")
		camera_sensitivity_probe.free()
		return
	camera_sensitivity_probe.free()
	var camera_collision_player := world.get("player") as CharacterBody3D
	if camera_collision_player == null or camera_collision_player.get("camera_pivot") == null or camera_collision_player.get("camera") == null:
		_fail("Player camera rig is unavailable for obstacle-avoidance validation.")
		return
	var saved_camera_player_position: Vector3 = camera_collision_player.global_position
	var saved_camera_pivot_rotation: Vector3 = camera_collision_player.camera_pivot.rotation
	var saved_camera_rotation: Vector3 = camera_collision_player.camera.rotation
	var saved_camera_target: Vector3 = camera_collision_player.get("_camera_target_position")
	var saved_camera_position: Vector3 = camera_collision_player.camera.position
	camera_collision_player.global_position = Vector3(1000.0, 10.0, 1000.0)
	camera_collision_player.camera_pivot.rotation = Vector3.ZERO
	camera_collision_player.set("_camera_target_position", Vector3(0.0, 2.2, 6.8))
	camera_collision_player.camera.position = Vector3(0.0, 2.2, 6.8)
	var camera_test_wall := StaticBody3D.new()
	camera_test_wall.name = "CameraObstructionSmokeWall"
	var camera_test_wall_shape := CollisionShape3D.new()
	var camera_test_box := BoxShape3D.new()
	camera_test_box.size = Vector3(3.0, 3.0, 0.3)
	camera_test_wall_shape.shape = camera_test_box
	camera_test_wall.add_child(camera_test_wall_shape)
	world.add_child(camera_test_wall)
	camera_test_wall.global_position = camera_collision_player.camera_pivot.global_position + Vector3(0.0, 1.1, 3.4)
	await get_tree().physics_frame
	camera_collision_player.call("_update_camera_obstruction", 1.0)
	if camera_collision_player.camera.position.length() >= Vector3(0.0, 2.2, 6.8).length() - 0.5:
		_fail("Third-person camera did not move forward when a wall blocked its view.")
		return
	camera_test_wall.queue_free()
	await get_tree().physics_frame
	camera_collision_player.call("_update_camera_obstruction", 1.0)
	if camera_collision_player.camera.position.distance_to(Vector3(0.0, 2.2, 6.8)) > 0.05:
		_fail("Third-person camera did not smoothly return to its preferred distance after the obstruction cleared.")
		return
	camera_collision_player.global_position = saved_camera_player_position
	camera_collision_player.camera_pivot.rotation = saved_camera_pivot_rotation
	camera_collision_player.camera.rotation = saved_camera_rotation
	camera_collision_player.set("_camera_target_position", saved_camera_target)
	camera_collision_player.camera.position = saved_camera_position
	var crouch_probe := CharacterBody3D.new()
	crouch_probe.set_script(load("res://scripts/player.gd"))
	if not is_equal_approx(float(crouch_probe.call("_get_crouch_speed_multiplier")), 0.52) or not is_equal_approx(float(crouch_probe.call("_get_crouch_capsule_height")), 1.15):
		_fail("Player crouch movement profile is not configured correctly.")
		return
	crouch_probe.set("mobile_sprinting", true)
	crouch_probe.call("set_mobile_crouch", true)
	crouch_probe.call("_update_crouch_state", 0.1, true)
	if not bool(crouch_probe.get("mobile_crouching")) or bool(crouch_probe.get("mobile_sprinting")) or not bool(crouch_probe.call("_is_crouching")):
		_fail("Crouching did not disable sprint and activate the crouch stance.")
		return
	crouch_probe.call("set_mobile_crouch", false)
	crouch_probe.call("_update_crouch_state", 0.2, false)
	if bool(crouch_probe.call("_is_crouching")):
		_fail("Player crouch stance did not return to standing.")
		return
	if not crouch_probe.has_method("_has_standing_clearance"):
		_fail("Player crouch controller is missing standing-clearance validation.")
		return
	crouch_probe.position = Vector3(500.0, 0.1, 500.0)
	add_child(crouch_probe)
	await get_tree().process_frame
	crouch_probe.call("_update_crouch_state", 0.2, true)
	var low_ceiling := StaticBody3D.new()
	low_ceiling.position = crouch_probe.global_position + Vector3(0.0, 1.6, 0.0)
	var ceiling_shape := CollisionShape3D.new()
	var ceiling_box := BoxShape3D.new()
	ceiling_box.size = Vector3(3.0, 0.2, 3.0)
	ceiling_shape.shape = ceiling_box
	low_ceiling.add_child(ceiling_shape)
	add_child(low_ceiling)
	await get_tree().physics_frame
	if bool(crouch_probe.call("_has_standing_clearance")):
		_fail("Standing clearance check ignored a real low ceiling.")
		return
	crouch_probe.call("_update_crouch_state", 0.2, false)
	if not bool(crouch_probe.call("_is_crouching")):
		_fail("Player stood up while a low ceiling blocked standing clearance.")
		return
	low_ceiling.queue_free()
	await get_tree().physics_frame
	crouch_probe.call("_update_crouch_state", 0.2, false)
	if not bool(crouch_probe.call("_has_standing_clearance")) or bool(crouch_probe.call("_is_crouching")):
		_fail("Player did not stand after low-ceiling obstruction was removed.")
		return
	crouch_probe.queue_free()
	var steering_probe := CharacterBody3D.new()
	steering_probe.set_script(VEHICLE_SCRIPT)
	var centered_steering := float(steering_probe.call("_get_steering_wheel_angle", 0.0))
	var left_steering := float(steering_probe.call("_get_steering_wheel_angle", -1.0))
	var half_steering := float(steering_probe.call("_get_steering_wheel_angle", 0.5))
	if not is_equal_approx(centered_steering, 0.0) or not is_equal_approx(left_steering, -2.35) or not is_equal_approx(half_steering, 1.175):
		_fail("Cockpit steering wheel angle does not follow driver steering input.")
		return
	steering_probe.free()
	var chassis_probe := CharacterBody3D.new()
	chassis_probe.set_script(VEHICLE_SCRIPT)
	var straight_tilt: Vector2 = chassis_probe.call("_get_chassis_tilt", 0.0, 0.0, 1.0, 100.0)
	var accelerating_tilt: Vector2 = chassis_probe.call("_get_chassis_tilt", 1.0, 0.0, 1.0, 100.0)
	var cornering_tilt: Vector2 = chassis_probe.call("_get_chassis_tilt", 0.0, 1.0, 1.0, 100.0, 1.0)
	var wet_cornering_tilt: Vector2 = chassis_probe.call("_get_chassis_tilt", 0.0, 1.0, 0.5, 100.0, 1.0)
	if absf(straight_tilt.x) > 0.001 or absf(straight_tilt.y) > 0.001 or accelerating_tilt.x >= 0.0 or cornering_tilt.y >= 0.0 or absf(wet_cornering_tilt.y) <= absf(cornering_tilt.y):
		_fail("Vehicle chassis pitch/roll does not respond correctly to acceleration, steering, and wet grip.")
		return
	chassis_probe.free()
	var impact_visual_probe := CharacterBody3D.new()
	impact_visual_probe.set_script(VEHICLE_SCRIPT)
	var no_impact_kick: Vector2 = impact_visual_probe.call("_get_impact_visual_kick", Vector3.RIGHT, 4.9)
	var side_impact_kick: Vector2 = impact_visual_probe.call("_get_impact_visual_kick", Vector3.RIGHT, 18.0)
	var front_impact_kick: Vector2 = impact_visual_probe.call("_get_impact_visual_kick", Vector3.FORWARD, 18.0)
	if no_impact_kick.length() > 0.001 or absf(side_impact_kick.y) < 0.04 or absf(front_impact_kick.x) < 0.02:
		_fail("Vehicle collision visual kick does not respond to impact direction and strength.")
		return
	impact_visual_probe.call("_apply_impact_visual_kick", Vector3.RIGHT, 18.0)
	impact_visual_probe.call("_apply_impact_visual_kick", Vector3.FORWARD, 18.0)
	if absf(float(impact_visual_probe.get("_impact_roll"))) < 0.04 or absf(float(impact_visual_probe.get("_impact_pitch"))) < 0.02:
		_fail("Vehicle side impact did not add a recoverable chassis roll impulse.")
		return
	var pitch_before_decay := float(impact_visual_probe.get("_impact_pitch"))
	var roll_before_decay := float(impact_visual_probe.get("_impact_roll"))
	impact_visual_probe.call("_decay_impact_visual_kick", 0.1)
	if not (absf(float(impact_visual_probe.get("_impact_pitch"))) < absf(pitch_before_decay)) or not (absf(float(impact_visual_probe.get("_impact_roll"))) < absf(roll_before_decay)):
		_fail("Vehicle collision chassis impulses did not recover smoothly over time.")
		return
	impact_visual_probe.call("_decay_impact_visual_kick", -1.0)
	if absf(float(impact_visual_probe.get("_impact_pitch"))) > absf(pitch_before_decay) or absf(float(impact_visual_probe.get("_impact_roll"))) > absf(roll_before_decay):
		_fail("Vehicle collision chassis recovery accepted a negative time step.")
		return
	impact_visual_probe.free()
	var damage_probe := CharacterBody3D.new()
	damage_probe.set_script(VEHICLE_SCRIPT)
	var pristine_performance := float(damage_probe.call("_get_damage_performance_factor", 100.0))
	var worn_performance := float(damage_probe.call("_get_damage_performance_factor", 50.0))
	var critical_performance := float(damage_probe.call("_get_damage_performance_factor", 0.0))
	if not is_equal_approx(pristine_performance, 1.0) or not (worn_performance < pristine_performance and worn_performance > critical_performance) or not is_equal_approx(critical_performance, 0.55):
		_fail("Vehicle engine performance does not degrade progressively with condition.")
		return
	var undamaged_visual := float(damage_probe.call("_get_damage_visual_intensity", 100.0))
	var half_damage_visual := float(damage_probe.call("_get_damage_visual_intensity", 50.0))
	var destroyed_visual := float(damage_probe.call("_get_damage_visual_intensity", 0.0))
	if not is_equal_approx(undamaged_visual, 0.0) or not is_equal_approx(half_damage_visual, 0.5) or not is_equal_approx(destroyed_visual, 1.0):
		_fail("Vehicle visual damage intensity does not map condition to damage correctly.")
		return
	damage_probe.free()
	var spray_probe := CharacterBody3D.new()
	spray_probe.set_script(VEHICLE_SCRIPT)
	if not bool(spray_probe.call("_should_emit_tire_spray", 8.0, "rain")) or not bool(spray_probe.call("_should_emit_tire_spray", 8.0, "storm")):
		_fail("Driving through rain did not activate wheel spray.")
		return
	if bool(spray_probe.call("_should_emit_tire_spray", 8.0, "clear")) or bool(spray_probe.call("_should_emit_tire_spray", 3.0, "rain")):
		_fail("Wheel spray activated in dry weather or below the speed threshold.")
		return
	spray_probe.set("traffic_vehicle_type", "bus")
	if bool(spray_probe.call("_should_emit_tire_spray", 12.0, "rain")):
		_fail("Bus wheel spray should remain disabled in the lightweight effect profile.")
		return
	spray_probe.set("traffic_vehicle_type", "car")
	spray_probe.set("traffic_mode", true)
	if bool(spray_probe.call("_should_emit_tire_spray", 12.0, "rain")):
		_fail("Autonomous traffic should not create player wheel spray effects.")
		return
	spray_probe.free()
	var skid_probe := CharacterBody3D.new()
	skid_probe.set_script(VEHICLE_SCRIPT)
	if not bool(skid_probe.call("_should_emit_skid_marks", 12.0, 0.82, 0.0)):
		_fail("Hard cornering at speed did not trigger tire skid marks.")
		return
	if not bool(skid_probe.call("_should_emit_skid_marks", 12.0, 0.0, 0.78)):
		_fail("Hard braking at speed did not trigger tire skid marks.")
		return
	if bool(skid_probe.call("_should_emit_skid_marks", 5.0, 0.95, 0.9)):
		_fail("Tire skid marks were emitted below the minimum speed.")
		return
	skid_probe.set("traffic_vehicle_type", "bus")
	if bool(skid_probe.call("_should_emit_skid_marks", 16.0, 0.95, 0.9)):
		_fail("Bus traffic should not create player tire skid marks.")
		return
	skid_probe.set("traffic_vehicle_type", "car")
	skid_probe.set("traffic_mode", true)
	if bool(skid_probe.call("_should_emit_skid_marks", 16.0, 0.95, 0.9)):
		_fail("Autonomous traffic should not create player tire skid marks.")
		return
	skid_probe.free()
	menu_probe.free()
	var engine_stream_a := AudioSystem.create_engine_stream()
	var engine_stream_b := AudioSystem.create_engine_stream()
	if engine_stream_a != engine_stream_b:
		_fail("Generated vehicle engine streams are not shared by the audio cache.")
		return
	if AudioSystem.get_cached_stream_count() > AudioSystem.MAX_CACHED_STREAMS:
		_fail("Procedural audio stream cache exceeded its configured memory limit.")
		return
	var tire_squeal_stream := AudioSystem.create_tire_squeal_stream()
	if tire_squeal_stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or tire_squeal_stream.data.size() < AudioSystem.MIX_RATE * 2:
		_fail("Procedural tire squeal must have a valid continuous audio loop.")
		return
	var siren_stream := AudioSystem.create_siren_stream()
	if siren_stream.data.size() < AudioSystem.MIX_RATE * 3 or siren_stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or siren_stream.loop_end != AudioSystem.MIX_RATE * 1.6:
		_fail("Procedural police siren is missing its layered loop or valid sample length.")
		return
	var siren_peak := 0
	for sample_index in range(0, siren_stream.data.size(), 2):
		siren_peak = maxi(siren_peak, absi(siren_stream.data.decode_s16(sample_index)))
	if siren_peak < 1000:
		_fail("Procedural police siren waveform is silent.")
		return
	if get_tree().get_nodes_in_group("ambient_wildlife").size() != 1:
		_fail("Coastal wildlife controller was not created.")
		return
	var street_lamps := get_tree().get_nodes_in_group("street_lamp_meshes")
	var street_lights := get_tree().get_nodes_in_group("street_lights")
	if street_lamps.size() < 10 or street_lights.size() < 5:
		_fail("Coastal promenade street lighting fixtures are incomplete.")
		return
	world.call("_set_street_lighting", true)
	if not (street_lamps[0] as MeshInstance3D).visible:
		_fail("Street lamp emissive fixtures did not activate at night.")
		return
	world.call("_set_street_lighting", false)
	if (street_lamps[0] as MeshInstance3D).visible:
		_fail("Street lamp fixtures remained visibly lit during daytime.")
		return
	var wildlife_controller := get_tree().get_nodes_in_group("ambient_wildlife")[0]
	if wildlife_controller.get_child_count() < 6:
		_fail("The coastal bird flock is missing procedural birds.")
		return
	if get_tree().get_nodes_in_group("building_facades").size() < 40:
		_fail("Four-sided building facade window system is missing.")
		return
	if get_tree().get_nodes_in_group("rooftop_details").size() < 12:
		_fail("Procedural rooftop HVAC and water tank details are missing.")
		return
	if get_tree().get_nodes_in_group("roadside_infrastructure").size() < 12:
		_fail("Main-road sidewalks and raised curbs are missing.")
		return
	if get_tree().get_nodes_in_group("cargo_container_details").size() < 48:
		_fail("Port cargo container ribs and top rails are incomplete.")
		return
	var facade_nodes := get_tree().get_nodes_in_group("building_facades")
	world.call("_set_window_lighting", true)
	var facade_glass := facade_nodes[0].get("material_override") as StandardMaterial3D
	if facade_glass == null or facade_glass.emission.r < 0.5:
		_fail("Night-time city window illumination did not activate.")
		return
	world.call("_set_window_lighting", false)
	if facade_glass.emission.r > 0.1:
		_fail("City window illumination did not return to daytime levels.")
		return
	if get_tree().get_nodes_in_group("beach_amenities").size() < 12:
		_fail("Beach amenity clusters were not built.")
		return
	if get_tree().get_nodes_in_group("pedestrians").size() < 20:
		_fail("Expected pedestrian routes were not populated.")
		return
	var stagger_probe := CharacterBody3D.new()
	stagger_probe.set_script(PEDESTRIAN_SCRIPT)
	stagger_probe.set("patrol_points", [Vector3.ZERO, Vector3(8, 0, 0)])
	world.add_child(stagger_probe)
	await get_tree().process_frame
	var stagger_reaction := float(stagger_probe.get("_reaction_scan"))
	var stagger_weather := float(stagger_probe.get("_weather_check"))
	var stagger_avoidance := float(stagger_probe.get("_avoidance_refresh"))
	var stagger_emergency := float(stagger_probe.get("_emergency_scan_timer"))
	if stagger_reaction <= 0.0 or stagger_reaction > 0.49 or stagger_weather <= 0.0 or stagger_weather > 8.0 or stagger_avoidance <= 0.0 or stagger_avoidance > 0.19 or stagger_emergency <= 0.0 or stagger_emergency > 0.17:
		_fail("Pedestrian periodic AI timers were not initialized with safe staggered offsets.")
		return
	stagger_probe.set("resident_id", "resident_relationship_probe")
	var relationship_state := {
		"known_residents": ["resident_relationship_probe"],
		"resident_contacts": [{"id": "resident_relationship_probe", "rapport": 1, "conversations": 2, "first_met_unix": 800, "last_rapport_unix": 900}],
		"reputation": 10
	}
	var early_relationship: Dictionary = stagger_probe.call("_update_resident_relationship", relationship_state, 1019)
	var early_contact: Dictionary = relationship_state["resident_contacts"][0]
	if bool(early_relationship.get("rapport_gained", true)) or int(early_contact.get("rapport", -1)) != 1 or int(early_contact.get("conversations", -1)) != 3:
		_fail("Resident rapport increased before its 120-second cooldown expired.")
		return
	var due_relationship: Dictionary = stagger_probe.call("_update_resident_relationship", relationship_state, 1020)
	var due_contact: Dictionary = relationship_state["resident_contacts"][0]
	if not bool(due_relationship.get("rapport_gained", false)) or int(due_contact.get("rapport", -1)) != 2 or int(due_contact.get("last_rapport_unix", -1)) != 1020 or int(relationship_state.get("reputation", -1)) != 11:
		_fail("Resident rapport did not increase with reputation after the exact cooldown.")
		return
	var repeated_relationship: Dictionary = stagger_probe.call("_update_resident_relationship", relationship_state, 1021)
	var repeated_contact: Dictionary = relationship_state["resident_contacts"][0]
	if bool(repeated_relationship.get("rapport_gained", true)) or int(repeated_contact.get("rapport", -1)) != 2 or int(repeated_contact.get("conversations", -1)) != 5:
		_fail("Resident rapport cooldown was not retained across consecutive conversations.")
		return
	var near_avoidance_interval := float(stagger_probe.call("_get_avoidance_interval_for_distance", 12.0))
	var mid_avoidance_interval := float(stagger_probe.call("_get_avoidance_interval_for_distance", 42.0))
	var far_avoidance_interval := float(stagger_probe.call("_get_avoidance_interval_for_distance", 90.0))
	if not is_equal_approx(near_avoidance_interval, 0.18) or not is_equal_approx(mid_avoidance_interval, 0.34) or not is_equal_approx(far_avoidance_interval, 0.62) or not (near_avoidance_interval < mid_avoidance_interval and mid_avoidance_interval < far_avoidance_interval):
		_fail("Pedestrian crowd-avoidance LOD did not increase its refresh interval with distance.")
		return
	if not stagger_probe.has_method("_get_greeting_arm_swing") or not stagger_probe.has_method("react_to_vehicle_horn") or not stagger_probe.has_method("_get_horn_startle_arm_pose"):
		_fail("Pedestrian greeting animation helper is missing.")
		return
	var greeting_pose_a := float(stagger_probe.call("_get_greeting_arm_swing", 0.0))
	var greeting_pose_b := float(stagger_probe.call("_get_greeting_arm_swing", 0.224399))
	if absf(greeting_pose_a) > 0.001 or greeting_pose_b < 0.30:
		_fail("Pedestrian greeting gesture does not animate through a visible wave.")
		return
	var horn_pose_left := float(stagger_probe.call("_get_horn_startle_arm_pose", 0.0, -1.0))
	var horn_pose_right := float(stagger_probe.call("_get_horn_startle_arm_pose", 0.0, 1.0))
	if horn_pose_left >= -0.5 or horn_pose_right <= 0.5:
		_fail("Pedestrian horn startle pose does not raise both arms symmetrically.")
		return
	stagger_probe.global_position = Vector3(2.0, 0.0, 0.0)
	if not bool(stagger_probe.call("react_to_vehicle_horn", Vector3.ZERO)):
		_fail("Pedestrian did not react to a nearby vehicle horn.")
		return
	if str(stagger_probe.get("_animation_state")) != "startled":
		_fail("Pedestrian horn reaction did not enter its startled animation state.")
		return
	if bool(stagger_probe.call("react_to_vehicle_horn", Vector3(100, 0, 0))):
		_fail("Pedestrian reacted to a vehicle horn outside the audible reaction radius.")
		return
	if not stagger_probe.has_method("react_to_vehicle_approach"):
		_fail("Pedestrian fast-vehicle avoidance response is missing.")
		return
	stagger_probe.global_position = Vector3(1.5, 0.0, -4.0)
	if not bool(stagger_probe.call("react_to_vehicle_approach", Vector3.ZERO, Vector3(0, 0, -1), 12.0)):
		_fail("Pedestrian did not step aside from a fast vehicle approaching in its path.")
		return
	var sidestep_direction: Vector3 = stagger_probe.get("_vehicle_avoidance_direction")
	if sidestep_direction.length() < 0.9 or float(stagger_probe.get("_vehicle_avoidance_timer")) <= 0.0:
		_fail("Pedestrian fast-vehicle response did not choose a sidestep direction.")
		return
	var startled_mouth_opening := float(stagger_probe.call("_get_startled_mouth_opening", 0.5))
	var startled_head_tilt := float(stagger_probe.call("_get_startled_head_tilt", 0.5))
	if startled_mouth_opening <= 1.0 or absf(startled_head_tilt) > 0.056:
		_fail("Pedestrian startled facial and head animation is missing or outside its subtle motion range.")
		return
	if bool(stagger_probe.call("react_to_vehicle_approach", Vector3(100, 0, 0), Vector3(0, 0, -1), 12.0)):
		_fail("Pedestrian reacted to a fast vehicle outside its approach zone.")
		return
	if bool(stagger_probe.call("react_to_vehicle_approach", Vector3.ZERO, Vector3(0, 0, -1), 7.9)):
		_fail("Pedestrian avoided a vehicle moving below the fast-approach threshold.")
		return
	stagger_probe.global_position = Vector3(5.0, 0.0, -4.0)
	if bool(stagger_probe.call("react_to_vehicle_approach", Vector3.ZERO, Vector3(0, 0, -1), 12.0)):
		_fail("Pedestrian reacted to a vehicle outside the lateral avoidance corridor.")
		return
	stagger_probe.global_position = Vector3(0.0, 0.0, 4.0)
	if bool(stagger_probe.call("react_to_vehicle_approach", Vector3.ZERO, Vector3(0, 0, -1), 12.0)):
		_fail("Pedestrian reacted to a vehicle approaching from behind.")
		return
	if not stagger_probe.has_method("react_to_player_approach") or not stagger_probe.has_method("_update_player_avoidance_reaction"):
		_fail("Pedestrian running-player avoidance response is missing.")
		return
	stagger_probe.global_position = Vector3(1.5, 0.0, -4.0)
	if not bool(stagger_probe.call("react_to_player_approach", Vector3.ZERO, Vector3(0.0, 0.0, -5.0))):
		_fail("Pedestrian did not step aside when a player ran directly toward it.")
		return
	var player_sidestep: Vector3 = stagger_probe.get("_player_avoidance_direction")
	if player_sidestep.dot(Vector3.RIGHT) < 0.95 or float(stagger_probe.get("_player_avoidance_timer")) <= 0.0:
		_fail("Running-player avoidance did not choose a clear lateral step or start its reaction timer.")
		return
	stagger_probe.velocity = Vector3.ZERO
	if not bool(stagger_probe.call("_update_player_avoidance_reaction", 0.1)) or float(stagger_probe.velocity.x) <= 0.0:
		_fail("Pedestrian running-player reaction did not apply lateral movement.")
		return
	stagger_probe.set("_player_avoidance_timer", 0.0)
	# A player-triggered sidestep must not move a pedestrian into a red crossing.
	var saved_probe_signal_cache: Array = stagger_probe.get("_cached_crossing_signals").duplicate()
	var saved_probe_signal_timer := float(stagger_probe.get("_crossing_signal_scan_timer"))
	var saved_probe_signal_position: Vector3 = stagger_probe.get("_crossing_signal_scan_position")
	var sidestep_signal := LegacyTrafficSignal.new()
	sidestep_signal.red = true
	sidestep_signal.add_to_group("traffic_signals")
	world.add_child(sidestep_signal)
	sidestep_signal.global_position = stagger_probe.global_position + Vector3.RIGHT * 4.0
	# Prime the cache through the same production scan used by pedestrians.
	# This avoids testing an injected cache that the normal scan would immediately replace.
	stagger_probe.set("_crossing_signal_scan_timer", 0.0)
	if not bool(stagger_probe.call("_is_crossing_signal_blocked", Vector3.RIGHT)):
		_fail("Red crossing signal was not detected while priming the pedestrian cache.")
		return
	stagger_probe.set("_crossing_signal_scan_timer", 10.0)
	if not bool(stagger_probe.call("react_to_player_approach", Vector3.ZERO, Vector3(0.0, 0.0, -5.0))):
		_fail("Pedestrian did not prepare a sidestep for the crossing-priority regression test.")
		return
	stagger_probe.velocity = Vector3.ZERO
	var red_light_probe_heading: Vector3 = stagger_probe.get("_player_avoidance_direction")
	if not bool(stagger_probe.call("_is_crossing_signal_blocked", red_light_probe_heading)):
		var signal_group_nodes := get_tree().get_nodes_in_group("traffic_signals")
		var signal_scan_distance := stagger_probe.global_position.distance_to(stagger_probe.get("_crossing_signal_scan_position"))
		_fail("Red sidestep signal probe was not detected. direction=%s pedestrian=%s signal=%s cached=%s group_count=%s group_has_signal=%s timer=%s scan_distance=%s inside_tree=%s" % [str(red_light_probe_heading), str(stagger_probe.global_position), str(sidestep_signal.global_position), str(stagger_probe.get("_cached_crossing_signals").size()), str(signal_group_nodes.size()), str(signal_group_nodes.has(sidestep_signal)), str(stagger_probe.get("_crossing_signal_scan_timer")), str(signal_scan_distance), str(sidestep_signal.is_inside_tree())])
		return
	var sidestep_reaction_applied := bool(stagger_probe.call("_update_player_avoidance_reaction", 0.1))
	if sidestep_reaction_applied:
		_fail("Running-player sidestep overrode a red pedestrian crossing signal.")
		return
	if float(stagger_probe.get("_player_avoidance_timer")) > 0.0 or stagger_probe.velocity.length_squared() > 0.001:
		_fail("Red crossing did not cancel the sidestep timer and movement.")
		return
	sidestep_signal.red = false
	if not bool(stagger_probe.call("react_to_player_approach", Vector3.ZERO, Vector3(0.0, 0.0, -5.0))) or not bool(stagger_probe.call("_update_player_avoidance_reaction", 0.1)) or float(stagger_probe.velocity.x) <= 0.0:
		_fail("Running-player sidestep was incorrectly blocked by a green pedestrian crossing signal.")
		return
	stagger_probe.set("_player_avoidance_timer", 0.0)
	stagger_probe.set("_player_avoidance_direction", Vector3.ZERO)
	stagger_probe.velocity = Vector3.ZERO
	sidestep_signal.queue_free()
	await get_tree().process_frame
	stagger_probe.set("_cached_crossing_signals", saved_probe_signal_cache)
	stagger_probe.set("_crossing_signal_scan_timer", saved_probe_signal_timer)
	stagger_probe.set("_crossing_signal_scan_position", saved_probe_signal_position)
	stagger_probe.velocity = Vector3.ZERO
	if bool(stagger_probe.call("react_to_player_approach", Vector3.ZERO, Vector3(0.0, 0.0, -2.0))):
		_fail("Pedestrian sidestepped for a slowly walking player.")
		return
	stagger_probe.global_position = Vector3(0.0, 0.0, 4.0)
	if bool(stagger_probe.call("react_to_player_approach", Vector3.ZERO, Vector3(0.0, 0.0, -5.0))):
		_fail("Pedestrian sidestepped for a player approaching from behind.")
		return
	stagger_probe.global_position = Vector3(4.0, 0.0, -4.0)
	if bool(stagger_probe.call("react_to_player_approach", Vector3.ZERO, Vector3(0.0, 0.0, -5.0))):
		_fail("Pedestrian sidestepped for a player outside the forward avoidance corridor.")
		return
	if not stagger_probe.has_method("_get_contextual_greeting"):
		_fail("Pedestrian contextual dialogue helper is missing.")
		return
	var storm_greeting := str(stagger_probe.call("_get_contextual_greeting", false, "Гроза"))
	var rain_greeting := str(stagger_probe.call("_get_contextual_greeting", false, "Дождь"))
	var fog_greeting := str(stagger_probe.call("_get_contextual_greeting", false, "Туман"))
	var night_greeting := str(stagger_probe.call("_get_contextual_greeting", true, "Ясно"))
	var day_greeting := str(stagger_probe.call("_get_contextual_greeting", false, "Ясно"))
	if not storm_greeting.contains("побережью") or not rain_greeting.contains("скользкая") or not fog_greeting.contains("тумана") or not night_greeting.contains("К вечеру") or not day_greeting.contains("прогулки"):
		_fail("Pedestrian dialogue did not react correctly to storm, rain, fog, night and clear daytime conditions.")
		return
	if storm_greeting == rain_greeting or night_greeting == day_greeting:
		_fail("Pedestrian contextual dialogue collapsed distinct weather or time-of-day states.")
		return

	var context_player := PLAYER_SCRIPT.new() as CharacterBody3D
	context_player.hunger = 100.0
	context_player.thirst = 10.0
	context_player.health = 100.0
	var thirst_line := str(stagger_probe.call("_get_player_contextual_line", context_player))
	if not thirst_line.contains("возьми воды"):
		_fail("Pedestrian dialogue did not react to critical thirst.")
		context_player.free()
		return
	var integrated_thirst_lines: Array[String] = stagger_probe.call("get_dialogue_lines", context_player)
	if not integrated_thirst_lines.has(thirst_line):
		_fail("Player-aware dialogue helper output was not included in the resident conversation.")
		context_player.free()
		return
	context_player.thirst = 100.0
	context_player.hunger = 10.0
	var hunger_line := str(stagger_probe.call("_get_player_contextual_line", context_player))
	if not hunger_line.contains("перекусить"):
		_fail("Pedestrian dialogue did not react to critical hunger.")
		context_player.free()
		return
	context_player.hunger = 100.0
	context_player.health = 20.0
	var health_line := str(stagger_probe.call("_get_player_contextual_line", context_player))
	if not health_line.contains("восстановиться"):
		_fail("Pedestrian dialogue did not react to low player health.")
		context_player.free()
		return
	context_player.health = 100.0
	if has_node("/root/WantedSystem"):
		var previous_wanted_level := int(WantedSystem.wanted_level)
		WantedSystem.wanted_level = 1
		var wanted_line := str(stagger_probe.call("_get_player_contextual_line", context_player))
		WantedSystem.wanted_level = previous_wanted_level
		if not wanted_line.contains("лишнего внимания"):
			_fail("Pedestrian dialogue did not react to an active wanted level.")
			context_player.free()
			return
	if not str(stagger_probe.call("_get_player_contextual_line", context_player)).is_empty():
		_fail("Pedestrian dialogue produced a critical-status line for a healthy player with no wanted level.")
		context_player.free()
		return
	var generic_dialogue_actor := Node3D.new()
	var generic_actor_line := str(stagger_probe.call("_get_player_contextual_line", generic_dialogue_actor))
	if not generic_actor_line.is_empty():
		_fail("Pedestrian dialogue attempted to infer player needs from a generic scene actor.")
		generic_dialogue_actor.free()
		context_player.free()
		return
	if not stagger_probe.has_method("_set_actor_feedback"):
		_fail("Pedestrian interaction feedback guard is missing.")
		generic_dialogue_actor.free()
		context_player.free()
		return
	stagger_probe.call("_set_actor_feedback", generic_dialogue_actor, "Проверка", 5.0)
	if bool(stagger_probe.call("_has_player_status_property", generic_dialogue_actor, "status_message")) or bool(stagger_probe.call("_has_player_status_property", generic_dialogue_actor, "message_time")):
		_fail("Generic scene actors must not receive undeclared player-only feedback properties.")
		generic_dialogue_actor.free()
		context_player.free()
		return
	stagger_probe.call("_set_actor_feedback", context_player, "РАЗГОВОР: Тест", 5.0)
	if str(context_player.status_message) != "РАЗГОВОР: Тест" or not is_equal_approx(float(context_player.message_time), 5.0):
		_fail("Player interaction feedback was not delivered to actors that expose the expected properties.")
		generic_dialogue_actor.free()
		context_player.free()
		return
	generic_dialogue_actor.free()
	context_player.free()
	var near_visual_interval := float(stagger_probe.call("_get_visual_animation_interval_for_distance", 12.0))
	var mid_visual_interval := float(stagger_probe.call("_get_visual_animation_interval_for_distance", 42.0))
	var far_visual_interval := float(stagger_probe.call("_get_visual_animation_interval_for_distance", 90.0))
	if not is_equal_approx(near_visual_interval, 0.0) or not is_equal_approx(mid_visual_interval, 0.08) or not is_equal_approx(far_visual_interval, 0.16):
		_fail("Pedestrian facial animation LOD did not preserve close-up updates and reduce distant refreshes.")
		return
	stagger_probe.queue_free()
	if get_tree().get_nodes_in_group("side_activities").size() < 23:
		_fail("Expanded city contract board is missing new delivery activities.")
		return
	if get_tree().get_nodes_in_group("city_events").size() < 17:
		_fail("Expanded public city event network is incomplete.")
		return
	if get_tree().get_nodes_in_group("discoveries").size() < 13:
		_fail("Expanded island secret collection is incomplete.")
		return

	var traffic_car: Node3D
	for candidate in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(candidate) and _as_bool(candidate.get("traffic_mode")):
			traffic_car = candidate as Node3D
			break
	if traffic_car == null or not traffic_car.has_method("_is_pedestrian_ahead"):
		_fail("Traffic pedestrian-yield logic is missing.")
		return
	if not traffic_car.has_method("_get_vehicle_visual_interval_for_distance"):
		_fail("Distance-based vehicle visual LOD helper is missing.")
		return
	var near_vehicle_visual := float(traffic_car.call("_get_vehicle_visual_interval_for_distance", 20.0))
	var mid_vehicle_visual := float(traffic_car.call("_get_vehicle_visual_interval_for_distance", 55.0))
	var far_vehicle_visual := float(traffic_car.call("_get_vehicle_visual_interval_for_distance", 110.0))
	if not is_equal_approx(near_vehicle_visual, 0.0) or not is_equal_approx(mid_vehicle_visual, 0.08) or not is_equal_approx(far_vehicle_visual, 0.16):
		_fail("Vehicle wheel animation LOD did not preserve close-up detail and reduce distant updates.")
		return
	if not traffic_car.has_method("_calculate_vehicle_follow_speed"):
		_fail("Adaptive traffic following speed calculation is missing.")
		return
	var close_follow_speed := float(traffic_car.call("_calculate_vehicle_follow_speed", 4.0, 0.0, 8.0, 9.0))
	var open_follow_speed := float(traffic_car.call("_calculate_vehicle_follow_speed", 14.0, 0.0, 8.0, 9.0))
	var moving_follow_speed := float(traffic_car.call("_calculate_vehicle_follow_speed", 14.0, 5.0, 8.0, 9.0))
	var wet_follow_speed := float(traffic_car.call("_calculate_vehicle_follow_speed", 8.0, 3.0, 8.0, 9.0, 0.5))
	var dry_follow_speed := float(traffic_car.call("_calculate_vehicle_follow_speed", 8.0, 3.0, 8.0, 9.0, 1.0))
	if close_follow_speed < 0.0 or close_follow_speed >= open_follow_speed or moving_follow_speed < open_follow_speed or moving_follow_speed > 9.0 or wet_follow_speed >= dry_follow_speed:
		_fail("Adaptive traffic following did not preserve wet-road spacing, slow for a close stopped vehicle, or respect the speed limit.")
		return
	if not traffic_car.has_method("_get_traffic_stop_approach_speed") or not traffic_car.has_method("_get_traffic_stop_dwell_duration"):
		_fail("Bus stop approach and dwell helpers are missing.")
		return
	traffic_car.set("traffic_vehicle_type", "bus")
	var bus_far_approach := float(traffic_car.call("_get_traffic_stop_approach_speed", 30.0, 12.0, 18.0))
	var bus_near_approach := float(traffic_car.call("_get_traffic_stop_approach_speed", 7.0, 12.0, 18.0))
	var bus_dwell := float(traffic_car.call("_get_traffic_stop_dwell_duration"))
	var bus_arrival_radius := float(traffic_car.call("_get_traffic_stop_arrival_radius"))
	if bus_far_approach > 18.0 or bus_near_approach >= bus_far_approach or bus_near_approach < 0.0 or bus_dwell <= 4.5 or bus_arrival_radius <= 0.0:
		_fail("Bus did not smoothly reduce speed near a stop or use its dedicated dwell time.")
		return
	traffic_car.set("traffic_vehicle_type", "car")
	var car_dwell := float(traffic_car.call("_get_traffic_stop_dwell_duration"))
	var car_arrival_radius := float(traffic_car.call("_get_traffic_stop_arrival_radius"))
	if not is_equal_approx(car_dwell, 4.5) or car_arrival_radius <= bus_arrival_radius:
		_fail("Regular traffic stop behavior changed while adding dedicated bus stop timing.")
		return
	if not traffic_car.has_method("_get_traffic_signal_approach_speed") or not traffic_car.has_method("_get_cached_traffic_signal_distance"):
		_fail("Gradual red-light approach helpers are missing.")
		return
	var signal_far_approach := float(traffic_car.call("_get_traffic_signal_approach_speed", 32.0, 14.0, 20.0))
	var signal_near_approach := float(traffic_car.call("_get_traffic_signal_approach_speed", 8.0, 14.0, 20.0))
	var signal_at_line_approach := float(traffic_car.call("_get_traffic_signal_approach_speed", 2.0, 14.0, 20.0))
	var signal_unbounded_approach := float(traffic_car.call("_get_traffic_signal_approach_speed", 100.0, 14.0, 20.0))
	var signal_wet_approach := float(traffic_car.call("_get_traffic_signal_approach_speed", 8.0, 14.0, 20.0, 0.5))
	var signal_dry_approach := float(traffic_car.call("_get_traffic_signal_approach_speed", 8.0, 14.0, 20.0, 1.0))
	if signal_far_approach > 20.0 or signal_near_approach >= signal_far_approach or signal_at_line_approach != 0.0 or not is_equal_approx(signal_unbounded_approach, 20.0) or signal_wet_approach >= signal_dry_approach:
		_fail("Vehicles did not progressively brake for a red light, adapt to wet-road grip, or respect the road speed limit.")
		return
	var test_pedestrian := Node3D.new()
	test_pedestrian.name = "TrafficYieldTestPedestrian"
	test_pedestrian.add_to_group("pedestrians")
	var test_direction := -traffic_car.global_basis.z
	world.add_child(test_pedestrian)
	test_pedestrian.global_position = traffic_car.global_position + test_direction * 4.0
	traffic_car.set("_pedestrian_scan_timer", 0.0)
	if not _as_bool(traffic_car.call("_is_pedestrian_ahead", test_direction)):
		_fail("Traffic did not detect a pedestrian directly ahead.")
		test_pedestrian.queue_free()
		return
	test_pedestrian.queue_free()
	await get_tree().process_frame
	if not _as_bool(traffic_car.call("_is_pedestrian_ahead", test_direction)):
		_fail("Traffic pedestrian detection cache did not retain its short valid result.")
		return
	traffic_car.set("_pedestrian_scan_timer", 0.0)
	if _as_bool(traffic_car.call("_is_pedestrian_ahead", test_direction)):
		_fail("Traffic pedestrian detection cache did not refresh after its timer expired.")
		return
	var test_traffic_obstacle := Node3D.new()
	test_traffic_obstacle.name = "TrafficVehicleCacheTestObstacle"
	test_traffic_obstacle.add_to_group("vehicles")
	world.add_child(test_traffic_obstacle)
	test_traffic_obstacle.global_position = traffic_car.global_position + test_direction * 5.0
	traffic_car.set("_vehicle_scan_timer", 0.0)
	if not _as_bool(traffic_car.call("_is_vehicle_ahead", test_direction)):
		_fail("Traffic did not detect another vehicle directly ahead.")
		test_traffic_obstacle.remove_from_group("vehicles")
		test_traffic_obstacle.queue_free()
		return
	if not _as_bool(traffic_car.call("_is_vehicle_ahead", test_direction)):
		_fail("Traffic vehicle detection cache did not retain a still-valid obstacle.")
		test_traffic_obstacle.remove_from_group("vehicles")
		test_traffic_obstacle.queue_free()
		return
	test_traffic_obstacle.global_position = traffic_car.global_position + Vector3(-test_direction.z, 0.0, test_direction.x) * 5.0
	if _as_bool(traffic_car.call("_is_vehicle_ahead", test_direction)):
		_fail("Traffic vehicle cache did not revalidate an obstacle that moved out of the lane.")
		test_traffic_obstacle.remove_from_group("vehicles")
		test_traffic_obstacle.queue_free()
		return
	test_traffic_obstacle.global_position = traffic_car.global_position + test_direction * 5.0
	# The previous scan cached an empty lane; expire that short negative cache before testing a new obstacle.
	traffic_car.set("_vehicle_scan_timer", 0.0)
	if not _as_bool(traffic_car.call("_is_vehicle_ahead", test_direction)):
		_fail("Traffic vehicle cache did not recognize the obstacle after it returned to the lane.")
		test_traffic_obstacle.remove_from_group("vehicles")
		test_traffic_obstacle.queue_free()
		return
	test_traffic_obstacle.remove_from_group("vehicles")
	if _as_bool(traffic_car.call("_is_vehicle_ahead", test_direction)):
		_fail("Traffic vehicle cache retained an obstacle after it left the vehicles group.")
		test_traffic_obstacle.queue_free()
		return
	test_traffic_obstacle.queue_free()
	traffic_car.set("_vehicle_scan_timer", 0.0)
	if _as_bool(traffic_car.call("_is_vehicle_ahead", test_direction)):
		_fail("Traffic vehicle detection cache did not refresh after its timer expired.")
		return
	await get_tree().process_frame

	var test_police := CharacterBody3D.new()
	test_police.name = "EmergencyYieldTestPolice"
	test_police.add_to_group("police_units")
	test_police.set_script(POLICE_SCRIPT)
	world.add_child(test_police)
	test_police.global_position = traffic_car.global_position - test_direction * 8.0
	test_police.rotation.y = traffic_car.rotation.y
	if not _as_bool(traffic_car.call("_is_emergency_vehicle_behind", test_direction)):
		_fail("Traffic did not detect an approaching police response vehicle.")
		test_police.queue_free()
		return
	var emergency_distance := float(traffic_car.call("_get_emergency_vehicle_behind_distance", test_direction))
	var initial_search_radius := float(test_police.call("_get_search_radius", 0.0))
	var mid_search_radius := float(test_police.call("_get_search_radius", 8.0))
	var final_search_radius := float(test_police.call("_get_search_radius", 16.0))
	var extended_search_radius := float(test_police.call("_get_search_radius", 40.0))
	if not is_equal_approx(initial_search_radius, 7.0) or mid_search_radius <= initial_search_radius or not is_equal_approx(final_search_radius, 22.0) or not is_equal_approx(extended_search_radius, 22.0):
		_fail("Police search area did not expand progressively or exceeded its safe radius.")
		test_police.queue_free()
		return
	var distant_siren_mix: Vector2 = test_police.call("_get_siren_mix", 80.0, -8.0)
	var nearby_siren_mix: Vector2 = test_police.call("_get_siren_mix", 12.0, 8.0)
	var receding_siren_mix: Vector2 = test_police.call("_get_siren_mix", 12.0, -8.0)
	if nearby_siren_mix.x <= distant_siren_mix.x or nearby_siren_mix.y <= receding_siren_mix.y:
		_fail("Police siren did not adapt volume and pitch to patrol distance.")
		test_police.queue_free()
		return
	if not is_equal_approx(emergency_distance, 8.0):
		_fail("Traffic did not measure the nearest emergency vehicle distance correctly.")
		test_police.queue_free()
		return
	var near_yield_speed := float(traffic_car.call("_get_emergency_yield_speed", 3.0))
	var far_yield_speed := float(traffic_car.call("_get_emergency_yield_speed", 17.0))
	if near_yield_speed >= far_yield_speed or near_yield_speed > 1.2 or far_yield_speed > 3.3:
		_fail("Traffic did not progressively slow more for a closer emergency vehicle.")
		test_police.queue_free()
		return
	test_police.call("_set_response_state", "SEARCH")
	if _as_bool(test_police.call("are_emergency_lights_active")):
		_fail("Police emergency lightbar stayed active after leaving pursuit.")
		test_police.queue_free()
		return
	test_police.call("_set_response_state", "PURSUIT")
	if not _as_bool(test_police.call("are_emergency_lights_active")):
		_fail("Police emergency lightbar did not reactivate during pursuit.")
		test_police.queue_free()
		return
	var red_beacon := test_police.get_node_or_null("RedBeaconGlow") as OmniLight3D
	var blue_beacon := test_police.get_node_or_null("BlueBeaconGlow") as OmniLight3D
	if red_beacon == null or blue_beacon == null or red_beacon.shadow_enabled or blue_beacon.shadow_enabled:
		_fail("Police emergency light spill nodes are missing or use costly dynamic shadows.")
		test_police.queue_free()
		return
	test_police.call("_update_lights", 0.1)
	if red_beacon.light_energy <= 0.0 and blue_beacon.light_energy <= 0.0:
		_fail("Police emergency lightbar does not illuminate the nearby environment.")
		test_police.queue_free()
		return
	test_police.call("_set_response_state", "SEARCH")
	test_police.call("_update_lights", 0.1)
	if red_beacon.light_energy > 0.0 or blue_beacon.light_energy > 0.0:
		_fail("Police beacon light spill remained active outside pursuit.")
		test_police.queue_free()
		return
	test_police.call("_set_response_state", "PURSUIT")
	test_police.call("_set_response_state", "SEARCH")
	if _as_bool(traffic_car.call("_is_emergency_vehicle_behind", test_direction)):
		_fail("Traffic yielded to a police unit that was no longer pursuing.")
		test_police.queue_free()
		return
	if float(traffic_car.call("_get_emergency_vehicle_behind_distance", test_direction)) >= 0.0:
		_fail("Traffic retained an emergency distance after the patrol left pursuit.")
		test_police.queue_free()
		return
	# Resume pursuit before checking pedestrian yielding; the preceding assertions intentionally tested SEARCH mode.
	test_police.call("_set_response_state", "PURSUIT")
	var yield_test_pedestrian := get_tree().get_nodes_in_group("pedestrians")[0]
	(yield_test_pedestrian as Node3D).global_position = test_police.global_position + (-test_police.global_basis.z * 6.0)
	if (yield_test_pedestrian as Node3D).has_method("get_emergency_yield_direction"):
		if (yield_test_pedestrian as Node3D).call("get_emergency_yield_direction").length_squared() < 0.5:
			_fail("Pedestrians did not detect an approaching police response vehicle.")
			test_police.queue_free()
			return
	test_police.call("_set_response_state", "SEARCH")
	if (yield_test_pedestrian as Node3D).has_method("get_emergency_yield_direction") and (yield_test_pedestrian as Node3D).call("get_emergency_yield_direction").length_squared() > 0.01:
		_fail("Pedestrians reacted to a patrol that was no longer pursuing.")
		test_police.queue_free()
		return
	test_police.queue_free()
	await get_tree().process_frame

	var schedule_probe := PEDESTRIAN_SCRIPT.new() as CharacterBody3D
	schedule_probe.set("occupation", "курьер")
	if not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 8.0 / 24.0)), 1.12) or not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 14.0 / 24.0)), 0.94) or not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 18.0 / 24.0)), 1.08):
		_fail("Courier daily routine did not apply its morning, midday and evening pace.")
		schedule_probe.free()
		return
	schedule_probe.set("occupation", "студент")
	if not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 8.0 / 24.0)), 1.10) or not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 12.0 / 24.0)), 0.88):
		_fail("Student daily routine did not distinguish commute and class hours.")
		schedule_probe.free()
		return
	schedule_probe.set("occupation", "турист")
	if not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 13.0 / 24.0)), 1.12) or not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 22.0 / 24.0)), 0.82):
		_fail("Tourist daily routine did not prioritize daytime activity.")
		schedule_probe.free()
		return
	schedule_probe.set("occupation", "местный житель")
	if not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", -1.0 / 24.0)), 0.86) or not is_equal_approx(float(schedule_probe.call("_get_daily_schedule_speed", 12.0 / 24.0)), 1.0):
		_fail("Default resident routine did not wrap the day clock or preserve daytime pace.")
		schedule_probe.free()
		return
	schedule_probe.free()
	var cached_crowd_agent: Node = get_tree().get_nodes_in_group("pedestrians")[0]
	var crossing_signal: Node3D
	for candidate_signal in get_tree().get_nodes_in_group("traffic_signals"):
		if is_instance_valid(candidate_signal):
			crossing_signal = candidate_signal as Node3D
			break
	if crossing_signal == null or not cached_crowd_agent.has_method("_is_crossing_signal_blocked"):
		_fail("Pedestrian traffic-signal crossing logic is missing.")
		return
	if not cached_crowd_agent.has_method("_is_crossing_signal_in_path"):
		_fail("Pedestrian crossing path filter is missing.")
		return
	var saved_crossing_position: Vector3 = cached_crowd_agent.global_position
	cached_crowd_agent.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, 4.0)
	var signal_ahead := _as_bool(cached_crowd_agent.call("_is_crossing_signal_in_path", crossing_signal.global_position, Vector3.FORWARD))
	cached_crowd_agent.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, -4.0)
	var signal_behind := _as_bool(cached_crowd_agent.call("_is_crossing_signal_in_path", crossing_signal.global_position, Vector3.FORWARD))
	cached_crowd_agent.global_position = crossing_signal.global_position + Vector3(7.0, 0.0, 0.0)
	var signal_off_path := _as_bool(cached_crowd_agent.call("_is_crossing_signal_in_path", crossing_signal.global_position, Vector3.FORWARD))
	cached_crowd_agent.global_position = saved_crossing_position
	if not signal_ahead or signal_behind or signal_off_path:
		_fail("Pedestrians were blocked by signals behind them or outside their walking path.")
		return
	if not cached_crowd_agent.has_method("_get_crossing_stop_deceleration"):
		_fail("Pedestrian crossing braking helper is missing.")
		return
	var saved_walk_speed := float(cached_crowd_agent.get("walk_speed"))
	var normal_crossing_brake := float(cached_crowd_agent.call("_get_crossing_stop_deceleration"))
	cached_crowd_agent.set("walk_speed", 0.5)
	var slow_crossing_brake := float(cached_crowd_agent.call("_get_crossing_stop_deceleration"))
	cached_crowd_agent.set("walk_speed", saved_walk_speed)
	if normal_crossing_brake <= slow_crossing_brake or slow_crossing_brake < 2.0:
		_fail("Pedestrian crossing braking did not scale safely with walking speed.")
		return
	if crossing_signal.find_child("PedestrianSignalHousing", true, false) == null or crossing_signal.find_child("PedestrianWalk_X", true, false) == null or crossing_signal.find_child("PedestrianWalk_Z", true, false) == null or not crossing_signal.has_method("is_pedestrian_crossing_allowed"):
		_fail("Dedicated pedestrian crossing signal indicators are missing.")
		return
	if crossing_signal.find_child("PedestrianSignalCountdown_X", true, false) == null or crossing_signal.find_child("PedestrianSignalCountdown_Z", true, false) == null or not crossing_signal.has_method("get_seconds_to_phase_change") or not crossing_signal.has_method("get_pedestrian_signal_text"):
		_fail("Pedestrian crossing countdown displays are missing.")
		return
	cached_crowd_agent.set("_crossing_signal_scan_timer", 0.0)
	cached_crowd_agent.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, 4.0)
	cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3.FORWARD)
	var cached_crossings: Array = cached_crowd_agent.get("_cached_crossing_signals")
	if not cached_crossings.has(crossing_signal):
		_fail("Pedestrian did not cache the nearby crossing signal.")
		return

	# Keep compatibility with older signal nodes that expose only is_red_for_direction().
	var legacy_signal := LegacyTrafficSignal.new()
	legacy_signal.red = true
	add_child(legacy_signal)
	# Place the compatibility probe directly ahead of the pedestrian, independent of world layout.
	legacy_signal.global_position = cached_crowd_agent.global_position + Vector3(0.0, 0.0, -4.0)
	legacy_signal.add_to_group("traffic_signals")
	if not _as_bool(cached_crowd_agent.call("_is_crossing_signal_in_path", legacy_signal.global_position, Vector3.FORWARD)):
		_fail("Legacy traffic-signal regression probe was not placed on the pedestrian path.")
		legacy_signal.queue_free()
		return
	cached_crowd_agent.set("_crossing_signal_scan_timer", 0.0)
	var legacy_red_blocks := _as_bool(cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3.FORWARD))
	legacy_signal.red = false
	cached_crowd_agent.set("_crossing_signal_scan_timer", 0.0)
	var legacy_green_blocks := _as_bool(cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3.FORWARD))
	if not legacy_red_blocks or legacy_green_blocks:
		_fail("Legacy traffic-signal fallback must stop pedestrians only for a red direction.")
		legacy_signal.queue_free()
		return
	legacy_signal.queue_free()
	await get_tree().process_frame
	cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3.FORWARD)
	var cached_crossings_after: Array = cached_crowd_agent.get("_cached_crossing_signals")
	if cached_crossings_after.size() != cached_crossings.size():
		_fail("Pedestrian crossing cache changed during its valid interval.")
		return
	var saved_traffic_position := traffic_car.global_position
	traffic_car.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, 5.0)
	var signal_test_direction := Vector3(0.0, 0.0, -1.0)
	traffic_car.set("_traffic_signal_scan_timer", 0.0)
	traffic_car.call("_is_red_light_ahead", signal_test_direction)
	if traffic_car.get("_cached_traffic_signal") != crossing_signal:
		_fail("Traffic did not cache the nearest signal ahead.")
		traffic_car.global_position = saved_traffic_position
		return
	traffic_car.call("_is_red_light_ahead", signal_test_direction)
	if traffic_car.get("_cached_traffic_signal") != crossing_signal:
		_fail("Traffic signal cache did not retain the nearest valid signal.")
		traffic_car.global_position = saved_traffic_position
		return
	traffic_car.set("_traffic_signal_scan_timer", 0.0)
	traffic_car.call("_is_red_light_ahead", signal_test_direction)
	if traffic_car.get("_cached_traffic_signal") != crossing_signal:
		_fail("Traffic signal cache did not refresh after its timer expired.")
		traffic_car.global_position = saved_traffic_position
		return
	traffic_car.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, 0.5)
	traffic_car.set("_traffic_signal_scan_timer", 0.0)
	traffic_car.call("_is_red_light_ahead", signal_test_direction)
	if traffic_car.get("_cached_traffic_signal") != crossing_signal:
		_fail("Traffic failed to cache a signal immediately ahead.")
		traffic_car.global_position = saved_traffic_position
		return
	traffic_car.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, -0.5)
	traffic_car.call("_is_red_light_ahead", signal_test_direction)
	if traffic_car.get("_cached_traffic_signal") == crossing_signal:
		_fail("Traffic kept using a signal after passing its stop line.")
		traffic_car.global_position = saved_traffic_position
		return
	traffic_car.global_position = saved_traffic_position
	if float(crossing_signal.call("get_seconds_to_phase_change")) <= 0.0:
		_fail("Traffic signal phase countdown must remain positive.")
		return
	var saved_cycle_duration := float(crossing_signal.get("cycle_duration"))
	var saved_signal_clock := float(crossing_signal.get("_clock"))
	crossing_signal.set("cycle_duration", 0.0)
	crossing_signal.set("_clock", 0.1)
	if float(crossing_signal.call("get_seconds_to_phase_change")) <= 0.0 or not _as_bool(crossing_signal.call("_is_vehicle_phase_active")):
		_fail("Traffic signal timing did not recover safely from a zero-length cycle.")
		crossing_signal.set("cycle_duration", saved_cycle_duration)
		crossing_signal.set("_clock", saved_signal_clock)
		return
	crossing_signal.set("cycle_duration", saved_cycle_duration)
	crossing_signal.set("_clock", saved_signal_clock)
	var countdown_label := crossing_signal.find_child("PedestrianSignalCountdown_X", true, false) as Label3D
	var previous_countdown_text := countdown_label.text
	var signal_clock := float(crossing_signal.get("_clock"))
	crossing_signal.set("_clock", fposmod(signal_clock + 1.1, float(crossing_signal.get("cycle_duration"))))
	crossing_signal.call("_update_phase")
	if countdown_label.text == previous_countdown_text:
		_fail("Pedestrian countdown display did not refresh when its displayed second changed.")
		return
	crossing_signal.set("_clock", signal_clock)
	crossing_signal.call("_update_phase")
	var countdown_label_z := crossing_signal.find_child("PedestrianSignalCountdown_Z", true, false) as Label3D
	var cycle_length := float(crossing_signal.get("cycle_duration"))
	crossing_signal.set("_clock", 1.0)
	crossing_signal.call("_update_phase")
	if not countdown_label.text.begins_with("WAIT ") or countdown_label.modulate.r <= countdown_label.modulate.g:
		_fail("Pedestrian WAIT countdown did not use a red visual state.")
		return
	if not countdown_label_z.text.begins_with("WALK ") or countdown_label_z.modulate.g <= countdown_label_z.modulate.r:
		_fail("Pedestrian WALK countdown did not use a green visual state.")
		return
	crossing_signal.set("_clock", cycle_length * 0.5 + 1.0)
	crossing_signal.call("_update_phase")
	if not countdown_label.text.begins_with("WALK ") or countdown_label.modulate.g <= countdown_label.modulate.r:
		_fail("Pedestrian countdown did not switch to green when its crossing became safe.")
		return
	if not countdown_label_z.text.begins_with("WAIT ") or countdown_label_z.modulate.r <= countdown_label_z.modulate.g:
		_fail("Pedestrian countdown did not switch to red when its crossing became unsafe.")
		return
	# During each all-red clearance, only one pedestrian direction may walk.
	crossing_signal.set("_clock", cycle_length * 0.46)
	crossing_signal.call("_update_phase")
	if not countdown_label.text.begins_with("WALK ") or not countdown_label_z.text.begins_with("WAIT "):
		_fail("First all-red clearance did not grant exactly one pedestrian crossing direction.")
		return
	crossing_signal.set("_clock", cycle_length * 0.96)
	crossing_signal.call("_update_phase")
	if not countdown_label_z.text.begins_with("WALK ") or not countdown_label.text.begins_with("WAIT "):
		_fail("Second all-red clearance did not grant exactly one pedestrian crossing direction.")
		return
	# Sweep the complete cycle, including both clearance windows, to catch conflicting WALK indications.
	for sample_index in range(0, 240):
		var sample_clock := cycle_length * float(sample_index) / 240.0
		crossing_signal.set("_clock", sample_clock)
		crossing_signal.call("_update_phase")
		var walk_x := _as_bool(crossing_signal.call("is_pedestrian_crossing_allowed", Vector3.RIGHT))
		var walk_z := _as_bool(crossing_signal.call("is_pedestrian_crossing_allowed", Vector3.FORWARD))
		if walk_x and walk_z:
			_fail("Pedestrian signal granted WALK to both crossing directions during the cycle sweep.")
			return
		if _as_bool(crossing_signal.call("_is_vehicle_phase_active")):
			var green_axis := str(crossing_signal.get("_green_axis"))
			if (green_axis == "x" and walk_x) or (green_axis == "z" and walk_z):
				_fail("Pedestrian signal allowed a crossing parallel to active vehicle traffic.")
				return
	# Exercise the pedestrian stop/go decision against one deterministic live signal.
	# Pin the cache to this signal so nearby intersections cannot make the result flaky.
	var saved_agent_crossing_position: Vector3 = cached_crowd_agent.global_position
	var saved_agent_crossing_cache: Array = cached_crowd_agent.get("_cached_crossing_signals").duplicate()
	var saved_agent_scan_timer := float(cached_crowd_agent.get("_crossing_signal_scan_timer"))
	var saved_agent_scan_position: Vector3 = cached_crowd_agent.get("_crossing_signal_scan_position")
	cached_crowd_agent.global_position = crossing_signal.global_position + Vector3(0.0, 0.0, 4.0)
	cached_crowd_agent.set("_cached_crossing_signals", [crossing_signal])
	cached_crowd_agent.set("_crossing_signal_scan_position", cached_crowd_agent.global_position)
	cached_crowd_agent.set("_crossing_signal_scan_timer", 10.0)
	crossing_signal.set("_clock", 1.0)
	crossing_signal.call("_update_phase")
	if _as_bool(cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3.FORWARD)):
		_fail("Pedestrian stopped despite a WALK signal for its crossing direction.")
		cached_crowd_agent.global_position = saved_agent_crossing_position
		cached_crowd_agent.set("_cached_crossing_signals", saved_agent_crossing_cache)
		cached_crowd_agent.set("_crossing_signal_scan_timer", saved_agent_scan_timer)
		cached_crowd_agent.set("_crossing_signal_scan_position", saved_agent_scan_position)
		crossing_signal.set("_clock", signal_clock)
		crossing_signal.call("_update_phase")
		return
	crossing_signal.set("_clock", cycle_length * 0.5 + 1.0)
	crossing_signal.call("_update_phase")
	if not _as_bool(cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3.FORWARD)):
		_fail("Pedestrian entered a crossing while its signal showed WAIT.")
		cached_crowd_agent.global_position = saved_agent_crossing_position
		cached_crowd_agent.set("_cached_crossing_signals", saved_agent_crossing_cache)
		cached_crowd_agent.set("_crossing_signal_scan_timer", saved_agent_scan_timer)
		cached_crowd_agent.set("_crossing_signal_scan_position", saved_agent_scan_position)
		crossing_signal.set("_clock", signal_clock)
		crossing_signal.call("_update_phase")
		return
	cached_crowd_agent.global_position = saved_agent_crossing_position
	cached_crowd_agent.set("_cached_crossing_signals", saved_agent_crossing_cache)
	cached_crowd_agent.set("_crossing_signal_scan_timer", saved_agent_scan_timer)
	cached_crowd_agent.set("_crossing_signal_scan_position", saved_agent_scan_position)
	crossing_signal.set("_clock", signal_clock)
	crossing_signal.call("_update_phase")
	var traffic_vehicle_probe := CharacterBody3D.new()
	traffic_vehicle_probe.set_script(load("res://scripts/vehicle.gd"))
	var crossing_offset := Vector3(1.3, 0.0, -4.0)
	if _as_bool(traffic_vehicle_probe.call("_is_pedestrian_in_vehicle_path", crossing_offset, Vector3.FORWARD, Vector3.FORWARD)):
		_fail("Traffic unnecessarily treated a pedestrian walking parallel along the sidewalk as crossing its path.")
		traffic_vehicle_probe.free()
		return
	traffic_vehicle_probe.position = Vector3.ZERO
	var nearby_pedestrian_probe := CharacterBody3D.new()
	nearby_pedestrian_probe.position = Vector3(0.0, 0.0, 9.5)
	var distant_pedestrian_probe := CharacterBody3D.new()
	distant_pedestrian_probe.position = Vector3(0.0, 0.0, 10.5)
	if not _as_bool(traffic_vehicle_probe.call("_is_pedestrian_near_fast_vehicle", nearby_pedestrian_probe)):
		_fail("Fast-vehicle pedestrian scan ignored a nearby pedestrian inside its broadphase radius.")
		traffic_vehicle_probe.free()
		nearby_pedestrian_probe.free()
		distant_pedestrian_probe.free()
		return
	if _as_bool(traffic_vehicle_probe.call("_is_pedestrian_near_fast_vehicle", distant_pedestrian_probe)):
		_fail("Fast-vehicle pedestrian scan included a distant pedestrian outside its broadphase radius.")
		traffic_vehicle_probe.free()
		nearby_pedestrian_probe.free()
		distant_pedestrian_probe.free()
		return
	if _as_bool(traffic_vehicle_probe.call("_is_pedestrian_near_fast_vehicle", nearby_pedestrian_probe, 0.0)):
		_fail("Fast-vehicle pedestrian scan accepted a non-overlapping NPC with a zero radius.")
		traffic_vehicle_probe.free()
		nearby_pedestrian_probe.free()
		distant_pedestrian_probe.free()
		return
	nearby_pedestrian_probe.position = Vector3.ZERO
	if not _as_bool(traffic_vehicle_probe.call("_is_pedestrian_near_fast_vehicle", nearby_pedestrian_probe, 0.0)):
		_fail("Fast-vehicle pedestrian scan rejected an overlapping NPC with a zero radius.")
		traffic_vehicle_probe.free()
		nearby_pedestrian_probe.free()
		distant_pedestrian_probe.free()
		return
	nearby_pedestrian_probe.free()
	distant_pedestrian_probe.free()
	if not _as_bool(traffic_vehicle_probe.call("_is_pedestrian_in_vehicle_path", crossing_offset, Vector3.FORWARD, Vector3.RIGHT)):
		_fail("Traffic did not yield to a pedestrian moving across its path.")
		traffic_vehicle_probe.free()
		return
	if not _as_bool(traffic_vehicle_probe.call("_is_pedestrian_in_vehicle_path", crossing_offset, Vector3.FORWARD, Vector3.ZERO)):
		_fail("Traffic did not conservatively yield to a stationary pedestrian in its path.")
		traffic_vehicle_probe.free()
		return
	if _as_bool(traffic_vehicle_probe.call("_is_pedestrian_in_vehicle_path", Vector3(2.0, 0.0, -4.0), Vector3.FORWARD, Vector3.RIGHT)):
		_fail("Traffic treated a pedestrian outside its path corridor as a collision risk.")
		traffic_vehicle_probe.free()
		return
	var pedestrian_speed_far := float(traffic_vehicle_probe.call("_get_pedestrian_approach_speed", 20.0, 8.0, 9.0))
	var pedestrian_speed_near := float(traffic_vehicle_probe.call("_get_pedestrian_approach_speed", 4.0, 9.0, 9.0))
	var pedestrian_speed_at_buffer := float(traffic_vehicle_probe.call("_get_pedestrian_approach_speed", 2.0, 9.0, 9.0))
	var pedestrian_speed_wet := float(traffic_vehicle_probe.call("_get_pedestrian_approach_speed", 4.0, 9.0, 9.0, 0.5))
	if absf(pedestrian_speed_far - 9.0) > 0.01:
		_fail("Traffic slowed too early for a pedestrian far outside its stopping zone.")
		traffic_vehicle_probe.free()
		return
	if pedestrian_speed_near >= 9.0 or pedestrian_speed_near <= 0.0:
		_fail("Traffic did not progressively reduce speed while approaching a crossing pedestrian.")
		traffic_vehicle_probe.free()
		return
	if pedestrian_speed_at_buffer > 0.01:
		_fail("Traffic did not target a full stop at the pedestrian safety buffer.")
		traffic_vehicle_probe.free()
		return
	if pedestrian_speed_wet >= pedestrian_speed_near:
		_fail("Wet-road grip did not increase the caution of pedestrian approach braking.")
		traffic_vehicle_probe.free()
		return
	traffic_vehicle_probe.free()
	var saved_green_axis := str(crossing_signal.get("_green_axis"))
	var saved_pedestrian_position := (cached_crowd_agent as Node3D).global_position
	(cached_crowd_agent as Node3D).global_position = crossing_signal.global_position + Vector3(0, 0, 2)
	crossing_signal.set("_green_axis", "x")
	if not _as_bool(cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3(1, 0, 0))):
		_fail("Pedestrian crossed while same-axis traffic had a green signal.")
		return
	crossing_signal.set("_green_axis", "z")
	if _as_bool(cached_crowd_agent.call("_is_crossing_signal_blocked", Vector3(1, 0, 0))):
		_fail("Pedestrian did not accept a safe crossing phase.")
		return
	crossing_signal.set("_green_axis", saved_green_axis)
	(cached_crowd_agent as Node3D).global_position = saved_pedestrian_position
	var zero_duration_signal := Node3D.new()
	zero_duration_signal.name = "ZeroDurationSignalSafetyTest"
	zero_duration_signal.set_script(load("res://scripts/traffic_light.gd"))
	zero_duration_signal.set("cycle_duration", 0.0)
	world.add_child(zero_duration_signal)
	await get_tree().process_frame
	var safe_signal_countdown := float(zero_duration_signal.call("get_seconds_to_phase_change"))
	if not is_finite(safe_signal_countdown) or safe_signal_countdown <= 0.0:
		_fail("Traffic signal did not protect its phase timer from a zero-length cycle.")
		zero_duration_signal.queue_free()
		return
	if not str(zero_duration_signal.call("get_pedestrian_signal_text", Vector3.RIGHT)).begins_with("WALK ") and not str(zero_duration_signal.call("get_pedestrian_signal_text", Vector3.RIGHT)).begins_with("WAIT "):
		_fail("Traffic signal did not produce a valid pedestrian state with a safe cycle duration.")
		zero_duration_signal.queue_free()
		return
	zero_duration_signal.queue_free()
	await get_tree().process_frame
	if cached_crowd_agent.find_child("PedestrianArm_L", true, false) == null or cached_crowd_agent.find_child("PedestrianLeg_R", true, false) == null or cached_crowd_agent.find_child("PedestrianShoe_L", true, false) == null or cached_crowd_agent.find_child("PedestrianHair", true, false) == null or cached_crowd_agent.find_child("PedestrianCollar", true, false) == null:
		_fail("Pedestrian limb, clothing, hair or collar geometry is missing.")
	var pedestrian_shoes: Array = cached_crowd_agent.get("_shoe_nodes")
	if pedestrian_shoes.size() != 2:
		_fail("Pedestrian footwear gait animation nodes are missing.")
		return
	if cached_crowd_agent.find_child("PedestrianEye_L", true, false) == null or cached_crowd_agent.find_child("PedestrianEye_R", true, false) == null or cached_crowd_agent.find_child("PedestrianNose", true, false) == null or cached_crowd_agent.find_child("PedestrianMouth", true, false) == null or cached_crowd_agent.find_child("PedestrianEar_L", true, false) == null or cached_crowd_agent.find_child("PedestrianEyebrow_R", true, false) == null:
		_fail("Pedestrian face details are incomplete.")
		return
	if not cached_crowd_agent.has_method("get_animation_state") or str(cached_crowd_agent.call("get_animation_state")) not in ["idle", "walk", "talk"]:
		_fail("Pedestrian idle, walking and conversation animation state is missing.")
		return
	if not cached_crowd_agent.has_method("_update_mouth_animation") or not cached_crowd_agent.get("_mouth_node") is MeshInstance3D:
		_fail("Pedestrian conversation mouth animation is missing.")
		return
	var old_animation_state := str(cached_crowd_agent.get("_animation_state"))
	var old_idle_clock := float(cached_crowd_agent.get("_idle_clock"))
	cached_crowd_agent.set("_animation_state", "talk")
	# Use a non-zero speaking-animation phase so the test is deterministic.
	cached_crowd_agent.set("_idle_clock", 0.2)
	cached_crowd_agent.call("_update_mouth_animation", 0.1)
	if float((cached_crowd_agent.get("_mouth_node") as MeshInstance3D).scale.y) <= 1.0:
		_fail("Pedestrian mouth did not animate during conversation.")
		return
	cached_crowd_agent.set("_animation_state", old_animation_state)
	cached_crowd_agent.set("_idle_clock", old_idle_clock)
	if not cached_crowd_agent.has_method("_calculate_crowd_avoidance") or not cached_crowd_agent.has_method("_get_crowd_avoidance"):
		_fail("Pedestrian crowd avoidance optimization is missing.")
		return
	var has_player_headlights := false
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(vehicle) and not _as_bool(vehicle.get("traffic_mode")) and vehicle.has_node("FunctionalHeadlight"):
			has_player_headlights = true
			break
	if not has_player_headlights:
		_fail("Player-driven vehicle headlights were not created.")
		return
	var detailed_car: Node3D
	var vehicle_detail_counts := {"vehicles": 0, "player": 0, "windshield": 0, "left_mirror": 0, "right_mirror": 0, "hub": 0}
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(vehicle):
			continue
		vehicle_detail_counts["vehicles"] += 1
		var candidate := vehicle as Node3D
		var is_player_vehicle := not _as_bool(candidate.get("traffic_mode"))
		if is_player_vehicle:
			vehicle_detail_counts["player"] += 1
		var has_windshield := candidate.find_child("FrontWindshield", true, false) != null
		var has_left_mirror := candidate.find_child("SideMirror_Left", true, false) != null
		var has_right_mirror := candidate.find_child("SideMirror_Right", true, false) != null
		var has_side_mirror := has_left_mirror and has_right_mirror
		var has_wheel_hub := candidate.find_child("WheelHub_00", true, false) != null
		if has_windshield:
			vehicle_detail_counts["windshield"] += 1
		if has_left_mirror:
			vehicle_detail_counts["left_mirror"] += 1
		if has_right_mirror:
			vehicle_detail_counts["right_mirror"] += 1
		if has_wheel_hub:
			vehicle_detail_counts["hub"] += 1
		if is_player_vehicle and has_windshield and has_side_mirror and has_wheel_hub:
			detailed_car = candidate
			break
	if detailed_car == null:
		print("VEHICLE DETAIL DIAGNOSTICS: ", vehicle_detail_counts)
		_fail("No player coupe contains the expected windshield, mirror and wheel-hub details.")
		return
	if detailed_car.find_child("ExhaustPipe_Left", true, false) == null or detailed_car.find_child("ExhaustPipe_Right", true, false) == null or detailed_car.find_child("VehicleExhaust", true, false) == null:
		_fail("Player coupe exhaust pipes or exhaust particle effect are missing.")
		return
	var nitro_flames: Array = detailed_car.get("_nitro_flame_nodes")
	if nitro_flames.size() != 2 or detailed_car.find_child("NitroGlow", true, false) == null:
		_fail("Dual nitro exhaust flames or boost glow are missing.")
		return
	detailed_car.call("_update_nitro_visuals", true)
	var all_nitro_active := true
	for flame in nitro_flames:
		all_nitro_active = all_nitro_active and _as_bool(flame.emitting)
	if not all_nitro_active or not _as_bool(detailed_car.get("_nitro_light").visible):
		_fail("Nitro boost did not activate exhaust flames and rear glow.")
		return
	detailed_car.call("_update_nitro_visuals", false)
	if _as_bool(detailed_car.get("_nitro_light").visible):
		_fail("Nitro glow did not switch off after boost.")
		return
	if detailed_car.find_child("RegistrationPlate_Front", true, false) == null or detailed_car.find_child("RegistrationPlate_Rear", true, false) == null or detailed_car.find_child("RegistrationText_Front", true, false) == null or detailed_car.find_child("RegistrationText_Rear", true, false) == null:
		_fail("Vehicle front/rear registration plate details are missing.")
		return
	for cockpit_part in ["CockpitDashboard", "CockpitSteeringWheel", "CockpitRearViewMirror", "CockpitDriverSeat"]:
		if detailed_car.find_child(cockpit_part, true, false) == null:
			_fail("Player coupe cockpit part is missing: " + cockpit_part)
			return
	var has_detailed_interior := false
	for building in get_tree().get_nodes_in_group("buildings"):
		if is_instance_valid(building) and building.find_child("ReceptionMonitor", true, false) != null:
			has_detailed_interior = true
			break
	if not has_detailed_interior:
		_fail("Public building interior furnishing details are missing.")
		return
	var test_car: Node3D
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(vehicle) and not _as_bool(vehicle.get("traffic_mode")):
			test_car = vehicle
			break
	var weather_controller := get_tree().get_nodes_in_group("weather_controller")[0]
	weather_controller.set("_day_clock", 0.9)
	test_car.set("entered", true)
	test_car.call("refresh_headlights")
	if not _as_bool(test_car.get("_headlights_last_state")):
		_fail("Headlight state cache did not record the night transition.")
		return
	var headlight_nodes: Array = test_car.get("_headlight_nodes")
	var visible_headlight_count := 0
	for headlight in headlight_nodes:
		if headlight.visible:
			visible_headlight_count += 1
	if visible_headlight_count < 2:
		_fail("Headlights did not switch on during the night.")
		return
	weather_controller.set("_day_clock", 0.3)
	test_car.call("refresh_headlights")
	if _as_bool(test_car.get("_headlights_last_state")):
		_fail("Headlight state cache did not record the daytime transition.")
		return
	for headlight in headlight_nodes:
		if headlight.visible:
			_fail("Headlights remained visible after the daytime transition.")
			return
	weather_controller.set("_day_clock", 0.9)
	test_car.call("refresh_headlights")
	weather_controller.set("_weather_mode", "rain")
	if float(test_car.call("_get_weather_grip")) >= 1.0:
		_fail("Rain did not reduce vehicle grip.")
		return
	weather_controller.set("_weather_mode", "clear")
	if not is_equal_approx(float(test_car.call("_get_weather_grip")), 1.0):
		_fail("Dry weather did not restore normal vehicle grip.")
		return
	weather_controller.set("_weather_mode", "storm")
	weather_controller.call("_apply_weather")
	var storm_text := str(weather_controller.call("get_weather_text"))
	var storm_boat := get_node_or_null("Main/ViceCoastSpeedboat") as Node3D
	if not _as_bool(weather_controller.call("is_storming")) or not storm_text.begins_with("Гроза") or not _as_bool(weather_controller.get("_rain").emitting):
		_fail("Thunderstorm weather state, text or rainfall did not activate.")
		return
	if float(test_car.call("_get_weather_grip")) >= 0.65 or storm_boat == null or float(storm_boat.call("_get_weather_grip")) >= 0.85:
		_fail("Thunderstorm did not reduce road and watercraft grip.")
		return
	weather_controller.set("_lightning_clock", 0.01)
	weather_controller.call("_update_storm_effects", 0.02)
	if not _as_bool(weather_controller.call("is_lightning_flash_active")):
		_fail("Thunderstorm lightning flash did not trigger.")
		return
	weather_controller.set("_weather_mode", "clear")
	weather_controller.call("_apply_weather")
	var brake_lamps: Array = test_car.get("_brake_lamp_nodes")
	if brake_lamps.size() != 2:
		_fail("Vehicle brake lamps were not created.")
		return
	test_car.call("_update_brake_lights", true)
	if not _as_bool(test_car.call("are_brake_lights_on")):
		_fail("Brake lamps did not brighten during braking.")
		return
	test_car.call("_update_brake_lights", false)
	if _as_bool(test_car.call("are_brake_lights_on")):
		_fail("Brake lamps did not return to normal brightness.")
		return
	test_car.call("set_turn_indicator", -1)
	if int(test_car.call("get_turn_indicator_mode")) != -1 or int(test_car.call("_get_effective_indicator_mode", 0.0)) != -1:
		_fail("Manual left indicator did not override neutral steering input.")
		return
	test_car.call("set_turn_indicator", 1)
	if int(test_car.call("get_turn_indicator_mode")) != 1 or int(test_car.call("_get_effective_indicator_mode", -0.5)) != 1:
		_fail("Manual right indicator did not override automatic steering direction.")
		return
	test_car.call("set_turn_indicator", 1)
	if int(test_car.call("get_turn_indicator_mode")) != 0 or int(test_car.call("_get_effective_indicator_mode", 0.0)) != 0:
		_fail("Tapping the active turn indicator did not switch it off.")
		return
	test_car.call("set_turn_indicator", -1)
	if _as_bool(test_car.call("set_turn_indicator", 2)) or int(test_car.call("get_turn_indicator_mode")) != -1:
		_fail("Invalid turn indicator mode was accepted or changed the active signal.")
		return
	var lighting_state: Dictionary = test_car.call("get_lighting_state")
	test_car.call("set_hazard_lights", true)
	if not _as_bool(test_car.call("get_hazard_lights_enabled")) or int(test_car.call("get_turn_indicator_mode")) != 0:
		_fail("Hazard lights did not activate or clear the individual turn signal.")
		return
	test_car.call("_update_turn_signals", true, true, 0.1)
	lighting_state = test_car.call("get_lighting_state")
	if not _as_bool(lighting_state.get("left_indicator", false)) or not _as_bool(lighting_state.get("right_indicator", false)):
		_fail("Hazard lights did not activate both indicator sides.")
		return
	test_car.call("set_hazard_lights", false)
	test_car.set("traffic_mode", true)
	if _as_bool(test_car.call("set_hazard_lights", true)) or _as_bool(test_car.call("get_hazard_lights_enabled")):
		_fail("Traffic-controlled vehicles accepted a manual hazard-light override.")
		return
	test_car.set("traffic_mode", false)
	if _as_bool(test_car.call("get_hazard_lights_enabled")):
		_fail("Hazard lights did not switch off.")
		return
	test_car.call("set_turn_indicator", -1)
	if _as_bool(test_car.call("get_hazard_lights_enabled")):
		_fail("Selecting an individual turn signal did not disable hazard mode.")
		return
	test_car.call("set_turn_indicator", 0)
	test_car.call("set_turn_indicator", -1)
	test_car.call("_update_turn_signals", true, false, 0.1)
	lighting_state = test_car.call("get_lighting_state")
	if not _as_bool(lighting_state.get("left_indicator", false)) or _as_bool(lighting_state.get("right_indicator", false)):
		_fail("Left turn indicator state was not set correctly.")
		return
	test_car.call("_update_turn_signals", false, true, 0.1)
	lighting_state = test_car.call("get_lighting_state")
	if _as_bool(lighting_state.get("left_indicator", false)) or not _as_bool(lighting_state.get("right_indicator", false)):
		_fail("Right turn indicator state was not set correctly.")
		return
	test_car.call("_update_turn_signals", false, false, 0.1)
	test_car.call("_update_reverse_lights", true)
	lighting_state = test_car.call("get_lighting_state")
	if not _as_bool(lighting_state.get("reverse", false)):
		_fail("Reverse lights did not activate.")
		return
	test_car.call("_update_reverse_lights", false)
	if not _as_bool(test_car.call("honk")) or _as_bool(test_car.call("honk")):
		_fail("Vehicle horn did not play or its cooldown did not prevent rapid repeats.")
		return
	test_car.call("set_nitro_charge", 42.0)
	test_car.call("set_nitro_enabled", true)
	if not is_equal_approx(float(test_car.call("get_nitro_charge")), 42.0):
		_fail("Nitro charge setter did not preserve the selected charge.")
		return
	if not _as_bool(test_car.get("nitro_enabled")):
		_fail("Nitro toggle did not enable boost mode.")
		return
	test_car.call("set_nitro_charge", 0.0)
	if _as_bool(test_car.get("nitro_enabled")) or _as_bool(test_car.call("is_nitro_active")):
		_fail("Empty nitro tank did not disable boost mode.")
		return
	test_car.call("set_nitro_charge", 100.0)
	test_car.set("entered", false)
	test_car.call("_process", 0.5)
	for headlight in headlight_nodes:
		if headlight.visible:
			_fail("Headlights remained on after leaving the driver's seat.")
			return
	var pedestrian_test: Node3D
	for candidate in get_tree().get_nodes_in_group("pedestrians"):
		if is_instance_valid(candidate):
			pedestrian_test = candidate as Node3D
			break
	if pedestrian_test == null:
		_fail("Pedestrian safety test could not find a resident.")
		return
	var dialogue_lines: Array = pedestrian_test.call("get_dialogue_lines")
	if dialogue_lines.size() < 6:
		_fail("Resident dialogue did not include enough contextual lines.")
		return
	var has_personal_context := false
	for dialogue_line in dialogue_lines:
		if str(dialogue_line).contains(str(pedestrian_test.get("district_name"))) or str(dialogue_line).contains(str(pedestrian_test.get("occupation"))):
			has_personal_context = true
			break
	if not has_personal_context:
		_fail("Resident dialogue did not reference the resident's district or occupation.")
		return
	var original_pedestrian_position := pedestrian_test.global_position
	var original_car_position := test_car.global_position
	var original_car_speed := float(test_car.get("speed"))
	pedestrian_test.global_position = Vector3(4001.5, 0.0, 4000.0)
	test_car.global_position = Vector3(4000.0, 0.0, 4000.0)
	test_car.set("speed", 8.0)
	var vehicle_avoidance: Vector3 = pedestrian_test.call("_calculate_crowd_avoidance")
	if vehicle_avoidance.x <= 0.2:
		_fail("Pedestrian did not move away from a nearby moving vehicle.")
		return
	pedestrian_test.global_position = original_pedestrian_position
	test_car.global_position = original_car_position
	test_car.set("speed", original_car_speed)
	var player := get_node_or_null("Main/Player") as CharacterBody3D
	if player == null:
		_fail("Player character is missing from the world.")
		return
	if not InputMap.has_action("jump") or not player.has_method("request_jump"):
		_fail("Keyboard or mobile jump input is not registered.")
		return
	player.call("request_jump")
	if not _as_bool(player.get("_jump_requested")):
		_fail("Mobile jump input did not queue a jump for the player.")
		return
	player.set("_jump_requested", false)
	var expected_camera_sensitivity := 0.0035 * clampf(float(GameSave.settings.get("camera_sensitivity", 1.0)), 0.3, 2.0)
	if not is_equal_approx(float(player.get("look_sensitivity")), expected_camera_sensitivity):
		_fail("Saved camera sensitivity was not applied to the player controls.")
		return
	player.global_position = Vector3(0, -13, 30)
	player.call("_physics_process", 0.016)
	if player.global_position.y < -12.0:
		_fail("Falling below the world did not recover the player.")
		return
	var boat := get_node_or_null("Main/ViceCoastSpeedboat") as Node3D
	if boat == null or not boat.has_method("interact"):
		_fail("Drivable east-coast speedboat is missing.")
		return
	var boat_wakes: Array = boat.get("_wake_emitters")
	if boat_wakes.size() != 2 or boat.get_node_or_null("BoatBowSpray") == null or boat.get_node_or_null("DeckRail_1") == null:
		_fail("Speedboat wake, bow spray or deck rail details were not created.")
		return
	var boat_status: Dictionary = boat.call("get_status_data")
	if int(boat_status.get("fuel_percent", -1)) != 100 or int(boat_status.get("condition_percent", -1)) != 100:
		_fail("Speedboat dashboard status did not report fuel and hull condition.")
		return
	boat.set_durability(10.0)
	var visible_hull_marks := 0
	for mark in boat.get("_damage_marks"):
		if is_instance_valid(mark) and mark.visible:
			visible_hull_marks += 1
	if visible_hull_marks < 3:
		_fail("Severe speedboat hull damage did not appear visually.")
		return
	boat.repair()
	for mark in boat.get("_damage_marks"):
		if is_instance_valid(mark) and mark.visible:
			_fail("Speedboat repair did not clear visual hull damage.")
			return
	if not _as_bool(boat.call("honk")) or _as_bool(boat.call("honk")):
		_fail("Speedboat horn did not play or its cooldown did not prevent rapid repeats.")
		return
	boat.call("interact", player)
	player.set_mobile_direction(Vector2(0, -1))
	boat.call("_physics_process", 0.1)
	if float(boat.get("speed")) <= 0.0 or player.current_vehicle != boat:
		_fail("Speedboat did not accept player driving input.")
		return
	boat.set("speed", 12.0)
	boat.call("_update_wake_effects")
	var active_wake_count := 0
	for wake in boat.get("_wake_emitters"):
		if is_instance_valid(wake) and wake.emitting:
			active_wake_count += 1
	if active_wake_count != 2 or not _as_bool(boat.get("_bow_spray").emitting):
		_fail("Speedboat wake and bow spray did not activate at cruising speed.")
		return
	boat.set("speed", 0.0)
	boat.call("_update_wake_effects")
	if _as_bool(boat.get("_bow_spray").emitting):
		_fail("Speedboat bow spray remained active after stopping.")
		return
	boat.call("interact", player)
	player.set_mobile_direction(Vector2.ZERO)
	if player.current_vehicle != null or player.global_position.x > 142.1:
		_fail("Speedboat exit did not return the player to the nearby shore.")
		return
	var boat_saved_position := Vector3(118.0, 0.2, 42.0)
	boat.global_position = boat_saved_position
	boat.fuel = 63.0
	boat.durability = 81.0
	var boat_data: Dictionary = boat.call("get_save_data")
	boat.global_position = Vector3(149.0, 0.16, 28.0)
	boat.fuel = 100.0
	boat.durability = 100.0
	boat.call("apply_save_data", boat_data)
	if boat.global_position.distance_to(boat_saved_position) > 0.01 or not is_equal_approx(float(boat.fuel), 63.0) or not is_equal_approx(float(boat.durability), 81.0):
		_fail("Speedboat position, fuel and durability did not survive save-state restoration.")
		return
	boat.global_position = Vector3(149.0, 0.16, 28.0)
	boat.fuel = 100.0
	boat.set_durability(34.0)
	boat.call("repair")
	if not is_equal_approx(float(boat.durability), 100.0):
		_fail("Speedboat repair did not restore hull condition.")
		return
	boat.durability = 100.0
	if get_tree().get_nodes_in_group("buildings").size() < 8:
		_fail("Enterable buildings and exit points were not created.")
		return
	if get_tree().get_nodes_in_group("mission_points").size() < 20:
		_fail("The expanded main story mission chain is incomplete.")
		return
	var migration_slot := ""
	for slot in GameSave.list_slots():
		if not _as_bool(slot.get("exists", false)):
			migration_slot = str(slot.get("id", ""))
			break
	if migration_slot.is_empty() or not GameSave.create_new_game(migration_slot):
		_fail("Could not create an isolated save for story migration testing.")
		return
	var stats_start_position := player.global_position
	world.set("_runtime_stats", {"play_seconds": 0.0, "walking_distance_m": 0.0, "driving_distance_m": 0.0, "total_distance_m": 0.0})
	world.set("_stats_last_position", stats_start_position)
	world.set("_stats_last_position_valid", true)
	player.global_position = stats_start_position + Vector3(3.0, 0.0, 4.0)
	world.call("_update_world_statistics", 2.5)
	var balance_before_stats := int(GameSave.load_game_state(migration_slot).get("money", 0))
	world.set("_last_money_balance", balance_before_stats)
	var credited_state: Dictionary = GameSave.load_game_state(migration_slot)
	credited_state["money"] = balance_before_stats + 300
	GameSave.save_game_state(credited_state, migration_slot)
	world.call("_update_world_statistics", 0.5)
	var debited_state: Dictionary = GameSave.load_game_state(migration_slot)
	debited_state["money"] = balance_before_stats + 250
	GameSave.save_game_state(debited_state, migration_slot)
	world.call("_update_world_statistics", 0.5)
	var reset_balance_state: Dictionary = GameSave.load_game_state(migration_slot)
	reset_balance_state["money"] = balance_before_stats
	GameSave.save_game_state(reset_balance_state, migration_slot)
	world.set("_last_money_balance", balance_before_stats)
	var tracked_stats: Dictionary = world.get("_runtime_stats")
	if not is_equal_approx(float(tracked_stats.get("walking_distance_m", 0.0)), 5.0) or not is_equal_approx(float(tracked_stats.get("total_distance_m", 0.0)), 5.0) or not is_equal_approx(float(tracked_stats.get("play_seconds", 0.0)), 3.5) or int(tracked_stats.get("money_earned", 0)) != 300 or int(tracked_stats.get("money_spent", 0)) != 50 or int(tracked_stats.get("transactions_count", 0)) != 2:
		_fail("World statistics did not track walking distance and play time.")
		return
	player.global_position = stats_start_position
	world.set("_stats_last_position", stats_start_position)
	world.call("_save_current_state")
	var saved_stats_state: Dictionary = GameSave.load_game_state(migration_slot)
	if not is_equal_approx(float(saved_stats_state.get("world_stats", {}).get("walking_distance_m", 0.0)), 5.0):
		_fail("World statistics were not persisted in the active save slot.")
		return
	var legacy_state: Dictionary = GameSave.load_game_state(migration_slot)
	legacy_state["mission_states"] = {"harbor_shift": "completed"}
	legacy_state["active_mission"] = ""
	legacy_state["watercraft_state"] = boat.call("get_save_data")
	if not GameSave.save_game_state(legacy_state, migration_slot):
		_fail("Could not prepare completed first-chapter save.")
		return
	GameSave.profile["last_slot"] = migration_slot
	GameSave.save_profile()
	var lighthouse_secret: Area3D
	for discovery in get_tree().get_nodes_in_group("discoveries"):
		if is_instance_valid(discovery) and str(discovery.get("discovery_id")) == "Секрет маяка":
			lighthouse_secret = discovery as Area3D
			break
	if lighthouse_secret == null:
		_fail("Lighthouse discovery was not created.")
		return
	var resident: Node3D
	for pedestrian in get_tree().get_nodes_in_group("pedestrians"):
		if is_instance_valid(pedestrian):
			resident = pedestrian as Node3D
			break
	if resident == null:
		_fail("No resident is available for the contact system test.")
		return
	var original_hunger := float(player.get("hunger"))
	var original_thirst := float(player.get("thirst"))
	var original_health := float(player.get("health"))
	player.set("thirst", 10.0)
	if not resident.call("get_dialogue_lines", player).has("Ты выглядишь уставшим. Загляни в магазин или кафе и возьми воды."):
		_fail("Resident dialogue did not react to the player's low hydration.")
		return
	player.set("thirst", 100.0)
	player.set("hunger", 10.0)
	if not resident.call("get_dialogue_lines", player).has("Давно не ел? В кафе неподалёку можно перекусить."):
		_fail("Resident dialogue did not react to the player's low hunger.")
		return
	player.set("hunger", 100.0)
	player.set("health", 20.0)
	if not resident.call("get_dialogue_lines", player).has("Побереги себя. После такой прогулки стоит найти безопасное место и восстановиться."):
		_fail("Resident dialogue did not react to the player's low health.")
		return
	player.set("health", original_health)
	if has_node("/root/WantedSystem"):
		var original_resident_wanted_level := int(WantedSystem.wanted_level)
		WantedSystem.wanted_level = 1
		if not resident.call("get_dialogue_lines", player).has("По городу говорят о недавнем происшествии. Лучше пока не привлекать лишнего внимания."):
			WantedSystem.wanted_level = original_resident_wanted_level
			_fail("Integrated resident conversation did not react to an active wanted level.")
			return
		WantedSystem.wanted_level = original_resident_wanted_level
	player.set("hunger", original_hunger)
	player.set("thirst", original_thirst)
	resident.call("interact", player)
	var contact_state: Dictionary = GameSave.load_game_state(migration_slot)
	var first_contact_records: Array = contact_state.get("resident_contacts", [])
	if int(contact_state.get("reputation", 0)) != 1 or contact_state.get("known_residents", []).size() != 1 or first_contact_records.size() != 1 or not first_contact_records[0] is Dictionary or str(first_contact_records[0].get("id", "")) != str(resident.get("resident_id")) or int(first_contact_records[0].get("conversations", 0)) != 1 or not _as_bool(contact_state.get("achievements", {}).get("first_contact", false)):
		_fail("First resident conversation did not persist its structured contact, reputation and achievement.")
		return
	var contact_money := int(contact_state.get("money", 0))
	var contact_achievement_count: int = contact_state.get("achievement_history", []).size()
	resident.call("interact", player)
	contact_state = GameSave.load_game_state(migration_slot)
	var repeated_contact_records: Array = contact_state.get("resident_contacts", [])
	if int(contact_state.get("reputation", 0)) != 1 or contact_state.get("known_residents", []).size() != 1 or repeated_contact_records.size() != 1 or not repeated_contact_records[0] is Dictionary or int(repeated_contact_records[0].get("conversations", 0)) != 2 or int(contact_state.get("money", 0)) != contact_money or contact_state.get("achievement_history", []).size() != contact_achievement_count:
		_fail("Repeated resident conversation changed reputation/rewards or failed to persist the structured conversation count.")
		return
	world.hud.call("open_mission_journal")
	var journal_panel: Control = world.hud.get("shop_panel")
	if journal_panel == null or not _contains_label_text(journal_panel, "ДОВЕРИЕ: ЗНАКОМЫЙ  1/5") or not _contains_label_text(journal_panel, "РАЗГОВОРОВ: 2"):
		_fail("Mission journal did not display resident trust tier and saved conversation count.")
		return
	world.hud.call("_close_shop")
	var rapport_test_state := contact_state.duplicate(true)
	var resident_record: Dictionary = rapport_test_state.get("resident_contacts", [])[0].duplicate(true)
	var rapport_test_now := int(resident_record.get("last_rapport_unix", 0)) + 120
	var rapport_result: Dictionary = resident.call("_update_resident_relationship", rapport_test_state, rapport_test_now)
	var rapport_record: Dictionary = rapport_test_state.get("resident_contacts", [])[0]
	if int(rapport_result.get("rapport", 0)) != 2 or not _as_bool(rapport_result.get("rapport_gained", false)) or int(rapport_test_state.get("reputation", 0)) != 2 or int(rapport_record.get("conversations", 0)) != 3:
		_fail("Resident rapport did not increase after its persisted cooldown or update conversation history.")
		return
	var immediate_repeat: Dictionary = resident.call("_update_resident_relationship", rapport_test_state, rapport_test_now + 30)
	if _as_bool(immediate_repeat.get("rapport_gained", true)) or int(rapport_test_state.get("reputation", 0)) != 2:
		_fail("Resident rapport cooldown allowed rapid repeated interactions to farm reputation.")
		return
	var maximum_rapport := rapport_test_state.duplicate(true)
	var max_contact: Dictionary = maximum_rapport.get("resident_contacts", [])[0].duplicate(true)
	max_contact["rapport"] = 5
	maximum_rapport["resident_contacts"][0] = max_contact
	var capped_result: Dictionary = resident.call("_update_resident_relationship", maximum_rapport, rapport_test_now + 5000)
	if int(capped_result.get("rapport", 0)) != 5 or int(maximum_rapport.get("reputation", 0)) != 2:
		_fail("Resident rapport exceeded its five-level cap or kept granting reputation after max trust.")
		return
	var resident_achievement_probe: Dictionary = GameSave._default_state()
	var probe_contacts: Array = []
	var probe_known: Array = []
	for resident_index in range(5):
		var probe_id := "rapport_probe_%d" % resident_index
		probe_known.append(probe_id)
		probe_contacts.append({
			"id": probe_id,
			"name": "Тестовый житель %d" % resident_index,
			"rapport": 5 if resident_index == 0 else 3,
			"conversations": 4,
			"last_rapport_unix": 1000
		})
	resident_achievement_probe["known_residents"] = probe_known
	resident_achievement_probe["resident_contacts"] = probe_contacts
	var resident_progress: Dictionary = AchievementManager.get_progress_summary(resident_achievement_probe)
	if int(resident_progress.get("trusted_residents", 0)) != 5 or int(resident_progress.get("close_residents", 0)) != 1:
		_fail("Resident trust milestone progress did not count rapport tiers correctly.")
		return
	var resident_unlocked: Array[Dictionary] = AchievementManager.evaluate(resident_achievement_probe)
	if resident_unlocked.size() != 5 or not _as_bool(resident_achievement_probe.get("achievements", {}).get("first_contact", false)) or not _as_bool(resident_achievement_probe.get("achievements", {}).get("resident_five", false)) or not _as_bool(resident_achievement_probe.get("achievements", {}).get("trusted_neighbor", false)) or not _as_bool(resident_achievement_probe.get("achievements", {}).get("neighborhood_circle", false)) or not _as_bool(resident_achievement_probe.get("achievements", {}).get("local_guide", false)) or int(resident_achievement_probe.get("money", 0)) != 1405:
		_fail("Resident contact and trust achievements did not unlock their five milestones and rewards exactly.")
		return
	var secret_reward := int(lighthouse_secret.get("reward"))
	lighthouse_secret.call("_on_body_entered", player)
	var secret_state: Dictionary = GameSave.load_game_state(migration_slot)
	var secret_achievement_total := 0
	var secret_achievement_history: Array = secret_state.get("achievement_history", [])
	for achievement in secret_achievement_history:
		secret_achievement_total += int(achievement.get("reward", 0))
	if int(secret_state.get("money", 0)) != secret_reward + secret_achievement_total or not _as_bool(secret_state.get("discoveries", {}).get("Секрет маяка", false)) or secret_state.get("discovery_history", []).size() != 1 or not _as_bool(secret_state.get("achievements", {}).get("first_secret", false)):
		_fail("Secret reward or achievement payout was not saved correctly.")
		return
	var money_after_secret := int(secret_state.get("money", 0))
	var achievement_count_after_secret := secret_achievement_history.size()
	lighthouse_secret.call("_on_body_entered", player)
	secret_state = GameSave.load_game_state(migration_slot)
	if int(secret_state.get("money", 0)) != money_after_secret or secret_state.get("discovery_history", []).size() != 1 or secret_state.get("achievement_history", []).size() != achievement_count_after_secret:
		_fail("A discovered secret granted its reward or achievements more than once.")
		return
	world.call("_restore_saved_state")
	var migrated_state: Dictionary = GameSave.load_game_state(migration_slot)
	if not migrated_state.get("watercraft_state", {}) is Dictionary:
		_fail("Versioned save did not preserve the speedboat state dictionary.")
		return
	if str(migrated_state.get("active_mission", "")) != "promenade_night" or str(migrated_state.get("mission_states", {}).get("promenade_night", "")) != "active":
		_fail("Completed legacy story saves did not unlock the new chapter.")
		return
	var story_point := world.get_node_or_null("Mission_promenade_night")
	if story_point == null or not story_point.has_method("interact"):
		_fail("Active story objective is missing its interaction handler.")
		return
	var money_before_story := int(migrated_state.get("money", 0))
	var achievements_before_story: Array = migrated_state.get("achievement_history", [])
	var achievement_rewards_before_story := 0
	for achievement in achievements_before_story:
		achievement_rewards_before_story += int(achievement.get("reward", 0))
	player.global_position = Vector3(0.0, 1.2, 0.0)
	story_point.call("interact", player)
	var distant_state: Dictionary = GameSave.load_game_state(migration_slot)
	if str(distant_state.get("active_mission", "")) != "promenade_night" or int(distant_state.get("money", 0)) != money_before_story:
		_fail("Story objective completed without the player reaching its location.")
		return
	player.global_position = story_point.global_position + Vector3(0.0, 1.2, 0.0)
	story_point.call("interact", player)
	var progressed_state: Dictionary = GameSave.load_game_state(migration_slot)
	if str(progressed_state.get("active_mission", "")) != "palm_grove_witness" or str(progressed_state.get("mission_states", {}).get("promenade_night", "")) != "completed":
		_fail("Explicit story interaction did not complete the current objective and unlock the next one.")
		return
	var achievement_rewards_after_story := 0
	var achievements_after_story: Array = progressed_state.get("achievement_history", [])
	for achievement in achievements_after_story:
		achievement_rewards_after_story += int(achievement.get("reward", 0))
	if int(progressed_state.get("money", 0)) != money_before_story + 1650 + achievement_rewards_after_story - achievement_rewards_before_story or progressed_state.get("mission_history", []).size() != 1:
		_fail("Story reward, achievement reward or mission journal was not saved correctly.")
		return
	if world.hud == null or not world.hud.has_method("open_mission_journal"):
		_fail("Mobile story journal is not available from the HUD.")
		return
	if world.hud.get("pause_button") == null or world.hud.get("pause_overlay") == null:
		_fail("Mobile pause controls were not created.")
		return
	if int(world.hud.process_mode) != Node.PROCESS_MODE_ALWAYS:
		_fail("Pause HUD cannot receive input while the game tree is paused.")
		return
	var android_back_event := InputEventKey.new()
	android_back_event.keycode = KEY_ESCAPE
	android_back_event.pressed = true
	world.hud.call("_unhandled_input", android_back_event)
	if not get_tree().paused or not _as_bool(world.hud.get("pause_overlay").visible):
		_fail("Android back/Escape key did not open the pause menu.")
		return
	world.hud.call("_unhandled_input", android_back_event)
	if get_tree().paused or _as_bool(world.hud.get("pause_overlay").visible):
		_fail("Android back/Escape key did not resume the game.")
		return
	if AchievementManager.get_definitions().size() < 21:
		_fail("Expanded achievement catalogue is incomplete.")
		return
	var legacy_chapter_two := GameSave.load_game_state(migration_slot)
	legacy_chapter_two["mission_states"] = {
		"harbor_shift": "completed",
		"promenade_night": "completed",
		"marina_finale": "completed"
	}
	legacy_chapter_two["active_mission"] = ""
	GameSave.save_game_state(legacy_chapter_two, migration_slot)
	world.call("_restore_saved_state")
	var chapter_two_state: Dictionary = GameSave.load_game_state(migration_slot)
	var hotel_guest_point := world.get_node_or_null("Mission_hotel_guest")
	if str(chapter_two_state.get("active_mission", "")) != "hotel_guest" or hotel_guest_point == null or not hotel_guest_point.visible:
		_fail("Completed legacy first-chapter saves did not unlock and display chapter two.")
		return
	var money_after_story := int(progressed_state.get("money", 0))
	var achievement_count_after_story := achievements_after_story.size()
	story_point.call("interact", player)
	var duplicate_state: Dictionary = GameSave.load_game_state(migration_slot)
	if int(duplicate_state.get("money", 0)) != money_after_story or duplicate_state.get("mission_history", []).size() != 1 or duplicate_state.get("achievement_history", []).size() != achievement_count_after_story:
		_fail("Completed story objective paid its reward or achievements more than once.")
		return
	if hotel_guest_point.get("mission_steps").size() != 2:
		_fail("Investigation mission did not expose its two story stages.")
		return
	var hotel_step_positions: Array = hotel_guest_point.get("mission_step_positions")
	if hotel_step_positions.size() != 2:
		_fail("Investigation stages must define two world locations.")
		return
	var hotel_first_location: Vector3 = hotel_step_positions[0]
	var hotel_second_location: Vector3 = hotel_step_positions[1]
	if hotel_first_location.distance_to(hotel_second_location) < 10.0:
		_fail("Investigation stages must use distinct world locations.")
		return
	var chapter_two_money := int(chapter_two_state.get("money", 0))
	player.global_position = hotel_guest_point.global_position + Vector3(0.0, 1.2, 0.0)
	hotel_guest_point.call("interact", player)
	var first_stage_state: Dictionary = GameSave.load_game_state(migration_slot)
	if str(first_stage_state.get("active_mission", "")) != "hotel_guest" or int(first_stage_state.get("mission_objective_steps", {}).get("hotel_guest", 0)) != 1 or int(first_stage_state.get("money", 0)) != chapter_two_money:
		_fail("First investigation stage did not persist independently without paying the mission reward.")
		return
	if hotel_guest_point.global_position.distance_to(hotel_second_location) > 0.01:
		_fail("Mission marker did not move to the second investigation location.")
		return
	player.global_position = hotel_guest_point.global_position + Vector3(0.0, 1.2, 0.0)
	hotel_guest_point.call("interact", player)
	var second_stage_state: Dictionary = GameSave.load_game_state(migration_slot)
	if str(second_stage_state.get("active_mission", "")) != "market_receipt" or str(second_stage_state.get("mission_states", {}).get("hotel_guest", "")) != "completed" or int(second_stage_state.get("money", 0)) != chapter_two_money + 2200:
		_fail("Final investigation stage did not complete the mission and grant its reward exactly once.")
		return
	for mission_id in ["signal_trace", "coast_guard", "tower_records", "forest_relay", "port_shutdown"]:
		var chapter_three_point := world.get_node_or_null("Mission_" + mission_id)
		if chapter_three_point == null or chapter_three_point.get("mission_steps").size() != 2:
			_fail("Third story chapter is missing a multi-stage objective: " + mission_id)
			return
		var chapter_three_positions: Array = chapter_three_point.get("mission_step_positions")
		if chapter_three_positions.size() != 2:
			_fail("Third-chapter investigation stages lack two locations: " + mission_id)
			return
		var chapter_three_first: Vector3 = chapter_three_positions[0]
		var chapter_three_second: Vector3 = chapter_three_positions[1]
		if chapter_three_first.distance_to(chapter_three_second) < 10.0:
			_fail("Third-chapter investigation stages do not lead to distinct locations: " + mission_id)
			return
	var achievement_probe: Dictionary = second_stage_state.duplicate(true)
	var achievement_probe_missions: Dictionary = achievement_probe.get("mission_states", {})
	achievement_probe_missions["port_shutdown"] = "completed"
	achievement_probe["mission_states"] = achievement_probe_missions
	if int(AchievementManager.get_progress_summary(achievement_probe).get("chapter_three", 0)) != 1:
		_fail("Third chapter completion achievement progress was not calculated.")
		return
	var chapter_three_migration: Dictionary = second_stage_state.duplicate(true)
	var chapter_three_states: Dictionary = chapter_three_migration.get("mission_states", {})
	chapter_three_states["harbor_signal"] = "completed"
	chapter_three_states.erase("signal_trace")
	chapter_three_migration["mission_states"] = chapter_three_states
	chapter_three_migration["active_mission"] = ""
	if not GameSave.save_game_state(chapter_three_migration, migration_slot):
		_fail("Could not prepare legacy chapter-three migration test.")
		return
	world.call("_restore_saved_state")
	var chapter_three_loaded: Dictionary = GameSave.load_game_state(migration_slot)
	if str(chapter_three_loaded.get("active_mission", "")) != "signal_trace" or str(chapter_three_loaded.get("mission_states", {}).get("signal_trace", "")) != "active":
		_fail("Completed chapter-two saves did not unlock the third story chapter.")
		return
	var services: Dictionary = {}
	for service in get_tree().get_nodes_in_group("building_services"):
		services[str(service.get("service_type"))] = service
	if services.size() < 6:
		_fail("Hotel, diner, cafe and police services were not created.")
		return
	if get_tree().get_nodes_in_group("marina_services").size() != 2:
		_fail("Marina service markers were not registered for the map.")
		return
	var service_state: Dictionary = GameSave.load_game_state(migration_slot)
	service_state["money"] = 1000
	service_state["player_health"] = 45.0
	service_state["player_stamina"] = 15.0
	GameSave.save_game_state(service_state, migration_slot)
	player.health = 45.0
	player.stamina = 15.0
	services["rest"].call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if float(service_state.get("player_health", 0.0)) < 99.0 or float(service_state.get("player_stamina", 0.0)) < 99.0 or int(service_state.get("money", 0)) != 925:
		_fail("Hotel rest service did not restore needs and charge the correct price.")
		return
	service_state["player_health"] = 85.0
	service_state["player_stamina"] = 30.0
	GameSave.save_game_state(service_state, migration_slot)
	player.health = 85.0
	player.stamina = 30.0
	services["meal"].call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if float(service_state.get("player_health", 0.0)) < 95.0 or float(service_state.get("player_stamina", 0.0)) < 70.0 or int(service_state.get("money", 0)) != 897:
		_fail("Diner meal service did not apply its recovery and price.")
		return
	service_state["player_stamina"] = 40.0
	GameSave.save_game_state(service_state, migration_slot)
	player.stamina = 40.0
	services["coffee"].call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if float(service_state.get("player_stamina", 0.0)) < 75.0 or int(service_state.get("money", 0)) != 879:
		_fail("Cafe coffee service did not restore stamina and charge correctly.")
		return
	WantedSystem.report_incident(45.0, "CI test")
	var active_police := get_tree().get_nodes_in_group("police_units")
	if active_police.size() < 2:
		_fail("Wanted level three did not dispatch multiple police units.")
		return
	var police_unit: Node = active_police[0]
	if not police_unit.has_method("get_response_state") or str(police_unit.call("get_response_state")) != "PURSUIT":
		_fail("Police unit did not enter pursuit mode.")
		return
	police_unit.call("_set_response_state", "SEARCH")
	if str(police_unit.call("get_response_state")) != "SEARCH":
		_fail("Police unit did not enter search mode after losing visual contact.")
		return
	police_unit.call("_set_response_state", "PURSUIT")
	player.current_vehicle = boat
	boat.speed = 7.0
	police_unit.call("_try_safe_stop", 3.0, 1.0)
	if float(police_unit.get("_capture_timer")) != 0.0:
		_fail("Police attempted to stop a moving vehicle unsafely.")
		return
	boat.speed = 0.0
	police_unit.call("_try_safe_stop", 3.0, 1.0)
	if not is_equal_approx(float(police_unit.get("_capture_timer")), 1.0):
		_fail("Police did not recognize a safely stopped vehicle.")
		return
	player.current_vehicle = null
	service_state = GameSave.load_game_state(migration_slot)
	service_state["wanted_state"] = WantedSystem.get_save_data()
	GameSave.save_game_state(service_state, migration_slot)
	services["police_fine"].call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if WantedSystem.wanted_level != 0 or int(service_state.get("money", 0)) != 129 or float(service_state.get("wanted_state", {}).get("heat", 1.0)) != 0.0:
		_fail("Police station fine service did not clear wanted level and save the payment.")
		return
	service_state = GameSave.load_game_state(migration_slot)
	service_state["inventory"] = [{"id": "repair_kit", "name": "Ремонтный набор"}]
	GameSave.save_game_state(service_state, migration_slot)
	player.current_vehicle = boat
	boat.set_durability(42.0)
	player.call("use_inventory_item", 0)
	service_state = GameSave.load_game_state(migration_slot)
	if float(boat.durability) < 99.0 or not service_state.get("inventory", []).is_empty() or float(service_state.get("watercraft_state", {}).get("durability", 0.0)) < 99.0:
		_fail("Repair kit did not atomically repair and save the speedboat.")
		return
	service_state["inventory"] = [{"id": "premium_fuel", "name": "Премиальное топливо"}]
	GameSave.save_game_state(service_state, migration_slot)
	boat.fuel = 35.0
	player.call("use_inventory_item", 0)
	service_state = GameSave.load_game_state(migration_slot)
	if float(boat.fuel) < 74.0 or not service_state.get("inventory", []).is_empty() or float(service_state.get("watercraft_state", {}).get("fuel", 0.0)) < 74.0:
		_fail("Premium fuel did not atomically refuel and save the speedboat.")
		return
	# Mixed consumables must apply every benefit while consuming only the selected entry.
	player.current_vehicle = null
	player.health = 60.0
	player.stamina = 50.0
	player.hunger = 40.0
	player.thirst = 30.0
	service_state = GameSave.load_game_state(migration_slot)
	service_state["player_health"] = 60.0
	service_state["player_stamina"] = 50.0
	service_state["player_hunger"] = 40.0
	service_state["player_thirst"] = 30.0
	service_state["inventory"] = [{"id": "sandwich", "name": "Сэндвич"}, {"id": "water", "name": "Вода"}]
	if not GameSave.save_game_state(service_state, migration_slot):
		_fail("Could not prepare the mixed-consumable inventory test.")
		return
	var sandwich_result := str(player.call("use_inventory_item", 0))
	service_state = GameSave.load_game_state(migration_slot)
	var remaining_consumables: Array = service_state.get("inventory", [])
	if not sandwich_result.begins_with("Использовано: Сэндвич") or not sandwich_result.contains("СЫТОСТЬ 75%") or not sandwich_result.contains("ВОДА 40%") or float(service_state.get("player_health", 0.0)) < 67.9 or float(service_state.get("player_stamina", 0.0)) < 74.9 or float(service_state.get("player_hunger", 0.0)) < 74.9 or float(service_state.get("player_thirst", 0.0)) < 39.9 or remaining_consumables.size() != 1 or str(remaining_consumables[0].get("id", "")) != "water":
		_fail("Sandwich use did not persist all recovery effects, feedback and the untouched remaining inventory item.")
		return
	player.health = float(service_state.get("player_health", 100.0))
	player.stamina = float(service_state.get("player_stamina", 100.0))
	player.hunger = float(service_state.get("player_hunger", 100.0))
	player.thirst = float(service_state.get("player_thirst", 100.0))
	service_state = GameSave.load_game_state(migration_slot)
	service_state["money"] = 2000
	GameSave.save_game_state(service_state, migration_slot)
	boat.fuel = 38.0
	boat.set_durability(55.0)
	player.global_position = Vector3(140.0, 1.2, 24.5)
	var marina_repair: Node = services.get("boat_repair") as Node
	var marina_refuel: Node = services.get("boat_refuel") as Node
	if marina_repair == null or marina_refuel == null:
		_fail("Marina repair and refuelling services were not created.")
		return
	marina_repair.call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if float(boat.durability) < 99.0 or int(service_state.get("money", 0)) != 1865 or float(service_state.get("watercraft_state", {}).get("durability", 0.0)) < 99.0:
		_fail("Marina boat repair service did not charge and save the repaired hull.")
		return
	marina_refuel.call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if float(boat.fuel) < 99.0 or int(service_state.get("money", 0)) != 1796 or float(service_state.get("watercraft_state", {}).get("fuel", 0.0)) < 99.0:
		_fail("Marina refuelling service did not charge and save the full tank.")
		return
	boat.fuel = 40.0
	service_state["money"] = 1
	GameSave.save_game_state(service_state, migration_slot)
	marina_refuel.call("interact", player)
	service_state = GameSave.load_game_state(migration_slot)
	if not is_equal_approx(float(boat.fuel), 40.0) or int(service_state.get("money", 0)) != 1:
		_fail("Unaffordable marina service changed the boat or charged the player.")
		return
	var garage_node: Node3D
	for candidate in get_tree().get_nodes_in_group("garages"):
		if is_instance_valid(candidate):
			garage_node = candidate as Node3D
			break
	if garage_node == null:
		_fail("Vehicle tuning garage was not created.")
		return
	service_state["money"] = 10000
	GameSave.save_game_state(service_state, migration_slot)
	garage_node.call("buy_vehicle", 1)
	var owned_car: Node3D
	for candidate in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(candidate) and str(candidate.get("owner_vehicle_id")) == "sunset_gt":
			owned_car = candidate as Node3D
			break
	if owned_car == null:
		_fail("Purchased personal car was not delivered to the garage.")
		return
	player.current_vehicle = owned_car
	garage_node.call("upgrade_nearby", player, "engine")
	garage_node.call("upgrade_nearby", player, "handling")
	garage_node.call("upgrade_nearby", player, "brakes")
	garage_node.call("upgrade_nearby", player, "tires")
	var upgrade_levels: Dictionary = owned_car.call("get_upgrade_data")
	service_state = GameSave.load_game_state(migration_slot)
	var saved_owned_states: Array = service_state.get("owned_vehicle_states", [])
	var found_saved_upgrades := false
	for saved_vehicle in saved_owned_states:
		if str(saved_vehicle.get("id", "")) == "sunset_gt":
			var saved_upgrades: Dictionary = saved_vehicle.get("upgrades", {})
			found_saved_upgrades = int(saved_upgrades.get("engine", 0)) == 1 and int(saved_upgrades.get("handling", 0)) == 1 and int(saved_upgrades.get("brakes", 0)) == 1 and int(saved_upgrades.get("tires", 0)) == 1
			break
	if int(upgrade_levels.get("engine", 0)) != 1 or int(upgrade_levels.get("handling", 0)) != 1 or int(upgrade_levels.get("brakes", 0)) != 1 or int(upgrade_levels.get("tires", 0)) != 1 or not found_saved_upgrades:
		_fail("Engine, handling and brake upgrades were not applied and persisted.")
		return
	if float(owned_car.call("get_tire_visual_width")) <= 1.0:
		_fail("Tire upgrade did not widen the vehicle wheel visuals.")
		return
	var visible_calipers := 0
	for caliper in owned_car.get("_brake_caliper_nodes"):
		if is_instance_valid(caliper) and caliper.visible:
			visible_calipers += 1
	if visible_calipers != 4:
		_fail("Brake upgrade did not reveal all four brake calipers.")
		return
	var paint_result := str(garage_node.call("paint_nearby", player, 1))
	if not paint_result.contains("нанесён") or str(owned_car.call("get_paint_id")) != "ocean_blue":
		_fail("Garage paint service did not apply the selected finish.")
		return
	var paint_state := GameSave.load_game_state()
	var paint_saved := false
	for paint_record in paint_state.get("owned_vehicle_states", []):
		if str(paint_record.get("id", "")) == str(owned_car.get("owner_vehicle_id")) and str(paint_record.get("paint_id", "")) == "ocean_blue":
			paint_saved = true
	if not paint_saved:
		_fail("Vehicle paint finish was not persisted.")
		return
	var garage_collection: Array[Dictionary] = garage_node.call("get_owned_vehicle_collection")
	if garage_collection.size() != 1:
		_fail("Garage collection did not return exactly the purchased personal vehicle.")
		return
	var collection_entry: Dictionary = garage_collection[0]
	var collection_upgrades: Dictionary = collection_entry.get("upgrades", {})
	if str(collection_entry.get("id", "")) != "sunset_gt" or str(collection_entry.get("name", "")) != "Sunset GT" or not bool(collection_entry.get("spawned", false)):
		_fail("Garage collection did not identify the owned and spawned vehicle.")
		return
	if str(collection_entry.get("paint_id", "")) != "ocean_blue" or int(collection_upgrades.get("engine", 0)) != 1 or int(collection_upgrades.get("tires", 0)) != 1:
		_fail("Garage collection summary did not expose persisted paint and upgrade levels.")
		return
	owned_car.set("fuel", 37.0)
	owned_car.set_durability(81.0)
	owned_car.call("set_damage_zone_data", {"front": 63.0, "rear": 94.0, "left": 88.0, "right": 72.0})
	owned_car.call("set_nitro_charge", 29.0)
	var live_garage_collection: Array[Dictionary] = garage_node.call("get_owned_vehicle_collection")
	var live_summary: Dictionary = live_garage_collection[0] if not live_garage_collection.is_empty() else {}
	var live_zones: Dictionary = live_summary.get("damage_zones", {})
	if live_garage_collection.size() != 1 or not is_equal_approx(float(live_summary.get("fuel", -1.0)), 37.0) or not is_equal_approx(float(live_summary.get("durability", -1.0)), 81.0) or not is_equal_approx(float(live_zones.get("front", -1.0)), 63.0) or not is_equal_approx(float(live_zones.get("right", -1.0)), 72.0) or not is_equal_approx(float(live_summary.get("nitro_charge", -1.0)), 29.0):
		_fail("Garage collection summary did not expose current spawned vehicle fuel, durability, localized damage and nitro charge.")
		return
	owned_car.call("set_damage_zone_data", {"front": 65.0, "rear": 100.0, "left": 100.0, "right": 84.0})
	var damage_zone_state: Dictionary = GameSave.load_game_state()
	garage_node.call("_store_vehicle_state", damage_zone_state, owned_car)
	if not GameSave.save_game_state(damage_zone_state):
		_fail("Localized vehicle damage zones could not be saved with the owned vehicle.")
		return
	var saved_zone_record: Dictionary = {}
	for saved_zone_vehicle in GameSave.load_game_state().get("owned_vehicle_states", []):
		if str(saved_zone_vehicle.get("id", "")) == str(owned_car.get("owner_vehicle_id")):
			saved_zone_record = saved_zone_vehicle.get("damage_zones", {})
			break
	if not is_equal_approx(float(saved_zone_record.get("front", 0.0)), 65.0) or not is_equal_approx(float(saved_zone_record.get("right", 0.0)), 84.0):
		_fail("Garage did not persist localized vehicle damage zone condition.")
		return
	owned_car.call("set_damage_zone_data", saved_zone_record)
	var restored_zone_data: Dictionary = owned_car.call("get_damage_zone_data")
	if not is_equal_approx(float(restored_zone_data.get("front", 0.0)), 65.0) or not is_equal_approx(float(restored_zone_data.get("right", 0.0)), 84.0):
		_fail("Owned vehicle did not restore its saved localized damage zones.")
		return
	owned_car.call("set_nitro_charge", 57.0)
	if not bool(world.call("_save_current_state")):
		_fail("World autosave could not persist the owned vehicle state.")
		return
	var world_saved_vehicle: Dictionary = {}
	for world_saved_record in GameSave.load_game_state(migration_slot).get("owned_vehicle_states", []):
		if str(world_saved_record.get("id", "")) == str(owned_car.get("owner_vehicle_id")):
			world_saved_vehicle = world_saved_record
			break
	var world_saved_zones: Dictionary = world_saved_vehicle.get("damage_zones", {})
	if not is_equal_approx(float(world_saved_zones.get("front", 0.0)), 65.0) or not is_equal_approx(float(world_saved_zones.get("right", 0.0)), 84.0) or str(world_saved_vehicle.get("paint_id", "")) != "ocean_blue" or not is_equal_approx(float(world_saved_vehicle.get("nitro_charge", -1.0)), 57.0):
		_fail("World autosave did not preserve vehicle damage zones, paint and nitro charge.")
		return
	# Inventory service items must save their vehicle changes in the same transaction as item removal.
	owned_car.set_durability(58.0)
	owned_car.call("set_damage_zone_data", {"front": 58.0, "rear": 100.0, "left": 100.0, "right": 84.0})
	var repair_item_state: Dictionary = GameSave.load_game_state(migration_slot)
	repair_item_state["inventory"] = [{"id": "repair_kit", "name": "Ремонтный набор"}]
	if not GameSave.save_game_state(repair_item_state, migration_slot):
		_fail("Could not prepare the owned-vehicle repair-kit persistence test.")
		return
	var previous_player_vehicle: Node3D = player.current_vehicle
	player.current_vehicle = owned_car
	var repair_item_result := str(player.call("use_inventory_item", 0))
	var repaired_item_state: Dictionary = GameSave.load_game_state(migration_slot)
	var repaired_item_record: Dictionary = {}
	for repaired_vehicle in repaired_item_state.get("owned_vehicle_states", []):
		if str(repaired_vehicle.get("id", "")) == str(owned_car.get("owner_vehicle_id")):
			repaired_item_record = repaired_vehicle
			break
	var repaired_item_zones: Dictionary = repaired_item_record.get("damage_zones", {})
	if not repair_item_result.begins_with("Использовано:") or not repaired_item_state.get("inventory", []).is_empty() or float(repaired_item_record.get("durability", 0.0)) < 99.5 or float(repaired_item_zones.get("front", 0.0)) < 99.5:
		_fail("Repair kit did not save its owned-vehicle repair together with inventory consumption.")
		return
	player.current_vehicle = previous_player_vehicle
	var upgraded_speed := float(owned_car.get("max_speed"))
	owned_car.call("repair")
	if not is_equal_approx(float(owned_car.get("max_speed")), upgraded_speed):
		_fail("Repair reset the installed engine upgrade.")
		return
	service_state["money"] = 0
	GameSave.save_game_state(service_state, migration_slot)
	garage_node.call("upgrade_nearby", player, "engine")
	var unchanged_levels: Dictionary = owned_car.call("get_upgrade_data")
	if int(unchanged_levels.get("engine", 0)) != 1:
		_fail("Unaffordable tuning changed the installed vehicle upgrades.")
		return
	service_state["money"] = 10000
	GameSave.save_game_state(service_state, migration_slot)
	for _level in range(2):
		garage_node.call("upgrade_nearby", player, "engine")
		garage_node.call("upgrade_nearby", player, "handling")
		garage_node.call("upgrade_nearby", player, "brakes")
	var maxed_levels: Dictionary = owned_car.call("get_upgrade_data")
	service_state = GameSave.load_game_state(migration_slot)
	if int(maxed_levels.get("engine", 0)) != 3 or int(maxed_levels.get("handling", 0)) != 3 or int(maxed_levels.get("brakes", 0)) != 3 or int(maxed_levels.get("tires", 0)) != 1 or not _as_bool(service_state.get("achievements", {}).get("master_tuner", false)):
		_fail("Fully upgraded vehicle did not unlock the master tuner achievement.")
		return
	# The six remaining engine/handling/brake upgrades cost $8,850; the master tuner milestone returns $400.
	if int(service_state.get("money", 0)) != 1550:
		_fail("Tuning costs or master tuner reward were not recorded correctly.")
		return
	player.current_vehicle = null
	# Exercise the same owned-vehicle respawn path used when a saved game is opened.
	owned_car.global_position = Vector3(24.0, 0.1, 31.0)
	owned_car.global_rotation = Vector3(0.0, 0.42, 0.0)
	owned_car.set_durability(72.0)
	owned_car.call("set_damage_zone_data", {"front": 41.0, "rear": 92.0, "left": 76.0, "right": 83.0})
	owned_car.set("fuel", 46.0)
	owned_car.call("apply_upgrades", {"engine": 2, "handling": 1, "brakes": 2, "tires": 1})
	owned_car.call("set_nitro_charge", 33.0)
	if not bool(world.call("_save_current_state")):
		_fail("Could not save the owned vehicle before the reload round-trip test.")
		return
	var expected_reload_position: Vector3 = owned_car.global_position
	var expected_reload_rotation: Vector3 = owned_car.global_rotation
	owned_car.queue_free()
	await get_tree().process_frame
	garage_node.call("spawn_owned_vehicles")
	var reloaded_owned_car: Node3D
	for reloaded_candidate in get_tree().get_nodes_in_group("vehicles"):
		if is_instance_valid(reloaded_candidate) and str(reloaded_candidate.get("owner_vehicle_id")) == "sunset_gt":
			reloaded_owned_car = reloaded_candidate as Node3D
			break
	if reloaded_owned_car == null:
		_fail("Owned vehicle was not respawned from its saved state after reload.")
		return
	var reloaded_zones: Dictionary = reloaded_owned_car.call("get_damage_zone_data")
	var reloaded_upgrades: Dictionary = reloaded_owned_car.call("get_upgrade_data")
	if reloaded_owned_car.global_position.distance_to(expected_reload_position) > 0.02 or reloaded_owned_car.global_rotation.distance_to(expected_reload_rotation) > 0.02 or not is_equal_approx(float(reloaded_owned_car.get("durability")), 72.0) or not is_equal_approx(float(reloaded_zones.get("front", 0.0)), 41.0) or not is_equal_approx(float(reloaded_zones.get("rear", 0.0)), 92.0) or not is_equal_approx(float(reloaded_zones.get("left", 0.0)), 76.0) or not is_equal_approx(float(reloaded_zones.get("right", 0.0)), 83.0) or not is_equal_approx(float(reloaded_owned_car.get("fuel")), 46.0) or int(reloaded_upgrades.get("engine", 0)) != 2 or int(reloaded_upgrades.get("handling", 0)) != 1 or int(reloaded_upgrades.get("brakes", 0)) != 2 or int(reloaded_upgrades.get("tires", 0)) != 1 or str(reloaded_owned_car.call("get_paint_id")) != "ocean_blue" or not is_equal_approx(float(reloaded_owned_car.call("get_nitro_charge")), 33.0):
		_fail("Owned vehicle reload did not restore its position, condition, fuel, upgrades, paint and nitro charge.")
		return
	var city_event_probe := CITY_EVENT_SCRIPT.new() as Node3D
	city_event_probe.configure("smoke_route", "Проверка маршрута", "Тест", 100, Vector3(0, 0, 0), Vector3(20, 0, 10), Color.CYAN)
	var first_event_stage: Vector3 = city_event_probe.call("_checkpoint_position_for_stage", 0)
	var final_event_stage: Vector3 = city_event_probe.call("_checkpoint_position_for_stage", 1)
	if first_event_stage.distance_to(Vector3(10, 0, 5)) > 0.01 or final_event_stage.distance_to(Vector3(20, 0, 10)) > 0.01:
		_fail("City event stages do not route through the saved intermediate and final checkpoints.")
		return
	city_event_probe.free()
	var side_activity_probe := SIDE_ACTIVITY_SCRIPT.new() as Node3D
	side_activity_probe.call("configure", "smoke_contract", "Тестовая работа", "Тест", 100, Vector3(-10, 0, 0), Vector3(30, 0, 20), Color.CYAN)
	var first_contract_stage: Vector3 = side_activity_probe.call("_checkpoint_position_for_stage", 0)
	var final_contract_stage: Vector3 = side_activity_probe.call("_checkpoint_position_for_stage", 1)
	if first_contract_stage.distance_to(Vector3(20, 0, 10)) > 0.01 or final_contract_stage.distance_to(Vector3(40, 0, 20)) > 0.01:
		_fail("Side contract stages do not route through the saved intermediate and final checkpoints.")
		return
	side_activity_probe.free()
	print("CI CHECKPOINT: vehicle systems checks complete")
	var hud_probe := MOBILE_HUD_SCRIPT.new() as CanvasLayer
	add_child(hud_probe)
	hud_probe.target_player = player
	var previous_garage_ui_vehicle: Node3D = player.current_vehicle
	player.current_vehicle = reloaded_owned_car
	var garage_ui_collection: Array[Dictionary] = garage_node.call("get_owned_vehicle_collection")
	var garage_ui_summary: Dictionary = {}
	for entry in garage_ui_collection:
		if str(entry.get("id", "")) == "sunset_gt":
			garage_ui_summary = entry
			break
	hud_probe.call("open_garage", garage_node)
	var garage_condition_visible := false
	for button_node in hud_probe.find_children("*", "Button", true, false):
		if button_node is Button and str(button_node.text).contains("УЖЕ ТВОЯ"):
			var condition_text := "СОСТ. %d%%" % roundi(clampf(float(garage_ui_summary.get("durability", 100.0)), 0.0, 100.0))
			var fuel_text := "ТОПЛ. %d%%" % roundi(clampf(float(garage_ui_summary.get("fuel", 100.0)), 0.0, 100.0))
			if str(button_node.text).contains(condition_text) and str(button_node.text).contains(fuel_text) and str(button_node.text).contains("СЕЙЧАС"):
				garage_condition_visible = true
				break
	if not garage_condition_visible:
		_fail("Garage collection UI did not display the owned vehicle condition, fuel and active-vehicle marker.")
		player.current_vehicle = previous_garage_ui_vehicle
		return
	player.current_vehicle = previous_garage_ui_vehicle
	var live_menu_probe := MENU_SCRIPT.new() as Control
	add_child(live_menu_probe)
	live_menu_probe.call("_show_settings")
	var opacity_slider := live_menu_probe.find_child("Setting_touch_control_opacity", true, false) as HSlider
	if opacity_slider == null:
		_fail("Settings screen is missing the touch-control opacity slider.")
		return
	var saved_live_opacity := float(GameSave.settings.get("touch_control_opacity", 1.0))
	opacity_slider.value = 0.65
	var live_action_button := hud_probe.get("action_button") as Control
	if live_action_button == null or not is_equal_approx(live_action_button.modulate.a, 0.65):
		_fail("Changing touch-control opacity in settings did not update the active mobile HUD immediately.")
		GameSave.settings["touch_control_opacity"] = saved_live_opacity
		hud_probe.call("_apply_touch_control_opacity")
		live_menu_probe.free()
		return
	opacity_slider.value = saved_live_opacity
	if not is_equal_approx(live_action_button.modulate.a, saved_live_opacity):
		_fail("Restoring touch-control opacity in settings did not update the active mobile HUD.")
		live_menu_probe.free()
		return
	live_menu_probe.free()
	# Failed item use must show its reason without consuming the item.
	var inventory_feedback_state: Dictionary = GameSave.load_game_state(migration_slot)
	var original_feedback_state: Dictionary = inventory_feedback_state.duplicate(true)
	var previous_feedback_health: float = float(player.health)
	var previous_feedback_message: String = str(player.status_message)
	var previous_feedback_message_time: float = float(player.message_time)
	player.health = player.max_health
	inventory_feedback_state["inventory"] = [{"id": "first_aid", "name": "Аптечка"}]
	if not GameSave.save_game_state(inventory_feedback_state, migration_slot):
		_fail("Could not prepare inventory feedback smoke test.")
		return
	hud_probe.set("target_player", player)
	hud_probe.call("_use_inventory_item", 0)
	var feedback_saved_state: Dictionary = GameSave.load_game_state(migration_slot)
	if player.status_message != "Здоровье уже полностью восстановлено." or feedback_saved_state.get("inventory", []).size() != 1:
		_fail("Inventory HUD did not show the item-use reason or preserve an unusable item.")
		GameSave.save_game_state(original_feedback_state, migration_slot)
		player.health = previous_feedback_health
		player.status_message = previous_feedback_message
		player.message_time = previous_feedback_message_time
		return
	GameSave.save_game_state(original_feedback_state, migration_slot)
	player.health = previous_feedback_health
	player.status_message = previous_feedback_message
	player.message_time = previous_feedback_message_time
	var hud_stamina_probe := CharacterBody3D.new()
	hud_stamina_probe.set_script(load("res://scripts/player.gd"))
	hud_stamina_probe.set("stamina", 37.5)
	hud_probe.set("target_player", hud_stamina_probe)
	var stamina_bar_probe := hud_probe.get("stamina_bar") as ProgressBar
	var joystick_probe := hud_probe.get("joystick") as Control
	var joystick_base_probe := hud_probe.get("_joystick_base") as ColorRect
	var joystick_knob_probe := hud_probe.get("knob") as ColorRect
	if joystick_probe == null or joystick_base_probe == null or joystick_knob_probe == null:
		_fail("Mobile HUD is missing its configurable touch joystick components.")
		return
	var saved_joystick_scale := float(GameSave.settings.get("joystick_scale", 1.0))
	GameSave.settings["joystick_scale"] = 1.25
	hud_probe.call("_apply_joystick_scale")
	if joystick_probe.size.distance_to(Vector2(187.5, 187.5)) > 0.01 or joystick_base_probe.size.distance_to(Vector2(177.5, 177.5)) > 0.01 or joystick_knob_probe.size.distance_to(Vector2(72.5, 72.5)) > 0.01:
		_fail("Mobile joystick size setting did not scale the base and knob together.")
		GameSave.settings["joystick_scale"] = saved_joystick_scale
		hud_probe.call("_apply_joystick_scale")
		return
	GameSave.settings["joystick_scale"] = 0.2
	hud_probe.call("_apply_joystick_scale")
	if not is_equal_approx(float(hud_probe.get("_joystick_scale")), 0.8):
		_fail("Mobile joystick size setting did not clamp unsafe out-of-range values.")
		GameSave.settings["joystick_scale"] = saved_joystick_scale
		hud_probe.call("_apply_joystick_scale")
		return
	GameSave.settings["joystick_scale"] = saved_joystick_scale
	hud_probe.call("_apply_joystick_scale")
	if joystick_probe.size.distance_to(Vector2.ONE * 150.0 * saved_joystick_scale) > 0.01:
		_fail("Mobile joystick did not restore the saved scale.")
		return
	var saved_touch_opacity := float(GameSave.settings.get("touch_control_opacity", 1.0))
	GameSave.settings["touch_control_opacity"] = 0.55
	hud_probe.call("_apply_touch_control_opacity")
	var action_button_probe := hud_probe.get("action_button") as Control
	if action_button_probe == null or not is_equal_approx(action_button_probe.modulate.a, 0.55) or not is_equal_approx(joystick_base_probe.modulate.a, 0.55) or not is_equal_approx(joystick_knob_probe.modulate.a, 0.55):
		_fail("Touch control opacity setting did not apply consistently to buttons and joystick visuals.")
		GameSave.settings["touch_control_opacity"] = saved_touch_opacity
		hud_probe.call("_apply_touch_control_opacity")
		return
	GameSave.settings["touch_control_opacity"] = 0.1
	hud_probe.call("_apply_touch_control_opacity")
	if not is_equal_approx(float(hud_probe.get("_touch_control_opacity")), 0.35):
		_fail("Touch control opacity setting did not clamp values below its supported minimum.")
		GameSave.settings["touch_control_opacity"] = saved_touch_opacity
		hud_probe.call("_apply_touch_control_opacity")
		return
	GameSave.settings["touch_control_opacity"] = saved_touch_opacity
	hud_probe.call("_apply_touch_control_opacity")
	if not is_equal_approx(action_button_probe.modulate.a, saved_touch_opacity):
		_fail("Touch control opacity setting did not restore the saved value.")
		return
	var compact_joystick_scale := float(hud_probe.call("_get_layout_joystick_scale", 320.0))
	var compact_touch_width := 150.0 * compact_joystick_scale
	if compact_touch_width + 24.0 + float(action_button_probe.custom_minimum_size.x) + 60.0 > 320.0 + 0.01:
		_fail("Compact-phone touch layout allows the joystick and action button to overlap.")
		return
	var saved_touch_layout := str(GameSave.settings.get("touch_layout", "right"))
	var hud_viewport_width := get_viewport().get_visible_rect().size.x
	GameSave.settings["touch_layout"] = "left"
	hud_probe.call("apply_control_layout")
	if absf(float(joystick_probe.position.x) - (hud_viewport_width - 16.0 - joystick_probe.size.x)) > 0.01 or absf(float(action_button_probe.position.x) - 32.0) > 0.01 or absf(float(hud_probe.get("sprint_button").position.x) - 32.0) > 0.01:
		_fail("Left-handed touch layout did not move the joystick and action controls to the opposite sides.")
		GameSave.settings["touch_layout"] = saved_touch_layout
		hud_probe.call("apply_control_layout")
		return
	GameSave.settings["touch_layout"] = "right"
	hud_probe.call("apply_control_layout")
	if absf(float(joystick_probe.position.x) - 28.0) > 0.01 or absf(float(action_button_probe.position.x) - (hud_viewport_width - 158.0)) > 0.01:
		_fail("Right-handed touch layout did not restore the default control positions.")
		GameSave.settings["touch_layout"] = saved_touch_layout
		hud_probe.call("apply_control_layout")
		return
	GameSave.settings["touch_layout"] = saved_touch_layout
	hud_probe.call("apply_control_layout")
	if stamina_bar_probe == null or hud_probe.find_child("StaminaBar", true, false) == null:
		_fail("Mobile HUD is missing the visual stamina bar.")
		return
	hud_probe.call("_update_stamina_bar")
	if not is_equal_approx(float(stamina_bar_probe.value), 37.5) or not is_equal_approx(float(stamina_bar_probe.max_value), 100.0):
		_fail("Visual stamina bar did not reflect the player's current stamina.")
		return
	hud_stamina_probe.set("stamina", 12.0)
	hud_probe.call("_update_stamina_bar")
	if stamina_bar_probe.value != 12.0 or hud_probe.get("_stamina_fill_style").bg_color != Color(1.0, 0.25, 0.20, 0.98):
		_fail("Low stamina did not switch the visual bar to its warning color.")
		return
	hud_stamina_probe.free()
	if hud_probe.find_child("PlayerNeedsLabel", true, false) == null or hud_probe.get("needs_label") == null:
		_fail("Mobile HUD is missing the persistent hunger and hydration indicators.")
		return
	if hud_probe.find_child("HazardButton", true, false) == null or hud_probe.find_child("JumpButton", true, false) == null or hud_probe.find_child("CrouchButton", true, false) == null or hud_probe.get("jump_button") == null or hud_probe.get("crouch_button") == null or hud_probe.get("hazard_button") == null or hud_probe.get("indicator_left_button") == null or hud_probe.get("indicator_right_button") == null:
		_fail("Mobile HUD is missing jump, hazard or turn-indicator controls.")
		return
	if not _as_bool(hud_probe.get("jump_button").visible) or _as_bool(hud_probe.get("hazard_button").visible) or _as_bool(hud_probe.get("indicator_left_button").visible) or _as_bool(hud_probe.get("indicator_right_button").visible):
		_fail("On-foot jump control or vehicle-only lighting visibility is incorrect.")
		return
	var previous_active_state: Dictionary = GameSave.active_state.duplicate(true)
	GameSave.active_state = {"map_waypoint": null, "active_activity": {"id": "smoke_contract", "stage": 0, "checkpoint": Vector3(3, 0, 4), "destination": Vector3(30, 0, 20)}, "active_city_event": {}}
	if hud_probe.call("_get_navigation_target") != Vector3(3, 0, 4):
		_fail("HUD navigation did not select the intermediate side contract checkpoint.")
		return
	GameSave.active_state["active_activity"]["stage"] = 1
	if hud_probe.call("_get_navigation_target") != Vector3(30, 0, 20):
		_fail("HUD navigation did not switch to the final side contract destination.")
		return
	GameSave.active_state = {"map_waypoint": null, "active_activity": {}, "active_city_event": {"id": "smoke_route", "stage": 0, "checkpoint": Vector3(-2, 0, 6), "destination": Vector3(20, 0, 10)}}
	if hud_probe.call("_get_navigation_target") != Vector3(-2, 0, 6):
		_fail("HUD navigation did not select the intermediate city event checkpoint.")
		return
	GameSave.active_state["active_city_event"]["stage"] = 1
	if hud_probe.call("_get_navigation_target") != Vector3(20, 0, 10):
		_fail("HUD navigation did not switch to the final city event destination.")
		return
	GameSave.active_state = previous_active_state
	hud_probe.free()
	if is_instance_valid(world):
		world.free()
		world = null
	if has_node("/root/AudioSystem"):
		AudioSystem.stop_transient_players()
	# Let the audio server release stopped WAV playback instances before quitting.
	for frame_index in range(8):
		await get_tree().process_frame
	print("CI CHECKPOINT: mobile HUD and navigation checks complete")
	print("WORLD SMOKE TEST: passed world systems, boat persistence, repair, refuelling, marina affordability, interiors and story migration.")
	call_deferred("_quit_with_code", 0)
