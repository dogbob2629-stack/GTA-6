extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")
const CAR_SCRIPT = preload("res://scripts/vehicle.gd")
const BOAT_SCRIPT = preload("res://scripts/watercraft.gd")
const DISCOVERY_SCRIPT = preload("res://scripts/discovery.gd")
const MISSION_SCRIPT = preload("res://scripts/mission_point.gd")
const PEDESTRIAN_SCRIPT = preload("res://scripts/pedestrian.gd")
const POLICE_SCRIPT = preload("res://scripts/police_unit.gd")
const WEATHER_SCRIPT = preload("res://scripts/weather_system.gd")
const SHOP_SCRIPT = preload("res://scripts/shop.gd")
const GARAGE_SCRIPT = preload("res://scripts/garage.gd")
const ACTIVITY_SCRIPT = preload("res://scripts/side_activity.gd")
const TRAFFIC_LIGHT_SCRIPT = preload("res://scripts/traffic_light.gd")
const BUILDING_INTERIOR_SCRIPT = preload("res://scripts/building_interior.gd")
const CITY_EVENT_SCRIPT = preload("res://scripts/city_event.gd")
const BUILDING_SERVICE_SCRIPT = preload("res://scripts/building_service.gd")
const WILDLIFE_SCRIPT = preload("res://scripts/ambient_wildlife.gd")

var player: CharacterBody3D
var hud: CanvasLayer
var police_units: Array[Node3D] = []
var weather_controller: Node3D
var _street_light_clock := 0.0
var _autosave_clock := 0.0
var _street_light_count := 0
var _runtime_stats: Dictionary = {}
var _stats_last_position := Vector3.ZERO
var _stats_last_position_valid := false
var _last_money_balance := -1
var world_environment_node: WorldEnvironment
var sun_light: DirectionalLight3D
var _window_lighting_initialized := false
var _windows_are_lit := false

func _process(delta: float) -> void:
	_update_world_statistics(delta)
	_autosave_clock += delta
	if _autosave_clock >= 60.0:
		_autosave_clock = 0.0
		if is_instance_valid(player) and GameSave.has_continue_game():
			_save_current_state()
	_street_light_clock += delta
	if _street_light_clock < 0.75:
		return
	_street_light_clock = 0.0
	var night := is_instance_valid(weather_controller) and weather_controller.has_method("is_night") and bool(weather_controller.call("is_night"))
	if not _window_lighting_initialized or night != _windows_are_lit:
		_set_window_lighting(night)
	_set_street_lighting(night)


func _set_street_lighting(night: bool) -> void:
	for light_node in get_tree().get_nodes_in_group("street_lights"):
		if is_instance_valid(light_node) and light_node is OmniLight3D:
			light_node.visible = night
	for lamp_node in get_tree().get_nodes_in_group("street_lamp_meshes"):
		if is_instance_valid(lamp_node) and lamp_node is MeshInstance3D:
			lamp_node.visible = night


func _ready() -> void:
	_build_environment()
	_build_weather_controller()
	_build_island()
	_build_beach_amenities()
	_build_ambient_wildlife()
	if has_node("/root/AudioSystem"):
		AudioSystem.start_ambience(self)
	_build_roads()
	_build_city()
	_build_expansion_districts()
	_build_east_promenade()
	_build_palm_grove()
	_build_district_roads()
	_build_shops()
	_build_enterable_interiors()
	_build_garage()
	_build_side_activities()
	_build_city_events()
	_build_pedestrians()
	_build_landmarks()
	_build_vehicle()
	_build_watercraft()
	_build_marina_services()
	_build_traffic()
	_build_public_transport()
	_build_traffic_lights()
	_build_player()
	if weather_controller:
		weather_controller.set("follow_target", player)
	_build_missions()
	_restore_saved_state()
	_load_world_statistics()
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
	world_env.name = "WorldEnvironment"
	world_environment_node = world_env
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
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "DirectionalLight3D"
	sun_light = sun
	sun.rotation_degrees = Vector3(-38, -28, 0)
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.2
	_apply_graphics_profile(env, sun)
	add_child(sun)

func _apply_graphics_profile(env: Environment, sun: DirectionalLight3D) -> void:
	var realistic := true
	if has_node("/root/GameSave"):
		realistic = str(GameSave.settings.get("graphics_mode", "realistic")) == "realistic"
	env.ambient_light_energy = 0.72 if realistic else 0.60
	env.tonemap_exposure = 1.08 if realistic else 1.0
	env.glow_enabled = realistic
	env.glow_intensity = 0.32 if realistic else 0.12
	env.glow_bloom = 0.06 if realistic else 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08 if realistic else 1.02
	env.adjustment_saturation = 1.12 if realistic else 1.04
	sun.light_energy = 1.25 if realistic else 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0 if realistic else 72.0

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
	_build_ocean_surface()
	_add_box("North beach", Vector3(0, -0.02, -136), Vector3(278, 0.22, 18), Color(0.82, 0.72, 0.54))
	_add_box("East beach", Vector3(136, -0.02, 0), Vector3(18, 0.22, 278), Color(0.82, 0.72, 0.54))
	_add_box("South beach", Vector3(0, -0.02, 136), Vector3(278, 0.22, 18), Color(0.82, 0.72, 0.54))
	_add_box("West beach", Vector3(-136, -0.02, 0), Vector3(18, 0.22, 278), Color(0.82, 0.72, 0.54))


func _build_ocean_surface() -> void:
	var ocean := MeshInstance3D.new()
	ocean.name = "AnimatedOcean"
	var plane := PlaneMesh.new()
	plane.size = Vector2(800, 800)
	plane.subdivide_width = 80
	plane.subdivide_depth = 80
	ocean.mesh = plane
	ocean.position.y = -0.12
	var water_shader := Shader.new()
	water_shader.code = """
shader_type spatial;
render_mode cull_back, depth_draw_opaque;
uniform vec3 deep_color : source_color = vec3(0.012, 0.105, 0.19);
uniform vec3 shallow_color : source_color = vec3(0.025, 0.34, 0.39);
uniform float wave_height = 0.075;
uniform float wave_speed = 0.72;
varying vec3 world_position;
void vertex() {
	float wave_a = sin(VERTEX.x * 0.055 + TIME * wave_speed);
	float wave_b = cos(VERTEX.z * 0.047 - TIME * wave_speed * 0.73);
	float wave_c = sin((VERTEX.x + VERTEX.z) * 0.026 + TIME * 0.42);
	VERTEX.y += (wave_a * 0.48 + wave_b * 0.34 + wave_c * 0.18) * wave_height;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float distance_from_center = length(world_position.xz) / 210.0;
	float shallows = 1.0 - smoothstep(0.25, 0.95, distance_from_center);
	float ripple = sin(world_position.x * 0.12 + TIME * 0.8) * cos(world_position.z * 0.09 - TIME * 0.63);
	float glint = smoothstep(0.72, 0.98, ripple) * 0.10;
	vec3 water = mix(deep_color, shallow_color, shallows * 0.52);
	ALBEDO = water + vec3(glint * 0.42, glint * 0.72, glint);
	ROUGHNESS = 0.24;
	METALLIC = 0.18;
	SPECULAR = 0.72;
}
"""
	var water_material := ShaderMaterial.new()
	water_material.shader = water_shader
	ocean.material_override = water_material
	add_child(ocean)


func _build_beach_amenities() -> void:
	var beach_colors: Array[Color] = [
		Color(0.94, 0.38, 0.24), Color(0.20, 0.62, 0.88),
		Color(0.96, 0.78, 0.28), Color(0.26, 0.68, 0.48)
	]
	for index in range(5):
		var offset := -88.0 + float(index) * 44.0
		_add_beach_setup(Vector3(offset, 0.10, -136), beach_colors[index % beach_colors.size()], 0.0)
		_add_beach_setup(Vector3(offset, 0.10, 136), beach_colors[(index + 2) % beach_colors.size()], PI)
	for index in range(3):
		var offset := -72.0 + float(index) * 72.0
		_add_beach_setup(Vector3(136, 0.10, offset), beach_colors[(index + 1) % beach_colors.size()], -PI * 0.5)
		_add_beach_setup(Vector3(-136, 0.10, offset), beach_colors[(index + 3) % beach_colors.size()], PI * 0.5)

