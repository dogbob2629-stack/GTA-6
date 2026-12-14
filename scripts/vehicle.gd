extends CharacterBody3D

@export var acceleration := 13.0
@export var max_speed := 25.0
@export var steering_speed := 1.8
var driver: Node3D
var throttle := 0.0
var steering := 0.0
var speed := 0.0
var entered := false

func _ready() -> void:
	_build_car()

func _physics_process(delta: float) -> void:
	if entered:
		throttle = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		steering = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
		speed = move_toward(speed, throttle * max_speed, acceleration * delta)
		rotation.y -= steering * steering_speed * delta * clamp(abs(speed) / max_speed, 0.2, 1.0) * sign(speed if abs(speed) > 0.1 else 1.0)
		velocity = -global_basis.z * speed
		velocity.y -= 18.0 * delta
		move_and_slide()
		if driver:
			driver.global_position = global_position + Vector3(0, 1.4, 0)
			if driver.has_method("set_vehicle_camera"):
				driver.set_vehicle_camera(global_position)

func interact(actor: Node3D) -> String:
	if entered:
		entered = false
		speed = 0.0
		if actor.has_method("exit_vehicle"):
			actor.exit_vehicle(global_position + global_basis.x * 2.0)
		driver = null
		return "Ты вышел из машины."
	if driver == null:
		driver = actor
		entered = true
		if actor.has_method("enter_vehicle"):
			actor.enter_vehicle(self)
		return "Ты сел за руль. Используй джойстик."
	return "Машина занята."

func _build_car() -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.0, 0.72, 4.2)
	body.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.72, 0.12, 0.09)
	paint.metallic = 0.55
	paint.roughness = 0.28
	body.material_override = paint
	body.position.y = 0.8
	add_child(body)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.65, 0.68, 1.8)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0, 1.45, -0.25)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.12, 0.22, 0.29, 0.78)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cabin.material_override = glass
	add_child(cabin)
	for x in [-0.92, 0.92]:
		for z in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.38
			wheel_mesh.bottom_radius = 0.38
			wheel_mesh.height = 0.22
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.42, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.025, 0.03, 0.035)
			wheel.material_override = rubber
			add_child(wheel)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.5, 4.2)
	collision.shape = shape
	collision.position.y = 0.8
	add_child(collision)
