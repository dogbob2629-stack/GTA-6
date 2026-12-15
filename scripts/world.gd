extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")
const CAR_SCRIPT = preload("res://scripts/vehicle.gd")
const DISCOVERY_SCRIPT = preload("res://scripts/discovery.gd")
const MISSION_SCRIPT = preload("res://scripts/mission_point.gd")
const PEDESTRIAN_SCRIPT = preload("res://scripts/pedestrian.gd")
const POLICE_SCRIPT = preload("res://scripts/police_unit.gd")
const WEATHER_SCRIPT = preload("res://scripts/weather_system.gd")
const SHOP_SCRIPT = preload("res://scripts/shop.gd")
const GARAGE_SCRIPT = preload("res://scripts/garage.gd")
const ACTIVITY_SCRIPT = preload("res://scripts/side_activity.gd")

var player: CharacterBody3D
var hud: CanvasLayer
var police_units: Array[Node3D] = []
var weather_controller: Node3D

func _ready() -> void:
	_build_environment()
	_build_weather_controller()
	_build_island()
	if has_node("/root/AudioSystem"):
		AudioSystem.start_ambience(self)
	_build_roads()
	_build_city()
	_build_expansion_districts()
	_build_district_roads()
	_build_shops()
	_build_garage()
	_build_side_activities()
	_build_pedestrians()
	_build_landmarks()
	_build_vehicle()
	_build_traffic()
	_build_player()
	if weather_controller:
		weather_controller.set("follow_target", player)
	_build_missions()
	_restore_saved_state()
	_build_hud()
	_spawn_owned_garage_cars()
	if has_node("/root/WantedSystem"):
		WantedSystem.wanted_level_changed.connect(_on_wanted_level_changed)
		_sync_police_units(WantedSystem.wanted_level)

func _on_wanted_level_changed(level: int) -> void:
	_sync_police_units(level)
	if player:
		player.status_message = ("Уровень розыска: %d/5. Патруль направляется к тебе." % level) if level > 0 else "Розыск прекращён."
		player.message_time = 4.0

func _sync_police_units(level: int) -> void:
	var desired_count := 0
	if level >= 1:
		desired_count = 1
	if level >= 3:
		desired_count = 2
	if level >= 5:
		desired_count = 3
	while police_units.size() > desired_count:
		var unit: Node3D = police_units.pop_back()
		if is_instance_valid(unit):
			unit.queue_free()
	while police_units.size() < desired_count and player:
		var index := police_units.size()
		var unit := CharacterBody3D.new()
		unit.name = "PoliceUnit_%02d" % (index + 1)
		unit.set_script(POLICE_SCRIPT)
		var angle := float(index) * TAU / 3.0
		unit.position = player.global_position + Vector3(cos(angle) * 24.0, 0.15, sin(angle) * 24.0)
		add_child(unit)
		unit.set("target_player", player)
		police_units.append(unit)

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.035, 0.12, 0.27)
	sky_mat.sky_horizon_color = Color(0.88, 0.55, 0.39)
	sky_mat.ground_bottom_color = Color(0.035, 0.075, 0.10)
	sky_mat.ground_horizon_color = Color(0.30, 0.43, 0.46)
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.88)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.06
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.2
	add_child(sun)

func _build_weather_controller() -> void:
	weather_controller = Node3D.new()
	weather_controller.name = "WeatherController"
	weather_controller.set_script(WEATHER_SCRIPT)
	add_child(weather_controller)
	var environment_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun_node := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	weather_controller.call_deferred("setup", environment_node, sun_node, player)

func _build_island() -> void:
	_add_box("Island", Vector3(0, -1.2, 0), Vector3(290, 2.4, 290), Color(0.28, 0.39, 0.28))
	_add_box("Ocean", Vector3(0, -2.65, 0), Vector3(800, 1, 800), Color(0.035, 0.20, 0.31))
	_add_box("North beach", Vector3(0, -0.02, -136), Vector3(278, 0.22, 18), Color(0.82, 0.72, 0.54))
	_add_box("East beach", Vector3(136, -0.02, 0), Vector3(18, 0.22, 278), Color(0.82, 0.72, 0.54))
	_add_box("South beach", Vector3(0, -0.02, 136), Vector3(278, 0.22, 18), Color(0.82, 0.72, 0.54))
	_add_box("West beach", Vector3(-136, -0.02, 0), Vector3(18, 0.22, 278), Color(0.82, 0.72, 0.54))