func _add_beach_setup(pos: Vector3, canopy_color: Color, facing: float) -> void:
	var setup := Node3D.new()
	setup.name = "BeachAmenities"
	setup.add_to_group("beach_amenities")
	setup.position = pos
	setup.rotation.y = facing
	add_child(setup)
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.035
	pole_mesh.bottom_radius = 0.055
	pole_mesh.height = 2.25
	pole.mesh = pole_mesh
	pole.position.y = 1.12
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.78, 0.78, 0.72)
	pole_material.metallic = 0.42
	pole.material_override = pole_material
	setup.add_child(pole)
	var canopy := MeshInstance3D.new()
	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 0.10
	canopy_mesh.bottom_radius = 1.22
	canopy_mesh.height = 0.22
	canopy.mesh = canopy_mesh
	canopy.position.y = 2.28
	var canopy_material := StandardMaterial3D.new()
	canopy_material.albedo_color = canopy_color
	canopy_material.roughness = 0.72
	canopy.material_override = canopy_material
	setup.add_child(canopy)
	for side in [-1.0, 1.0]:
		var lounger := MeshInstance3D.new()
		var lounger_mesh := BoxMesh.new()
		lounger_mesh.size = Vector3(1.65, 0.13, 0.58)
		lounger.mesh = lounger_mesh
		lounger.position = Vector3(side * 1.1, 0.32, 0.0)
		lounger.rotation.y = side * 0.12
		var fabric := StandardMaterial3D.new()
		fabric.albedo_color = canopy_color.lightened(0.22)
		fabric.roughness = 0.88
		lounger.material_override = fabric
		setup.add_child(lounger)
		for leg_side in [-1.0, 1.0]:
			var leg := MeshInstance3D.new()
			var leg_mesh := BoxMesh.new()
			leg_mesh.size = Vector3(0.09, 0.34, 0.09)
			leg.mesh = leg_mesh
			leg.position = Vector3(side * 1.1 + leg_side * 0.62, 0.15, 0.0)
			var frame := StandardMaterial3D.new()
			frame.albedo_color = Color(0.82, 0.83, 0.78)
			leg.material_override = frame
			setup.add_child(leg)
	var table := MeshInstance3D.new()
	var table_mesh := CylinderMesh.new()
	table_mesh.top_radius = 0.36
	table_mesh.bottom_radius = 0.36
	table_mesh.height = 0.10
	table.mesh = table_mesh
	table.position = Vector3(0, 0.58, 1.45)
	var table_material := StandardMaterial3D.new()
	table_material.albedo_color = Color(0.91, 0.87, 0.75)
	table.material_override = table_material
	setup.add_child(table)
	var bin := MeshInstance3D.new()
	var bin_mesh := CylinderMesh.new()
	bin_mesh.top_radius = 0.22
	bin_mesh.bottom_radius = 0.25
	bin_mesh.height = 0.72
	bin.mesh = bin_mesh
	bin.position = Vector3(2.6, 0.36, 1.0)
	var bin_material := StandardMaterial3D.new()
	bin_material.albedo_color = Color(0.12, 0.30, 0.27)
	bin_material.roughness = 0.9
	bin.material_override = bin_material
	setup.add_child(bin)

func _build_ambient_wildlife() -> void:
	var wildlife := Node3D.new()
	wildlife.name = "CoastalWildlife"
	wildlife.set_script(WILDLIFE_SCRIPT)
	add_child(wildlife)

func _build_roads() -> void:
	_add_box("Ocean Drive", Vector3(0, 0.02, 12), Vector3(15, 0.16, 190), Color(0.075, 0.085, 0.095))
	_add_box("Downtown Boulevard", Vector3(0, 0.03, -24), Vector3(190, 0.16, 13), Color(0.075, 0.085, 0.095))
	_add_box("Harbor Road", Vector3(-58, 0.03, 30), Vector3(13, 0.16, 145), Color(0.075, 0.085, 0.095))
	for z in range(-76, 100, 12):
		_add_box("Road marking", Vector3(0, 0.12, z), Vector3(0.20, 0.025, 4.0), Color(0.95, 0.82, 0.47), false)
	for x in range(-88, 100, 12):
		_add_box("Road marking", Vector3(x, 0.12, -24), Vector3(4.0, 0.025, 0.20), Color(0.95, 0.82, 0.47), false)

	_add_roadside_safety("Ocean Drive", Vector3(-8.1, 0.10, 12), Vector3(1.0, 0.20, 190))
	_add_roadside_safety("Ocean Drive", Vector3(8.1, 0.10, 12), Vector3(1.0, 0.20, 190))
	_add_roadside_safety("Downtown Boulevard", Vector3(0, 0.10, -31.1), Vector3(190, 0.20, 1.0))
	_add_roadside_safety("Downtown Boulevard", Vector3(0, 0.10, -16.9), Vector3(190, 0.20, 1.0))
	_add_roadside_safety("Harbor Road", Vector3(-65.1, 0.10, 30), Vector3(1.0, 0.20, 145))
	_add_roadside_safety("Harbor Road", Vector3(-50.9, 0.10, 30), Vector3(1.0, 0.20, 145))

func _add_roadside_safety(road_name: String, position: Vector3, size: Vector3) -> void:
	var sidewalk := _add_box(road_name + " Sidewalk", position, size, Color(0.43, 0.45, 0.44), false)
	sidewalk.add_to_group("roadside_infrastructure")
	var edge := _add_box(road_name + " Curb", position + Vector3(0, 0.12, 0), Vector3(size.x, 0.12, size.z), Color(0.68, 0.67, 0.60), false)
	edge.add_to_group("roadside_infrastructure")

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
			if h >= 12.0:
				_add_rooftop_equipment(pos, width, h, depth, rng)
			if rng.randf() > 0.48:
				_add_palm(Vector3(pos.x + width * 0.8, 0, pos.z + depth * 0.7), rng)
	for i in range(8):
		_add_box("Low coastal house", Vector3(-82 + i * 22, 3.2, 72), Vector3(13, 6.4, 10), Color(0.78, 0.63, 0.48))



func _add_rooftop_equipment(pos: Vector3, width: float, height: float, depth: float, rng: RandomNumberGenerator) -> void:
	var rooftop := Node3D.new()
	rooftop.name = "RooftopEquipment"
	rooftop.add_to_group("rooftop_details")
	rooftop.position = pos + Vector3(0, height * 0.5 + 0.35, 0)
	add_child(rooftop)
	var equipment_count := rng.randi_range(1, 2)
	for index in range(equipment_count):
		var unit := MeshInstance3D.new()
		unit.name = "RooftopHVAC_%02d" % index
		var unit_mesh := BoxMesh.new()
		unit_mesh.size = Vector3(minf(2.0, width * 0.28), 0.72, minf(1.45, depth * 0.28))
		unit.mesh = unit_mesh
		unit.position = Vector3(rng.randf_range(-width * 0.22, width * 0.22), 0.42, rng.randf_range(-depth * 0.20, depth * 0.20))
		var casing := StandardMaterial3D.new()
		casing.albedo_color = Color(0.34, 0.39, 0.41)
		casing.metallic = 0.42
		casing.roughness = 0.68
		unit.material_override = casing
		rooftop.add_child(unit)
		var vent := MeshInstance3D.new()
		vent.name = "RooftopVent_%02d" % index
		var vent_mesh := BoxMesh.new()
		vent_mesh.size = Vector3(0.9, 0.12, 0.62)
		vent.mesh = vent_mesh
		vent.position = unit.position + Vector3(0, 0.42, 0)
		var vent_material := StandardMaterial3D.new()
		vent_material.albedo_color = Color(0.19, 0.23, 0.25)
		vent.material_override = vent_material
		rooftop.add_child(vent)
	if rng.randf() < 0.38:
		var tank := MeshInstance3D.new()
		tank.name = "RooftopWaterTank"
		var tank_mesh := CylinderMesh.new()
		tank_mesh.top_radius = 0.48
		tank_mesh.bottom_radius = 0.52
		tank_mesh.height = 1.45
		tank.mesh = tank_mesh
		tank.position = Vector3(width * 0.22, 0.78, depth * 0.18)
		var tank_material := StandardMaterial3D.new()
		tank_material.albedo_color = Color(0.49, 0.54, 0.55)
		tank_material.metallic = 0.52
		tank.material_override = tank_material
		rooftop.add_child(tank)


func _add_building_windows(pos: Vector3, width: float, height: float, depth: float) -> void:
	var floors := maxi(2, int(floor(height / 3.2)))
	var window_mesh := QuadMesh.new()
	window_mesh.size = Vector2(0.92, 1.18)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.055, 0.16, 0.22, 1.0)
	glass.metallic = 0.28
	glass.roughness = 0.2
	glass.emission_enabled = true
	glass.emission = Color(0.018, 0.055, 0.075)
	var facade_specs: Array[Dictionary] = [
		{"span": width, "offset": Vector3(0, 0, depth * 0.5 + 0.035), "yaw": 0.0},
		{"span": width, "offset": Vector3(0, 0, -depth * 0.5 - 0.035), "yaw": PI},
		{"span": depth, "offset": Vector3(width * 0.5 + 0.035, 0, 0), "yaw": PI * 0.5},
		{"span": depth, "offset": Vector3(-width * 0.5 - 0.035, 0, 0), "yaw": -PI * 0.5}
	]
	var total_windows := 0
	for facade_spec in facade_specs:
		var facade_width := float(facade_spec["span"])
		total_windows += maxi(2, int(floor(facade_width / 2.2))) * floors
	var windows := MultiMesh.new()
	windows.transform_format = MultiMesh.TRANSFORM_3D
	windows.mesh = window_mesh
	windows.instance_count = total_windows
	var index := 0
	for facade_spec in facade_specs:
		var facade_width := float(facade_spec["span"])
		var columns := maxi(2, int(floor(facade_width / 2.2)))
		var yaw := float(facade_spec["yaw"])
		var rotation_basis := Basis(Vector3.UP, yaw)
		var offset: Vector3 = facade_spec["offset"]
		for floor_index in range(floors):
			for column_index in range(columns):
				var x := (float(column_index) - float(columns - 1) * 0.5) * (facade_width / float(columns))
				var y := 1.8 + float(floor_index) * 2.7
				var local_position := offset + rotation_basis * Vector3(x, y, 0)
				windows.set_instance_transform(index, Transform3D(rotation_basis, local_position))
				index += 1
	var facade := MultiMeshInstance3D.new()
	facade.name = "FacadeWindows"
	facade.add_to_group("building_facades")
	facade.multimesh = windows
	facade.material_override = glass
	facade.position = pos
	add_child(facade)


func _set_window_lighting(night: bool) -> void:
	_windows_are_lit = night
	_window_lighting_initialized = true
	var glow_color := Color(0.92, 0.62, 0.32) if night else Color(0.018, 0.055, 0.075)
	for facade in get_tree().get_nodes_in_group("building_facades"):
		if not is_instance_valid(facade):
			continue
		var glass := facade.get("material_override") as StandardMaterial3D
		if glass:
			glass.emission_enabled = true
			glass.emission = glow_color

