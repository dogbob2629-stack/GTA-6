extends CharacterBody3D

@export var walk_speed := 1.65
@export var arrival_distance := 0.8
@export var patrol_points: Array[Vector3] = []
@export var resident_name := "Житель"
@export var district_name := "Вайс-Коста"
@export var occupation := "горожанин"

var _target_index := 0
var _pause := 0.0
var _visual: Node3D
var _conversation_index := 0
var _reaction_scan := 0.0
var _player_close := false
var _personal_speed := 1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("pedestrians")
	_rng.seed = int(get_instance_id()) ^ 2629
	_personal_speed = _rng.randf_range(0.88, 1.14)
	_build_visual()
	if patrol_points.size() > 1:
		_target_index = 1

func _physics_process(delta: float) -> void:
	_reaction_scan -= delta
	if _reaction_scan <= 0.0:
		_reaction_scan = 0.38
		_check_player_proximity()
	if _pause > 0.0:
		_pause = maxf(0.0, _pause - delta)
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed * 3.0 * delta)
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		else:
			velocity.y = -0.15
		move_and_slide()
		return
	if patrol_points.size() < 2:
		return
	var target := patrol_points[_target_index]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() <= arrival_distance:
		_target_index = (_target_index + 1) % patrol_points.size()
		_pause = _rng.randf_range(0.55, 1.75)
		return
	var direction := offset.normalized()
	var current_speed := walk_speed * _personal_speed
	velocity.x = move_toward(velocity.x, direction.x * current_speed, 5.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * current_speed, 5.0 * delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.15
	if _visual:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-direction.x, -direction.z), delta * 5.0)
	move_and_slide()

func _check_player_proximity() -> void:
	var nearest_player: Node3D = null
	var nearest_distance := 4.0
	for candidate in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(candidate):
			continue
		var distance := global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_player = candidate
	if nearest_player and nearest_distance <= 2.8:
		if not _player_close:
			_player_close = true
			_pause = maxf(_pause, 1.15)
		var look := nearest_player.global_position - global_position
		look.y = 0.0
		if look.length_squared() > 0.05 and _visual:
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-look.x, -look.z), 0.22)
	elif nearest_distance >= 3.8:
		_player_close = false

func interact(actor: Node3D) -> String:
	_pause = maxf(_pause, 4.0)
	if actor:
		var look := actor.global_position - global_position
		look.y = 0.0
		if look.length_squared() > 0.05 and _visual:
			_visual.rotation.y = atan2(-look.x, -look.z)
	var lines := [
		"Привет! Хороший сегодня день для прогулки.",
		"Говорят, у старого маяка есть интересная история.",
		"На набережной вечером особенно красиво.",
		"Я живу неподалёку. Этот район становится всё оживлённее.",
		"Если ищешь марину, иди на восток вдоль побережья.",
		"Сегодня в городе много посетителей. Хорошо для местных кафе.",
		"На доске объявлений иногда появляются интересные подработки.",
		"После дождя на дорогах лучше не спешить.",
		"Я работаю здесь уже давно и знаю почти каждую улицу."
	]
	var line: String = lines[_conversation_index % lines.size()]
	_conversation_index += 1
	return "%s • %s, %s: %s" % [resident_name, occupation, district_name, line]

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
		Color(0.42, 0.38, 0.28),
		Color(0.26, 0.22, 0.38),
		Color(0.62, 0.42, 0.18)
	]
	coat.albedo_color = palette[_rng.randi_range(0, palette.size() - 1)]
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
	var skin_palette := [Color(0.68, 0.48, 0.35), Color(0.42, 0.27, 0.19), Color(0.82, 0.65, 0.50), Color(0.57, 0.38, 0.28)]
	skin.albedo_color = skin_palette[_rng.randi_range(0, skin_palette.size() - 1)]
	head.material_override = skin
	_visual.add_child(head)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = 1.65
	collision.shape = shape
	collision.position.y = 0.83
	add_child(collision)
