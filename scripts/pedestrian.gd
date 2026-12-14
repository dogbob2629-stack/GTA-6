extends CharacterBody3D

@export var walk_speed := 1.65
@export var arrival_distance := 0.8
@export var patrol_points: Array[Vector3] = []

var _target_index := 0
var _pause := 0.0
var _visual: Node3D
var _conversation_index := 0

func _ready() -> void:
	add_to_group("pedestrians")
	_build_visual()
	if patrol_points.size() > 1:
		_target_index = 1

func _physics_process(delta: float) -> void:
	if patrol_points.size() < 2:
		return
	if _pause > 0.0:
		_pause -= delta
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed * 3.0 * delta)
		move_and_slide()
		return
	var target := patrol_points[_target_index]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() <= arrival_distance:
		_target_index = (_target_index + 1) % patrol_points.size()
		_pause = 0.35
		return
	var direction := offset.normalized()
	velocity.x = move_toward(velocity.x, direction.x * walk_speed, 5.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * walk_speed, 5.0 * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	if _visual:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), delta * 5.0)
	move_and_slide()


func interact(_actor: Node3D) -> String:
	var lines := [
		"Привет! Хороший сегодня день для прогулки.",
		"Говорят, у старого маяка есть интересная история.",
		"На набережной вечером особенно красиво.",
		"Я живу неподалёку. Этот район становится всё оживлённее.",
		"Если ищешь марину, иди на восток вдоль побережья."
	]
	var line: String = lines[_conversation_index % lines.size()]
	_conversation_index += 1
	return "Житель: " + line

func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.27
	capsule.height = 1.35
	body.mesh = capsule
	body.position.y = 0.83
	var coat := StandardMaterial3D.new()
	var palette := [
		Color(0.12, 0.25, 0.42),
		Color(0.48, 0.20, 0.13),
		Color(0.18, 0.34, 0.25),
		Color(0.42, 0.38, 0.28)
	]
	coat.albedo_color = palette[get_instance_id() % palette.size()]
	coat.roughness = 0.82
	body.material_override = coat
	_visual.add_child(body)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.19
	sphere.height = 0.38
	head.mesh = sphere
	head.position.y = 1.62
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.68, 0.48, 0.35)
	head.material_override = skin
	_visual.add_child(head)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = 1.65
	collision.shape = shape
	collision.position.y = 0.83
	add_child(collision)
