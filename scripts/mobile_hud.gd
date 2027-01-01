extends CanvasLayer

var target_player: CharacterBody3D
var _ui_refresh_timer := 0.0
var stick_active := false
var stick_vector := Vector2.ZERO
var joystick: Control
var knob: ColorRect
var _joystick_base: ColorRect
var _joystick_scale := 1.0
var _layout_joystick_scale := 1.0
var _touch_control_opacity := 1.0
var action_button: Button
var info_label: Label
var wanted_label: Label
var hint_label: Label
var camera_pad: Control
var _ui_root: Control
var shop_panel: PanelContainer
var money_label: Label
var weather_label: Label
var objective_label: Label
var vehicle_status_label: Label
var navigation_label: Label
var map_view: Control
var map_toggle_button: Button
var map_clear_button: Button
var inventory_button: Button
var journal_button: Button
var sprint_button: Button
var crouch_button: Button
var jump_button: Button
var horn_button: Button
var indicator_left_button: Button
var indicator_right_button: Button
var hazard_button: Button
var nitro_button: Button
var nitro_status_label: Label
var pause_button: Button
var pause_overlay: Control
var pause_status_label: Label
var stats_label: Label
var needs_label: Label
var stamina_bar: ProgressBar
var _stamina_fill_style: StyleBoxFlat
var map_expanded := false
const MAP_SCRIPT = preload("res://scripts/minimap.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("mobile_hud")
	_build_ui()
	get_viewport().size_changed.connect(_layout_ui)
	_layout_ui()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_toggle_pause_menu()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# HUD text and status polling do not need to run at the render frame rate.
	_ui_refresh_timer -= delta
	if _ui_refresh_timer > 0.0:
		return
	_ui_refresh_timer = 0.10
	if wanted_label and has_node("/root/WantedSystem"):
		wanted_label.text = WantedSystem.get_display_text()
	if target_player and info_label:
		info_label.text = target_player.status_message
	if horn_button and target_player:
		var active_vehicle: Variant = target_player.current_vehicle
		var in_car: bool = active_vehicle is Node3D and is_instance_valid(active_vehicle) and active_vehicle.has_method("honk")
		if jump_button:
			jump_button.visible = not in_car
		if crouch_button:
			crouch_button.visible = not in_car
			if in_car and crouch_button.button_pressed:
				crouch_button.set_pressed_no_signal(false)
				_on_crouch_toggled(false)
		horn_button.visible = in_car
		indicator_left_button.visible = in_car
		indicator_right_button.visible = in_car
		hazard_button.visible = in_car
		if in_car and active_vehicle.has_method("get_turn_indicator_mode"):
			var indicator_mode := int(active_vehicle.call("get_turn_indicator_mode"))
			indicator_left_button.button_pressed = indicator_mode == -1
			indicator_right_button.button_pressed = indicator_mode == 1
		if in_car and active_vehicle.has_method("get_hazard_lights_enabled"):
			hazard_button.set_pressed_no_signal(bool(active_vehicle.call("get_hazard_lights_enabled")))
		nitro_button.visible = in_car and active_vehicle.has_method("set_nitro_enabled")
		nitro_status_label.visible = nitro_button.visible
		if not nitro_button.visible and nitro_button.button_pressed:
			nitro_button.set_pressed_no_signal(false)
		if nitro_button.visible:
			var charge := float(active_vehicle.call("get_nitro_charge"))
			nitro_button.text = "НИТРО  %d%%" % int(round(charge))
			nitro_button.disabled = charge < 1.0
			nitro_status_label.text = "УСКОРЕНИЕ" if bool(active_vehicle.call("is_nitro_active")) else "ЗАРЯД НИТРО: %d%%" % int(round(charge))
	if stats_label and target_player:
		var stamina_status := str(target_player.call("get_stamina_status_text")) if target_player.has_method("get_stamina_status_text") else ""
		stats_label.text = "ЗДОРОВЬЕ %d%%   •   ВЫНОСЛИВОСТЬ %d%%%s   •   РЕПУТАЦИЯ %d" % [int(round(target_player.health)), int(round(target_player.stamina)), stamina_status, int(GameSave.active_state.get("reputation", 0)) if has_node("/root/GameSave") else 0]
		if needs_label:
			var needs_status := str(target_player.call("get_needs_status_text")) if target_player.has_method("get_needs_status_text") else ""
			needs_label.text = "СЫТОСТЬ %d%%   •   ВОДА %d%%%s" % [int(round(target_player.get("hunger"))), int(round(target_player.get("thirst"))), needs_status]
	_update_stamina_bar()
	if money_label and has_node("/root/GameSave"):
		money_label.text = "$%d" % int(GameSave.active_state.get("money", 0))
	if weather_label and target_player:
		var weather := target_player.get_parent().get_node_or_null("WeatherController")
		if weather and weather.has_method("get_weather_text"):
			weather_label.text = weather.get_weather_text()
	if objective_label and target_player and has_node("/root/GameSave"):
		var active: Dictionary = GameSave.active_state.get("active_activity", {})
		var city_event: Dictionary = GameSave.active_state.get("active_city_event", {})
		var current_objective: Dictionary = active if not active.is_empty() else city_event
		if current_objective.is_empty():
			var active_mission := str(GameSave.active_state.get("active_mission", ""))
			var mission_found := false
			if not active_mission.is_empty():
				for mission_point in get_tree().get_nodes_in_group("mission_points"):
					if is_instance_valid(mission_point) and str(mission_point.get("mission_id")) == active_mission:
						var mission_distance := int(round(target_player.global_position.distance_to(mission_point.global_position)))
						var mission_steps: Array = mission_point.get("mission_steps")
						var progress: Dictionary = GameSave.active_state.get("mission_objective_steps", {})
						var step_index := int(progress.get(active_mission, 0))
						var step_text := ""
						if not mission_steps.is_empty():
							var safe_index := clampi(step_index, 0, mission_steps.size() - 1)
							var step_data: Dictionary = mission_steps[safe_index]
							step_text = "  •  ЭТАП %d/%d: %s" % [safe_index + 1, mission_steps.size(), str(step_data.get("title", ""))]
						objective_label.text = "СЮЖЕТ  •  %s%s  •  %d м  •  $%d" % [
							str(mission_point.get("title")),
							step_text,
							mission_distance,
							int(mission_point.get("reward"))
						]
						mission_found = true
						break
			if not mission_found:
				var event_stats: Dictionary = GameSave.active_state.get("city_event_stats", {})
				var event_count := int(event_stats.get("completed", 0))
				var event_earnings := int(event_stats.get("earned", 0))
				objective_label.text = "СОБЫТИЯ  •  %d выполнено  •  +$%d" % [event_count, event_earnings] if event_count > 0 else "РАБОТЫ И СОБЫТИЯ  •  ищи значки в городе"
		else:
			var destination: Variant = current_objective.get("destination", target_player.global_position)
			var distance_text := ""
			if destination is Vector3:
				var distance := int(round(target_player.global_position.distance_to(destination)))
				distance_text = "  •  %d м" % distance
			var prefix := "СОБЫТИЕ" if not city_event.is_empty() and active.is_empty() else "РАБОТА"
			var stage := clampi(int(current_objective.get("stage", 0)), 0, 1)
			var stage_text := "  •  ЭТАП %d/2" % (stage + 1)
			objective_label.text = "%s  •  %s%s%s  •  $%d" % [
				prefix,
				str(current_objective.get("title", "Доставка")),
				stage_text,
				distance_text,
				int(current_objective.get("reward", 0))
			]
	if vehicle_status_label and target_player:
		var current_vehicle: Node3D = target_player.current_vehicle
		vehicle_status_label.visible = current_vehicle != null
		if current_vehicle != null:
			var current_speed := int(round(absf(float(current_vehicle.get("speed"))) * 3.6))
			var current_fuel := int(round(float(current_vehicle.get("fuel"))))
			var current_condition := int(round(float(current_vehicle.get("durability"))))
			if current_vehicle.has_method("get_status_data"):
				var boat_status: Dictionary = current_vehicle.call("get_status_data")
				vehicle_status_label.text = "КАТЕР  •  %d км/ч   •   ТОПЛИВО %d%%   •   КОРПУС %d%%" % [int(boat_status.get("speed_kmh", current_speed)), int(boat_status.get("fuel_percent", current_fuel)), int(boat_status.get("condition_percent", current_condition))]
			else:
				vehicle_status_label.text = "СКОРОСТЬ %d км/ч   •   ТОПЛИВО %d%%   •   СОСТОЯНИЕ %d%%" % [current_speed, current_fuel, current_condition]
	if navigation_label and target_player:
		_update_navigation_display()
	if map_view and target_player:
		map_view.set("player_ref", target_player)
		map_view.call("set_waypoint", _get_navigation_target())
	if map_clear_button:
		map_clear_button.visible = map_expanded and _has_custom_waypoint()
	var custom_waypoint: Variant = GameSave.active_state.get("map_waypoint", null) if has_node("/root/GameSave") else null
	if target_player and custom_waypoint is Vector3 and target_player.global_position.distance_to(custom_waypoint) <= 7.0:
		_clear_map_waypoint(true)

func _has_custom_waypoint() -> bool:
	if not has_node("/root/GameSave"):
		return false
	return GameSave.active_state.get("map_waypoint", null) is Vector3

func _get_navigation_target() -> Variant:
	if not has_node("/root/GameSave"):
		return null
	var state: Dictionary = GameSave.active_state
	var custom_waypoint: Variant = state.get("map_waypoint", null)
	if custom_waypoint is Vector3:
		return custom_waypoint
	var activity: Dictionary = state.get("active_activity", {})
	if not activity.is_empty():
		var activity_target: Variant = activity.get("destination", null)
		if int(activity.get("stage", 0)) <= 0:
			activity_target = activity.get("checkpoint", activity_target)
		if activity_target is Vector3:
			return activity_target
	var city_event: Dictionary = state.get("active_city_event", {})
	if not city_event.is_empty():
		var event_target: Variant = city_event.get("destination", null)
		if int(city_event.get("stage", 0)) <= 0:
			event_target = city_event.get("checkpoint", event_target)
		if event_target is Vector3:
			return event_target
	var active_mission := str(state.get("active_mission", ""))
	if active_mission.is_empty():
		return null
	for point in get_tree().get_nodes_in_group("mission_points"):
		if is_instance_valid(point) and str(point.get("mission_id")) == active_mission:
			return point.global_position
	return null

func _update_navigation_display() -> void:
	var target_position: Variant = _get_navigation_target()
	if not target_position is Vector3:
		navigation_label.text = "КОМПАС   •   СВОБОДНОЕ ИССЛЕДОВАНИЕ"
		return
	var offset: Vector3 = target_position - target_player.global_position
	offset.y = 0.0
	var distance := int(round(offset.length()))
	var direction_text := "•"
	if offset.length() > 0.5 and target_player.camera_pivot:
		var target_angle := atan2(offset.x, -offset.z)
		var relative_angle := wrapf(target_angle + target_player.camera_pivot.global_rotation.y, -PI, PI)
		var directions: Array[String] = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
		var sector := posmod(int(round(relative_angle / (PI / 4.0))), 8)
		direction_text = directions[sector]
	var heading := "N"
	if target_player.camera_pivot:
		var yaw := wrapf(target_player.camera_pivot.global_rotation.y, -PI, PI)
		var heading_names: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
		var heading_sector := posmod(int(round(-yaw / (PI / 4.0))), 8)
		heading = heading_names[heading_sector]
	var target_caption := "МЕТКА" if _has_custom_waypoint() else "ЦЕЛЬ"
	navigation_label.text = "%s   •   %s %s %d м" % [heading, target_caption, direction_text, distance]

func _on_wanted_level_changed(level: int) -> void:
	if wanted_label and has_node("/root/WantedSystem"):
		wanted_label.text = WantedSystem.get_display_text()
	if level > 0 and has_node("/root/AudioSystem"):
		AudioSystem.play_alert()

func _on_wanted_message_changed(message: String) -> void:
	if target_player:
		target_player.status_message = message
		target_player.message_time = 4.0

func _update_stamina_bar() -> void:
	if stamina_bar == null or target_player == null:
		return
	var stamina_max := maxf(1.0, float(target_player.get("max_stamina")))
	var stamina_value := clampf(float(target_player.get("stamina")), 0.0, stamina_max)
	stamina_bar.max_value = stamina_max
	stamina_bar.value = stamina_value
	if _stamina_fill_style:
		if stamina_value <= stamina_max * 0.20:
			_stamina_fill_style.bg_color = Color(1.0, 0.25, 0.20, 0.98)
		elif stamina_value <= stamina_max * 0.45:
			_stamina_fill_style.bg_color = Color(1.0, 0.68, 0.20, 0.98)
		else:
			_stamina_fill_style.bg_color = Color(0.12, 0.82, 0.92, 0.98)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root = root
	add_child(root)
	info_label = Label.new()
	info_label.text = "VICE COAST • OPEN WORLD"
	info_label.add_theme_font_size_override("font_size", 18)
	info_label.add_theme_color_override("font_color", Color(1, 0.94, 0.82, 0.98))
	info_label.position = Vector2(24, 18)
	info_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	info_label.add_theme_constant_override("shadow_offset_x", 2)
	info_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(info_label)
	money_label = Label.new()
	money_label.text = "$0"
	money_label.add_theme_font_size_override("font_size", 18)
	money_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68))
	root.add_child(money_label)
	weather_label = Label.new()
	weather_label.position = Vector2(24, 104)
	weather_label.add_theme_font_size_override("font_size", 13)
	weather_label.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98))
	root.add_child(weather_label)
	objective_label = Label.new()
	objective_label.position = Vector2(24, 154)
	objective_label.add_theme_font_size_override("font_size", 12)
	objective_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.58))
	objective_label.text = "РАБОТЫ  •  доступны на досках города"
	root.add_child(objective_label)
	navigation_label = Label.new()
	navigation_label.name = "NavigationCompass"
	navigation_label.size = Vector2(360, 28)
	navigation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	navigation_label.position.y = 18
	navigation_label.add_theme_font_size_override("font_size", 15)
	navigation_label.add_theme_color_override("font_color", Color(0.82, 0.94, 1.0, 0.96))
	navigation_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	navigation_label.add_theme_constant_override("shadow_offset_x", 2)
	navigation_label.add_theme_constant_override("shadow_offset_y", 2)
	navigation_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(navigation_label)
	vehicle_status_label = Label.new()
	vehicle_status_label.position = Vector2(24, 184)
	vehicle_status_label.add_theme_font_size_override("font_size", 12)
	vehicle_status_label.add_theme_color_override("font_color", Color(0.65, 0.93, 1.0))
	vehicle_status_label.visible = false
	root.add_child(vehicle_status_label)
	wanted_label = Label.new()
	wanted_label.text = "РОЗЫСК  ☆☆☆☆☆"
	wanted_label.add_theme_font_size_override("font_size", 16)
	wanted_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42, 0.98))
	wanted_label.position = Vector2(24, 76)
	money_label.position = Vector2(24, 132)
	root.add_child(wanted_label)
	stats_label = Label.new()
	stats_label.position = Vector2(24, 210)
	stats_label.add_theme_font_size_override("font_size", 12)
	stats_label.add_theme_color_override("font_color", Color(0.78, 0.91, 0.98))
	root.add_child(stats_label)
	stamina_bar = ProgressBar.new()
	stamina_bar.name = "StaminaBar"
	stamina_bar.min_value = 0.0
	stamina_bar.max_value = 100.0
	stamina_bar.value = 100.0
	stamina_bar.show_percentage = false
	stamina_bar.custom_minimum_size = Vector2(190, 10)
	stamina_bar.size = Vector2(190, 10)
	stamina_bar.position = Vector2(24, 236)
	stamina_bar.tooltip_text = "Запас выносливости"
	stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamina_background := StyleBoxFlat.new()
	stamina_background.bg_color = Color(0.035, 0.075, 0.11, 0.92)
	stamina_background.corner_radius_top_left = 5
	stamina_background.corner_radius_top_right = 5
	stamina_background.corner_radius_bottom_left = 5
	stamina_background.corner_radius_bottom_right = 5
	stamina_bar.add_theme_stylebox_override("background", stamina_background)
	_stamina_fill_style = StyleBoxFlat.new()
	_stamina_fill_style.bg_color = Color(0.12, 0.82, 0.92, 0.98)
	_stamina_fill_style.corner_radius_top_left = 5
	_stamina_fill_style.corner_radius_top_right = 5
	_stamina_fill_style.corner_radius_bottom_left = 5
	_stamina_fill_style.corner_radius_bottom_right = 5
	stamina_bar.add_theme_stylebox_override("fill", _stamina_fill_style)
	root.add_child(stamina_bar)
	needs_label = Label.new()
	needs_label.name = "PlayerNeedsLabel"
	needs_label.position = Vector2(24, 255)
	needs_label.add_theme_font_size_override("font_size", 11)
	needs_label.add_theme_color_override("font_color", Color(0.78, 0.91, 0.98))
	root.add_child(needs_label)
	inventory_button = Button.new()
	inventory_button.text = "СУМКА"
	inventory_button.custom_minimum_size = Vector2(96, 38)
	inventory_button.pressed.connect(open_inventory)
	root.add_child(inventory_button)
	journal_button = Button.new()
	journal_button.text = "ЖУРНАЛ"
	journal_button.custom_minimum_size = Vector2(96, 38)
	journal_button.pressed.connect(open_mission_journal)
	root.add_child(journal_button)
	sprint_button = Button.new()
	sprint_button.text = "БЕГ"
	sprint_button.toggle_mode = true
	sprint_button.custom_minimum_size = Vector2(126, 42)
	sprint_button.toggled.connect(_on_sprint_toggled)
	root.add_child(sprint_button)
	crouch_button = Button.new()
	crouch_button.name = "CrouchButton"
	crouch_button.text = "ПРИСЕСТЬ"
	crouch_button.toggle_mode = true
	crouch_button.custom_minimum_size = Vector2(126, 42)
	crouch_button.toggled.connect(_on_crouch_toggled)
	root.add_child(crouch_button)
	jump_button = Button.new()
	jump_button.name = "JumpButton"
	jump_button.text = "ПРЫЖОК"
	jump_button.custom_minimum_size = Vector2(126, 42)
	jump_button.z_index = 20
	jump_button.pressed.connect(_on_jump_pressed)
	root.add_child(jump_button)
	horn_button = Button.new()
	horn_button.text = "СИГНАЛ"
	horn_button.custom_minimum_size = Vector2(112, 42)
	horn_button.visible = false
	horn_button.z_index = 20
	horn_button.pressed.connect(_on_horn_pressed)
	root.add_child(horn_button)
	indicator_left_button = Button.new()
	indicator_left_button.text = "◀ ПОВОРОТ"
	indicator_left_button.toggle_mode = true
	indicator_left_button.custom_minimum_size = Vector2(92, 40)
	indicator_left_button.visible = false
	indicator_left_button.z_index = 20
	indicator_left_button.pressed.connect(func(): _on_indicator_pressed(-1))
	root.add_child(indicator_left_button)
	indicator_right_button = Button.new()
	indicator_right_button.text = "ПОВОРОТ ▶"
	indicator_right_button.toggle_mode = true
	indicator_right_button.custom_minimum_size = Vector2(92, 40)
	indicator_right_button.visible = false
	indicator_right_button.z_index = 20
	indicator_right_button.pressed.connect(func(): _on_indicator_pressed(1))
	root.add_child(indicator_right_button)
	hazard_button = Button.new()
	hazard_button.name = "HazardButton"
	hazard_button.text = "АВАРИЙКА"
	hazard_button.toggle_mode = true
	hazard_button.custom_minimum_size = Vector2(92, 40)
	hazard_button.visible = false
	hazard_button.z_index = 20
	hazard_button.toggled.connect(_on_hazard_toggled)
	root.add_child(hazard_button)
	nitro_button = Button.new()
	nitro_button.text = "НИТРО  100%"
	nitro_button.toggle_mode = true
	nitro_button.custom_minimum_size = Vector2(132, 42)
	nitro_button.visible = false
	nitro_button.z_index = 20
	nitro_button.toggled.connect(_on_nitro_toggled)
	root.add_child(nitro_button)
	nitro_status_label = Label.new()
	nitro_status_label.add_theme_font_size_override("font_size", 11)
	nitro_status_label.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0))
	nitro_status_label.visible = false
	root.add_child(nitro_status_label)
	pause_button = Button.new()
	pause_button.text = "ПАУЗА"
	pause_button.custom_minimum_size = Vector2(96, 38)
	pause_button.z_index = 32
	pause_button.pressed.connect(_toggle_pause_menu)
	root.add_child(pause_button)
	_build_pause_overlay(root)
	if has_node("/root/WantedSystem"):
		WantedSystem.wanted_level_changed.connect(_on_wanted_level_changed)
		WantedSystem.wanted_message_changed.connect(_on_wanted_message_changed)
		_on_wanted_level_changed(WantedSystem.wanted_level)
	hint_label = Label.new()
	hint_label.text = "Найди машину и исследуй секретные места"
	hint_label.add_theme_font_size_override("font_size", 13)
	hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	hint_label.position = Vector2(24, 48)
	root.add_child(hint_label)
	camera_pad = Control.new()
	camera_pad.name = "CameraLookArea"
	camera_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	camera_pad.gui_input.connect(_on_camera_input)
	root.add_child(camera_pad)
	joystick = Control.new()
	joystick.custom_minimum_size = Vector2(150, 150)
	joystick.gui_input.connect(_on_joystick_input)
	root.add_child(joystick)
	_joystick_base = ColorRect.new()
	_joystick_base.name = "JoystickBase"
	_joystick_base.color = Color(0.04, 0.07, 0.10, 0.48)
	_joystick_base.size = Vector2(142, 142)
	_joystick_base.position = Vector2(4, 4)
	_joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick.add_child(_joystick_base)
	knob = ColorRect.new()
	knob.color = Color(0.88, 0.94, 1.0, 0.78)
	knob.size = Vector2(58, 58)
	knob.position = Vector2(46, 46)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick.add_child(knob)
	_apply_joystick_scale()
	action_button = Button.new()
	action_button.text = "ДЕЙСТВИЕ"
	action_button.custom_minimum_size = Vector2(126, 64)
	action_button.add_theme_font_size_override("font_size", 15)
	action_button.modulate = Color(1, 1, 1, 0.92)
	root.add_child(action_button)
	action_button.pressed.connect(_on_action_pressed)
	map_toggle_button = Button.new()
	map_toggle_button.text = "КАРТА"
	map_toggle_button.custom_minimum_size = Vector2(96, 38)
	map_toggle_button.z_index = 32
	map_toggle_button.pressed.connect(_toggle_map)
	root.add_child(map_toggle_button)
	map_view = Control.new()
	map_view.name = "IslandMap"
	map_view.set_script(MAP_SCRIPT)
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view.z_index = 30
	map_view.call("set_expanded", false)
	root.add_child(map_view)
	map_view.connect("waypoint_selected", _on_map_waypoint_selected)
	map_clear_button = Button.new()
	map_clear_button.text = "УБРАТЬ МЕТКУ"
	map_clear_button.custom_minimum_size = Vector2(108, 34)
	map_clear_button.z_index = 34
	map_clear_button.visible = false
	map_clear_button.pressed.connect(_on_clear_map_button_pressed)
	root.add_child(map_clear_button)
	_apply_touch_control_opacity()

