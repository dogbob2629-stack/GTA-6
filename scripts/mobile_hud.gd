extends CanvasLayer

var target_player: CharacterBody3D
var stick_origin := Vector2.ZERO
var stick_active := false
var stick_vector := Vector2.ZERO
var joystick: Control
var knob: ColorRect
var action_button: Button
var info_label: Label

func _ready() -> void:
	_build_ui()
	get_viewport().size_changed.connect(_layout_ui)
	_layout_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	info_label = Label.new()
	info_label.text = "VICE COAST  •  ALPHA"
	info_label.add_theme_font_size_override("font_size", 18)
	info_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	info_label.position = Vector2(24, 18)
	root.add_child(info_label)

	joystick = Control.new()
	joystick.custom_minimum_size = Vector2(150, 150)
	joystick.gui_input.connect(_on_joystick_input)
	root.add_child(joystick)
	var base := ColorRect.new()
	base.color = Color(0.05, 0.08, 0.12, 0.42)
	base.size = Vector2(142, 142)
	base.position = Vector2(4, 4)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick.add_child(base)
	knob = ColorRect.new()
	knob.color = Color(0.88, 0.94, 1.0, 0.72)
	knob.size = Vector2(58, 58)
	knob.position = Vector2(46, 46)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick.add_child(knob)

	action_button = Button.new()
	action_button.text = "ДЕЙСТВИЕ"
	action_button.custom_minimum_size = Vector2(112, 64)
	action_button.add_theme_font_size_override("font_size", 15)
	action_button.modulate = Color(1, 1, 1, 0.85)
	root.add_child(action_button)
	action_button.pressed.connect(_on_action_pressed)

func _layout_ui() -> void:
	if not is_node_ready():
		return
	var size := get_viewport().get_visible_rect().size
	joystick.position = Vector2(28, size.y - 178)
	action_button.position = Vector2(size.x - 148, size.y - 112)

func _on_joystick_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		stick_active = event.pressed
		if not stick_active:
			stick_vector = Vector2.ZERO
			_update_player_input()
	elif event is InputEventScreenDrag and stick_active:
		var center := joystick.size * 0.5
		var offset: Vector2 = (event.position - joystick.global_position) - center
		stick_vector = offset.limit_length(54.0) / 54.0
		knob.position = Vector2(71, 71) + stick_vector * 42.0
		_update_player_input()

func _update_player_input() -> void:
	if target_player and target_player.has_method("set_mobile_direction"):
		target_player.set_mobile_direction(stick_vector)

func _on_action_pressed() -> void:
	info_label.text = "VICE COAST  •  ИССЛЕДУЙ ГОРОД"