func _build_roads() -> void:
	_add_box("Ocean Drive", Vector3(0, 0.02, 12), Vector3(15, 0.16, 190), Color(0.075, 0.085, 0.095))
	_add_box("Downtown Boulevard", Vector3(0, 0.03, -24), Vector3(190, 0.16, 13), Color(0.075, 0.085, 0.095))
	_add_box("Harbor Road", Vector3(-58, 0.03, 30), Vector3(13, 0.16, 145), Color(0.075, 0.085, 0.095))
	for z in range(-76, 100, 12):
		_add_box("Road marking", Vector3(0, 0.12, z), Vector3(0.20, 0.025, 4.0), Color(0.95, 0.82, 0.47), false)
	for x in range(-88, 100, 12):
		_add_box("Road marking", Vector3(x, 0.12, -24), Vector3(4.0, 0.025, 0.20), Color(0.95, 0.82, 0.47), false)

func _build_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2629
	for x in range(-6, 7):
		for z in range(-6, 7):
			if abs(x) < 2 and abs(z) < 2:
				continue
			if rng.randf() < 0.22:
				continue
			var h := rng.randf_range(7.0, 29.0)
			var width := rng.randf_range(6.0, 10.0)
			var depth := rng.randf_range(6.0, 10.0)
			var pos := Vector3(x * 14.0, h * 0.5, z * 14.0)
			var tint := rng.randf_range(-0.035, 0.035)
			var color := Color(0.55 + tint, 0.59 + tint, 0.61 + tint)
			_add_box("Building", pos, Vector3(width, h, depth), color)
			_add_building_windows(pos, width, h, depth)
			if rng.randf() > 0.48:
				_add_palm(Vector3(pos.x + width * 0.8, 0, pos.z + depth * 0.7), rng)
	for i in range(8):
		_add_box("Low coastal house", Vector3(-82 + i * 22, 3.2, 72), Vector3(13, 6.4, 10), Color(0.78, 0.63, 0.48))



func _add_building_windows(pos: Vector3, width: float, height: float, depth: float) -> void:
	var columns := maxi(2, int(floor(width / 2.2)))
	var floors := maxi(2, int(floor(height / 3.2)))
	var window_mesh := QuadMesh.new()
	window_mesh.size = Vector2(0.92, 1.18)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.055, 0.16, 0.22, 1.0)
	glass.metallic = 0.28
	glass.roughness = 0.2
	glass.emission_enabled = true
	glass.emission = Color(0.018, 0.055, 0.075)
	var windows := MultiMesh.new()
	windows.transform_format = MultiMesh.TRANSFORM_3D
	windows.mesh = window_mesh
	windows.instance_count = columns * floors
	var index := 0
	for floor_index in range(floors):
		for column_index in range(columns):
			var x := (float(column_index) - float(columns - 1) * 0.5) * (width / float(columns))
			var y := 1.8 + float(floor_index) * 2.7
			windows.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(x, y, 0)))
			index += 1
	var facade := MultiMeshInstance3D.new()
	facade.name = "FacadeWindows"
	facade.multimesh = windows
	facade.material_override = glass
	facade.position = Vector3(pos.x, 0, pos.z + depth * 0.5 + 0.035)
	add_child(facade)