func _build_expansion_districts() -> void:
	# Airport district: runway, taxi lines and a compact terminal.
	_add_box("Coastline Airport Runway", Vector3(91, 0.08, -105), Vector3(76, 0.16, 13), Color(0.075, 0.085, 0.095))
	_add_box("Airport Runway Centerline", Vector3(91, 0.18, -105), Vector3(66, 0.025, 0.22), Color(0.92, 0.91, 0.78), false)
	for index in range(10):
		_add_box("Runway Dash %02d" % index, Vector3(59 + index * 7.0, 0.19, -105), Vector3(2.4, 0.03, 0.16), Color(1.0, 0.96, 0.82), false)
	_add_box("Airport Terminal", Vector3(88, 3.2, -88), Vector3(28, 6.4, 13), Color(0.66, 0.72, 0.72))
	_add_building_windows(Vector3(88, 3.2, -88), 28, 6.4, 13)
	_add_box("Airport Terminal Entrance Canopy", Vector3(88, 2.7, -80.9), Vector3(12, 0.28, 2.2), Color(0.18, 0.28, 0.32), false)
	_add_box("Airport Terminal Sign", Vector3(88, 5.2, -80.95), Vector3(8.5, 0.72, 0.22), Color(0.08, 0.23, 0.30), false)
	for lamp_x in [62.0, 88.0, 114.0]:
		_add_promenade_lamp(Vector3(lamp_x, 0, -78))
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
		var rib_color := container_colors[index % container_colors.size()].lightened(0.13)
		for rib_index in range(5):
			var rib_x := container_position.x - 3.35 + float(rib_index) * 1.68
			var cargo_rib := _add_box("Cargo Rib %02d_%02d" % [index, rib_index], Vector3(rib_x, container_position.y, container_position.z + 3.79), Vector3(0.10, 2.42, 0.075), rib_color, false)
			cargo_rib.add_to_group("cargo_container_details")
		var cargo_rail := _add_box("Cargo Top Rail %02d" % index, container_position + Vector3(0, 1.31, 0), Vector3(8.35, 0.08, 7.38), rib_color.darkened(0.12), false)
		cargo_rail.add_to_group("cargo_container_details")
	_add_box("Harbor Crane Left", Vector3(91, 7.0, 119), Vector3(1.0, 14.0, 1.0), Color(0.82, 0.56, 0.14))
	_add_box("Harbor Crane Right", Vector3(125, 7.0, 119), Vector3(1.0, 14.0, 1.0), Color(0.82, 0.56, 0.14))
	_add_box("Harbor Crane Beam", Vector3(108, 14.0, 119), Vector3(35, 1.0, 1.0), Color(0.82, 0.56, 0.14))
	_add_box("Harbor Crane Trolley", Vector3(113, 12.5, 119), Vector3(2.0, 2.0, 2.0), Color(0.12, 0.15, 0.17))
	for lamp_position in [Vector3(88, 0, 88), Vector3(133, 0, 88), Vector3(88, 0, 119), Vector3(133, 0, 119)]:
		_add_promenade_lamp(lamp_position)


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

func _build_east_promenade() -> void:
	# A new walkable coastal quarter with a hotel, diner, public boardwalk and rescue point.
	_add_box("Promenade Coastal Boulevard", Vector3(108, 0.035, 8), Vector3(8.5, 0.17, 156), Color(0.075, 0.085, 0.095))
	for z in range(-64, 84, 10):
		_add_box("Promenade Lane Marking", Vector3(108, 0.135, z), Vector3(0.18, 0.025, 3.2), Color(0.95, 0.82, 0.47), false)
	for x in [103.0, 113.0]:
		_add_box("Promenade Road Shoulder", Vector3(x, 0.018, 8), Vector3(0.65, 0.035, 156), Color(0.36, 0.37, 0.34), false)

	# Hotel and diner: separate collision shells and detailed facade elements.
	_add_box("Seabreeze Hotel", Vector3(88, 4.2, -43), Vector3(19, 8.4, 17), Color(0.72, 0.68, 0.57))
	_add_box("Hotel Roof Canopy", Vector3(88, 8.65, -43), Vector3(20, 0.35, 18), Color(0.16, 0.28, 0.34), false)
	_add_box("Hotel Entrance", Vector3(88, 1.8, -34.25), Vector3(5.5, 3.6, 0.18), Color(0.10, 0.25, 0.31), false)
	_add_box("Hotel Sign", Vector3(88, 7.2, -34.0), Vector3(9.0, 1.0, 0.25), Color(0.08, 0.48, 0.58), false)
	_add_building_windows(Vector3(88, 0, -43), 19, 8.4, 17)
	_add_box("Coastline Diner Building", Vector3(89, 2.5, -8), Vector3(16, 5, 12), Color(0.76, 0.72, 0.62))
	_add_box("Diner Awning", Vector3(89, 4.15, -1.65), Vector3(17, 0.45, 2.2), Color(0.72, 0.20, 0.15), false)
	_add_box("Diner Front Glass", Vector3(89, 1.8, -1.85), Vector3(11, 2.8, 0.12), Color(0.08, 0.25, 0.31), false)
	_add_box("Diner Sign", Vector3(89, 4.55, -1.7), Vector3(8.0, 0.75, 0.25), Color(0.96, 0.72, 0.35), false)

	# Boardwalk, pier, seating and a lifeguard station.
	_add_box("East Coast Boardwalk", Vector3(129, 0.12, 20), Vector3(9, 0.32, 106), Color(0.48, 0.32, 0.20))
	_add_box("Boardwalk Pier", Vector3(137, 0.08, 8), Vector3(13, 0.30, 18), Color(0.43, 0.29, 0.18))
	for z in range(-28, 72, 8):
		_add_box("Boardwalk Plank Seam", Vector3(129, 0.29, z), Vector3(8.7, 0.025, 0.10), Color(0.28, 0.20, 0.14), false)
	_add_box("Lifeguard Station", Vector3(120, 2.5, 60), Vector3(5.0, 5.0, 5.0), Color(0.90, 0.86, 0.72))
	_add_box("Lifeguard Roof", Vector3(120, 5.25, 60), Vector3(6.0, 0.55, 6.0), Color(0.78, 0.20, 0.14), false)
	_add_box("Lifeguard Front Window", Vector3(120, 3.4, 57.42), Vector3(3.2, 1.25, 0.12), Color(0.10, 0.29, 0.36), false)
	for z in [-22.0, 2.0, 26.0, 50.0]:
		_add_promenade_bench(Vector3(123, 0.34, z))
	for z in [-48.0, -18.0, 12.0, 42.0, 72.0]:
		_add_promenade_lamp(Vector3(103, 0, z))
		_add_promenade_lamp(Vector3(134, 0, z))
	_add_palm(Vector3(118, 0, -66), RandomNumberGenerator.new())
	_add_palm(Vector3(137, 0, -60), RandomNumberGenerator.new())
	_add_palm(Vector3(118, 0, 82), RandomNumberGenerator.new())

	_add_shop("COAST DINER", Vector3(89, 0, -7), Color(0.72, 0.24, 0.16), [
		{"id": "coffee", "name": "Кофе с собой", "price": 14, "category": "food"},
		{"id": "sandwich", "name": "Сэндвич", "price": 22, "category": "food"},
		{"id": "beach_kit", "name": "Пляжный набор", "price": 48, "category": "supplies"}
	])

func _add_promenade_lamp(pos: Vector3) -> void:
	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.07
	post_mesh.bottom_radius = 0.11
	post_mesh.height = 4.2
	post.mesh = post_mesh
	post.position = pos + Vector3(0, 2.1, 0)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.12, 0.16, 0.19)
	metal.metallic = 0.62
	metal.roughness = 0.38
	post.material_override = metal
	add_child(post)
	var lamp := MeshInstance3D.new()
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.32
	lamp_mesh.height = 0.64
	lamp.mesh = lamp_mesh
	lamp.position = pos + Vector3(0, 4.15, 0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.78, 0.48)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.48, 0.18) * 1.6
	lamp.material_override = glow
	lamp.visible = false
	lamp.add_to_group("street_lamp_meshes")
	add_child(lamp)
	_street_light_count += 1
	if _street_light_count % 2 == 0:
		var street_light := OmniLight3D.new()
		street_light.name = "NightStreetLight"
		street_light.position = pos + Vector3(0, 3.75, 0)
		street_light.light_color = Color(1.0, 0.72, 0.43)
		street_light.light_energy = 0.72
		street_light.omni_range = 8.5
		street_light.shadow_enabled = false
		street_light.visible = false
		street_light.add_to_group("street_lights")
		add_child(street_light)

func _add_promenade_bench(pos: Vector3) -> void:
	_add_box("Promenade Bench Seat", pos, Vector3(2.4, 0.18, 0.65), Color(0.34, 0.22, 0.14), false)
	_add_box("Promenade Bench Back", pos + Vector3(0, 0.52, -0.25), Vector3(2.4, 0.72, 0.16), Color(0.34, 0.22, 0.14), false)
	for x_offset in [-0.85, 0.85]:
		_add_box("Promenade Bench Leg", pos + Vector3(x_offset, -0.22, 0), Vector3(0.12, 0.55, 0.48), Color(0.12, 0.15, 0.17), false)

