extends Node3D
## Lightweight procedural seagull flock. No textures, imported assets or physics bodies.

@export_range(1, 12, 1) var bird_count := 7
@export var flight_center := Vector3.ZERO
@export var flight_radius := Vector2(62.0, 94.0)
@export var flight_height := Vector2(15.0, 23.0)

var _elapsed := 0.0
var _birds: Array[Dictionary] = []
var _wing_material: StandardMaterial3D

func _ready() -> void:
	add_to_group("ambient_wildlife")
	_wing_material = StandardMaterial3D.new()
	_wing_material.albedo_color = Color(0.82, 0.84, 0.80)
	_wing_material.roughness = 0.92
	_spawn_flock()

func _process(delta: float) -> void:
	_elapsed += delta
	for bird in _birds:
		var root: Node3D = bird["root"]
		var phase := float(bird["phase"])
		var speed := float(bird["speed"])
		var radius_x := float(bird["radius_x"])
		var radius_z := float(bird["radius_z"])
		var angle := phase + _elapsed * speed
		var bob := sin(_elapsed * 1.7 + phase) * 0.7
		root.position = flight_center + Vector3(cos(angle) * radius_x, float(bird["height"]) + bob, sin(angle) * radius_z)
		root.rotation.y = -angle + PI * 0.5
		var flap := sin(_elapsed * 7.2 + phase) * 0.48
		(bird["left"] as Node3D).rotation.z = flap
		(bird["right"] as Node3D).rotation.z = -flap

func _spawn_flock() -> void:
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.91, 0.91, 0.86)
	body_material.roughness = 0.88
	for index in range(bird_count):
		var phase := TAU * float(index) / float(maxi(1, bird_count))
		var root := Node3D.new()
		root.name = "CoastalGull_%02d" % (index + 1)
		add_child(root)
		var body := MeshInstance3D.new()
		var body_mesh := SphereMesh.new()
		body_mesh.radius = 0.24
		body_mesh.height = 0.42
		body.mesh = body_mesh
		body.scale = Vector3(1.0, 0.62, 1.65)
		body.material_override = body_material
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)
		var left := _make_wing()
		left.position = Vector3(-0.20, 0.035, 0.02)
		root.add_child(left)
		var right := _make_wing()
		right.position = Vector3(0.20, 0.035, 0.02)
		right.scale.x = -1.0
		root.add_child(right)
		_birds.append({
			"root": root,
			"left": left,
			"right": right,
			"phase": phase,
			"speed": 0.075 + float(index % 3) * 0.012,
			"radius_x": flight_radius.x + float(index % 4) * 5.0,
			"radius_z": flight_radius.y - float(index % 3) * 6.0,
			"height": lerpf(flight_height.x, flight_height.y, float(index % 5) / 4.0)
		})

func _make_wing() -> MeshInstance3D:
	var wing := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.58, 0.055, 0.18)
	wing.mesh = mesh
	wing.material_override = _wing_material
	wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return wing