func _build_expansion_districts() -> void:
	# Airport district: runway, taxi lines and a compact terminal.
	_add_box("Coastline Airport Runway", Vector3(91, 0.08, -105), Vector3(76, 0.16, 13), Color(0.075, 0.085, 0.095))
	_add_box("Airport Runway Centerline", Vector3(91, 0.18, -105), Vector3(66, 0.025, 0.22), Color(0.92, 0.91, 0.78), false)
	for index in range(10):
		_add_box("Runway Dash %02d" % index, Vector3(59 + index * 7.0, 0.19, -105), Vector3(2.4, 0.03, 0.16), Color(1.0, 0.96, 0.82), false)
	_add_box("Airport Terminal", Vector3(88, 3.2, -88), Vector3(28, 6.4, 13), Color(0.66, 0.72, 0.72))
	_add_box("Airport Hangar", Vector3(119, 4.0, -111), Vector3(16, 8, 15), Color(0.42, 0.48, 0.51))
	_add_box("Airport Control Tower", Vector3(70, 8.0, -89), Vector3(5, 16, 5), Color(0.72, 0.76, 0.74))
	_add_box("Airport Tower Glass", Vector3(70, 15.0, -89), Vector3(5.3, 2.0, 5.3), Color(0.08, 0.24, 0.31), false)

	# Forest preserve: a walkable green belt with a dirt trail.
	_add_box("Pine Preserve Trail", Vector3(-111, 0.035, -5), Vector3(9, 0.12, 72), Color(0.39, 0.31, 0.20))
	var forest_rng := RandomNumberGenerator.new()
	forest_rng.seed = 91027
	for index in range(22):
		var tree_x := forest_rng.randf_range(-132.0, -91.0)
		var tree_z := forest_rng.randf_range(-47.0, 39.0)
		if absf(tree_x + 111.0) < 7.0:
			continue
		_add_pine_tree(Vector3(tree_x, 0, tree_z), forest_rng.randf_range(0.82, 1.28))

	# Working harbor: container stacks, loading apron and crane frames.
	_add_box("South Container Port Apron", Vector3(111, 0.08, 103), Vector3(46, 0.18, 34), Color(0.25, 0.29, 0.30))
	var container_colors: Array[Color] = [
		Color(0.62, 0.19, 0.13), Color(0.12, 0.34, 0.43),
		Color(0.72, 0.48, 0.16), Color(0.22, 0.39, 0.27)
	]
	for index in range(8):
		var row := index / 4
		var column := index % 4
		var container_position := Vector3(95 + column * 10.0, 1.35 + (1.0 if index % 3 == 0 else 0.0), 93 + row * 9.0)
		_add_box("Cargo Container %02d" % index, container_position, Vector3(8.5, 2.7, 7.5), container_colors[index % container_colors.size()])
	_add_box("Harbor Crane Left", Vector3(91, 7.0, 119), Vector3(1.0, 14.0, 1.0), Color(0.82, 0.56, 0.14))
	_add_box("Harbor Crane Right", Vector3(125, 7.0, 119), Vector3(1.0, 14.0, 1.0), Color(0.82, 0.56, 0.14))
	_add_box("Harbor Crane Beam", Vector3(108, 14.0, 119), Vector3(35, 1.0, 1.0), Color(0.82, 0.56, 0.14))
	_add_box("Harbor Crane Trolley", Vector3(113, 12.5, 119), Vector3(2.0, 2.0, 2.0), Color(0.12, 0.15, 0.17))


func _build_district_roads() -> void:
	# Airport access: a short branch from the boulevard approaches the terminal
	# from the south, leaving the terminal and runway unobstructed.
	_add_box("Airport Access Road", Vector3(55, 0.035, -48), Vector3(8.5, 0.17, 48), Color(0.075, 0.085, 0.095))
	_add_box("Airport Terminal Approach", Vector3(71.5, 0.035, -72), Vector3(33, 0.17, 8.5), Color(0.075, 0.085, 0.095))
	for z in range(-68, -28, 10):
		_add_box("Airport Road Marking", Vector3(55, 0.135, z), Vector3(0.18, 0.025, 3.2), Color(0.95, 0.82, 0.47), false)
	for x in range(60, 87, 9):
		_add_box("Airport Approach Marking", Vector3(x, 0.135, -72), Vector3(3.0, 0.025, 0.18), Color(0.95, 0.82, 0.47), false)

	# Forest road links the western city edge to the existing ranger trail.
	_add_box("Forest Access Road", Vector3(-84.5, 0.035, 14), Vector3(53, 0.17, 8.5), Color(0.075, 0.085, 0.095))
	for x in range(-105, -62, 9):
		_add_box("Forest Road Marking", Vector3(x, 0.135, 14), Vector3(3.0, 0.025, 0.18), Color(0.95, 0.82, 0.47), false)

	# The existing Ocean Drive continues into a port access spur.
	_add_box("South Port Access Road", Vector3(55.5, 0.035, 103), Vector3(111, 0.17, 8.5), Color(0.075, 0.085, 0.095))
	for x in range(8, 105, 10):
		_add_box("Port Road Marking", Vector3(x, 0.135, 103), Vector3(3.2, 0.025, 0.18), Color(0.95, 0.82, 0.47), false)

	# Low, non-colliding shoulders make the road edges readable without
	# creating extra physics bodies on the mobile build.
	for x in [50.0, 60.0]:
		_add_box("Airport Road Shoulder", Vector3(x, 0.018, -48), Vector3(0.65, 0.035, 48), Color(0.36, 0.37, 0.34), false)
	for z in [9.0, 19.0]:
		_add_box("Forest Road Shoulder", Vector3(-84.5, 0.018, z), Vector3(53, 0.035, 0.65), Color(0.36, 0.37, 0.34), false)
	for z in [98.0, 108.0]:
		_add_box("Port Road Shoulder", Vector3(55.5, 0.018, z), Vector3(111, 0.035, 0.65), Color(0.36, 0.37, 0.34), false)