func _build_palm_grove() -> void:
	# A compact residential quarter with a community square and public transport stop.
	_add_box("Palm Grove Main Street", Vector3(-91, 0.035, 61), Vector3(8.5, 0.17, 74), Color(0.075, 0.085, 0.095))
	_add_box("Palm Grove Cross Street", Vector3(-101, 0.035, 43), Vector3(30, 0.17, 8.5), Color(0.075, 0.085, 0.095))
	for z in range(28, 94, 10):
		_add_box("Palm Grove Lane Marking", Vector3(-91, 0.135, z), Vector3(0.18, 0.025, 3.2), Color(0.95, 0.82, 0.47), false)
	for x in range(-112, -82, 9):
		_add_box("Palm Grove Cross Marking", Vector3(x, 0.135, 43), Vector3(3.0, 0.025, 0.18), Color(0.95, 0.82, 0.47), false)

	var house_positions: Array[Vector3] = [
		Vector3(-113, 3.0, 53), Vector3(-88, 3.4, 53),
		Vector3(-113, 3.1, 91), Vector3(-88, 3.2, 91)
	]
	var house_colors: Array[Color] = [
		Color(0.76, 0.60, 0.44), Color(0.66, 0.72, 0.68),
		Color(0.78, 0.72, 0.56), Color(0.62, 0.52, 0.43)
	]
	for index in range(house_positions.size()):
		var pos := house_positions[index]
		_add_box("Palm Grove Home %02d" % index, pos, Vector3(14, 6.0 + float(index % 2) * 0.8, 12), house_colors[index])
		_add_box("Palm Grove Roof %02d" % index, pos + Vector3(0, 3.2 + float(index % 2) * 0.4, 0), Vector3(14.8, 0.45, 12.8), Color(0.24, 0.19, 0.16), false)
		_add_building_windows(pos, 14, 6.0 + float(index % 2) * 0.8, 12)
		_add_box("Home Front Door %02d" % index, pos + Vector3(0, -1.0, 6.08), Vector3(1.7, 2.8, 0.12), Color(0.20, 0.13, 0.09), false)

	# Small public park and children's play area.
	_add_box("Palm Grove Community Park", Vector3(-119, 0.08, 77), Vector3(19, 0.18, 30), Color(0.20, 0.38, 0.22))
	_add_box("Playground Safety Surface", Vector3(-119, 0.20, 77), Vector3(10, 0.12, 12), Color(0.58, 0.38, 0.24), false)
	_add_box("Playground Slide Platform", Vector3(-119, 1.25, 77), Vector3(2.4, 0.35, 2.4), Color(0.82, 0.32, 0.16), false)
	_add_box("Playground Slide", Vector3(-119, 0.75, 79.0), Vector3(1.0, 0.12, 3.8), Color(0.16, 0.48, 0.76), false)
	_add_box("Swing Crossbar", Vector3(-124, 2.5, 72), Vector3(5.5, 0.18, 0.18), Color(0.18, 0.20, 0.22), false)
	for x_offset in [-2.2, 2.2]:
		_add_box("Swing Support", Vector3(-124 + x_offset, 1.25, 72), Vector3(0.16, 2.5, 0.16), Color(0.18, 0.20, 0.22), false)
	_add_box("Community Notice Board", Vector3(-103, 1.35, 74), Vector3(2.8, 2.7, 0.25), Color(0.35, 0.23, 0.14), false)
	_add_box("Bus Stop Shelter Roof", Vector3(-82, 3.0, 51), Vector3(7.5, 0.3, 3.0), Color(0.14, 0.24, 0.29), false)
	_add_box("Bus Stop Back Panel", Vector3(-82, 1.6, 52.3), Vector3(7.2, 3.0, 0.16), Color(0.13, 0.27, 0.31), false)
	_add_box("Bus Stop Bench", Vector3(-82, 0.55, 50.8), Vector3(4.0, 0.16, 0.65), Color(0.40, 0.26, 0.16), false)
	_add_box("Bus Stop Sign", Vector3(-78, 2.2, 49.2), Vector3(0.65, 1.4, 0.16), Color(0.10, 0.48, 0.57), false)
	for z in [36.0, 58.0, 82.0, 101.0]:
		_add_promenade_lamp(Vector3(-78, 0, z))
		_add_promenade_lamp(Vector3(-124, 0, z))
	for pos in [Vector3(-124, 0, 49), Vector3(-105, 0, 97), Vector3(-78, 0, 88)]:
		_add_palm(pos, RandomNumberGenerator.new())
	_add_discovery("Двор пальмовой рощи", "На старой скамейке оставлена памятная монета первых жителей района.", Vector3(-119, 0, 88))
	_add_discovery("Автобусная остановка", "На табличке сохранился маршрут самого первого городского автобуса.", Vector3(-78, 0, 49))
	_add_discovery("Детская площадка", "На ограждении площадки спрятан рисунок местного художника.", Vector3(-124, 0, 77))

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
	_add_shop("PALM GROVE CAFE", Vector3(-104, 0, 43), Color(0.58, 0.35, 0.18), [
		{"id": "espresso", "name": "Эспрессо", "price": 16, "category": "food"},
		{"id": "fruit_box", "name": "Коробка фруктов", "price": 26, "category": "food"},
		{"id": "local_map", "name": "Карта района", "price": 18, "category": "supplies"}
	])

func _add_shop(shop_title: String, shop_position: Vector3, color: Color, stock: Array[Dictionary]) -> void:
	var shop := Node3D.new()
	shop.name = shop_title.replace(" ", "")
	shop.set_script(SHOP_SCRIPT)
	shop.position = shop_position
	shop.configure(shop_title, color, stock)
	add_child(shop)


func _build_enterable_interiors() -> void:
	var hotel := Node3D.new()
	hotel.name = "SeabreezeHotelDoor"
	hotel.set_script(BUILDING_INTERIOR_SCRIPT)
	hotel.set("building_title", "Отель Seabreeze")
	hotel.set("interior_origin", Vector3(0, 250, 0))
	hotel.position = Vector3(88, 0, -33.5)
	add_child(hotel)

	var diner := Node3D.new()
	diner.name = "CoastlineDinerDoor"
	diner.set_script(BUILDING_INTERIOR_SCRIPT)
	diner.set("building_title", "Coastline Diner")
	diner.set("interior_origin", Vector3(30, 250, 0))
	diner.position = Vector3(89, 0, -1.2)
	add_child(diner)

	var cafe := Node3D.new()
	cafe.name = "PalmGroveCafeDoor"
	cafe.set_script(BUILDING_INTERIOR_SCRIPT)
	cafe.set("building_title", "Palm Grove Cafe")
	cafe.set("interior_origin", Vector3(60, 250, 0))
	cafe.position = Vector3(-104, 0, 38.0)
	add_child(cafe)

	var station := Node3D.new()
	station.name = "ViceCoastPoliceStationDoor"
	station.set_script(BUILDING_INTERIOR_SCRIPT)
	station.set("building_title", "Участок полиции Vice Coast")
	station.set("interior_origin", Vector3(180, 250, 0))
	station.position = Vector3(22, 0, 43)
	add_child(station)
	_add_box("Police Station Exterior", Vector3(22, 3.2, 51), Vector3(22, 6.4, 13), Color(0.54, 0.62, 0.67))
	_add_box("Police Station Sign", Vector3(22, 6.8, 44.2), Vector3(10, 1.0, 0.35), Color(0.08, 0.18, 0.27), false)
	_add_box("Police Station Parking", Vector3(22, 0.035, 35), Vector3(28, 0.14, 12), Color(0.10, 0.12, 0.13))
	for parking_x in [14.0, 22.0, 30.0]:
		_add_box("Police Parking Line", Vector3(parking_x, 0.12, 35), Vector3(0.14, 0.025, 9.0), Color(0.90, 0.90, 0.82), false)

	var home_specs: Array[Dictionary] = [
		{"title": "Дом семьи Маркес", "position": Vector3(-113, 0, 59)},
		{"title": "Дом у пальмовой улицы", "position": Vector3(-88, 0, 59)},
		{"title": "Дом на южной аллее", "position": Vector3(-113, 0, 97)},
		{"title": "Гостевой дом Palm Grove", "position": Vector3(-88, 0, 97)}
	]
	for index in range(home_specs.size()):
		var home := Node3D.new()
		home.name = "PalmGroveHomeDoor_%02d" % (index + 1)
		home.set_script(BUILDING_INTERIOR_SCRIPT)
		home.set("building_title", str(home_specs[index]["title"]))
		home.set("interior_origin", Vector3(90.0 + float(index) * 30.0, 250, 0))
		home.position = home_specs[index]["position"]
		add_child(home)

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
	_add_side_activity(
		"hotel_guest_luggage",
		"Чемодан у отеля",
		"Забери забытый чемодан у стойки отеля и доставь его на пирс.",
		460,
		Vector3(88, 0, -29),
		Vector3(137, 0, 8),
		Color(0.18, 0.52, 0.72)
	)
	_add_side_activity(
		"beach_rescue_supply",
		"Снаряжение спасателей",
		"Доставь спасательное снаряжение на пост у восточного пляжа.",
		520,
		Vector3(118, 0, 45),
		Vector3(120, 0, 60),
		Color(0.82, 0.25, 0.18)
	)
	_add_side_activity(
		"promenade_evening_delivery",
		"Вечерняя доставка",
		"Отнеси заказ посетителю на северной части променада.",
		490,
		Vector3(118, 0, -18),
		Vector3(129, 0, -42),
		Color(0.78, 0.60, 0.24)
	)
	_add_side_activity(
		"palm_grove_groceries",
		"Покупки для соседей",
		"Забери пакет в кафе и отнеси его к общественному парку.",
		340,
		Vector3(-112, 0, 34),
		Vector3(-119, 0, 77),
		Color(0.34, 0.62, 0.34)
	)
	_add_side_activity(
		"bus_stop_parcel",
		"Посылка на остановку",
		"Доставь небольшую посылку к автобусной остановке Palm Grove.",
		290,
		Vector3(-62, 0, 43),
		Vector3(-82, 0, 51),
		Color(0.20, 0.54, 0.72)
	)
	_add_side_activity(
		"park_equipment",
		"Инвентарь для парка",
		"Отвези спортивный инвентарь на площадку общественного парка.",
		390,
		Vector3(-130, 0, 62),
		Vector3(-119, 0, 77),
		Color(0.76, 0.48, 0.18)
	)

	_add_side_activity(
		"airport_catering",
		"Поставка для аэропорта",
		"Доставь коробки с питанием в служебную зону Coastline Airport.",
		560,
		Vector3(34, 0, -42),
		Vector3(108, 0, -91),
		Color(0.22, 0.48, 0.68)
	)
	_add_side_activity(
		"promenade_repairs",
		"Материалы для набережной",
		"Отвези крепёж и доски рабочим на восточный променад.",
		510,
		Vector3(52, 0, 42),
		Vector3(129, 0, 20),
		Color(0.68, 0.42, 0.20)
	)
	_add_side_activity(
		"forest_water",
		"Вода для заповедника",
		"Доставь питьевую воду на удалённый пост лесных смотрителей.",
		470,
		Vector3(-76, 0, 30),
		Vector3(-111, 0, -5),
		Color(0.20, 0.56, 0.38)
	)
	_add_side_activity(
		"harbor_toolbox",
		"Инструменты для механика",
		"Передай ящик инструментов в мастерскую контейнерного порта.",
		590,
		Vector3(66, 0, 64),
		Vector3(111, 0, 103),
		Color(0.72, 0.48, 0.16)
	)


	_add_side_activity(
		"coastline_cafe_stock",
		"Поставка в Coastline Diner",
		"Забери ящик у складского проезда и доставь продукты в закусочную.",
		620,
		Vector3(38, 0, 18),
		Vector3(89, 0, -7),
		Color(0.82, 0.48, 0.24)
	)
	_add_side_activity(
		"lighthouse_maintenance",
		"Обслуживание маяка",
		"Отвези комплект ламп и инструментов к старому маяку.",
		680,
		Vector3(24, 0, -48),
		Vector3(88, 0, -82),
		Color(0.82, 0.72, 0.34)
	)
	_add_side_activity(
		"promenade_photo_reel",
		"Кадры на променаде",
		"Доставь оборудование фотографу на восточную набережную.",
		640,
		Vector3(38, 0, 42),
		Vector3(129, 0, 50),
		Color(0.42, 0.48, 0.82)
	)
	_add_side_activity(
		"airport_maintenance_parts",
		"Детали для аэропорта",
		"Передай технический комплект сотрудникам ангара Coastline Airport.",
		720,
		Vector3(0, 0, -58),
		Vector3(108, 0, -91),
		Color(0.28, 0.56, 0.78)
	)

