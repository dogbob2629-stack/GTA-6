extends Node3D
## Reusable, lightweight enterable public-building interior.

@export var building_title := "Здание"
@export var interior_origin := Vector3(0, 250, 0)

const EXIT_SCRIPT = preload("res://scripts/building_exit.gd")
const SERVICE_SCRIPT = preload("res://scripts/building_service.gd")
var _inside_player: Node3D
var _return_position := Vector3.ZERO
var _room: Node3D

func _ready() -> void:
	add_to_group("buildings")
	_build_door_marker()
	_build_interior()

func _build_door_marker() -> void:
	var ring := MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 1.0
	ring_mesh.bottom_radius = 1.0
	ring_mesh.height = 0.10
	ring.mesh = ring_mesh
	ring.position.y = 0.08
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(0.08, 0.72, 0.88, 0.72)
	ring_material.emission_enabled = true
	ring_material.emission = Color(0.03, 0.38, 0.55)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_material
	add_child(ring)
	var label := Label3D.new()
	label.text = "ВХОД • ДЕЙСТВИЕ"
	label.font_size = 30
	label.pixel_size = 0.009
	label.position = Vector3(0, 2.7, 0)
	label.modulate = Color(0.82, 0.95, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

func interact(actor: Node3D) -> String:
	if not is_instance_valid(actor):
		return "Вход сейчас недоступен."
	if is_instance_valid(_inside_player):
		return "Сейчас помещение уже занято."
	_inside_player = actor
	_return_position = actor.global_position
	actor.global_position = interior_origin + Vector3(0, 1.25, 3.2)
	actor.set("velocity", Vector3.ZERO)
	actor.set("status_message", "ТЫ ВНУТРИ: " + building_title.to_upper())
	actor.set("message_time", 3.5)
	return "Ты вошёл: " + building_title + ". Чтобы выйти, подойди к двери и нажми «Действие»."

func exit_building(actor: Node3D) -> String:
	if not is_instance_valid(_inside_player) or actor != _inside_player:
		return "Это не твой выход."
	actor.global_position = _return_position + Vector3(0, 0, 2.2)
	actor.set("velocity", Vector3.ZERO)
	actor.set("status_message", "ТЫ ВЫШЕЛ: " + building_title.to_upper())
	actor.set("message_time", 3.0)
	_inside_player = null
	return "Ты вышел из здания."

func _build_interior() -> void:
	_room = Node3D.new()
	_room.name = building_title.replace(" ", "") + "Interior"
	_room.position = interior_origin - global_position
	add_child(_room)
	_room_box("Interior Floor", Vector3(0, -0.22, 0), Vector3(14, 0.44, 12), Color(0.39, 0.34, 0.28))
	_room_box("Interior Back Wall", Vector3(0, 2.4, -6), Vector3(14, 4.8, 0.35), Color(0.72, 0.68, 0.59))
	_room_box("Interior Left Wall", Vector3(-7, 2.4, 0), Vector3(0.35, 4.8, 12), Color(0.69, 0.66, 0.59))
	_room_box("Interior Right Wall", Vector3(7, 2.4, 0), Vector3(0.35, 4.8, 12), Color(0.69, 0.66, 0.59))
	_room_box("Interior Front Left", Vector3(-5.4, 2.4, 6), Vector3(3.2, 4.8, 0.35), Color(0.69, 0.66, 0.59))
	_room_box("Interior Front Right", Vector3(5.4, 2.4, 6), Vector3(3.2, 4.8, 0.35), Color(0.69, 0.66, 0.59))
	_room_box("Interior Ceiling", Vector3(0, 4.85, 0), Vector3(14, 0.25, 12), Color(0.58, 0.57, 0.52))
	_room_box("Reception Desk", Vector3(0, 0.62, -3.4), Vector3(5.0, 1.2, 1.1), Color(0.24, 0.18, 0.14), false)
	_room_box("Desk Countertop", Vector3(0, 1.28, -3.4), Vector3(5.25, 0.12, 1.25), Color(0.52, 0.37, 0.22), false)
	_room_box("Waiting Sofa", Vector3(-3.8, 0.55, -0.8), Vector3(2.6, 1.1, 1.0), Color(0.15, 0.30, 0.36), false)
	_room_box("Lounge Chair", Vector3(3.8, 0.48, -0.8), Vector3(1.5, 0.95, 1.2), Color(0.44, 0.25, 0.17), false)
	_room_box("Coffee Table", Vector3(0, 0.42, 0.2), Vector3(2.1, 0.18, 1.2), Color(0.28, 0.20, 0.14), false)
	_room_box("Interior Window", Vector3(-6.78, 2.8, -2.0), Vector3(0.08, 1.8, 3.0), Color(0.10, 0.30, 0.38), false)
	_build_interior_details()
	var ceiling_light := OmniLight3D.new()
	ceiling_light.position = Vector3(0, 4.2, 0)
	ceiling_light.light_color = Color(1.0, 0.82, 0.62)
	ceiling_light.light_energy = 1.1
	ceiling_light.omni_range = 12.0
	ceiling_light.shadow_enabled = false
	_room.add_child(ceiling_light)
	var exit_point := Node3D.new()
	exit_point.name = "InteriorExit"
	exit_point.position = Vector3(0, 0, 4.8)
	exit_point.set_script(EXIT_SCRIPT)
	exit_point.set("building_ref", self)
	_room.add_child(exit_point)
	var exit_label := Label3D.new()
	exit_label.text = "ВЫХОД"
	exit_label.font_size = 34
	exit_label.pixel_size = 0.009
	exit_label.position = Vector3(0, 2.7, 4.6)
	exit_label.modulate = Color(0.88, 0.96, 1.0)
	exit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	exit_point.add_child(exit_label)
	_add_building_service()


func _build_interior_details() -> void:
	# Lightweight architectural trim and small props shared by public interiors.
	var dark_wood := Color(0.16, 0.12, 0.10)
	var brass := Color(0.62, 0.43, 0.19)
	var soft_blue := Color(0.12, 0.34, 0.43)
	_room_box("ReceptionMonitor", Vector3(0.0, 1.72, -3.55), Vector3(0.72, 0.48, 0.10), Color(0.025, 0.055, 0.07), false)
	_room_box("ReceptionKeyboard", Vector3(0.0, 1.37, -2.95), Vector3(0.82, 0.045, 0.28), dark_wood, false)
	_room_box("InteriorWelcomeSign", Vector3(0.0, 3.65, -5.77), Vector3(4.2, 0.72, 0.10), soft_blue, false)
	_room_box("WelcomeSignTrim", Vector3(0.0, 4.03, -5.70), Vector3(4.35, 0.055, 0.13), brass, false)
	_room_box("EntranceRug", Vector3(0.0, 0.015, 4.45), Vector3(3.2, 0.035, 1.45), Color(0.18, 0.25, 0.27), false)
	_room_box("BackWallBaseboard", Vector3(0.0, 0.12, -5.76), Vector3(13.5, 0.22, 0.12), dark_wood, false)
	_room_box("LeftWallBaseboard", Vector3(-6.76, 0.12, 0.0), Vector3(0.12, 0.22, 11.5), dark_wood, false)
	_room_box("RightWallBaseboard", Vector3(6.76, 0.12, 0.0), Vector3(0.12, 0.22, 11.5), dark_wood, false)
	_room_box("CeilingFeatureBeam", Vector3(0.0, 4.58, -1.6), Vector3(13.2, 0.12, 0.18), brass, false)
	_room_box("WindowSill", Vector3(-6.58, 1.82, -2.0), Vector3(0.34, 0.12, 3.25), brass, false)
	_room_box("SideTableTop", Vector3(4.1, 0.95, 1.25), Vector3(1.0, 0.12, 0.8), dark_wood, false)
	_room_box("SideTableLeg", Vector3(4.1, 0.47, 1.25), Vector3(0.10, 0.9, 0.10), brass, false)

func _add_building_service() -> void:
	var service_type := ""
	var service_title := ""
	var service_price := 0
	var service_color := Color(0.18, 0.72, 0.82)
	match building_title:
		"Отель Seabreeze":
			service_type = "rest"
			service_title = "Отдых в отеле"
			service_price = 75
			service_color = Color(0.20, 0.66, 0.82)
		"Coastline Diner":
			service_type = "meal"
			service_title = "Заказать обед"
			service_price = 28
			service_color = Color(0.92, 0.48, 0.20)
		"Palm Grove Cafe":
			service_type = "coffee"
			service_title = "Кофе и отдых"
			service_price = 18
			service_color = Color(0.55, 0.42, 0.78)
		"Участок полиции Vice Coast":
			service_type = "police_fine"
			service_title = "Оплатить штраф"
			service_price = 250
			service_color = Color(0.20, 0.48, 0.82)
	if service_type.is_empty():
		return
	var service := Node3D.new()
	service.name = "BuildingService_" + service_type
	service.set_script(SERVICE_SCRIPT)
	service.set("service_type", service_type)
	service.set("service_title", service_title)
	service.set("service_price", service_price)
	service.set("service_color", service_color)
	service.position = Vector3(0, 0, 1.35)
	_room.add_child(service)

func _room_box(label: String, pos: Vector3, dimensions: Vector3, color: Color, solid: bool = true) -> void:
	var parent: Node3D = StaticBody3D.new() if solid else Node3D.new()
	parent.name = label
	parent.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.78
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		parent.add_child(collision)
	_room.add_child(parent)