func _on_map_waypoint_selected(world_position: Vector3) -> void:
	if not has_node("/root/GameSave"):
		return
	var state: Dictionary = GameSave.active_state.duplicate(true)
	state["map_waypoint"] = world_position
	if GameSave.save_game_state(state):
		if target_player:
			target_player.status_message = "МЕТКА НА КАРТЕ УСТАНОВЛЕНА"
			target_player.message_time = 3.0
	else:
		if target_player:
			target_player.status_message = "НЕ УДАЛОСЬ СОХРАНИТЬ МЕТКУ"
			target_player.message_time = 3.0

func _on_clear_map_button_pressed() -> void:
	_clear_map_waypoint()

func _clear_map_waypoint(show_message: bool = false) -> void:
	if not has_node("/root/GameSave"):
		return
	var state: Dictionary = GameSave.active_state.duplicate(true)
	if not state.has("map_waypoint"):
		return
	state.erase("map_waypoint")
	GameSave.save_game_state(state)
	if show_message and target_player:
		target_player.status_message = "МЕТКА ДОСТИГНУТА"
		target_player.message_time = 3.0
	if map_clear_button:
		map_clear_button.visible = false

func _toggle_map() -> void:
	map_expanded = not map_expanded
	if map_view:
		map_view.call("set_expanded", map_expanded)
	if map_toggle_button:
		map_toggle_button.text = "СВЕРНУТЬ" if map_expanded else "КАРТА"
	_layout_ui()

