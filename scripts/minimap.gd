extends Control
## Lightweight north-up island map for the mobile HUD.

var player_ref: Node3D
var waypoint: Variant = null
var expanded := false
var _refresh_clock := 0.0

const MAP_LIMIT := 145.0
const LANDMARKS := [
	{"name": "ЦЕНТР", "position": Vector2(0, -24), "color": Color(0.95, 0.78, 0.34)},
	{"name": "МАРИНА", "position": Vector2(78, 12), "color": Color(0.25, 0.82, 0.95)},
	{"name": "АЭРОПОРТ", "position": Vector2(91, -105), "color": Color(0.95, 0.95, 0.86)},
	{"name": "ЛЕС", "position": Vector2(-111, 14), "color": Color(0.42, 0.88, 0.48)},
	{"name": "ПОРТ", "position": Vector2(111, 103), "color": Color(1.0, 0.62, 0.25)},
	{"name": "МАЯК", "position": Vector2(88, -82), "color": Color(1.0, 0.82, 0.42)}
]

func _process(delta: float) -> void:
	_refresh_clock += delta
	if _refresh_clock >= 0.12:
		_refresh_clock = 0.0
		queue_redraw()

func set_waypoint(position: Variant) -> void:
	waypoint = position
	queue_redraw()

func set_expanded(value: bool) -> void:
	expanded = value
	custom_minimum_size = Vector2(300, 300) if expanded else Vector2(178, 178)
	size = custom_minimum_size
	queue_redraw()

func _map_point(world_xz: Vector2, center: Vector2, scale_value: float) -> Vector2:
	return center + world_xz * scale_value

func _draw() -> void:
	var side := minf(size.x, size.y)
	if side < 20.0:
		return
	var center := size * 0.5
	var scale_value := (side - 24.0) / (MAP_LIMIT * 2.0)
	var island_size := MAP_LIMIT * scale_value
	draw_circle(center, island_size + 5.0, Color(0.02, 0.08, 0.12, 0.92))
	draw_rect(Rect2(center - Vector2(island_size, island_size), Vector2(island_size * 2.0, island_size * 2.0)), Color(0.20, 0.34, 0.25, 0.98))
	draw_rect(Rect2(center - Vector2(island_size - 4.0, island_size - 4.0), Vector2((island_size - 4.0) * 2.0, (island_size - 4.0) * 2.0)), Color(0.24, 0.39, 0.28, 0.42), false, 1.0)
	# Coastal beaches.
	draw_line(_map_point(Vector2(-136, -136), center, scale_value), _map_point(Vector2(136, -136), center, scale_value), Color(0.88, 0.77, 0.56), 3.0)
	draw_line(_map_point(Vector2(136, -136), center, scale_value), _map_point(Vector2(136, 136), center, scale_value), Color(0.88, 0.77, 0.56), 3.0)
	draw_line(_map_point(Vector2(136, 136), center, scale_value), _map_point(Vector2(-136, 136), center, scale_value), Color(0.88, 0.77, 0.56), 3.0)
	draw_line(_map_point(Vector2(-136, 136), center, scale_value), _map_point(Vector2(-136, -136), center, scale_value), Color(0.88, 0.77, 0.56), 3.0)
	# Main roads and district connections.
	_draw_road([Vector2(0, -82), Vector2(0, 102)], center, scale_value)
	_draw_road([Vector2(-94, -24), Vector2(94, -24)], center, scale_value)
	_draw_road([Vector2(-58, -42), Vector2(-58, 102)], center, scale_value)
	_draw_road([Vector2(55, -27), Vector2(55, -48), Vector2(55, -68), Vector2(71, -72)], center, scale_value)
	_draw_road([Vector2(-111, 14), Vector2(-84, 14), Vector2(-58, 14)], center, scale_value)
	_draw_road([Vector2(3, 103), Vector2(55, 103), Vector2(105, 103)], center, scale_value)
	# Landmark markers.
	for landmark in LANDMARKS:
		var point := _map_point(landmark.position, center, scale_value)
		draw_circle(point, 4.2 if expanded else 3.0, landmark.color)
		if expanded:
			draw_string(ThemeDB.fallback_font, point + Vector2(7, -5), str(landmark.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.97, 0.98, 0.94))
	# Active waypoint.
	if waypoint is Vector3:
		var wp := _map_point(Vector2(waypoint.x, waypoint.z), center, scale_value)
		draw_circle(wp, 7.0 if expanded else 5.0, Color(1.0, 0.25, 0.22, 0.30))
		draw_arc(wp, 6.0 if expanded else 4.5, 0.0, TAU, 24, Color(1.0, 0.35, 0.28), 2.0)
	# Player marker and facing direction.
	if is_instance_valid(player_ref):
		var player_pos := player_ref.global_position
		var pp := _map_point(Vector2(player_pos.x, player_pos.z), center, scale_value)
		draw_circle(pp, 7.0 if expanded else 5.0, Color(0.15, 0.86, 1.0))
		var yaw := 0.0
		var camera_pivot = player_ref.get("camera_pivot")
		if camera_pivot is Node3D:
			yaw = camera_pivot.global_rotation.y
		var facing := Vector2(sin(yaw), -cos(yaw))
		var tip := pp + facing * (15.0 if expanded else 10.0)
		draw_line(pp, tip, Color(0.70, 0.96, 1.0), 2.5)
	# North marker and frame.
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 4, 13), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.98, 1.0))
	draw_arc(center, island_size + 5.0, 0.0, TAU, 64, Color(0.55, 0.78, 0.88, 0.9), 1.5)

func _draw_road(points: Array, center: Vector2, scale_value: float) -> void:
	for index in range(points.size() - 1):
		var a: Vector2 = _map_point(points[index], center, scale_value)
		var b: Vector2 = _map_point(points[index + 1], center, scale_value)
		draw_line(a, b, Color(0.10, 0.12, 0.14), 5.0 if expanded else 3.0)
		draw_line(a, b, Color(0.66, 0.68, 0.63), 1.2 if expanded else 0.8)
