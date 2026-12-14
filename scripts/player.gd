extends CharacterBody3D

@export var walk_speed := 5.2
@export var sprint_speed := 8.0
@export var acceleration := 18.0
@export var gravity := 19.6

var mobile_direction := Vector2.ZERO
var camera_pivot: Node3D
var camera: Camera3D
var visual: Node3D

func _ready() -> void:
	_make_character()
	_make_camera()

func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mobile_direction.length() > 0.12:
		input_dir = mobile_direction
	var direction := Vector3(input_dir.x, 0, input_dir.y)
	if camera:
		var forward := -camera.global_basis.z
		var right := camera.global_basis.x
		direction = (right * direction.x + forward * direction.z)
		direction.y = 0
		direction = direction.normalized()
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.2
	if direction.length() > 0.1 and visual:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)
	move_and_slide()

func _make_character() -> void:
	visual = Node3D.new()
	visual.name = "CharacterVisual"
	add_child(visual)
	var body_mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.65
	body_mesh.mesh = capsule
	body_mesh.position.y = 0.95
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.16, 0.28, 0.48)
	body_mesh.material_override = body_mat
	visual.add_child(body_mesh)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	head.mesh = sphere
	head.position.y = 2.0
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.78, 0.58, 0.42)
	head.material_override = skin
	visual.add_child(head)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)

func _make_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 2.4, 0)
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.2, 6.8)
	camera.rotation_degrees.x = -12
	camera.current = true
	camera.fov = 72
	camera_pivot.add_child(camera)

func set_mobile_direction(value: Vector2) -> void:
	mobile_direction = value
