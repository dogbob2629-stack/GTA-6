extends Node3D
## Lightweight timed traffic signal. Vehicles query the active green axis.

@export var phase_offset := 0.0
@export var cycle_duration := 24.0

var _clock := 0.0
var _green_axis := "x"
var _lamp_x: MeshInstance3D
var _lamp_z: MeshInstance3D
var _pedestrian_lamp_x: MeshInstance3D
var _pedestrian_lamp_z: MeshInstance3D
var _pedestrian_countdown_x: Label3D
var _pedestrian_countdown_z: Label3D
var _red_material: StandardMaterial3D
var _green_material: StandardMaterial3D
var _off_material: StandardMaterial3D
var _last_visual_phase := ""
var _last_countdown_x := ""
var _last_countdown_z := ""

func _ready() -> void:
	add_to_group("traffic_signals")
	cycle_duration = _get_safe_cycle_duration()
	_clock = fposmod(phase_offset, cycle_duration)
	_build_signal()
	_update_phase()

func _process(delta: float) -> void:
	cycle_duration = _get_safe_cycle_duration()
	_clock = fposmod(_clock + maxf(delta, 0.0), cycle_duration)
	_update_phase()


func _get_safe_cycle_duration() -> float:
	return maxf(cycle_duration, 1.0)


func is_red_for_direction(direction: Vector3) -> bool:
	var axis := "x" if absf(direction.x) > absf(direction.z) else "z"
	return not _is_vehicle_phase_active() or axis != _green_axis


func is_pedestrian_crossing_allowed(direction: Vector3) -> bool:
	var axis := "x" if absf(direction.x) > absf(direction.z) else "z"
	if _is_vehicle_phase_active():
		# During a vehicle green, pedestrians may cross perpendicular to traffic.
		return axis != _green_axis
	# During the all-red clearance, grant only the crossing aligned with
	# the next traffic phase. Never show WALK in both directions at once.
	return axis == _green_axis


func _is_vehicle_phase_active() -> bool:
	var safe_duration := _get_safe_cycle_duration()
	return _clock < safe_duration * 0.42 or (_clock >= safe_duration * 0.5 and _clock < safe_duration * 0.92)


func get_seconds_to_phase_change() -> float:
	var safe_duration := _get_safe_cycle_duration()
	var phase_clock := fposmod(_clock, safe_duration)
	if phase_clock < safe_duration * 0.42:
		return maxf(safe_duration * 0.42 - phase_clock, 0.01)
	if phase_clock < safe_duration * 0.5:
		return maxf(safe_duration * 0.5 - phase_clock, 0.01)
	if phase_clock < safe_duration * 0.92:
		return maxf(safe_duration * 0.92 - phase_clock, 0.01)
	return maxf(safe_duration - phase_clock, 0.01)


func get_pedestrian_signal_text(direction: Vector3) -> String:
	var state := "WALK" if is_pedestrian_crossing_allowed(direction) else "WAIT"
	return "%s %02d" % [state, ceili(get_seconds_to_phase_change())]

func _update_phase() -> void:
	var phase := _clock / _get_safe_cycle_duration()
	_green_axis = "x" if phase < 0.5 else "z"
	var active := _is_vehicle_phase_active()
	var walk_x := is_pedestrian_crossing_allowed(Vector3.RIGHT)
	var walk_z := is_pedestrian_crossing_allowed(Vector3.FORWARD)
	var visual_phase := "%s_%s_%s_%s" % [_green_axis, str(active), str(walk_x), str(walk_z)]
	if visual_phase != _last_visual_phase:
		_last_visual_phase = visual_phase
		if _lamp_x:
			_lamp_x.material_override = _green_material if active and _green_axis == "x" else _red_material
		if _lamp_z:
			_lamp_z.material_override = _green_material if active and _green_axis == "z" else _red_material
		if _pedestrian_lamp_x:
			_pedestrian_lamp_x.material_override = _green_material if walk_x else _red_material
		if _pedestrian_lamp_z:
			_pedestrian_lamp_z.material_override = _green_material if walk_z else _red_material
	if is_instance_valid(_pedestrian_countdown_x):
		var countdown_x := get_pedestrian_signal_text(Vector3.RIGHT)
		if countdown_x != _last_countdown_x:
			_last_countdown_x = countdown_x
			_pedestrian_countdown_x.text = countdown_x
			_pedestrian_countdown_x.modulate = Color(0.48, 1.0, 0.58) if walk_x else Color(1.0, 0.48, 0.42)
	if is_instance_valid(_pedestrian_countdown_z):
		var countdown_z := get_pedestrian_signal_text(Vector3.FORWARD)
		if countdown_z != _last_countdown_z:
			_last_countdown_z = countdown_z
			_pedestrian_countdown_z.text = countdown_z
			_pedestrian_countdown_z.modulate = Color(0.48, 1.0, 0.58) if walk_z else Color(1.0, 0.48, 0.42)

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
	var pedestrian_housing := MeshInstance3D.new()
	pedestrian_housing.name = "PedestrianSignalHousing"
	var pedestrian_housing_mesh := BoxMesh.new()
	pedestrian_housing_mesh.size = Vector3(0.82, 0.30, 0.24)
	pedestrian_housing.mesh = pedestrian_housing_mesh
	pedestrian_housing.position = Vector3(0, 1.55, -0.22)
	pedestrian_housing.material_override = metal
	add_child(pedestrian_housing)
	_pedestrian_lamp_x = _make_pedestrian_lamp("PedestrianWalk_X", Vector3(-0.19, 1.55, -0.365))
	_pedestrian_lamp_z = _make_pedestrian_lamp("PedestrianWalk_Z", Vector3(0.19, 1.55, -0.365))
	_pedestrian_countdown_x = _make_pedestrian_countdown("PedestrianSignalCountdown_X", Vector3(-0.19, 1.15, -0.38))
	_pedestrian_countdown_z = _make_pedestrian_countdown("PedestrianSignalCountdown_Z", Vector3(0.19, 1.15, -0.38))

func _make_pedestrian_countdown(node_name: String, pos: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.position = pos
	label.font_size = 30
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.88, 1.0, 0.88)
	label.text = "WAIT"
	add_child(label)
	return label


func _make_pedestrian_lamp(node_name: String, pos: Vector3) -> MeshInstance3D:
	var lamp := MeshInstance3D.new()
	lamp.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = 0.105
	mesh.height = 0.21
	lamp.mesh = mesh
	lamp.position = pos
	lamp.material_override = _red_material
	add_child(lamp)
	return lamp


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