func _layout_ui() -> void:
	if not is_node_ready():
		return
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.position = (get_viewport().get_visible_rect().size - shop_panel.size) * 0.5
	var size := get_viewport().get_visible_rect().size
	if navigation_label:
		navigation_label.position.x = (size.x - navigation_label.size.x) * 0.5
	if map_toggle_button:
		map_toggle_button.position = Vector2(size.x - 112, 16)
	if inventory_button:
		inventory_button.position = Vector2(size.x - 112, 62)
	if journal_button:
		journal_button.position = Vector2(size.x - 112, 108)
	if pause_button:
		pause_button.position = Vector2(size.x - 112, 154)
	var left_handed := has_node("/root/GameSave") and str(GameSave.settings.get("touch_layout", "right")) == "left"
	_layout_joystick_scale = _get_layout_joystick_scale(size.x)
	_apply_joystick_layout_scale()
	var primary_controls_x := 32.0 if left_handed else size.x - 158.0
	var secondary_controls_x := 168.0 if left_handed else size.x - 260.0
	if sprint_button:
		sprint_button.position = Vector2(primary_controls_x, size.y - 164)
	if crouch_button:
		crouch_button.position = Vector2(primary_controls_x, size.y - 264)
	if jump_button:
		jump_button.position = Vector2(primary_controls_x, size.y - 214)
	if horn_button:
		horn_button.position = Vector2(primary_controls_x, size.y - 214)
	if indicator_left_button:
		indicator_left_button.position = Vector2(secondary_controls_x, size.y - 214)
	if indicator_right_button:
		indicator_right_button.position = Vector2(secondary_controls_x, size.y - 166)
	if hazard_button:
		hazard_button.position = Vector2(secondary_controls_x, size.y - 118)
	if nitro_button:
		nitro_button.position = Vector2(primary_controls_x, size.y - 264)
	if nitro_status_label:
		nitro_status_label.position = Vector2(size.x - 166, size.y - 286)
	nitro_status_label.visible = nitro_button.visible
	if map_view:
		map_view.position = (size - map_view.size) * 0.5 if map_expanded else Vector2(size.x - map_view.size.x - 16, 60)
	if map_clear_button and map_view:
		map_clear_button.position = map_view.position + Vector2(map_view.size.x - 116, 8)
	camera_pad.position = Vector2(size.x * 0.48, 0)
	camera_pad.size = Vector2(size.x * 0.52, size.y)
	joystick.position = Vector2(size.x - 16.0 - joystick.size.x, size.y - 178.0 * _layout_joystick_scale) if left_handed else Vector2(28, size.y - 178.0 * _layout_joystick_scale)
	action_button.position = Vector2(32, size.y - 112) if left_handed else Vector2(size.x - 158, size.y - 112)

