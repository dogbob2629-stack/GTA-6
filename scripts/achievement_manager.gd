extends Node
## Persistent milestone tracker. Call evaluate() on a candidate save before committing it.

const DEFINITIONS := [
	{"id":"first_story","title":"Первый шаг","description":"Заверши первое сюжетное задание.","kind":"missions","target":1,"reward":100},
	{"id":"story_five","title":"Своя история","description":"Заверши пять сюжетных заданий.","kind":"missions","target":5,"reward":250},
	{"id":"story_twenty","title":"Легенда побережья","description":"Заверши двадцать сюжетных заданий.","kind":"missions","target":20,"reward":600},
	{"id":"first_secret","title":"Любопытный","description":"Найди первый секрет острова.","kind":"secrets","target":1,"reward":100},
	{"id":"secret_five","title":"Следопыт","description":"Найди пять секретов острова.","kind":"secrets","target":5,"reward":300},
	{"id":"secret_all","title":"Знает каждый уголок","description":"Найди все тринадцать секретов острова.","kind":"secrets","target":13,"reward":900},
	{"id":"first_job","title":"Честный заработок","description":"Выполни первую городскую работу.","kind":"jobs","target":1,"reward":100},
	{"id":"five_jobs","title":"Надёжный работник","description":"Выполни пять городских работ.","kind":"jobs","target":5,"reward":350},
	{"id":"first_event","title":"В нужное время","description":"Помоги городу в первом событии.","kind":"events","target":1,"reward":120},
	{"id":"five_events","title":"Городской герой","description":"Заверши пять городских событий.","kind":"events","target":5,"reward":400},
	{"id":"car_owner","title":"Свой гараж","description":"Приобрети дополнительный автомобиль.","kind":"vehicles","target":2,"reward":200},
	{"id":"first_contact","title":"Сосед по побережью","description":"Познакомься с первым жителем Vice Coast.","kind":"contacts","target":1,"reward":75},
	{"id":"resident_five","title":"Знают в лицо","description":"Познакомься с пятью жителями острова.","kind":"contacts","target":5,"reward":200},
	{"id":"local_legend","title":"Местная легенда","description":"Набери 25 пунктов репутации среди жителей.","kind":"reputation","target":25,"reward":500},
	{"id":"first_tuning","title":"Новая мощность","description":"Установи первое улучшение на личный автомобиль.","kind":"tuned_vehicles","target":1,"reward":150},
	{"id":"master_tuner","title":"Точная настройка","description":"Полностью прокачай двигатель, управляемость и тормоза одной машины.","kind":"maxed_vehicles","target":1,"reward":400},
	{"id":"third_chapter","title":"Последний сигнал","description":"Заверши третью главу расследования Vice Coast.","kind":"chapter_three","target":1,"reward":1000},
	{"id":"ten_jobs","title":"Своя служба доставки","description":"Выполни десять городских работ.","kind":"jobs","target":10,"reward":600},
	{"id":"ten_events","title":"Опора города","description":"Заверши десять городских событий.","kind":"events","target":10,"reward":650},
	{"id":"twenty_contacts","title":"Знакомое лицо","description":"Познакомься с двадцатью жителями острова.","kind":"contacts","target":20,"reward":700},
	{"id":"full_garage","title":"Автопарк побережья","description":"Собери весь доступный каталог личных автомобилей.","kind":"vehicles","target":4,"reward":800},
	{"id":"trusted_neighbor","title":"Надёжный сосед","description":"Добейся третьего уровня доверия с одним жителем.","kind":"trusted_residents","target":1,"reward":180},
	{"id":"neighborhood_circle","title":"Свой в каждом районе","description":"Добейся третьего уровня доверия с пятью жителями.","kind":"trusted_residents","target":5,"reward":550},
	{"id":"local_guide","title":"Свой человек","description":"Достигни максимального доверия с одним жителем.","kind":"close_residents","target":1,"reward":400}
]


func evaluate(state: Dictionary) -> Array[Dictionary]:
	var unlocked: Dictionary = state.get("achievements", {})
	var history: Array = state.get("achievement_history", [])
	var progress := get_progress_summary(state)
	var newly_unlocked: Array[Dictionary] = []
	for definition in DEFINITIONS:
		var achievement_id := str(definition["id"])
		if bool(unlocked.get(achievement_id, false)):
			continue
		var kind := str(definition["kind"])
		var current := int(progress.get(kind, 0))
		var target := int(definition["target"])
		if current < target:
			continue
		unlocked[achievement_id] = true
		var reward := int(definition["reward"])
		state["money"] = int(state.get("money", 0)) + reward
		var record := {
			"id": achievement_id,
			"title": str(definition["title"]),
			"description": str(definition["description"]),
			"reward": reward,
			"progress": current,
			"target": target
		}
		history.append(record)
		newly_unlocked.append(record)
	while history.size() > 100:
		history.pop_front()
	state["achievements"] = unlocked
	state["achievement_history"] = history
	return newly_unlocked


func get_progress_summary(state: Dictionary) -> Dictionary:
	var missions: Dictionary = state.get("mission_states", {})
	var mission_count := 0
	for status in missions.values():
		if str(status) == "completed":
			mission_count += 1
	var discoveries: Dictionary = state.get("discoveries", {})
	var secret_count := 0
	for found in discoveries.values():
		if bool(found):
			secret_count += 1
	var vehicles: Array = state.get("owned_vehicles", [])
	var vehicle_states: Array = state.get("owned_vehicle_states", [])
	var tuned_vehicle_count := 0
	var maxed_vehicle_count := 0
	for vehicle_state in vehicle_states:
		var upgrades: Dictionary = vehicle_state.get("upgrades", {})
		var engine_level := int(upgrades.get("engine", 0))
		var handling_level := int(upgrades.get("handling", 0))
		var brake_level := int(upgrades.get("brakes", 0))
		if engine_level + handling_level + brake_level > 0:
			tuned_vehicle_count += 1
		if engine_level >= 3 and handling_level >= 3 and brake_level >= 3:
			maxed_vehicle_count += 1
	var resident_records: Array = state.get("resident_contacts", [])
	var trusted_resident_count := 0
	var close_resident_count := 0
	for resident_record in resident_records:
		if not resident_record is Dictionary:
			continue
		var rapport := clampi(int(resident_record.get("rapport", 1)), 1, 5)
		if rapport >= 3:
			trusted_resident_count += 1
		if rapport >= 5:
			close_resident_count += 1
	var contacts: Array = state.get("known_residents", [])
	var jobs: Array = state.get("completed_activities", [])
	var event_stats: Dictionary = state.get("city_event_stats", {})
	var chapter_three_complete := 1 if str(missions.get("port_shutdown", "")) == "completed" else 0
	return {
		"missions": mission_count,
		"secrets": secret_count,
		"vehicles": vehicles.size(),
		"tuned_vehicles": tuned_vehicle_count,
		"maxed_vehicles": maxed_vehicle_count,
		"contacts": contacts.size(),
		"trusted_residents": trusted_resident_count,
		"close_residents": close_resident_count,
		"reputation": int(state.get("reputation", 0)),
		"jobs": jobs.size(),
		"events": int(event_stats.get("completed", 0)),
		"chapter_three": chapter_three_complete
	}


func get_definitions() -> Array:
	return DEFINITIONS.duplicate(true)
