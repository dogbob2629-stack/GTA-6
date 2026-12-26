extends Node
## Persistent profile and crash-resilient, versioned save slots.

const SETTINGS_PATH := "user://vice_coast_settings.cfg"
const PROFILE_PATH := "user://vice_coast_profile.cfg"
const SAVE_DIR := "user://saves"
const SAVE_VERSION := 4
const SLOT_IDS := ["slot_1", "slot_2", "slot_3"]
var settings: Dictionary = {}
var profile: Dictionary = {}
var active_state: Dictionary = {}

func _ready() -> void:
	load_settings()
	load_profile()

func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS_PATH) == OK:
		var loaded: Variant = file.get_value("settings", "values", {})
		settings = loaded if loaded is Dictionary else {}
	else:
		settings = {}
	settings.merge({
		"graphics_mode": "realistic",
		"language": "ru",
		"music_volume": 0.8,
		"ambience_volume": 0.65,
		"master_volume": 0.9,
		"effects_volume": 1.0,
		"ui_volume": 1.0,
		"camera_sensitivity": 1.0,
		"joystick_scale": 1.0,
		"touch_control_opacity": 1.0,
		"touch_layout": "right",
		"tutorial_hints": true
	}, false)
	for key in ["music_volume", "ambience_volume", "master_volume", "effects_volume", "ui_volume"]:
		settings[key] = clampf(float(settings.get(key, 1.0)), 0.0, 1.0)
	settings["joystick_scale"] = clampf(float(settings.get("joystick_scale", 1.0)), 0.8, 1.3)
	settings["touch_control_opacity"] = clampf(float(settings.get("touch_control_opacity", 1.0)), 0.35, 1.0)
	if not str(settings.get("touch_layout", "right")) in ["right", "left"]:
		settings["touch_layout"] = "right"
	if not str(settings.get("graphics_mode", "standard")) in ["standard", "realistic"]:
		settings["graphics_mode"] = "standard"
	save_settings()

func save_settings() -> bool:
	var file := ConfigFile.new()
	file.set_value("settings", "values", settings)
	return file.save(SETTINGS_PATH) == OK

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(PROFILE_PATH) == OK:
		var loaded: Variant = file.get_value("profile", "values", {})
		profile = loaded if loaded is Dictionary else {}
	else:
		profile = {}
	profile.merge({
		"first_launch_completed": false,
		"onboarding_completed": false,
		"last_slot": ""
	}, false)
	if not str(profile.get("last_slot", "")) in SLOT_IDS:
		profile["last_slot"] = ""
	save_profile()

func save_profile() -> bool:
	var file := ConfigFile.new()
	file.set_value("profile", "values", profile)
	return file.save(PROFILE_PATH) == OK

func is_first_launch() -> bool:
	return not bool(profile.get("first_launch_completed", false))

func is_onboarding_completed() -> bool:
	return bool(profile.get("onboarding_completed", false))

func complete_onboarding() -> bool:
	profile["first_launch_completed"] = true
	profile["onboarding_completed"] = true
	return save_profile()

func _slot_path(slot_id: String) -> String:
	return SAVE_DIR + "/" + slot_id + ".cfg"

func slot_exists(slot_id: String) -> bool:
	if not slot_id in SLOT_IDS:
		return false
	return FileAccess.file_exists(_slot_path(slot_id)) or FileAccess.file_exists(_slot_path(slot_id) + ".bak")

func _ensure_save_directory() -> bool:
	var absolute_dir := ProjectSettings.globalize_path(SAVE_DIR)
	if DirAccess.dir_exists_absolute(absolute_dir):
		return true
	return DirAccess.make_dir_recursive_absolute(absolute_dir) == OK

func _default_state() -> Dictionary:
	return {
		"money": 0,
		"mission_states": {"intro_city": "active"},
		"mission_history": [],
		"mission_objective_steps": {},
		"achievements": {},
		"achievement_history": [],
		"active_mission": "intro_city",
		"discoveries": {},
		"discovery_history": [],
		"reputation": 0,
		"known_residents": [],
		"resident_contacts": [],
		"owned_vehicles": [],
		"owned_vehicle_states": [],
		"active_activity": {},
		"completed_activities": [],
		"active_city_event": {},
		"city_event_cooldowns": {},
		"city_event_stats": {"completed": 0, "earned": 0},
		"inventory": [],
		"world_flags": {},
		"player_position": Vector3(0, 1.2, 30),
		"player_health": 100.0,
		"player_stamina": 100.0,
		"player_hunger": 100.0,
		"player_thirst": 100.0,
		"map_waypoint": null,
		"wanted_state": {},
		"watercraft_state": {},
		"world_stats": {"play_seconds": 0.0, "walking_distance_m": 0.0, "driving_distance_m": 0.0, "total_distance_m": 0.0, "money_earned": 0, "money_spent": 0, "transactions_count": 0}
	}

