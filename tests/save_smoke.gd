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