func _add_side_activity(id: String, title: String, description: String, reward: int, board_position: Vector3, target_position: Vector3, color: Color) -> void:
	var activity := Node3D.new()
	activity.name = "Activity_" + id
	activity.set_script(ACTIVITY_SCRIPT)
	activity.configure(id, title, description, reward, board_position, target_position, color)
	add_child(activity)

func _build_city_events() -> void:
	_add_city_event(
		"tourist_directions",
		"Заблудившийся турист",
		"Помоги туристу найти дорогу к старому маяку.",
		310,
		Vector3(-8, 0, -12),
		Vector3(88, 0, -82),
		Color(0.16, 0.72, 0.90)
	)
	_add_city_event(
		"park_supplies",
		"Помощь общественному парку",
		"Доставь коробку с инвентарём на детскую площадку Palm Grove.",
		230,
		Vector3(-78, 0, 54),
		Vector3(-119, 0, 77),
		Color(0.28, 0.82, 0.46)
	)
	_add_city_event(
		"harbor_worker_call",
		"Просьба портового рабочего",
		"Отнеси документы сотруднику у контейнерного причала.",
		360,
		Vector3(72, 0, 72),
		Vector3(132, 0, 124),
		Color(0.94, 0.62, 0.22)
	)

	_add_city_event(
		"beach_rescue_supply",
		"Срочная доставка спасателям",
		"Доставь аптечку на пост спасателей восточного пляжа.",
		420,
		Vector3(84, 0, 8),
		Vector3(120, 0, 60),
		Color(0.96, 0.36, 0.22),
		420
	)
	_add_city_event(
		"airport_lost_luggage",
		"Потерянный багаж",
		"Найди забытый чемодан у дороги и доставь его к терминалу.",
		390,
		Vector3(30, 0, -72),
		Vector3(88, 0, -77),
		Color(0.34, 0.62, 0.96),
		360
	)
	_add_city_event(
		"forest_ranger_radio",
		"Сигнал лесного рейнджера",
		"Отвези запасную радиостанцию к сторожевой тропе заповедника.",
		460,
		Vector3(-58, 0, 18),
		Vector3(-111, 0, 34),
		Color(0.32, 0.78, 0.42),
		480
	)
	_add_city_event(
		"marina_fuel_parts",
		"Запчасти для марины",
		"Доставь коробку с деталями на причал у марины.",
		340,
		Vector3(16, 0, 24),
		Vector3(52, 0, 72),
		Color(0.90, 0.72, 0.28),
		300
	)
	_add_city_event(
		"palm_grove_community",
		"Соседская помощь",
		"Отнеси набор инструментов организаторам общественного парка.",
		280,
		Vector3(-72, 0, 42),
		Vector3(-119, 0, 77),
		Color(0.72, 0.52, 0.88),
		300
	)
	_add_city_event(
		"night_diner_delivery",
		"Ночной заказ закусочной",
		"Доставь заказ к закусочной Coastline Diner.",
		315,
		Vector3(64, 0, 22),
		Vector3(89, 0, -7),
		Color(0.98, 0.62, 0.34),
		300
	)

	_add_city_event(
		"pier_fisherman",
		"Помощь рыбаку",
		"Отнеси снасти рыбаку на дальнем конце пирса.",
		380,
		Vector3(118, 0, 18),
		Vector3(137, 0, 8),
		Color(0.18, 0.68, 0.82),
		360
	)
	_add_city_event(
		"hotel_maintenance",
		"Заявка отеля",
		"Доставь комплект для ремонта к служебному входу Seabreeze.",
		440,
		Vector3(52, 0, -18),
		Vector3(88, 0, -52),
		Color(0.82, 0.66, 0.34),
		420
	)
	_add_city_event(
		"forest_first_aid",
		"Помощь рейнджеру",
		"Привези аптечку на лесной пост.",
		490,
		Vector3(-60, 0, -12),
		Vector3(-111, 0, 34),
		Color(0.24, 0.72, 0.40),
		480
	)
	_add_city_event(
		"airport_documents",
		"Документы диспетчеру",
		"Передай запечатанный пакет в административный корпус аэропорта.",
		530,
		Vector3(24, 0, -52),
		Vector3(70, 0, -89),
		Color(0.34, 0.58, 0.92),
		420
	)


	_add_city_event(
		"coastline_diner_guest",
		"Гость закусочной",
		"Помоги посетителю добраться от променада до Coastline Diner.",
		410,
		Vector3(118, 0, 26),
		Vector3(89, 0, -7),
		Color(0.94, 0.58, 0.30),
		360
	)
	_add_city_event(
		"lighthouse_signal_check",
		"Проверка маячного сигнала",
		"Доставь переносной прибор смотрителю старого маяка.",
		560,
		Vector3(12, 0, -44),
		Vector3(88, 0, -82),
		Color(0.88, 0.76, 0.32),
		480
	)
	_add_city_event(
		"airport_ground_crew",
		"Запрос наземной службы",
		"Передай комплект документов сотруднику наземной службы аэропорта.",
		610,
		Vector3(42, 0, -58),
		Vector3(108, 0, -91),
		Color(0.30, 0.58, 0.90),
		420
	)
	_add_city_event(
		"promenade_cleanup",
		"Чистая набережная",
		"Отнеси мешки и инвентарь городской бригаде на променаде.",
		470,
		Vector3(62, 0, 18),
		Vector3(129, 0, 20),
		Color(0.28, 0.72, 0.54),
		390
	)

func _add_city_event(id: String, title: String, description: String, reward: int, start_position: Vector3, target_position: Vector3, color: Color, cooldown: int = 300) -> void:
	var event_node := Node3D.new()
	event_node.name = "CityEvent_" + id
	event_node.set_script(CITY_EVENT_SCRIPT)
	event_node.configure(id, title, description, reward, start_position, target_position, color, cooldown)
	add_child(event_node)