func _add_pine_tree(pos: Vector3, scale_value: float) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18 * scale_value
	trunk_mesh.bottom_radius = 0.32 * scale_value
	trunk_mesh.height = 3.2 * scale_value
	trunk.mesh = trunk_mesh
	trunk.position = pos + Vector3(0, 1.6 * scale_value, 0)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.25, 0.17, 0.11)
	trunk.material_override = bark
	add_child(trunk)
	for tier in range(3):
		var crown := MeshInstance3D.new()
		var crown_mesh := CylinderMesh.new()
		crown_mesh.top_radius = 0.0
		crown_mesh.bottom_radius = (2.0 - tier * 0.34) * scale_value
		crown_mesh.height = 3.2 * scale_value
		crown.mesh = crown_mesh
		crown.position = pos + Vector3(0, (3.0 + tier * 1.55) * scale_value, 0)
		var foliage := StandardMaterial3D.new()
		foliage.albedo_color = Color(0.045, 0.19 + tier * 0.025, 0.095)
		foliage.roughness = 0.94
		crown.material_override = foliage
		add_child(crown)

func _build_shops() -> void:
	_add_shop("24/7 MARKET", Vector3(-78, 0, -8), Color(0.12, 0.55, 0.60), [
		{"id": "water", "name": "Бутылка воды", "price": 8, "category": "food"},
		{"id": "snack", "name": "Перекус", "price": 12, "category": "food"},
		{"id": "first_aid", "name": "Аптечка", "price": 35, "category": "supplies"}
	])
	_add_shop("VICE AUTO", Vector3(66, 0, 48), Color(0.72, 0.22, 0.12), [
		{"id": "repair_kit", "name": "Набор ремонта", "price": 120, "category": "vehicle"},
		{"id": "premium_fuel", "name": "Премиальное топливо", "price": 65, "category": "vehicle"}
	])
	_add_shop("COAST CLOTHING", Vector3(55, 0, -66), Color(0.35, 0.28, 0.68), [
		{"id": "cap", "name": "Городская кепка", "price": 45, "category": "clothing"},
		{"id": "jacket", "name": "Куртка побережья", "price": 90, "category": "clothing"}
	])

func _add_shop(shop_title: String, shop_position: Vector3, color: Color, stock: Array[Dictionary]) -> void:
	var shop := Node3D.new()
	shop.name = shop_title.replace(" ", "")
	shop.set_script(SHOP_SCRIPT)
	shop.position = shop_position
	shop.configure(shop_title, color, stock)
	add_child(shop)


func _build_garage() -> void:
	var garage := Node3D.new()
	garage.name = "ViceAutoGarage"
	garage.set_script(GARAGE_SCRIPT)
	garage.position = Vector3(68, 0.05, 54)
	add_child(garage)

func _spawn_owned_garage_cars() -> void:
	var garage := get_node_or_null("ViceAutoGarage")
	if garage and garage.has_method("spawn_owned_vehicles"):
		garage.spawn_owned_vehicles()