func _sanitize_dictionary_array(value: Variant) -> Array:
	var result: Array = []
	if not value is Array:
		return result
	for entry in value:
		if entry is Dictionary:
			result.append(entry.duplicate(true))
	return result


func _sanitize_owned_vehicle_states(value: Variant) -> Array:
	var result: Array = []
	var indices_by_id: Dictionary = {}
	if not value is Array:
		return result
	for entry in value:
		if not entry is Dictionary:
			continue
		var record: Dictionary = entry.duplicate(true)
		var vehicle_id := str(record.get("id", "")).strip_edges()
		if vehicle_id.is_empty():
			continue
		record["id"] = vehicle_id
		for field in ["position", "rotation"]:
			var vector_value: Variant = record.get(field, null)
			if vector_value != null and (not vector_value is Vector3 or not is_finite(vector_value.x) or not is_finite(vector_value.y) or not is_finite(vector_value.z)):
				record.erase(field)
		for field in ["durability", "fuel", "nitro_charge"]:
			record[field] = clampf(_finite_number(record.get(field, 100.0), 100.0), 0.0, 100.0)
		var damage_value: Variant = record.get("damage_zones", null)
		var damage_zones: Dictionary = damage_value.duplicate(true) if damage_value is Dictionary else {}
		for zone in ["front", "rear", "left", "right"]:
			damage_zones[zone] = clampf(_finite_number(damage_zones.get(zone, 100.0), 100.0), 0.0, 100.0)
		record["damage_zones"] = damage_zones
		var upgrades_value: Variant = record.get("upgrades", null)
		var upgrades: Dictionary = upgrades_value.duplicate(true) if upgrades_value is Dictionary else {}
		for upgrade in ["engine", "handling", "brakes", "tires"]:
			upgrades[upgrade] = clampi(int(_finite_number(upgrades.get(upgrade, 0), 0.0)), 0, 3)
		record["upgrades"] = upgrades
		var paint_id := str(record.get("paint_id", "factory_red")).strip_edges()
		record["paint_id"] = paint_id if not paint_id.is_empty() else "factory_red"
		if indices_by_id.has(vehicle_id):
			result[int(indices_by_id[vehicle_id])] = record
		else:
			indices_by_id[vehicle_id] = result.size()
			result.append(record)
	return result

func _sanitize_resident_contacts(value: Variant) -> Array:
	var contacts_by_id: Dictionary = {}
	var ordered_ids: Array[String] = []
	if not value is Array:
		return []
	var field_fallbacks := {
		"name": "Житель",
		"occupation": "горожанин",
		"district": "Вайс-Коста"
	}
	for entry in value:
		if not entry is Dictionary:
			continue
		var contact: Dictionary = entry.duplicate(true)
		var resident_key := str(contact.get("id", "")).strip_edges()
		if resident_key.is_empty():
			continue
		contact["id"] = resident_key
		contact["rapport"] = int(clampf(_finite_number(contact.get("rapport", 1), 1.0), 1.0, 5.0))
		contact["conversations"] = int(clampf(_finite_number(contact.get("conversations", 1), 1.0), 1.0, 2147483647.0))
		var first_met := int(clampf(_finite_number(contact.get("first_met_unix", 0), 0.0), 0.0, 9000000000000000.0))
		contact["first_met_unix"] = first_met
		var last_rapport := int(clampf(_finite_number(contact.get("last_rapport_unix", first_met), float(first_met)), 0.0, 9000000000000000.0))
		contact["last_rapport_unix"] = maxi(first_met, last_rapport)
		for field in field_fallbacks:
			var clean_value := str(contact.get(field, field_fallbacks[field])).strip_edges()
			contact[field] = clean_value if not clean_value.is_empty() else str(field_fallbacks[field])
		if not contacts_by_id.has(resident_key):
			ordered_ids.append(resident_key)
		contacts_by_id[resident_key] = contact
	while ordered_ids.size() > 120:
		var oldest_id: String = ordered_ids.pop_front()
		contacts_by_id.erase(oldest_id)
	var result: Array = []
	for resident_key in ordered_ids:
		result.append(contacts_by_id[resident_key])
	return result