func _build_missions() -> void:
	_add_mission("intro_city", "Первое знакомство", "Доберись до центра города и осмотрись.", Vector3(0, 0, -2), 250, "marina_visit")
	_add_mission("marina_visit", "Морской воздух", "Посети небольшую марину на восточном побережье.", Vector3(78, 0, 12), 400, "lighthouse_trip")
	_add_mission("lighthouse_trip", "Старый маяк", "Найди маяк и заверши первое исследование побережья.", Vector3(88, 0, -82), 650, "palm_trail")
	_add_mission("palm_trail", "Тропа среди пальм", "Исследуй тихую западную поляну и найди старую отметку на карте.", Vector3(-88, 0, -78), 520, "shipwreck_story")
	_add_mission("shipwreck_story", "Следы у берега", "Доберись до юго-западного берега и осмотри место старой морской истории.", Vector3(-88, 0, 88), 700, "south_overlook")
	_add_mission("south_overlook", "Горизонт Вайс-Коста", "Поднимись к южной смотровой точке и заверши первую главу исследования острова.", Vector3(0, 0, 96), 900, "airport_transfer")
	_add_mission("airport_transfer", "Последний рейс", "Доберись до терминала Coastline Airport и проверь странную запись в журнале рейсов.", Vector3(88, 0, -77), 1100, "forest_watch")
	_add_mission("forest_watch", "Тишина заповедника", "Найди старый пост лесных смотрителей на западной тропе.", Vector3(-111, 0, 34), 1250, "harbor_shift")
	_add_mission("harbor_shift", "Ночная смена в порту", "Передай грузовые документы на южном контейнерном причале.", Vector3(132, 0, 124), 1500, "promenade_night")
	_add_mission("promenade_night", "Огни после полуночи", "Проверь старую запись о ночной встрече на восточном променаде.", Vector3(129, 0, 50), 1650, "palm_grove_witness")
	_add_mission("palm_grove_witness", "Свидетель из Palm Grove", "Найди жителя района, который видел машину с портовыми номерами.", Vector3(-119, 0, 77), 1850, "police_briefing")
	_add_mission("police_briefing", "Дело Vice Coast", "Передай найденные сведения в участок и узнай, что скрывает старый отчёт.", Vector3(22, 0, 35), 2100, "airport_record")
	_add_mission("airport_record", "Запись последнего рейса", "Сверь журнал Coastline Airport и установи, кто покинул остров.", Vector3(88, 0, -77), 2450, "marina_finale")

	_add_mission("marina_finale", "Тайна старой марины", "Вернись к марине и передай финальные документы. Первая глава истории завершится.", Vector3(52, 0, 72), 3800, "hotel_guest")
	_add_mission("hotel_guest", "Гость из Seabreeze", "В отеле появился постоялец, который знает больше, чем говорит. Проверь его сообщение.", Vector3(88, 0, -34), 2200, "market_receipt")
	_add_mission("market_receipt", "Чек из центра", "Найди магазин, где был оформлен странный заказ, и изучи оставленный чек.", Vector3(-14, 0, -24), 2400, "promenade_courier")
	_add_mission("promenade_courier", "Ночной курьер", "На восточном променаде найди курьера и выясни, кому предназначалась посылка.", Vector3(134, 0, 42), 2600, "forest_archive")
	_add_mission("forest_archive", "Архив смотрителя", "В заповеднике сохранилась запись о старом маршруте. Найди архивный ящик.", Vector3(-111, 0, 34), 2900, "airport_manifest")
	_add_mission("airport_manifest", "Груз без отправителя", "Проверь грузовой манифест в аэропорту и сопоставь его с портовыми документами.", Vector3(88, 0, -77), 3300, "harbor_signal")
	_add_mission("harbor_signal", "Сигнал с причала", "Вернись в порт и раскрой, кто отправлял ночные сигналы. Заверши вторую главу истории.", Vector3(132, 0, 124), 4800, "signal_trace")
	_add_mission("signal_trace", "Источник помех", "Проследи путь сигнала от городского ретранслятора и выясни, кто менял частоту.", Vector3(0, 0, -24), 5200, "coast_guard")
	_add_mission("coast_guard", "Пост береговой охраны", "Поговори с дежурным и проверь журнал ночных вызовов.", Vector3(120, 0, 60), 5600, "tower_records")
	_add_mission("tower_records", "Данные диспетчерской", "Сверь записи аэропортовой башни с временем радиопередач.", Vector3(70, 0, -89), 6100, "forest_relay")
	_add_mission("forest_relay", "Тихий ретранслятор", "Найди лесной ретранслятор и восстанови цепочку сообщений.", Vector3(-111, 0, 34), 6800, "port_shutdown")
	_add_mission("port_shutdown", "Последний сигнал", "Вернись в порт, передай доказательства и заверши расследование.", Vector3(132, 0, 124), 8200, "")

func _mission_steps_for(id: String) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	match id:
		"hotel_guest":
			steps = [
				{"title": "Поговорить с постояльцем", "description": "Постоялец оставил сообщение. Изучи его."},
				{"title": "Проверить запись в журнале", "description": "Сопоставь время встречи с данными отеля."}
			]
		"market_receipt":
			steps = [
				{"title": "Найти кассовый чек", "description": "Осмотри документы магазина."},
				{"title": "Сверить номер заказа", "description": "Проверь, куда был отправлен заказ."}
			]
		"promenade_courier":
			steps = [
				{"title": "Найти курьера", "description": "Поговори с курьером на променаде."},
				{"title": "Проверить посылку", "description": "Уточни данные отправителя."}
			]
		"forest_archive":
			steps = [
				{"title": "Осмотреть архивный ящик", "description": "Найди старую запись смотрителя."},
				{"title": "Сверить маршрут", "description": "Сопоставь координаты с портовым журналом."}
			]
		"airport_manifest":
			steps = [
				{"title": "Изучить манифест", "description": "Проверь список грузов в аэропорту."},
				{"title": "Найти совпадение", "description": "Сравни номер груза с записью из лесного архива."}
			]
		"harbor_signal":
			steps = [
				{"title": "Проверить оборудование", "description": "Осмотри место, откуда подавали сигналы."},
				{"title": "Передать доказательства", "description": "Заверши расследование и передай документы."}
			]
		"signal_trace":
			steps = [
				{"title": "Осмотреть ретранслятор", "description": "Найди оборудование, которое передавало помехи."},
				{"title": "Сверить частоту", "description": "Сравни частоту сигнала с записью из порта."}
			]
		"coast_guard":
			steps = [
				{"title": "Поговорить с дежурным", "description": "Узнай, кто вызывал береговую охрану ночью."},
				{"title": "Проверить журнал вызовов", "description": "Найди совпадение с временем сигнала."}
			]
		"tower_records":
			steps = [
				{"title": "Изучить журнал башни", "description": "Проверь служебную запись диспетчерской."},
				{"title": "Сопоставить рейсы", "description": "Найди рейс, совпадающий с радиопередачей."}
			]
		"forest_relay":
			steps = [
				{"title": "Найти лесной узел", "description": "Осмотри оборудование на старом посту."},
				{"title": "Восстановить цепочку", "description": "Сопоставь данные ретранслятора с журналом башни."}
			]
		"port_shutdown":
			steps = [
				{"title": "Вернуться к причалу", "description": "Найди место последней передачи."},
				{"title": "Передать материалы", "description": "Заверши расследование и получи итоговую награду."}
			]
	return steps


func _mission_step_positions_for(id: String) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	match id:
		"hotel_guest":
			positions = [Vector3(88, 0, -34), Vector3(78, 0, 12)]
		"market_receipt":
			positions = [Vector3(-14, 0, -24), Vector3(0, 0, -2)]
		"promenade_courier":
			positions = [Vector3(134, 0, 42), Vector3(118, 0, 65)]
		"forest_archive":
			positions = [Vector3(-111, 0, 34), Vector3(-126, 0, -42)]
		"airport_manifest":
			positions = [Vector3(88, 0, -77), Vector3(70, 0, -89)]
		"harbor_signal":
			positions = [Vector3(132, 0, 124), Vector3(78, 0, 119)]
		"signal_trace":
			positions = [Vector3(0, 0, -24), Vector3(22, 0, 35)]
		"coast_guard":
			positions = [Vector3(120, 0, 60), Vector3(132, 0, 42)]
		"tower_records":
			positions = [Vector3(70, 0, -89), Vector3(88, 0, -77)]
		"forest_relay":
			positions = [Vector3(-111, 0, 34), Vector3(-88, 0, 52)]
		"port_shutdown":
			positions = [Vector3(132, 0, 124), Vector3(78, 0, 119)]
	if positions.size() != _mission_steps_for(id).size():
		return []
	return positions


func _add_mission(id: String, title: String, description: String, pos: Vector3, reward: int, next_id: String) -> void:
	var point := Area3D.new()
	point.name = "Mission_" + id
	point.set_script(MISSION_SCRIPT)
	point.set("mission_id", id)
	point.set("title", title)
	point.set("description", description)
	point.set("reward", reward)
	point.set("next_mission_id", next_id)
	point.set("action_label", _mission_action_label(id))
	point.set("mission_steps", _mission_steps_for(id))
	point.set("mission_step_positions", _mission_step_positions_for(id))
	point.position = pos
	add_child(point)


func _build_pedestrians() -> void:
	var routes: Array[Array] = [
		[Vector3(-76, 0, -33), Vector3(-38, 0, -33), Vector3(0, 0, -33), Vector3(38, 0, -33), Vector3(76, 0, -33)],
		[Vector3(-66, 0, -58), Vector3(-66, 0, -20), Vector3(-66, 0, 18), Vector3(-66, 0, 56), Vector3(-66, 0, 82)],
		[Vector3(12, 0, -78), Vector3(12, 0, -38), Vector3(12, 0, 2), Vector3(12, 0, 42), Vector3(12, 0, 82)],
		[Vector3(70, 0, -78), Vector3(88, 0, -78), Vector3(106, 0, -78), Vector3(106, 0, -70), Vector3(88, 0, -70)],
		[Vector3(-128, 0, -36), Vector3(-111, 0, -12), Vector3(-96, 0, 12), Vector3(-111, 0, 34)],
		[Vector3(88, 0, 91), Vector3(106, 0, 91), Vector3(125, 0, 91), Vector3(125, 0, 111), Vector3(105, 0, 111)],
		[Vector3(118, 0, -55), Vector3(118, 0, -25), Vector3(118, 0, 5), Vector3(118, 0, 35), Vector3(118, 0, 65)],
		[Vector3(132, 0, -48), Vector3(132, 0, -18), Vector3(132, 0, 12), Vector3(132, 0, 42), Vector3(132, 0, 68)],
		[Vector3(-119, 0, 48), Vector3(-91, 0, 48), Vector3(-82, 0, 60), Vector3(-91, 0, 72), Vector3(-119, 0, 72)],
		[Vector3(-124, 0, 70), Vector3(-105, 0, 70), Vector3(-88, 0, 70), Vector3(-88, 0, 91), Vector3(-108, 0, 91)],
		[Vector3(-100, 0, 35), Vector3(-82, 0, 35), Vector3(-82, 0, 52), Vector3(-100, 0, 52), Vector3(-112, 0, 52)]
	]
	for route_index in range(routes.size()):
		var route: Array = routes[route_index]
		var people_count := 3 if route_index >= 8 else 4
		for person_index in range(people_count):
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
			pedestrian.set("district_name", "Palm Grove" if route_index >= 8 else ("East Coast Promenade" if route_index >= 6 else "Вайс-Коста"))
			pedestrian.set("resident_name", ["Алекс", "Мария", "Даниэль", "София", "Марк", "Лина"][posmod(route_index * 3 + person_index, 6)])
			pedestrian.set("occupation", ["местный житель", "курьер", "студент", "продавец", "турист", "сотрудник кафе"][posmod(route_index + person_index, 6)])
			pedestrian.set("resident_id", "vc_resident_%02d_%02d" % [route_index, person_index])
			pedestrian.position = points[person_index]
			add_child(pedestrian)

