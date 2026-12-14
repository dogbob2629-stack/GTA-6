extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const HUD_SCRIPT = preload("res://scripts/mobile_hud.gd")

var player: CharacterBody3D

func _ready() -> void:
	_build_environment()
	_build_island()
	_build_city()
	_build_player()
	_build_hud()

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.30, 0.55)
	sky_mat.sky_horizon_color = Color(0.65, 0.82, 0.91)
	sky_mat.ground_bottom_color = Color(0.10, 0.13, 0.16)
	sky_mat.ground_horizon_color = Color(0.48, 0.58, 0.62)
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

func _build_island() -> void:
	_add_box("Island ground", Vector3(0, -1.0, 0), Vector3(180, 2, 180), Color(0.77, 0.68, 0.48))
	_add_box("Ocean", Vector3(0, -2.35, 0), Vector3(600, 1, 600), Color(0.08, 0.34, 0.52))
	_add_box("Beach north", Vector3(0, -0.02, -62), Vector3(170, 0.25, 16), Color(0.91, 0.79, 0.58))
	_add_box("Beach east", Vector3(70, -0.02, 0), Vector3(16, 0.25, 150), Color(0.91, 0.79, 0.58))
	_add_box("Main avenue", Vector3(0, 0.04, 8), Vector3(14, 0.18, 150), Color(0.13, 0.14, 0.15))
	_add_box("Cross avenue", Vector3(0, 0.05, -20), Vector3(145, 0.18, 12), Color(0.13, 0.14, 0.15))
	for i in range(12):
		var lane := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.22, 0.03, 5.0)
		lane.mesh = mesh
		lane.position = Vector3(0, 0.16, -58 + i * 12)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.83, 0.43)
		lane.material_override = mat
		add_child(lane)

func _build_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2629
	for x in range(-5, 6):
		for z in range(-5, 6):
			if abs(x) < 2 and abs(z) < 2:
				continue
			if rng.randf() < 0.18:
				continue
			var h := rng.randf_range(5.0, 20.0)
			var w := rng.randf_range(5.0, 9.0)
			var depth := rng.randf_range(5.0, 9.0)
			var pos := Vector3(x * 13.0 + rng.randf_range(-1.5, 1.5), h * 0.5, z * 13.0 + rng.randf_range(-1.5, 1.5))
			var color := Color.from_hsv(rng.randf_range(0.48, 0.62), rng.randf_range(0.12, 0.35), rng.randf_range(0.48, 0.85))
			_add_box("City building", pos, Vector3(w, h, depth), color)
			if rng.randf() > 0.55:
				_add_palm(Vector3(pos.x + w * 0.8, 0, pos.z + depth), rng)

func _add_palm(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.28
	cyl.height = 5.0
	trunk.mesh = cyl
	trunk.position = pos + Vector3(0, 2.5, 0)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.40, 0.25, 0.13)
	trunk.material_override = bark
	add_child(trunk)
	for i in range(6):
		var leaf := MeshInstance3D.new()
		var blade := BoxMesh.new()
		blade.size = Vector3(0.45, 0.12, 3.2)
		leaf.mesh = blade
		leaf.position = pos + Vector3(0, 4.9, 0)
		leaf.rotation = Vector3(-0.25, i * TAU / 6.0, 0.35)
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.12, rng.randf_range(0.34, 0.48), 0.19)
		leaf.material_override = green
		add_child(leaf)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0, 1.2, 25)
	add_child(player)

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.set_script(HUD_SCRIPT)
	hud.name = "MobileHUD"
	add_child(hud)
	hud.set("target_player", player)

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
