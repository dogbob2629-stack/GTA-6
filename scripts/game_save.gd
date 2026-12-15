extends Node
## Persistent local profile, settings and versioned save slots.

const SETTINGS_PATH := "user://vice_coast_settings.cfg"
const PROFILE_PATH := "user://vice_coast_profile.cfg"
const SAVE_DIR := "user://saves"
const SAVE_VERSION := 1
var settings: Dictionary = {}
var profile: Dictionary = {}
var active_state: Dictionary = {}

func _ready() -> void:
	load_settings()
	load_profile()

func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS_PATH) == OK:
		settings = file.get_value("settings", "values", {})
	else:
		settings = {}
	settings.merge({
		"graphics_mode": "standard",
		"language": "ru",
		"music_volume": 0.8,
		"ambience_volume": 0.65,
		"master_volume": 0.9,
		"effects_volume": 1.0,
		"ui_volume": 1.0,
		"camera_sensitivity": 1.0,
		"tutorial_hints": true
	}, false)
	save_settings()
func save_settings() -> bool:
	var file := ConfigFile.new()
	file.set_value("settings", "values", settings)
	return file.save(SETTINGS_PATH) == OK

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(PROFILE_PATH) == OK:
		profile = file.get_value("profile", "values", {})
	else:
		profile = {
			"first_launch_completed": false,
			"onboarding_completed": false,
			"last_slot": ""
		}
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
	return FileAccess.file_exists(_slot_path(slot_id))

func create_new_game(slot_id: String = "") -> bool:
	if slot_id.is_empty():
		for index in range(1, 4):
			var candidate := "slot_" + str(index)
			if not slot_exists(candidate):
				slot_id = candidate
				break
	if slot_id.is_empty() or slot_exists(slot_id):
		return false
	if not slot_id in ["slot_1", "slot_2", "slot_3"]:
		return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR)) != OK:
		return false
	var file := ConfigFile.new()
	file.set_value("meta", "version", SAVE_VERSION)
	file.set_value("meta", "created_unix", int(Time.get_unix_time_from_system()))
	active_state = {
		"money": 0,
		"mission_states": {"intro_city": "active"},
		"active_mission": "intro_city",
		"discoveries": {},
		"owned_vehicles": [],
		"owned_vehicle_states": [],
		"active_activity": {},
		"completed_activities": [],
		"active_city_event": {},
		"city_event_cooldowns": {},
		"city_event_stats": {"completed": 0, "earned": 0},
		"inventory": [],
		"world_flags": {},
		"player_position": Vector3(0, 1.2, 30)
	}
	file.set_value("game", "state", active_state)
	if file.save(_slot_path(slot_id)) != OK:
		return false
	profile["last_slot"] = slot_id
	return save_profile()

func get_last_slot() -> String:
	return str(profile.get("last_slot", ""))

func load_game_state(slot_id: String = "") -> Dictionary:
	var selected_slot := slot_id if not slot_id.is_empty() else get_last_slot()
	if selected_slot.is_empty():
		return {}
	var file := ConfigFile.new()
	if file.load(_slot_path(selected_slot)) != OK:
		var backup := ConfigFile.new()
		if backup.load(_slot_path(selected_slot) + ".bak") != OK:
			return {}
		file = backup
	var version := int(file.get_value("meta", "version", 0))
	if version != SAVE_VERSION:
		return {}
	profile["last_slot"] = selected_slot
	save_profile()
	active_state = file.get_value("game", "state", {})
	return active_state.duplicate(true)

func save_game_state(state: Dictionary, slot_id: String = "") -> bool:
	var selected_slot := slot_id if not slot_id.is_empty() else get_last_slot()
	if selected_slot.is_empty() or not selected_slot in ["slot_1", "slot_2", "slot_3"]:
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	var path := _slot_path(selected_slot)
	var backup_path := path + ".bak"
	if FileAccess.file_exists(path):
		var old_file := FileAccess.open(path, FileAccess.READ)
		if old_file != null:
			var old_data := old_file.get_buffer(old_file.get_length())
			old_file.close()
			var backup := FileAccess.open(backup_path, FileAccess.WRITE)
			if backup != null:
				backup.store_buffer(old_data)
				backup.close()
	var file := ConfigFile.new()
	file.set_value("meta", "version", SAVE_VERSION)
	file.set_value("meta", "saved_unix", int(Time.get_unix_time_from_system()))
	file.set_value("game", "state", state)
	var saved := file.save(path) == OK
	if saved:
		active_state = state.duplicate(true)
	return saved

func has_continue_game() -> bool:
	var slot_id := get_last_slot()
	return not slot_id.is_empty() and slot_exists(slot_id)

func select_slot(slot_id: String) -> bool:
	if not slot_id in ["slot_1", "slot_2", "slot_3"] or not slot_exists(slot_id):
		return false
	var state := load_game_state(slot_id)
	if state.is_empty():
		return false
	profile["last_slot"] = slot_id
	return save_profile()