func _build_side_activities() -> void:
	_add_side_activity(
		"market_delivery",
		"Срочная доставка",
		"Забери заказ у рынка и доставь его к старому маяку.",
		180,
		Vector3(-70, 0, -14),
		Vector3(88, 0, -82),
		Color(0.10, 0.62, 0.72)
	)
	_add_side_activity(
		"marina_supplies",
		"Снабжение марины",
		"Отвези коробку с припасами на восточную марину.",
		240,
		Vector3(58, 0, 40),
		Vector3(78, 0, 12),
		Color(0.72, 0.38, 0.12)
	)
	_add_side_activity(
		"coast_parcel",
		"Посылка на побережье",
		"Доставь посылку к южной смотровой площадке.",
		320,
		Vector3(47, 0, -58),
		Vector3(-82, 0, 72),
		Color(0.35, 0.30, 0.68)
	)

	_add_side_activity(
		"harbor_documents",
		"Документы для порта",
		"Передай документы сотруднику на дальнем причале.",
		260,
		Vector3(-56, 0, 68),
		Vector3(82, 0, 58),
		Color(0.18, 0.48, 0.68)
	)
	_add_side_activity(
		"beach_supplies",
		"Пляжное снабжение",
		"Доставь коробку с оборудованием на южный пляж.",
		210,
		Vector3(82, 0, 42),
		Vector3(0, 0, 96),
		Color(0.12, 0.62, 0.48)
	)
	_add_side_activity(
		"hill_photos",
		"Виды Вайс-Коста",
		"Отвези фотоаппарат на западную смотровую точку.",
		290,
		Vector3(-82, 0, 48),
		Vector3(-88, 0, -78),
		Color(0.56, 0.38, 0.72)
	)
	_add_side_activity(
		"marina_courier",
		"Курьер марины",
		"Передай срочную посылку на восточной стороне острова.",
		230,
		Vector3(58, 0, 32),
		Vector3(92, 0, -18),
		Color(0.72, 0.42, 0.16)
	)
	_add_side_activity(
		"coastal_rescue_kit",
		"Набор спасателя",
		"Доставь комплект первой помощи на южную спасательную станцию.",
		350,
		Vector3(-72, 0, -10),
		Vector3(72, 0, 92),
		Color(0.78, 0.24, 0.20)
	)

	_add_side_activity(
		"airport_baggage",
		"Багаж для терминала",
		"Доставь забытый багаж из городского офиса в аэропорт.",
		400,
		Vector3(46, 0, -50),
		Vector3(88, 0, -77),
		Color(0.18, 0.48, 0.72)
	)
	_add_side_activity(
		"forest_ranger_supply",
		"Запасы смотрителя",
		"Отвези комплект припасов на лесную станцию.",
		380,
		Vector3(-62, 0, 62),
		Vector3(-111, 0, 34),
		Color(0.20, 0.48, 0.25)
	)
	_add_side_activity(
		"harbor_manifest",
		"Портовая накладная",
		"Передай накладную бригадиру контейнерного причала.",
		420,
		Vector3(55, 0, 72),
		Vector3(132, 0, 124),
		Color(0.78, 0.48, 0.14)
	)

func _add_side_activity(id: String, title: String, description: String, reward: int, board_position: Vector3, target_position: Vector3, color: Color) -> void:
	var activity := Node3D.new()
	activity.name = "Activity_" + id
	activity.set_script(ACTIVITY_SCRIPT)
	activity.configure(id, title, description, reward, board_position, target_position, color)
	add_child(activity)

func _build_missions() -> void:
	_add_mission("intro_city", "Первое знакомство", "Доберись до центра города и осмотрись.", Vector3(0, 0, -2), 250, "marina_visit")
	_add_mission("marina_visit", "Морской воздух", "Посети небольшую марину на восточном побережье.", Vector3(78, 0, 12), 400, "lighthouse_trip")
	_add_mission("lighthouse_trip", "Старый маяк", "Найди маяк и заверши первое исследование побережья.", Vector3(88, 0, -82), 650, "palm_trail")
	_add_mission("palm_trail", "Тропа среди пальм", "Исследуй тихую западную поляну и найди старую отметку на карте.", Vector3(-88, 0, -78), 520, "shipwreck_story")
	_add_mission("shipwreck_story", "Следы у берега", "Доберись до юго-западного берега и осмотри место старой морской истории.", Vector3(-88, 0, 88), 700, "south_overlook")
	_add_mission("south_overlook", "Горизонт Вайс-Коста", "Поднимись к южной смотровой точке и заверши первую главу исследования острова.", Vector3(0, 0, 96), 900, "airport_transfer")
	_add_mission("airport_transfer", "Последний рейс", "Доберись до терминала Coastline Airport и проверь странную запись в журнале рейсов.", Vector3(88, 0, -77), 1100, "forest_watch")
	_add_mission("forest_watch", "Тишина заповедника", "Найди старый пост лесных смотрителей на западной тропе.", Vector3(-111, 0, 34), 1250, "harbor_shift")
	_add_mission("harbor_shift", "Ночная смена в порту", "Передай грузовые документы на южном контейнерном причале.", Vector3(132, 0, 124), 1500, "")

