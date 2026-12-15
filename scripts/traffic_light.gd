extends Node3D
## Lightweight timed traffic signal. Vehicles query the active green axis.

@export var phase_offset := 0.0
@export var cycle_duration := 24.0

var _clock := 0.0
var _green_axis := "x"
var _lamp_x: MeshInstance3D
var _lamp_z: MeshInstance3D
var _red_material: StandardMaterial3D
var _green_material: StandardMaterial3D
var _off_material: StandardMaterial3D

func _ready() -> void:
	add_to_group("traffic_signals")
	_clock = fposmod(phase_offset, cycle_duration)
	_build_signal()
	_update_phase()

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, cycle_duration)
	_update_phase()

func is_red_for_direction(direction: Vector3) -> bool:
	var axis := "x" if absf(direction.x) > absf(direction.z) else "z"
	return axis != _green_axis

func _update_phase() -> void:
	var phase := _clock / cycle_duration
	_green_axis = "x" if phase < 0.5 else "z"
	var active := _clock < cycle_duration * 0.42 or (_clock >= cycle_duration * 0.5 and _clock < cycle_duration * 0.92)
	if _lamp_x:
		_lamp_x.material_override = _green_material if active and _green_axis == "x" else _red_material
	if _lamp_z:
		_lamp_z.material_override = _green_material if active and _green_axis == "z" else _red_material

func _build_signal() -> void:
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.10
	pole_mesh.bottom_radius = 0.14
	pole_mesh.height = 4.8
	pole.mesh = pole_mesh
	pole.position.y = 2.4
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.10, 0.13, 0.15)
	metal.metallic = 0.55
	pole.material_override = metal
	add_child(pole)

	var housing := MeshInstance3D.new()
	var housing_mesh := BoxMesh.new()
	housing_mesh.size = Vector3(1.35, 0.8, 0.42)
	housing.mesh = housing_mesh
	housing.position = Vector3(0, 4.65, 0)
	housing.material_override = metal
	add_child(housing)

	_red_material = _make_lamp_material(Color(0.95, 0.08, 0.045))
	_green_material = _make_lamp_material(Color(0.10, 0.95, 0.28))
	_off_material = _make_lamp_material(Color(0.12, 0.14, 0.14))
	_lamp_x = _make_lamp(Vector3(-0.34, 4.65, -0.24))
	_lamp_z = _make_lamp(Vector3(0.34, 4.65, -0.24))

func _make_lamp(pos: Vector3) -> MeshInstance3D:
	var lamp := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	lamp.mesh = mesh
	lamp.position = pos
	lamp.material_override = _off_material
	add_child(lamp)
	return lamp

func _make_lamp_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color * 1.4
	material.roughness = 0.28
	return material
