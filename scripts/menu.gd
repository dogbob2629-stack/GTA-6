extends Control

const WORLD_SCENE := "res://scenes/main.tscn"
var root_box: VBoxContainer

func _ready() -> void:
	_build_menu()

func _build_menu() -> void:
	var background := ColorRect.new()
	background.color = Color(0.025, 0.045, 0.075, 1.0)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	root_box = VBoxContainer.new()
	root_box.custom_minimum_size = Vector2(560, 0)
	root_box.add_theme_constant_override("separation", 14)
	center.add_child(root_box)

	var title := Label.new()
	title.text = "VICE COAST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.48))
	root_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ОТКРЫТЫЙ МИР • ТВОЯ ИСТОРИЯ"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color(0.72, 0.81, 0.88))
	root_box.add_child(subtitle)

	if GameSave.is_first_launch() or not GameSave.is_onboarding_completed():
		_show_first_launch()
	else:
		_show_main_actions()

func _show_first_launch() -> void:
	var intro := Label.new()
	intro.text = "Добро пожаловать в Vice Coast!\n\nИсследуй город, выполняй задания, находи секреты и сохраняй свой прогресс.\n\nНа телефоне используй левый джойстик для движения и кнопку действия для взаимодействия. Камеру можно будет настроить в параметрах."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro.add_theme_font_size_override("font_size", 18)
	intro.add_theme_color_override("font_color", Color(0.9, 0.93, 0.96))
	root_box.add_child(intro)

	var start_button := _make_button("ПОНЯТНО — НАЧАТЬ")
	start_button.pressed.connect(_on_first_launch_continue)
	root_box.add_child(start_button)

func _on_first_launch_continue() -> void:
	if not GameSave.complete_onboarding():
		_show_message("Не удалось сохранить профиль. Проверь свободное место на устройстве.")
		return
	_clear_menu()
	_show_main_actions()

func _show_main_actions() -> void:
	if GameSave.has_continue_game():
		var continue_button := _make_button("ПРОДОЛЖИТЬ")
		continue_button.pressed.connect(_continue_game)
		root_box.add_child(continue_button)

	var new_button := _make_button("НОВАЯ ИГРА")
	new_button.pressed.connect(_new_game)
	root_box.add_child(new_button)

	var settings_button := _make_button("НАСТРОЙКИ")
	settings_button.pressed.connect(_show_settings)
	root_box.add_child(settings_button)

	var footer := Label.new()
	footer.text = "Локальный профиль • Прогресс хранится на устройстве"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.55, 0.65, 0.72))
	root_box.add_child(footer)

func _show_settings() -> void:
	_clear_menu()
	var heading := Label.new()
	heading.text = "НАСТРОЙКИ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 28)
	root_box.add_child(heading)

	var graphics := OptionButton.new()
	graphics.add_item("Обычная графика", 0)
	graphics.add_item("Реалистичная графика", 1)
	graphics.select(1 if str(GameSave.settings.get("graphics_mode", "standard")) == "realistic" else 0)
	graphics.item_selected.connect(func(index: int):
		GameSave.settings["graphics_mode"] = "realistic" if index == 1 else "standard"
		GameSave.save_settings()
	)
	root_box.add_child(graphics)

	var back := _make_button("НАЗАД")
	back.pressed.connect(func():
		_clear_menu()
		_show_main_actions()
	)
	root_box.add_child(back)

func _new_game() -> void:
	if not GameSave.create_new_game("slot_1"):
		_show_message("Не удалось создать сохранение. Проверь свободное место.")
		return
	get_tree().change_scene_to_file(WORLD_SCENE)

func _continue_game() -> void:
	if GameSave.load_game_state().is_empty():
		_show_message("Сохранение не удалось прочитать. Начни новую игру или проверь файл сохранения.")
		return
	get_tree().change_scene_to_file(WORLD_SCENE)

func _show_message(message: String) -> void:
	var label := Label.new()
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.55))
	root_box.add_child(label)

func _clear_menu() -> void:
	for child in root_box.get_children():
		child.queue_free()

func _make_button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 54)
	button.add_theme_font_size_override("font_size", 18)
	return button
