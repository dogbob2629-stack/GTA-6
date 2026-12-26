extends Node

func _ready() -> void:
	call_deferred("_run_save_smoke_test")

func _fail(message: String) -> void:
	push_error("SAVE SMOKE TEST: " + message)
	get_tree().quit(1)

func _run_save_smoke_test() -> void:
	var slots: Array[Dictionary] = GameSave.list_slots()
	if slots.size() != 3:
		_fail("list_slots() must return exactly three slots.")
		return
	var test_slot := ""
	for slot in slots:
		if not bool(slot.get("exists", false)):
			test_slot = str(slot.get("id", ""))
			break
	if test_slot.is_empty():
		_fail("No empty save slot is available for the isolated CI test.")
		return
	if not GameSave.create_new_game(test_slot):
		_fail("Could not create a new save slot.")
		return
	var state: Dictionary = GameSave.load_game_state(test_slot)
	if state.is_empty() or not state.has("player_health") or not state.has("wanted_state"):
		_fail("New save is missing required default fields.")
		return
	state["money"] = 321
	if not GameSave.save_game_state(state, test_slot):
		_fail("Atomic save operation failed.")
		return
	var saved_state: Dictionary = GameSave.load_game_state(test_slot)
	if int(saved_state.get("money", -1)) != 321:
		_fail("Saved money did not survive a reload.")
		return
	var legacy := ConfigFile.new()
	legacy.set_value("meta", "version", 1)
	legacy.set_value("game", "state", {"money": 654, "mission_states": {"intro_city": "active"}})
	if legacy.save(GameSave._slot_path(test_slot)) != OK:
		_fail("Could not prepare legacy version-1 fixture.")
		return
	var migrated: Dictionary = GameSave.load_game_state(test_slot)
	if int(migrated.get("money", -1)) != 654 or not migrated.has("player_stamina"):
		_fail("Legacy save migration did not preserve progress and add defaults.")
		return
	var broken := FileAccess.open(GameSave._slot_path(test_slot), FileAccess.WRITE)
	if broken == null:
		_fail("Could not prepare corrupted-main-file fixture.")
		return
	broken.store_string("intentionally invalid config data")
	broken.close()
	var recovered: Dictionary = GameSave.load_game_state(test_slot)
	if int(recovered.get("money", -1)) != 654:
		_fail("Backup recovery did not restore the previous save.")
		return
	var verify := ConfigFile.new()
	if verify.load(GameSave._slot_path(test_slot)) != OK or int(verify.get_value("meta", "version", 0)) != GameSave.SAVE_VERSION:
		_fail("Recovered save was not rewritten in the current format.")
		return
	var malformed_state: Dictionary = GameSave.load_game_state(test_slot)
	malformed_state["money"] = -500
	malformed_state["reputation"] = 900
	malformed_state["player_health"] = 250.0
	malformed_state["player_stamina"] = -20.0
	malformed_state["player_position"] = "not-a-vector"
	malformed_state["mission_states"] = {"intro_city": "impossible_status"}
	malformed_state["mission_objective_steps"] = {"intro_city": -8}
	malformed_state["inventory"] = ["broken-entry", {"id": "water"}]
	malformed_state["owned_vehicles"] = ["coastal_coupe", "", "coastal_coupe"]
	malformed_state["owned_vehicle_states"] = [
		{"id": "sunset_gt", "durability": 45.0, "fuel": 70.0},
		{"id": "sunset_gt", "position": Vector3(INF, 0.0, 0.0), "durability": 150.0, "fuel": -20.0, "nitro_charge": INF, "damage_zones": {"front": -5.0}, "upgrades": {"engine": 9, "handling": -1}, "paint_id": "", "custom_marker": "latest"},
		{"id": "ocean_runner", "damage_zones": "invalid-container", "upgrades": ["invalid-container"], "custom_marker": "fallback"}
	]
	malformed_state["world_stats"] = {"play_seconds": -10.0, "walking_distance_m": -4.0, "money_earned": -90}
	malformed_state["mission_history"] = []
	malformed_state["resident_contacts"] = [
		{"id": "resident_test", "rapport": 99, "conversations": -4, "first_met_unix": -50, "last_rapport_unix": -100, "name": "", "occupation": " ", "district": "Palm Grove"},
		"malformed-contact-entry",
		{"id": "resident_test", "rapport": -8, "conversations": 0, "first_met_unix": 1700000000, "last_rapport_unix": 1699999990, "name": "Повторный контакт", "occupation": "курьер", "district": "Palm Grove", "custom_marker": "preserved"},
		{"id": "resident_other", "rapport": 3.5, "conversations": 2.5, "first_met_unix": 1700000100, "last_rapport_unix": 1700000100}
	]
	for history_index in range(105):
		malformed_state["mission_history"].append({"id": "test_%d" % history_index})
	if not GameSave.save_game_state(malformed_state, test_slot):
		_fail("Malformed-but-readable save data could not be normalized and written.")
		return
	var normalized_state: Dictionary = GameSave.load_game_state(test_slot)
	if int(normalized_state.get("money", -1)) != 0 or int(normalized_state.get("reputation", -1)) != 100:
		_fail("Save normalization did not clamp the wallet and reputation.")
		return
	if float(normalized_state.get("player_health", -1.0)) != 100.0 or float(normalized_state.get("player_stamina", -1.0)) != 0.0 or not normalized_state.get("player_position") is Vector3:
		_fail("Save normalization did not repair invalid player stats and position.")
		return
	if str(normalized_state.get("mission_states", {}).get("intro_city", "")) != "locked" or int(normalized_state.get("mission_objective_steps", {}).get("intro_city", -1)) != 0:
		_fail("Save normalization did not repair invalid mission status and objective progress.")
		return
	if normalized_state.get("inventory", []).size() != 1 or normalized_state.get("owned_vehicles", []).size() != 1 or normalized_state.get("mission_history", []).size() != 100:
		_fail("Save normalization did not filter malformed entries, deduplicate IDs and bound history.")
		return
	var normalized_vehicle_states: Array = normalized_state.get("owned_vehicle_states", [])
	if normalized_vehicle_states.size() != 2:
		_fail("Owned vehicle save normalization did not deduplicate records by vehicle ID.")
		return
	var normalized_vehicle: Dictionary = normalized_vehicle_states[0]
	var normalized_zones: Dictionary = normalized_vehicle.get("damage_zones", {})
	var normalized_upgrades: Dictionary = normalized_vehicle.get("upgrades", {})
	if normalized_vehicle.has("position") or float(normalized_vehicle.get("durability", -1.0)) != 100.0 or float(normalized_vehicle.get("fuel", -1.0)) != 0.0 or float(normalized_vehicle.get("nitro_charge", -1.0)) != 100.0:
		_fail("Owned vehicle save normalization did not reject invalid transforms and clamp condition, fuel and nitro.")
		return
	if float(normalized_zones.get("front", -1.0)) != 0.0 or float(normalized_zones.get("rear", -1.0)) != 100.0 or int(normalized_upgrades.get("engine", -1)) != 3 or int(normalized_upgrades.get("handling", -1)) != 0 or str(normalized_vehicle.get("paint_id", "")) != "factory_red" or str(normalized_vehicle.get("custom_marker", "")) != "latest":
		_fail("Owned vehicle save normalization did not sanitize component state while preserving custom metadata.")
		return
	var fallback_vehicle: Dictionary = normalized_vehicle_states[1]
	var fallback_zones: Dictionary = fallback_vehicle.get("damage_zones", {})
	var fallback_upgrades: Dictionary = fallback_vehicle.get("upgrades", {})
	if str(fallback_vehicle.get("id", "")) != "ocean_runner" or float(fallback_zones.get("front", -1.0)) != 100.0 or float(fallback_zones.get("rear", -1.0)) != 100.0 or int(fallback_upgrades.get("engine", -1)) != 0 or int(fallback_upgrades.get("tires", -1)) != 0 or str(fallback_vehicle.get("custom_marker", "")) != "fallback":
		_fail("Malformed vehicle component containers did not receive complete defaults while preserving custom metadata.")
		return
	if float(normalized_state.get("world_stats", {}).get("play_seconds", -1.0)) != 0.0 or int(normalized_state.get("world_stats", {}).get("money_earned", -1)) != 0:
		_fail("Save normalization allowed negative lifetime statistics.")
		return
	var normalized_contacts: Array = normalized_state.get("resident_contacts", [])
	if normalized_contacts.size() != 2:
		_fail("Resident contact normalization did not remove malformed entries and duplicate IDs.")
		return
	var normalized_resident: Dictionary = {}
	for resident_contact in normalized_contacts:
		if str(resident_contact.get("id", "")) == "resident_test":
			normalized_resident = resident_contact
	if normalized_resident.is_empty() or int(normalized_resident.get("rapport", -1)) != 1 or int(normalized_resident.get("conversations", -1)) != 1:
		_fail("Resident relationship values were not clamped to valid ranges.")
		return
	if int(normalized_resident.get("first_met_unix", -1)) != 1700000000 or int(normalized_resident.get("last_rapport_unix", -1)) != 1700000000 or str(normalized_resident.get("custom_marker", "")) != "preserved":
		_fail("Resident contact normalization did not preserve valid timestamps and custom metadata.")
		return
	if str(normalized_resident.get("name", "")) != "Повторный контакт" or str(normalized_resident.get("occupation", "")) != "курьер":
		_fail("Duplicate resident contacts did not retain the latest valid profile data.")
		return
	var other_resident: Dictionary = {}
	for resident_contact in normalized_contacts:
		if str(resident_contact.get("id", "")) == "resident_other":
			other_resident = resident_contact
	if int(other_resident.get("rapport", -1)) != 3 or int(other_resident.get("conversations", -1)) != 2:
		_fail("Fractional resident relationship counters were not normalized consistently.")
		return
	for corrupt_path in [GameSave._slot_path(test_slot), GameSave._slot_path(test_slot) + ".bak"]:
		var corrupt_file := FileAccess.open(corrupt_path, FileAccess.WRITE)
		if corrupt_file == null:
			_fail("Could not prepare unreadable-slot menu fixture.")
			return
		corrupt_file.store_string("invalid save")
		corrupt_file.close()
	var damaged_slot_reported := false
	for slot in GameSave.list_slots():
		if str(slot.get("id", "")) == test_slot:
			damaged_slot_reported = bool(slot.get("exists", false)) and not bool(slot.get("valid", true))
	if not damaged_slot_reported:
		_fail("Menu slot listing must distinguish damaged occupied slots from empty slots.")
		return
	var absolute_slot := ProjectSettings.globalize_path(GameSave._slot_path(test_slot))
	for suffix in ["", ".bak", ".tmp"]:
		var candidate: String = absolute_slot + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)
	GameSave.profile["last_slot"] = ""
	GameSave.save_profile()
	print("SAVE SMOKE TEST: passed slot listing, save/load, v1 migration and backup recovery.")
	get_tree().quit(0)