func _build_landmarks() -> void:
	_add_discovery("Секрет маяка", "На старом маяке спрятан знак первых исследователей.", Vector3(88, 0, -82), 250)
	_add_discovery("Затонувшая легенда", "У берега лежит загадка, которую местные обходят стороной.", Vector3(-88, 0, 88), 500)
	_add_discovery("Неоновая крыша", "Ты нашёл скрытую точку с видом на весь город.", Vector3(46, 0, -46), 300)
	_add_discovery("Пальмовая поляна", "Редкое место, отмеченное на старой туристической карте.", Vector3(-88, 0, -78), 200)
	_add_box("Lighthouse", Vector3(88, 10, -82), Vector3(5, 20, 5), Color(0.88, 0.84, 0.72))
	_add_box("Lighthouse lamp", Vector3(88, 20.5, -82), Vector3(6, 1.5, 6), Color(1.0, 0.78, 0.38), false)
	_add_discovery("Огни аэропорта", "Среди взлётных огней есть место, о котором не пишут в туристических буклетах.", Vector3(70, 0, -104), 250)
	_add_discovery("Тихий заповедник", "Старая тропа хранит метку лесных смотрителей.", Vector3(-111, 0, 34), 250)
	_add_discovery("Портовый сигнал", "На грузовом причале спрятан знак старой команды докеров.", Vector3(132, 0, 124), 300)
	_add_discovery("Огни променада", "На восточной набережной сохранилась старая отметка ночного смотрителя.", Vector3(134, 0, 42), 200)
	_add_discovery("Пирс на рассвете", "С конца деревянного пирса открывается тихий вид на океан.", Vector3(141, 0, 8), 150)
	_add_discovery("Старый отель", "У входа в Seabreeze Hotel спрятана памятная табличка.", Vector3(88, 0, -34), 150)
	_add_discovery("Старый радиомаяк", "На северной кромке заповедника остался забытый навигационный знак.", Vector3(-126, 0, -42), 275)
	_add_discovery("Морская смотровая", "На южном берегу можно найти точку с необычным видом на открытый океан.", Vector3(0, 0, 129), 225)
	_add_discovery("Забытый груз", "За портовыми штабелями сохранилась метка старой грузовой смены.", Vector3(78, 0, 119), 325)

func _add_discovery(title: String, description: String, pos: Vector3, reward: int = 100) -> void:
	var item := Area3D.new()
	item.set_script(DISCOVERY_SCRIPT)
	item.set("discovery_id", title)
	item.set("title", title)
	item.set("description", description)
	item.set("reward", reward)
	item.position = pos
	add_child(item)

func _build_vehicle() -> void:
	var car := CharacterBody3D.new()
	car.name = "Coastal Coupe"
	car.set_script(CAR_SCRIPT)
	car.position = Vector3(7, 0.1, 25)
	add_child(car)

func _build_watercraft() -> void:
	var boat := CharacterBody3D.new()
	boat.name = "ViceCoastSpeedboat"
	boat.set_script(BOAT_SCRIPT)
	boat.position = Vector3(149, 0.16, 28)
	boat.rotation.y = -PI * 0.5
	add_child(boat)

func _build_marina_services() -> void:
	var service_specs: Array[Dictionary] = [
		{"type": "boat_repair", "title": "Ремонт катера", "price": 0, "position": Vector3(139.0, 0.12, 24.5), "color": Color(0.20, 0.72, 0.84)},
		{"type": "boat_refuel", "title": "Заправка катера", "price": 0, "position": Vector3(139.0, 0.12, 31.5), "color": Color(0.95, 0.62, 0.18)}
	]
	for spec in service_specs:
		var service := Node3D.new()
		service.name = "Marina_" + str(spec["type"])
		service.set_script(BUILDING_SERVICE_SCRIPT)
		service.set("service_type", str(spec["type"]))
		service.set("service_title", str(spec["title"]))
		service.set("service_price", int(spec["price"]))
		service.set("service_color", spec["color"])
		service.position = spec["position"]
		service.add_to_group("marina_services")
		add_child(service)

func _build_traffic() -> void:
	var routes: Array[Array] = [
		[Vector3(-3.2, 0.1, -82), Vector3(-3.2, 0.1, -24), Vector3(-3.2, 0.1, 82), Vector3(-3.2, 0.1, -24)],
		[Vector3(3.2, 0.1, 82), Vector3(3.2, 0.1, -24), Vector3(3.2, 0.1, -82), Vector3(3.2, 0.1, -24)],
		[Vector3(-88, 0.1, -27.2), Vector3(0, 0.1, -27.2), Vector3(88, 0.1, -27.2), Vector3(0, 0.1, -27.2)],
		[Vector3(88, 0.1, -20.8), Vector3(0, 0.1, -20.8), Vector3(-88, 0.1, -20.8), Vector3(0, 0.1, -20.8)],
		[Vector3(55, 0.1, -27), Vector3(55, 0.1, -48), Vector3(55, 0.1, -68), Vector3(71, 0.1, -72), Vector3(55, 0.1, -68), Vector3(55, 0.1, -48)],
		[Vector3(3.2, 0.1, 103), Vector3(55, 0.1, 103), Vector3(105, 0.1, 103), Vector3(55, 0.1, 103)],
		[Vector3(-60, 0.1, 14), Vector3(-84, 0.1, 14), Vector3(-108, 0.1, 14), Vector3(-84, 0.1, 14)],
		[Vector3(106, 0.1, -65), Vector3(106, 0.1, -25), Vector3(106, 0.1, 15), Vector3(106, 0.1, 55), Vector3(106, 0.1, 85), Vector3(106, 0.1, 15)]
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


func _build_public_transport() -> void:
	var route: Array[Vector3] = [
		Vector3(-82, 0.1, 51), Vector3(-91, 0.1, 43),
		Vector3(-91, 0.1, 20), Vector3(-66, 0.1, 20),
		Vector3(-66, 0.1, -24), Vector3(0, 0.1, -24),
		Vector3(55, 0.1, -24), Vector3(55, 0.1, -48),
		Vector3(55, 0.1, -68), Vector3(71, 0.1, -72),
		Vector3(88, 0.1, -72), Vector3(106, 0.1, -65),
		Vector3(106, 0.1, 8), Vector3(108, 0.1, 45),
		Vector3(129, 0.1, 45), Vector3(129, 0.1, 20),
		Vector3(108, 0.1, 8), Vector3(55, 0.1, 8),
		Vector3(12, 0.1, 8), Vector3(-66, 0.1, 8),
		Vector3(-82, 0.1, 30), Vector3(-82, 0.1, 51)
	]
	for bus_index in range(2):
		var bus := CharacterBody3D.new()
		bus.name = "ViceCoastCityBus_%02d" % (bus_index + 1)
		bus.set_script(CAR_SCRIPT)
		bus.set("traffic_mode", true)
		bus.set("traffic_vehicle_type", "bus")
		bus.set("vehicle_name", "Vice Coast City Bus")
		bus.set("vehicle_color", Color(0.08, 0.39, 0.48) if bus_index == 0 else Color(0.82, 0.48, 0.12))
		bus.set("traffic_speed", 6.2)
		bus.set("max_speed", 18.0)
		bus.set("patrol_points", route)
		bus.set("traffic_stop_indices", [0, 5, 8, 13, 20])
		var start_index := 0 if bus_index == 0 else 11
		bus.set("_traffic_target", (start_index + 1) % route.size())
		bus.position = route[start_index]
		var next_point: Vector3 = route[(start_index + 1) % route.size()]
		bus.rotation.y = atan2(-(next_point - route[start_index]).x, -(next_point - route[start_index]).z)
		add_child(bus)

	_add_box("Downtown Bus Stop Sign", Vector3(-4, 1.65, -17), Vector3(0.22, 3.3, 0.22), Color(0.10, 0.46, 0.58), false)
	_add_box("Airport Bus Stop Sign", Vector3(49, 1.65, -72), Vector3(0.22, 3.3, 0.22), Color(0.10, 0.46, 0.58), false)
	_add_box("Promenade Bus Stop Sign", Vector3(102, 1.65, 45), Vector3(0.22, 3.3, 0.22), Color(0.10, 0.46, 0.58), false)
	for stop_position in [Vector3(-4, 2.45, -17), Vector3(49, 2.45, -72), Vector3(102, 2.45, 45)]:
		var stop_label := Label3D.new()
		stop_label.text = "CITY BUS"
		stop_label.font_size = 24
		stop_label.pixel_size = 0.006
		stop_label.position = stop_position
		stop_label.modulate = Color(0.80, 0.96, 1.0)
		stop_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(stop_label)

func _build_traffic_lights() -> void:
	var intersections: Array[Dictionary] = [
		{"name": "Downtown Junction", "position": Vector3(0, 0, -18), "phase": 0.0, "crosswalk_axis": "x"},
		{"name": "Airport Junction", "position": Vector3(55, 0, -42), "phase": 6.0, "crosswalk_axis": "z"},
		{"name": "Forest Junction", "position": Vector3(-84, 0, 20), "phase": 12.0, "crosswalk_axis": "x"},
		{"name": "Harbor Junction", "position": Vector3(55, 0, 97), "phase": 18.0, "crosswalk_axis": "x"}
	]
	for intersection in intersections:
		var signal_node := Node3D.new()
		signal_node.name = str(intersection["name"]).replace(" ", "")
		signal_node.set_script(TRAFFIC_LIGHT_SCRIPT)
		signal_node.position = intersection["position"]
		signal_node.set("phase_offset", float(intersection["phase"]))
		add_child(signal_node)
		_add_crosswalk(intersection["position"], str(intersection["crosswalk_axis"]))

func _add_crosswalk(center: Vector3, axis: String) -> void:
	for index in range(6):
		var stripe_position := center
		var stripe_size := Vector3.ZERO
		if axis == "x":
			stripe_position += Vector3((float(index) - 2.5) * 1.05, 0.16, 0)
			stripe_size = Vector3(0.58, 0.035, 8.2)
		else:
			stripe_position += Vector3(0, 0.16, (float(index) - 2.5) * 1.05)
			stripe_size = Vector3(8.2, 0.035, 0.58)
		_add_box("Pedestrian Crosswalk Stripe", stripe_position, stripe_size, Color(0.88, 0.89, 0.82), false)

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

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color, solid: bool = true) -> Node3D:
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
	return parent