func apply_control_layout() -> void:
	_layout_ui()

func _apply_touch_control_opacity() -> void:
	var configured_opacity := 1.0
	if has_node("/root/GameSave"):
		configured_opacity = float(GameSave.settings.get("touch_control_opacity", 1.0))
	_touch_control_opacity = clampf(configured_opacity, 0.35, 1.0)
	for control in [inventory_button, journal_button, sprint_button, crouch_button, jump_button, horn_button, indicator_left_button, indicator_right_button, hazard_button, nitro_button, pause_button, action_button, map_toggle_button, map_clear_button]:
		if control is Control and is_instance_valid(control):
			control.modulate.a = _touch_control_opacity
	for control in [_joystick_base, knob]:
		if control is Control and is_instance_valid(control):
			control.modulate.a = _touch_control_opacity

func _apply_joystick_scale() -> void:
	var configured_scale := 1.0
	if has_node("/root/GameSave"):
		configured_scale = float(GameSave.settings.get("joystick_scale", 1.0))
	_joystick_scale = clampf(configured_scale, 0.8, 1.3)
	if not is_instance_valid(joystick) or not is_instance_valid(_joystick_base) or not is_instance_valid(knob):
		return
	joystick.custom_minimum_size = Vector2.ONE * 150.0 * _joystick_scale
	joystick.size = joystick.custom_minimum_size
	_joystick_base.size = Vector2.ONE * 142.0 * _joystick_scale
	_joystick_base.position = Vector2.ONE * 4.0 * _joystick_scale
	knob.size = Vector2.ONE * 58.0 * _joystick_scale
	knob.position = (joystick.size - knob.size) * 0.5