func _add_mission(id: String, title: String, description: String, pos: Vector3, reward: int, next_id: String) -> void:
	var point := Area3D.new()
	point.name = "Mission_" + id
	point.set_script(MISSION_SCRIPT)
	point.set("mission_id", id)
	point.set("title", title)
	point.set("description", description)
	point.set("reward", reward)
	point.set("next_mission_id", next_id)
	point.position = pos
	add_child(point)


func _build_pedestrians() -> void:
	var routes: Array[Array] = [
		[Vector3(-76, 0, -33), Vector3(-38, 0, -33), Vector3(0, 0, -33), Vector3(38, 0, -33), Vector3(76, 0, -33)],
		[Vector3(-66, 0, -58), Vector3(-66, 0, -20), Vector3(-66, 0, 18), Vector3(-66, 0, 56), Vector3(-66, 0, 82)],
		[Vector3(12, 0, -78), Vector3(12, 0, -38), Vector3(12, 0, 2), Vector3(12, 0, 42), Vector3(12, 0, 82)],
		[Vector3(70, 0, -78), Vector3(88, 0, -78), Vector3(106, 0, -78), Vector3(106, 0, -70), Vector3(88, 0, -70)],
		[Vector3(-128, 0, -36), Vector3(-111, 0, -12), Vector3(-96, 0, 12), Vector3(-111, 0, 34)],
		[Vector3(88, 0, 91), Vector3(106, 0, 91), Vector3(125, 0, 91), Vector3(125, 0, 111), Vector3(105, 0, 111)]
	]
	for route_index in range(routes.size()):
		var route: Array = routes[route_index]
		for person_index in range(4):
			var pedestrian := CharacterBody3D.new()
			pedestrian.name = "Pedestrian_%02d_%02d" % [route_index, person_index]
			pedestrian.set_script(PEDESTRIAN_SCRIPT)
			var points: Array[Vector3] = []
			for point in route:
				var adjusted: Vector3 = point
				if route_index == 0:
					adjusted.z += float(person_index) * 1.15
					adjusted.x += float(person_index) * 3.0
				elif route_index == 1:
					adjusted.x += float(person_index) * 1.15
					adjusted.z += float(person_index) * 3.0
				else:
					adjusted.x += float(person_index) * 1.15
					adjusted.z += float(person_index) * 3.0
				points.append(adjusted)
			pedestrian.set("patrol_points", points)
			pedestrian.position = points[person_index]
			add_child(pedestrian)

func _build_landmarks() -> void:
	_add_discovery("Секрет маяка", "На старом маяке спрятан знак первых исследователей.", Vector3(88, 0, -82))
	_add_discovery("Затонувшая легенда", "У берега лежит загадка, которую местные обходят стороной.", Vector3(-88, 0, 88))
	_add_discovery("Неоновая крыша", "Ты нашёл скрытую точку с видом на весь город.", Vector3(46, 0, -46))
	_add_discovery("Пальмовая поляна", "Редкое место, отмеченное на старой туристической карте.", Vector3(-88, 0, -78))
	_add_box("Lighthouse", Vector3(88, 10, -82), Vector3(5, 20, 5), Color(0.88, 0.84, 0.72))
	_add_box("Lighthouse lamp", Vector3(88, 20.5, -82), Vector3(6, 1.5, 6), Color(1.0, 0.78, 0.38), false)
	_add_discovery("Огни аэропорта", "Среди взлётных огней есть место, о котором не пишут в туристических буклетах.", Vector3(70, 0, -104))
	_add_discovery("Тихий заповедник", "Старая тропа хранит метку лесных смотрителей.", Vector3(-111, 0, 34))
	_add_discovery("Портовый сигнал", "На грузовом причале спрятан знак старой команды докеров.", Vector3(132, 0, 124))

func _add_discovery(title: String, description: String, pos: Vector3) -> void:
	var item := Area3D.new()
	item.set_script(DISCOVERY_SCRIPT)
	item.set("discovery_id", title)
	item.set("title", title)
	item.set("description", description)
	item.position = pos
	add_child(item)

func _build_vehicle() -> void:
	var car := CharacterBody3D.new()
	car.name = "Coastal Coupe"
	car.set_script(CAR_SCRIPT)
	car.position = Vector3(7, 0.1, 25)
	add_child(car)