func _restore_saved_state() -> void:
	if not has_node("/root/GameSave"):
		return
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty() or player == null:
		return
	var mission_states: Dictionary = state.get("mission_states", {})
	if str(mission_states.get("harbor_shift", "")) == "completed" and str(state.get("active_mission", "")).is_empty() and not mission_states.has("promenade_night"):
		mission_states["promenade_night"] = "active"
		state["mission_states"] = mission_states
		state["active_mission"] = "promenade_night"
		GameSave.save_game_state(state)
	if str(mission_states.get("marina_finale", "")) == "completed" and str(state.get("active_mission", "")).is_empty() and not mission_states.has("hotel_guest"):
		mission_states["hotel_guest"] = "active"
		state["mission_states"] = mission_states
		state["active_mission"] = "hotel_guest"
		GameSave.save_game_state(state)
	if str(mission_states.get("harbor_signal", "")) == "completed" and str(state.get("active_mission", "")).is_empty() and not mission_states.has("signal_trace"):
		mission_states["signal_trace"] = "active"
		state["mission_states"] = mission_states
		state["active_mission"] = "signal_trace"
		GameSave.save_game_state(state)
	var saved_position: Variant = state.get("player_position", player.global_position)
	if saved_position is Vector3:
		player.global_position = saved_position
	player.health = clampf(float(state.get("player_health", 100.0)), 1.0, player.max_health)
	player.stamina = clampf(float(state.get("player_stamina", 100.0)), 0.0, player.max_stamina)
	player.hunger = clampf(float(state.get("player_hunger", 100.0)), 0.0, 100.0)
	player.thirst = clampf(float(state.get("player_thirst", 100.0)), 0.0, 100.0)
	if state.has("wanted_state") and has_node("/root/WantedSystem"):
		WantedSystem.load_save_data(state.get("wanted_state", {}))
	var saved_boat: Variant = state.get("watercraft_state", {})
	var boat := get_node_or_null("ViceCoastSpeedboat")
	if boat and saved_boat is Dictionary and not saved_boat.is_empty() and boat.has_method("apply_save_data"):
		boat.call("apply_save_data", saved_boat)
	for mission_point in get_tree().get_nodes_in_group("mission_points"):
		if is_instance_valid(mission_point) and mission_point.has_method("refresh_state"):
			mission_point.refresh_state()

func _load_world_statistics() -> void:
	var state: Dictionary = GameSave.load_game_state() if has_node("/root/GameSave") else {}
	var saved: Variant = state.get("world_stats", {})
	_runtime_stats = saved.duplicate(true) if saved is Dictionary else {}
	_runtime_stats.merge({
		"play_seconds": 0.0,
		"walking_distance_m": 0.0,
		"driving_distance_m": 0.0,
		"total_distance_m": 0.0,
		"money_earned": 0,
		"money_spent": 0,
		"transactions_count": 0
	}, false)
	_last_money_balance = int(state.get("money", 0))
	_stats_last_position = player.global_position if is_instance_valid(player) else Vector3.ZERO
	_stats_last_position_valid = is_instance_valid(player)


func _update_world_statistics(delta: float) -> void:
	if not is_instance_valid(player) or not GameSave.has_continue_game():
		return
	if _runtime_stats.is_empty():
		_load_world_statistics()
	_runtime_stats["play_seconds"] = float(_runtime_stats.get("play_seconds", 0.0)) + maxf(delta, 0.0)
	var current_balance := int(GameSave.active_state.get("money", 0))
	if _last_money_balance >= 0 and current_balance != _last_money_balance:
		var balance_change := current_balance - _last_money_balance
		if balance_change > 0:
			_runtime_stats["money_earned"] = int(_runtime_stats.get("money_earned", 0)) + balance_change
		else:
			_runtime_stats["money_spent"] = int(_runtime_stats.get("money_spent", 0)) + abs(balance_change)
		_runtime_stats["transactions_count"] = int(_runtime_stats.get("transactions_count", 0)) + 1
	_last_money_balance = current_balance
	var current_position := player.global_position
	if _stats_last_position_valid:
		var moved := current_position.distance_to(_stats_last_position)
		if moved > 0.001 and moved < 25.0:
			var distance_key := "driving_distance_m" if player.current_vehicle != null else "walking_distance_m"
			_runtime_stats[distance_key] = float(_runtime_stats.get(distance_key, 0.0)) + moved
			_runtime_stats["total_distance_m"] = float(_runtime_stats.get("total_distance_m", 0.0)) + moved
	_stats_last_position = current_position
	_stats_last_position_valid = true


func _save_current_state() -> bool:
	if not has_node("/root/GameSave") or player == null or not GameSave.has_continue_game():
		return false
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return false
	state["player_position"] = player.global_position
	state["player_health"] = player.health
	state["player_stamina"] = player.stamina
	state["player_hunger"] = player.hunger
	state["player_thirst"] = player.thirst
	state["world_stats"] = _runtime_stats.duplicate(true)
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
			"damage_zones": vehicle.call("get_damage_zone_data") if vehicle.has_method("get_damage_zone_data") else {},
			"fuel": float(vehicle.get("fuel")),
			"upgrades": vehicle.call("get_upgrade_data") if vehicle.has_method("get_upgrade_data") else {},
			"paint_id": str(vehicle.call("get_paint_id")) if vehicle.has_method("get_paint_id") else "factory_red",
			"nitro_charge": float(vehicle.call("get_nitro_charge")) if vehicle.has_method("get_nitro_charge") else 100.0
		})
	state["owned_vehicle_states"] = owned_vehicle_states
	var boat := get_node_or_null("ViceCoastSpeedboat")
	if boat and boat.has_method("get_save_data"):
		state["watercraft_state"] = boat.call("get_save_data")
	if has_node("/root/WantedSystem"):
		state["wanted_state"] = WantedSystem.get_save_data()
	return GameSave.save_game_state(state)


func _exit_tree() -> void:
	# Stop every world-owned playback before its generated WAV stream is released.
	_stop_audio_nodes(self)
	if has_node("/root/AudioSystem"):
		AudioSystem.release_world(self)

func _stop_audio_nodes(node: Node) -> void:
	for child in node.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stop()
			player.stream = null
		elif child is AudioStreamPlayer2D:
			var player_2d := child as AudioStreamPlayer2D
			player_2d.stop()
			player_2d.stream = null
		elif child is AudioStreamPlayer3D:
			var player_3d := child as AudioStreamPlayer3D
			player_3d.stop()
			player_3d.stream = null
		_stop_audio_nodes(child)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_current_state()


func _mission_action_label(id: String) -> String:
	match id:
		"intro_city", "lighthouse_trip", "palm_trail", "shipwreck_story", "south_overlook":
			return "ОСМОТРЕТЬ МЕСТО"
		"marina_visit", "marina_finale":
			return "ПОГОВОРИТЬ С СОТРУДНИКОМ"
		"hotel_guest":
			return "ПРОВЕРИТЬ СООБЩЕНИЕ"
		"market_receipt":
			return "ИЗУЧИТЬ ЧЕК"
		"promenade_courier":
			return "ПОГОВОРИТЬ С КУРЬЕРОМ"
		"forest_archive":
			return "ОТКРЫТЬ АРХИВ"
		"airport_manifest":
			return "СВЕРИТЬ МАНИФЕСТ"
		"harbor_signal":
			return "РАСКРЫТЬ ИСТОЧНИК СИГНАЛА"
		"signal_trace":
			return "ПРОВЕРИТЬ РЕТРАНСЛЯТОР"
		"coast_guard":
			return "ПОГОВОРИТЬ С ДЕЖУРНЫМ"
		"tower_records":
			return "ИЗУЧИТЬ ЖУРНАЛ БАШНИ"
		"forest_relay":
			return "ВОССТАНОВИТЬ СВЯЗЬ"
		"port_shutdown":
			return "ПЕРЕДАТЬ ДОКАЗАТЕЛЬСТВА"
		"airport_transfer", "airport_record":
			return "ПРОВЕРИТЬ ЖУРНАЛ"
		"forest_watch":
			return "ОСМОТРЕТЬ ПОСТ"
		"harbor_shift":
			return "ПЕРЕДАТЬ ДОКУМЕНТЫ"
		"promenade_night":
			return "ИЗУЧИТЬ ЗАПИСЬ"
		"palm_grove_witness":
			return "ПОГОВОРИТЬ СО СВИДЕТЕЛЕМ"
		"police_briefing":
			return "ПЕРЕДАТЬ МАТЕРИАЛЫ"
		_:
			return "ВЫПОЛНИТЬ ЗАДАНИЕ"