func _get_layout_joystick_scale(viewport_width: float) -> float:
	# Keep the joystick and action button in separate touch zones on compact phones.
	var action_width := float(action_button.custom_minimum_size.x) if is_instance_valid(action_button) else 126.0
	var available_width := viewport_width - 28.0 - 32.0 - action_width - 24.0
	var fit_scale := clampf(available_width / 150.0, 0.55, 1.3)
	return minf(_joystick_scale, fit_scale)

func _apply_joystick_layout_scale() -> void:
	if not is_instance_valid(joystick) or not is_instance_valid(_joystick_base) or not is_instance_valid(knob):
		return
	joystick.custom_minimum_size = Vector2.ONE * 150.0 * _layout_joystick_scale
	joystick.size = joystick.custom_minimum_size
	_joystick_base.size = Vector2.ONE * 142.0 * _layout_joystick_scale
	_joystick_base.position = Vector2.ONE * 4.0 * _layout_joystick_scale
	knob.size = Vector2.ONE * 58.0 * _layout_joystick_scale
	knob.position = (joystick.size - knob.size) * 0.5

func _on_joystick_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		stick_active = event.pressed
		if not stick_active:
			stick_vector = Vector2.ZERO
			knob.position = (joystick.size - knob.size) * 0.5
			_update_player_input()
	elif event is InputEventScreenDrag and stick_active:
		var center := joystick.size * 0.5
		var offset: Vector2 = (event.position - joystick.global_position) - center
		stick_vector = offset.limit_length(54.0 * _joystick_scale) / (54.0 * _joystick_scale)
		knob.position = (joystick.size - knob.size) * 0.5 + stick_vector * 42.0 * _joystick_scale
		_update_player_input()

func _update_player_input() -> void:
	if target_player and target_player.has_method("set_mobile_direction"):
		target_player.set_mobile_direction(stick_vector)

func _on_camera_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and target_player and target_player.has_method("add_camera_drag"):
		target_player.add_camera_drag(event.relative)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		if target_player and target_player.has_method("add_camera_drag"):
			target_player.add_camera_drag(event.relative)