func _sanitize_string_array(value: Variant) -> Array:
	var result: Array = []
	if not value is Array:
		return result
	for entry in value:
		var item := str(entry).strip_edges()
		if not item.is_empty() and not result.has(item):
			result.append(item)
	return result


func _finite_number(value: Variant, fallback: float = 0.0) -> float:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return fallback
	var number := float(value)
	return number if is_finite(number) else fallback


func _normalize_state(raw_state: Dictionary) -> Dictionary:
	var state := raw_state.duplicate(true)
	state.merge(_default_state(), false)
	for key in ["mission_states", "mission_objective_steps", "discoveries", "achievements", "city_event_cooldowns", "city_event_stats", "world_flags", "wanted_state", "watercraft_state", "world_stats", "active_activity", "active_city_event"]:
		if not state.get(key) is Dictionary:
			state[key] = _default_state()[key]
	for key in ["owned_vehicles", "completed_activities", "known_residents"]:
		state[key] = _sanitize_string_array(state.get(key, []))
	state["owned_vehicle_states"] = _sanitize_owned_vehicle_states(state.get("owned_vehicle_states", []))
	for key in ["inventory", "mission_history", "achievement_history", "discovery_history"]:
		state[key] = _sanitize_dictionary_array(state.get(key, []))
	state["resident_contacts"] = _sanitize_resident_contacts(state.get("resident_contacts", []))

	state["money"] = maxi(0, int(_finite_number(state.get("money", 0), 0.0)))
	state["reputation"] = clampi(int(_finite_number(state.get("reputation", 0), 0.0)), 0, 100)
	state["player_health"] = clampf(_finite_number(state.get("player_health", 100.0), 100.0), 0.0, 100.0)
	state["player_stamina"] = clampf(_finite_number(state.get("player_stamina", 100.0), 100.0), 0.0, 100.0)
	state["player_hunger"] = clampf(_finite_number(state.get("player_hunger", 100.0), 100.0), 0.0, 100.0)
	state["player_thirst"] = clampf(_finite_number(state.get("player_thirst", 100.0), 100.0), 0.0, 100.0)
	var position: Variant = state.get("player_position", Vector3(0, 1.2, 30))
	if not position is Vector3 or not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		state["player_position"] = Vector3(0, 1.2, 30)

	var mission_states: Dictionary = state["mission_states"]
	for mission_id in mission_states.keys():
		var status := str(mission_states[mission_id])
		if not status in ["locked", "active", "completed"]:
			mission_states[mission_id] = "locked"
	state["mission_states"] = mission_states

	var objective_steps: Dictionary = state["mission_objective_steps"]
	for mission_id in objective_steps.keys():
		objective_steps[mission_id] = maxi(0, int(_finite_number(objective_steps[mission_id], 0.0)))
	state["mission_objective_steps"] = objective_steps

	var stats: Dictionary = state["world_stats"]
	for key in ["play_seconds", "walking_distance_m", "driving_distance_m", "total_distance_m"]:
		stats[key] = maxf(0.0, _finite_number(stats.get(key, 0.0)))
	for key in ["money_earned", "money_spent", "transactions_count"]:
		stats[key] = maxi(0, int(_finite_number(stats.get(key, 0), 0.0)))
	state["world_stats"] = stats

	var event_stats: Dictionary = state["city_event_stats"]
	event_stats["completed"] = maxi(0, int(_finite_number(event_stats.get("completed", 0), 0.0)))
	event_stats["earned"] = maxi(0, int(_finite_number(event_stats.get("earned", 0), 0.0)))
	state["city_event_stats"] = event_stats

	for key in ["mission_history", "achievement_history", "discovery_history"]:
		while state[key].size() > 100:
			state[key].pop_front()
	return state