func _build_traffic() -> void:
	var routes: Array[Array] = [
		[Vector3(-3.2, 0.1, -82), Vector3(-3.2, 0.1, -24), Vector3(-3.2, 0.1, 82), Vector3(-3.2, 0.1, -24)],
		[Vector3(3.2, 0.1, 82), Vector3(3.2, 0.1, -24), Vector3(3.2, 0.1, -82), Vector3(3.2, 0.1, -24)],
		[Vector3(-88, 0.1, -27.2), Vector3(0, 0.1, -27.2), Vector3(88, 0.1, -27.2), Vector3(0, 0.1, -27.2)],
		[Vector3(88, 0.1, -20.8), Vector3(0, 0.1, -20.8), Vector3(-88, 0.1, -20.8), Vector3(0, 0.1, -20.8)],
		[Vector3(55, 0.1, -27), Vector3(55, 0.1, -48), Vector3(55, 0.1, -68), Vector3(71, 0.1, -72), Vector3(55, 0.1, -68), Vector3(55, 0.1, -48)],
		[Vector3(3.2, 0.1, 103), Vector3(55, 0.1, 103), Vector3(105, 0.1, 103), Vector3(55, 0.1, 103)],
		[Vector3(-60, 0.1, 14), Vector3(-84, 0.1, 14), Vector3(-108, 0.1, 14), Vector3(-84, 0.1, 14)]
	]
	for index in range(routes.size()):
		var car := CharacterBody3D.new()
		car.name = "TrafficCar_%02d" % index
		car.set_script(CAR_SCRIPT)
		car.set("traffic_mode", true)
		car.set("traffic_speed", 7.5 + float(index % 2) * 1.5)
		var points: Array[Vector3] = []
		for point in routes[index]:
			points.append(point)
		car.set("patrol_points", points)
		car.position = points[0]
		car.rotation.y = atan2(-(points[1] - points[0]).x, -(points[1] - points[0]).z)
		add_child(car)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.add_to_group("player")
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 1.2, 30)
	add_child(player)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.set_script(HUD_SCRIPT)
	hud.name = "MobileHUD"
	add_child(hud)
	hud.set("target_player", player)

func _add_palm(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var trunk := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.14
	cylinder.bottom_radius = 0.25
	cylinder.height = 5.2
	trunk.mesh = cylinder
	trunk.position = pos + Vector3(0, 2.6, 0)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.34, 0.20, 0.11)
	trunk.material_override = bark
	add_child(trunk)
	for i in range(7):
		var leaf := MeshInstance3D.new()
		var blade := BoxMesh.new()
		blade.size = Vector3(0.42, 0.10, 3.8)
		leaf.mesh = blade
		leaf.position = pos + Vector3(0, 5.0, 0)
		leaf.rotation = Vector3(-0.24, i * TAU / 7.0, 0.32)
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.08, rng.randf_range(0.28, 0.40), 0.14)
		leaf.material_override = green
		add_child(leaf)

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color, solid: bool = true) -> void:
	var parent: Node3D
	if solid:
		parent = StaticBody3D.new()
	else:
		parent = Node3D.new()
	parent.name = label
	parent.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		parent.add_child(collision)
	add_child(parent)


func _restore_saved_state() -> void:
	if not has_node("/root/GameSave"):
		return
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty() or player == null:
		return
	var saved_position: Variant = state.get("player_position", player.global_position)
	if saved_position is Vector3:
		player.global_position = saved_position
	if state.has("wanted_state") and has_node("/root/WantedSystem"):
		WantedSystem.load_save_data(state.get("wanted_state", {}))

func _save_current_state() -> void:
	if not has_node("/root/GameSave") or player == null or not GameSave.has_continue_game():
		return
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return
	state["player_position"] = player.global_position
	var owned_vehicle_states: Array[Dictionary] = []
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		if not is_instance_valid(vehicle):
			continue
		var vehicle_id := str(vehicle.get("owner_vehicle_id"))
		if vehicle_id.is_empty():
			continue
		owned_vehicle_states.append({
			"id": vehicle_id,
			"position": vehicle.global_position,
			"rotation": vehicle.global_rotation,
			"durability": float(vehicle.get("durability")),
			"fuel": float(vehicle.get("fuel"))
		})
	state["owned_vehicle_states"] = owned_vehicle_states
	if has_node("/root/WantedSystem"):
		state["wanted_state"] = WantedSystem.get_save_data()
	GameSave.save_game_state(state)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_current_state()