func open_shop(shop: Node) -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
	shop_panel = PanelContainer.new()
	shop_panel.name = "ShopPanel"
	shop_panel.custom_minimum_size = Vector2(300, 260)
	shop_panel.size = Vector2(300, 260)
	shop_panel.position = (get_viewport().get_visible_rect().size - shop_panel.size) * 0.5
	shop_panel.z_index = 20
	_ui_root.add_child(shop_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	shop_panel.add_child(layout)
	var heading := Label.new()
	heading.text = str(shop.get("shop_name")) + "  •  МАГАЗИН"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 17)
	layout.add_child(heading)
	var stock: Array = shop.get_items()
	for index in range(stock.size()):
		var item: Dictionary = stock[index]
		var item_button := Button.new()
		item_button.text = "%s   •   $%d" % [str(item.get("name", "Товар")), int(item.get("price", 0))]
		item_button.custom_minimum_size = Vector2(0, 42)
		item_button.pressed.connect(func(): _purchase_shop_item(shop, index))
		layout.add_child(item_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(0, 42)
	close_button.pressed.connect(_close_shop)
	layout.add_child(close_button)

func open_garage(garage: Node) -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
	shop_panel = PanelContainer.new()
	shop_panel.name = "GaragePanel"
	shop_panel.custom_minimum_size = Vector2(320, 410)
	shop_panel.size = Vector2(320, 410)
	shop_panel.position = (get_viewport().get_visible_rect().size - shop_panel.size) * 0.5
	shop_panel.z_index = 20
	_ui_root.add_child(shop_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	shop_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "VICE AUTO  •  ГАРАЖ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 17)
	layout.add_child(heading)
	var state: Dictionary = GameSave.load_game_state()
	var owned: Array = state.get("owned_vehicles", [])
	var owned_summaries: Dictionary = {}
	if garage.has_method("get_owned_vehicle_collection"):
		for summary in garage.call("get_owned_vehicle_collection"):
			if summary is Dictionary:
				owned_summaries[str(summary.get("id", ""))] = summary
	for index in range(garage.get_catalog().size()):
		var item: Dictionary = garage.get_catalog()[index]
		var id := str(item.get("id", ""))
		var already_owned := id in owned
		var car_button := Button.new()
		if already_owned:
			var summary: Dictionary = owned_summaries.get(id, {})
			var condition := clampf(float(summary.get("durability", 100.0)), 0.0, 100.0)
			var fuel := clampf(float(summary.get("fuel", 100.0)), 0.0, 100.0)
			var is_active_vehicle := false
			if target_player and is_instance_valid(target_player):
				var active_vehicle: Variant = target_player.current_vehicle
				is_active_vehicle = active_vehicle is Node3D and is_instance_valid(active_vehicle) and str(active_vehicle.get("owner_vehicle_id")) == id
			var active_marker := "  •  СЕЙЧАС" if is_active_vehicle else ""
			car_button.text = "%s  •  УЖЕ ТВОЯ  •  СОСТ. %d%%  •  ТОПЛ. %d%%%s" % [str(item.get("name", "Автомобиль")), roundi(condition), roundi(fuel), active_marker]
		else:
			car_button.text = "%s  •  $%d" % [str(item.get("name", "Автомобиль")), int(item.get("price", 0))]
		car_button.custom_minimum_size = Vector2(0, 43)
		car_button.disabled = already_owned
		car_button.pressed.connect(func(): _buy_garage_vehicle(garage, index))
		layout.add_child(car_button)
	var repair_button := Button.new()
	repair_button.text = "ОТРЕМОНТИРОВАТЬ СВОЮ МАШИНУ"
	repair_button.custom_minimum_size = Vector2(0, 46)
	repair_button.pressed.connect(func(): _repair_garage_vehicle(garage))
	layout.add_child(repair_button)
	var fuel_button := Button.new()
	fuel_button.text = "ЗАПРАВИТЬ ДО ПОЛНОГО"
	fuel_button.custom_minimum_size = Vector2(0, 46)
	fuel_button.pressed.connect(func(): _refuel_garage_vehicle(garage))
	layout.add_child(fuel_button)
	var tuning_button := Button.new()
	tuning_button.text = "ТЮНИНГ  •  УЛУЧШИТЬ МАШИНУ"
	tuning_button.custom_minimum_size = Vector2(0, 42)
	tuning_button.pressed.connect(func(): open_vehicle_tuning(garage))
	layout.add_child(tuning_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(0, 40)
	close_button.pressed.connect(_close_shop)
	layout.add_child(close_button)

func open_vehicle_tuning(garage: Node) -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
	var viewport_size := get_viewport().get_visible_rect().size
	shop_panel = PanelContainer.new()
	shop_panel.name = "VehicleTuningPanel"
	shop_panel.size = Vector2(minf(390.0, viewport_size.x - 24.0), minf(520.0, viewport_size.y - 24.0))
	shop_panel.custom_minimum_size = shop_panel.size
	shop_panel.position = (viewport_size - shop_panel.size) * 0.5
	shop_panel.z_index = 21
	_ui_root.add_child(shop_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	shop_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "VICE AUTO  •  ТЮНИНГ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 17)
	layout.add_child(heading)
	var levels: Dictionary = garage.get_upgrade_levels(target_player)
	if levels.is_empty():
		var missing := Label.new()
		missing.text = "Подгони личный автомобиль к сервисной зоне или сядь в него."
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		layout.add_child(missing)
	else:
		var upgrade_costs: Dictionary = {
			"engine": [750, 1300, 2100],
			"handling": [600, 1100, 1800],
			"brakes": [500, 950, 1600],
			"tires": [450, 850, 1450]
		}
		var upgrade_names := {
			"engine": "ДВИГАТЕЛЬ",
			"handling": "УПРАВЛЯЕМОСТЬ",
			"brakes": "ТОРМОЗА",
			"tires": "ШИНЫ / СЦЕПЛЕНИЕ"
		}
		for upgrade_type in ["engine", "handling", "brakes", "tires"]:
			var selected_type: String = upgrade_type
			var level := clampi(int(levels.get(selected_type, 0)), 0, 3)
			var button := Button.new()
			button.custom_minimum_size = Vector2(0, 46)
			if level >= 3:
				button.text = "%s  •  МАКСИМУМ 3/3" % str(upgrade_names[selected_type])
				button.disabled = true
			else:
				var price := int(upgrade_costs[selected_type][level])
				button.text = "%s  •  УРОВЕНЬ %d/3  •  $%d" % [str(upgrade_names[selected_type]), level, price]
				button.pressed.connect(func(): _upgrade_garage_vehicle(garage, selected_type))
			layout.add_child(button)
		var paint_heading := Label.new()
		paint_heading.text = "ЦВЕТ КУЗОВА"
		paint_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layout.add_child(paint_heading)
		var paints: Array = garage.get_paint_catalog()
		for paint_index in range(paints.size()):
			var paint_item: Dictionary = paints[paint_index]
			var paint_button := Button.new()
			paint_button.custom_minimum_size = Vector2(0, 38)
			paint_button.text = "%s  •  %s" % [str(paint_item.name), "БЕСПЛАТНО" if int(paint_item.price) == 0 else "$%d" % int(paint_item.price)]
			var selected_paint_index := paint_index
			paint_button.pressed.connect(func(): _paint_garage_vehicle(garage, selected_paint_index))
			layout.add_child(paint_button)
	var close_button := Button.new()
	close_button.text = "НАЗАД В ГАРАЖ"
	close_button.custom_minimum_size = Vector2(0, 40)
	close_button.pressed.connect(func(): open_garage(garage))
	layout.add_child(close_button)


func _paint_garage_vehicle(garage: Node, paint_index: int) -> void:
	var result := str(garage.paint_nearby(target_player, paint_index))
	_show_garage_result(result)
	open_vehicle_tuning(garage)


func _upgrade_garage_vehicle(garage: Node, upgrade_type: String) -> void:
	var result := str(garage.upgrade_nearby(target_player, upgrade_type))
	_show_garage_result(result)
	open_vehicle_tuning(garage)


func _buy_garage_vehicle(garage: Node, index: int) -> void:
	var result := str(garage.buy_vehicle(index))
	_show_garage_result(result)

func _repair_garage_vehicle(garage: Node) -> void:
	var result := str(garage.repair_nearby(target_player))
	_show_garage_result(result)

func _refuel_garage_vehicle(garage: Node) -> void:
	var result := str(garage.refuel_nearby(target_player))
	_show_garage_result(result)

func _show_garage_result(result: String) -> void:
	if target_player:
		target_player.status_message = result
		target_player.message_time = 5.0
	if info_label:
		info_label.text = result

func _purchase_shop_item(shop: Node, item_index: int) -> void:
	if not is_instance_valid(shop):
		return
	var result := str(shop.purchase(item_index))
	if target_player:
		target_player.status_message = result
		target_player.message_time = 4.0
	if info_label:
		info_label.text = result


func open_mission_journal() -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
	var viewport_size := get_viewport().get_visible_rect().size
	shop_panel = PanelContainer.new()
	shop_panel.name = "MissionJournalPanel"
	shop_panel.size = Vector2(minf(440.0, viewport_size.x - 24.0), minf(420.0, viewport_size.y - 24.0))
	shop_panel.custom_minimum_size = shop_panel.size
	shop_panel.position = (viewport_size - shop_panel.size) * 0.5
	shop_panel.z_index = 26
	_ui_root.add_child(shop_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	shop_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "VICE COAST  •  СЮЖЕТНЫЙ ЖУРНАЛ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 17)
	layout.add_child(heading)
	var state: Dictionary = GameSave.load_game_state() if has_node("/root/GameSave") else {}
	var mission_states: Dictionary = state.get("mission_states", {})
	var completed_count := 0
	for status in mission_states.values():
		if str(status) == "completed":
			completed_count += 1
	var progress := Label.new()
	progress.text = "СЮЖЕТ  •  ВЫПОЛНЕНО ЗАДАНИЙ: %d" % completed_count
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	layout.add_child(progress)
	var world_stats: Dictionary = state.get("world_stats", {})
	var play_seconds := int(world_stats.get("play_seconds", 0.0))
	var play_hours := int(play_seconds / 3600)
	var play_minutes := int((play_seconds % 3600) / 60)
	var stats_heading := Label.new()
	stats_heading.text = "СТАТИСТИКА ПРОХОЖДЕНИЯ"
	stats_heading.add_theme_font_size_override("font_size", 13)
	layout.add_child(stats_heading)
	var stats_label := Label.new()
	stats_label.text = "Время в игре: %d ч %d мин\nПешком: %.2f км  •  За рулём: %.2f км\nВсего пройдено: %.2f км\nЗаработано: $%d  •  Потрачено: $%d\nОпераций с деньгами: %d" % [
		play_hours,
		play_minutes,
		float(world_stats.get("walking_distance_m", 0.0)) / 1000.0,
		float(world_stats.get("driving_distance_m", 0.0)) / 1000.0,
		float(world_stats.get("total_distance_m", 0.0)) / 1000.0,
		int(world_stats.get("money_earned", 0)),
		int(world_stats.get("money_spent", 0)),
		int(world_stats.get("transactions_count", 0))
	]
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(stats_label)
	var active_id := str(state.get("active_mission", ""))
	var active_panel := PanelContainer.new()
	layout.add_child(active_panel)
	var active_box := VBoxContainer.new()
	active_panel.add_child(active_box)
	var active_title := Label.new()
	active_title.text = "ТЕКУЩАЯ ЦЕЛЬ"
	active_title.add_theme_font_size_override("font_size", 13)
	active_box.add_child(active_title)
	var active_description := Label.new()
	active_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	active_description.custom_minimum_size = Vector2(0, 46)
	if active_id.is_empty():
		active_description.text = "Первая глава завершена. Исследуй город, выполняй работы и ищи секреты."
	else:
		active_description.text = "Ищи активную цель на карте."
		for mission_point in get_tree().get_nodes_in_group("mission_points"):
			if is_instance_valid(mission_point) and str(mission_point.get("mission_id")) == active_id:
				active_description.text = "%s\n%s\nДействие: %s  •  Награда: $%d" % [
					str(mission_point.get("title")),
					str(mission_point.get("description")),
					str(mission_point.get("action_label")),
					int(mission_point.get("reward"))
				]
				break
	active_box.add_child(active_description)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var journal_content := VBoxContainer.new()
	journal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(journal_content)
	var history_heading := Label.new()
	history_heading.text = "ИСТОРИЯ ВЫПОЛНЕННЫХ ЗАДАНИЙ"
	history_heading.add_theme_font_size_override("font_size", 13)
	journal_content.add_child(history_heading)
	var history_list := VBoxContainer.new()
	history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_content.add_child(history_list)
	var history: Array = state.get("mission_history", [])
	if history.is_empty():
		var empty := Label.new()
		empty.text = "Пока нет завершённых сюжетных заданий."
		history_list.add_child(empty)
	else:
		for index in range(history.size() - 1, -1, -1):
			var entry: Dictionary = history[index]
			var row := Label.new()
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.text = "%02d. %s\n%s  •  +$%d" % [
				index + 1,
				str(entry.get("title", "Задание")),
				str(entry.get("action", "Выполнено")),
				int(entry.get("reward", 0))
			]
			history_list.add_child(row)
	var secret_heading := Label.new()
	secret_heading.text = "НАЙДЕННЫЕ СЕКРЕТЫ"
	secret_heading.add_theme_font_size_override("font_size", 13)
	journal_content.add_child(secret_heading)
	var discovery_history: Array = state.get("discovery_history", [])
	var discovery_list := VBoxContainer.new()
	discovery_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_content.add_child(discovery_list)
	if discovery_history.is_empty():
		var no_secrets := Label.new()
		no_secrets.text = "Секреты ещё не найдены."
		discovery_list.add_child(no_secrets)
	else:
		for index in range(discovery_history.size() - 1, -1, -1):
			var secret: Dictionary = discovery_history[index]
			var secret_label := Label.new()
			secret_label.text = "%s  •  +$%d" % [str(secret.get("title", "Секрет")), int(secret.get("reward", 0))]
			secret_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			discovery_list.add_child(secret_label)
	var achievement_heading := Label.new()
	achievement_heading.text = "ДОСТИЖЕНИЯ"
	achievement_heading.add_theme_font_size_override("font_size", 13)
	journal_content.add_child(achievement_heading)
	var achievement_history: Array = state.get("achievement_history", [])
	var achievement_list := VBoxContainer.new()
	achievement_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_content.add_child(achievement_list)
	var unlocked_achievements: Dictionary = state.get("achievements", {})
	var achievement_definitions: Array = AchievementManager.get_definitions()
	var achievement_count := achievement_history.size()
	var achievement_total := achievement_definitions.size()
	var achievement_progress := Label.new()
	achievement_progress.text = "ОТКРЫТО: %d / %d" % [achievement_count, achievement_total]
	achievement_progress.add_theme_color_override("font_color", Color(0.72, 0.91, 0.78))
	achievement_list.add_child(achievement_progress)
	var progress_values: Dictionary = AchievementManager.get_progress_summary(state)
	for definition in achievement_definitions:
		var achievement_id := str(definition.get("id", ""))
		var is_unlocked := bool(unlocked_achievements.get(achievement_id, false))
		var current_progress := int(progress_values.get(str(definition.get("kind", "")), 0))
		var target_progress := int(definition.get("target", 1))
		var achievement_label := Label.new()
		achievement_label.text = "%s %s  •  %d/%d%s\n%s" % [
			"★" if is_unlocked else "◇",
			str(definition.get("title", "Достижение")),
			min(current_progress, target_progress),
			target_progress,
			"  •  ОТКРЫТО" if is_unlocked else "  •  $" + str(definition.get("reward", 0)),
			str(definition.get("description", ""))
		]
		achievement_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		achievement_list.add_child(achievement_label)
	var contacts_heading := Label.new()
	contacts_heading.text = "ЗНАКОМЫЕ ЖИТЕЛИ"
	contacts_heading.add_theme_font_size_override("font_size", 13)
	journal_content.add_child(contacts_heading)
	var contacts: Array = state.get("resident_contacts", [])
	var contact_summary := Label.new()
	contact_summary.text = "ЗНАКОМСТВА: %d  •  РЕПУТАЦИЯ: %d/100" % [contacts.size(), clampi(int(state.get("reputation", 0)), 0, 100)]
	contact_summary.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
	journal_content.add_child(contact_summary)
	var contacts_list := VBoxContainer.new()
	contacts_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_content.add_child(contacts_list)
	if contacts.is_empty():
		var no_contacts := Label.new()
		no_contacts.text = "Пока ты ни с кем не познакомился."
		contacts_list.add_child(no_contacts)
	else:
		for index in range(contacts.size() - 1, -1, -1):
			var contact: Dictionary = contacts[index]
			var contact_label := Label.new()
			var rapport := clampi(int(contact.get("rapport", 1)), 1, 5)
			var rapport_titles := ["ЗНАКОМЫЙ", "СОСЕД", "ПРИЯТЕЛЬ", "ДРУГ", "ДОВЕРЕННЫЙ"]
			var rapport_title: String = rapport_titles[rapport - 1]
			contact_label.text = "%s  •  %s, %s\nДОВЕРИЕ: %s  %d/5  •  РАЗГОВОРОВ: %d" % [
				str(contact.get("name", "Житель")),
				str(contact.get("occupation", "горожанин")),
				str(contact.get("district", "Вайс-Коста")),
				rapport_title,
				rapport,
				maxi(1, int(contact.get("conversations", 1)))
			]
			contact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			contacts_list.add_child(contact_label)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(0, 38)
	close_button.pressed.connect(_close_shop)
	layout.add_child(close_button)


func open_inventory() -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
	shop_panel = PanelContainer.new()
	shop_panel.name = "InventoryPanel"
	shop_panel.custom_minimum_size = Vector2(320, 340)
	shop_panel.size = Vector2(320, 340)
	shop_panel.position = (get_viewport().get_visible_rect().size - shop_panel.size) * 0.5
	shop_panel.z_index = 24
	_ui_root.add_child(shop_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	shop_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "ИНВЕНТАРЬ • СУМКА"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 17)
	layout.add_child(heading)
	var state: Dictionary = GameSave.load_game_state() if has_node("/root/GameSave") else {}
	var inventory: Array = state.get("inventory", [])
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var item_list := VBoxContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(item_list)
	if inventory.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Сумка пуста. Предметы можно купить в магазинах."
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_list.add_child(empty_label)
	else:
		for index in range(inventory.size()):
			var item: Dictionary = inventory[index]
			var item_button := Button.new()
			item_button.text = "%s  •  ИСПОЛЬЗОВАТЬ" % str(item.get("name", "Предмет"))
			item_button.custom_minimum_size = Vector2(0, 42)
			item_button.pressed.connect(func(): _use_inventory_item(index))
			item_list.add_child(item_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(0, 40)
	close_button.pressed.connect(_close_shop)
	layout.add_child(close_button)

func _use_inventory_item(index: int) -> void:
	if target_player and target_player.has_method("use_inventory_item"):
		var result := str(target_player.call("use_inventory_item", index))
		if not result.is_empty():
			target_player.status_message = result
			target_player.message_time = 3.5
	_close_shop()
	open_inventory()

func _on_sprint_toggled(enabled: bool) -> void:
	if target_player and target_player.has_method("set_mobile_sprint"):
		target_player.set_mobile_sprint(enabled)

func _on_crouch_toggled(enabled: bool) -> void:
	if target_player and target_player.has_method("set_mobile_crouch"):
		target_player.set_mobile_crouch(enabled)

func _on_jump_pressed() -> void:
	if target_player and target_player.has_method("request_jump"):
		target_player.request_jump()

func _close_shop() -> void:
	if shop_panel and is_instance_valid(shop_panel):
		shop_panel.queue_free()
	shop_panel = null

func _build_pause_overlay(root: Control) -> void:
	pause_overlay = Control.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	pause_overlay.z_index = 100
	root.add_child(pause_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.045, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(290, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "ПАУЗА"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	column.add_child(heading)
	pause_status_label = Label.new()
	pause_status_label.text = "Игра приостановлена"
	pause_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(pause_status_label)
	var resume := Button.new()
	resume.text = "ПРОДОЛЖИТЬ"
	resume.custom_minimum_size = Vector2(0, 48)
	resume.pressed.connect(_close_pause_menu)
	column.add_child(resume)
	var save_button := Button.new()
	save_button.text = "СОХРАНИТЬ"
	save_button.custom_minimum_size = Vector2(0, 48)
	save_button.pressed.connect(_save_from_pause_menu)
	column.add_child(save_button)
	var menu_button := Button.new()
	menu_button.text = "СОХРАНИТЬ И В МЕНЮ"
	menu_button.custom_minimum_size = Vector2(0, 48)
	menu_button.pressed.connect(_return_to_main_menu)
	column.add_child(menu_button)


func _toggle_pause_menu() -> void:
	if pause_overlay == null:
		return
	if pause_overlay.visible:
		_close_pause_menu()
	else:
		pause_overlay.visible = true
		get_tree().paused = true


func _close_pause_menu() -> void:
	if pause_overlay:
		pause_overlay.visible = false
	get_tree().paused = false


func _save_world_state() -> bool:
	var world := get_parent()
	if world and world.has_method("_save_current_state"):
		world.call("_save_current_state")
		return true
	if has_node("/root/GameSave") and not GameSave.get_last_slot().is_empty():
		return GameSave.save_game_state(GameSave.active_state)
	return false


func _save_from_pause_menu() -> void:
	var saved := _save_world_state()
	if pause_status_label:
		pause_status_label.text = "СОХРАНЕНО" if saved else "НЕ УДАЛОСЬ СОХРАНИТЬ"


func _return_to_main_menu() -> void:
	_save_world_state()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _on_nitro_toggled(enabled: bool) -> void:
	if target_player == null:
		return
	var active_vehicle: Variant = target_player.current_vehicle
	if active_vehicle is Node3D and is_instance_valid(active_vehicle) and active_vehicle.has_method("set_nitro_enabled"):
		active_vehicle.call("set_nitro_enabled", enabled)
		if enabled and float(active_vehicle.call("get_nitro_charge")) <= 0.5:
			nitro_button.button_pressed = false
			target_player.status_message = "ЗАРЯД НИТРО ИСЧЕРПАН"
			target_player.message_time = 2.5


func _on_hazard_toggled(enabled: bool) -> void:
	if not target_player or not is_instance_valid(target_player.current_vehicle):
		if hazard_button:
			hazard_button.set_pressed_no_signal(false)
		return
	var vehicle: Node3D = target_player.current_vehicle
	if not vehicle.has_method("set_hazard_lights"):
		if hazard_button:
			hazard_button.set_pressed_no_signal(false)
		return
	vehicle.call("set_hazard_lights", enabled)
	if enabled:
		if indicator_left_button:
			indicator_left_button.set_pressed_no_signal(false)
		if indicator_right_button:
			indicator_right_button.set_pressed_no_signal(false)


func _on_indicator_pressed(mode: int) -> void:
	if not target_player or not is_instance_valid(target_player.current_vehicle):
		return
	var vehicle: Node3D = target_player.current_vehicle
	if not vehicle.has_method("set_turn_indicator"):
		return
	vehicle.call("set_turn_indicator", mode)
	var active_mode := int(vehicle.call("get_turn_indicator_mode"))
	if indicator_left_button:
		indicator_left_button.set_pressed_no_signal(active_mode == -1)
	if indicator_right_button:
		indicator_right_button.set_pressed_no_signal(active_mode == 1)


func _on_horn_pressed() -> void:
	if not target_player or not is_instance_valid(target_player.current_vehicle):
		return
	var vehicle: Node3D = target_player.current_vehicle
	if vehicle.has_method("honk"):
		vehicle.call("honk")


func _on_action_pressed() -> void:
	if target_player and target_player.has_method("interact_nearby"):
		target_player.interact_nearby()