func _write_slot_atomic(slot_id: String, state: Dictionary, created: bool = false) -> bool:
	if not slot_id in SLOT_IDS or not _ensure_save_directory():
		return false
	var path := _slot_path(slot_id)
	var temp_path := path + ".tmp"
	var backup_path := path + ".bak"
	var file := ConfigFile.new()
	file.set_value("meta", "version", SAVE_VERSION)
	file.set_value("meta", "saved_unix", int(Time.get_unix_time_from_system()))
	if created:
		file.set_value("meta", "created_unix", int(Time.get_unix_time_from_system()))
	file.set_value("game", "state", state)
	if file.save(temp_path) != OK:
		return false
	var verification := ConfigFile.new()
	if verification.load(temp_path) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return false
	var verified_state: Variant = verification.get_value("game", "state", null)
	if not verified_state is Dictionary:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path))
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(backup_path)) != OK:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
			return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_path), ProjectSettings.globalize_path(path)) != OK:
		if not FileAccess.file_exists(path) and FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(backup_path), ProjectSettings.globalize_path(path))
		return false
	return true

func create_new_game(slot_id: String = "") -> bool:
	if slot_id.is_empty():
		for candidate in SLOT_IDS:
			if not slot_exists(candidate):
				slot_id = candidate
				break
	if not slot_id in SLOT_IDS or slot_exists(slot_id):
		return false
	var new_state := _default_state()
	if not _write_slot_atomic(slot_id, new_state, true):
		return false
	active_state = new_state.duplicate(true)
	profile["last_slot"] = slot_id
	if not save_profile():
		return false
	return true

func get_last_slot() -> String:
	return str(profile.get("last_slot", ""))

func _read_slot(slot_id: String) -> Dictionary:
	if not slot_id in SLOT_IDS:
		return {}
	for candidate_path in [_slot_path(slot_id), _slot_path(slot_id) + ".bak"]:
		var file := ConfigFile.new()
		if file.load(candidate_path) != OK:
			continue
		var version := int(file.get_value("meta", "version", 0))
		if version < 0 or version > SAVE_VERSION:
			continue
		var raw_state: Variant = file.get_value("game", "state", {})
		if not raw_state is Dictionary or raw_state.is_empty():
			continue
		var state := _normalize_state(raw_state)
		return {"state": state, "version": version, "source": candidate_path}
	return {}

func load_game_state(slot_id: String = "") -> Dictionary:
	var selected_slot := slot_id if not slot_id.is_empty() else get_last_slot()
	if not selected_slot in SLOT_IDS:
		return {}
	var loaded := _read_slot(selected_slot)
	if loaded.is_empty():
		return {}
	var state: Dictionary = loaded["state"]
	var needs_migration := int(loaded["version"]) < SAVE_VERSION or str(loaded["source"]) != _slot_path(selected_slot)
	active_state = state.duplicate(true)
	profile["last_slot"] = selected_slot
	save_profile()
	if needs_migration:
		_write_slot_atomic(selected_slot, state)
	return active_state.duplicate(true)

func save_game_state(state: Dictionary, slot_id: String = "") -> bool:
	var selected_slot := slot_id if not slot_id.is_empty() else get_last_slot()
	if not selected_slot in SLOT_IDS or state.is_empty():
		return false
	var normalized := _normalize_state(state)
	if not _write_slot_atomic(selected_slot, normalized):
		return false
	active_state = normalized.duplicate(true)
	return true

func list_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot_id in SLOT_IDS:
		var loaded := _read_slot(slot_id) if slot_exists(slot_id) else {}
		var state: Dictionary = loaded.get("state", {})
		var mission_states: Dictionary = state.get("mission_states", {})
		var mission_count := 0
		for status in mission_states.values():
			if str(status) == "completed":
				mission_count += 1
		result.append({
			"id": slot_id,
			"exists": slot_exists(slot_id),
			"valid": not loaded.is_empty(),
			"money": int(state.get("money", 0)),
			"mission_count": mission_count
		})
	return result

func has_continue_game() -> bool:
	var slot_id := get_last_slot()
	return not slot_id.is_empty() and not _read_slot(slot_id).is_empty()

func select_slot(slot_id: String) -> bool:
	if not slot_id in SLOT_IDS:
		return false
	var state := load_game_state(slot_id)
	if state.is_empty():
		return false
	profile["last_slot"] = slot_id
	return save_profile()
