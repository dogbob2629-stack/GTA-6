extends Control

const WORLD_SCENE := "res://scenes/main.tscn"
var root_box: VBoxContainer
var scroll: ScrollContainer
var message_label: Label
var onboarding_step := 0
var onboarding_title: Label
var onboarding_body: Label
var onboarding_next_button: Button
const ONBOARDING_LESSONS := [
	{"title": "ДВИЖЕНИЕ И КАМЕРА", "body": "На телефоне веди персонажа виртуальным джойстиком слева. Проводи пальцем по правой части экрана, чтобы осмотреться. На компьютере используй WASD и мышь."},
	{"title": "ДЕЙСТВИЯ И ПРЫЖОК", "body": "Подходи к отмеченным объектам и нажимай ДЕЙСТВИЕ. Кнопки БЕГ, ПРИСЕСТЬ и ПРЫЖОК помогают перемещаться по городу. На компьютере нажми C, чтобы присесть; на телефоне используй экранную кнопку. Следи за запасом выносливости."},
	{"title": "ТРАНСПОРТ", "body": "Подойди к доступной машине или катеру и нажми ДЕЙСТВИЕ. В транспорте появятся отдельные кнопки управления, поворотников, аварийки и сигнала."},
	{"title": "КАРТА И СОХРАНЕНИЕ", "body": "Открой КАРТУ, чтобы поставить маршрутную метку, а ЖУРНАЛ — чтобы посмотреть задания и открытия. Игра периодически сохраняется автоматически; через ПАУЗА можно сохранить её вручную."}
]

func _ready() -> void:
	_build_shell()
	if GameSave.is_first_launch() or not GameSave.is_onboarding_completed():
		_show_first_launch()
	else:
		_show_main_actions()

func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = Color(0.018, 0.035, 0.065, 1.0)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var glow := ColorRect.new()
	glow.color = Color(0.10, 0.20, 0.25, 0.22)
	glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 190
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 22
	scroll.offset_top = 18
	scroll.offset_right = -22
	scroll.offset_bottom = -18
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.custom_minimum_size = Vector2(0, 0)
	root_box.add_theme_constant_override("separation", 12)
	center.add_child(root_box)
	var title := Label.new()
	title.name = "BrandTitle"
	title.text = "VICE COAST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.96, 0.76, 0.43))
	root_box.add_child(title)
	var subtitle := Label.new()
	subtitle.name = "BrandSubtitle"
	subtitle.text = "ТВОЙ ГОРОД • ТВОЯ ИСТОРИЯ"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.67, 0.80, 0.87))
	root_box.add_child(subtitle)
	message_label = Label.new()
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.52))
	root_box.add_child(message_label)

func _show_first_launch() -> void:
	_clear_menu()
	_add_section_label("ЗНАКОМСТВО С VICE COAST")
	onboarding_title = Label.new()
	onboarding_title.name = "OnboardingLessonTitle"
	onboarding_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	onboarding_title.add_theme_font_size_override("font_size", 20)
	onboarding_title.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	root_box.add_child(onboarding_title)
	onboarding_body = Label.new()
	onboarding_body.name = "OnboardingLessonBody"
	onboarding_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	onboarding_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	onboarding_body.add_theme_font_size_override("font_size", 17)
	root_box.add_child(onboarding_body)
	onboarding_next_button = _add_button("ДАЛЕЕ  •  1/4", _advance_onboarding)
	_add_button("ПРОПУСТИТЬ ЗНАКОМСТВО", _skip_onboarding)
	_refresh_onboarding_lesson()

func _refresh_onboarding_lesson() -> void:
	var lesson: Dictionary = ONBOARDING_LESSONS[clampi(onboarding_step, 0, ONBOARDING_LESSONS.size() - 1)]
	onboarding_title.text = str(lesson["title"])
	onboarding_body.text = str(lesson["body"])
	onboarding_next_button.text = "ДАЛЕЕ  •  %d/4" % (onboarding_step + 1)

func _advance_onboarding() -> void:
	onboarding_step += 1
	if onboarding_step >= ONBOARDING_LESSONS.size():
		_finish_onboarding()
		return
	_refresh_onboarding_lesson()

func _skip_onboarding() -> void:
	_finish_onboarding()

func _finish_onboarding() -> void:
	if not GameSave.complete_onboarding():
		_show_message("Не удалось сохранить профиль. Проверь свободное место.")
		return
	onboarding_step = 0
	_show_main_actions()

func _show_main_actions() -> void:
	_clear_menu()
	_add_section_label("ГЛАВНОЕ МЕНЮ")
	if GameSave.has_continue_game():
		_add_button("ПРОДОЛЖИТЬ", _continue_game)
	_add_button("ВЫБРАТЬ СОХРАНЕНИЕ", _show_slots)
	_add_button("НОВАЯ ИГРА", _show_new_game_slots)
	_add_button("СТАТИСТИКА", _show_statistics)
	_add_button("НАСТРОЙКИ", _show_settings)
	var footer := Label.new()
	footer.text = "Одиночная игра • Локальные сохранения"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.52, 0.64, 0.72))
	root_box.add_child(footer)

func _show_slots() -> void:
	_clear_menu()
	_add_section_label("ЗАГРУЗКА ИГРЫ")
	for slot in GameSave.list_slots():
		var slot_id: String = slot["id"]
		if bool(slot["exists"]) and bool(slot.get("valid", true)):
			var caption := "СЛОТ %s  •  $%s  •  %s заданий" % [slot_id.right(1), str(slot["money"]), str(slot["mission_count"])]
			_add_button(caption, func(): _load_slot(slot_id))
		elif bool(slot["exists"]):
			_add_button("СЛОТ %s  •  ОШИБКА СОХРАНЕНИЯ" % slot_id.right(1), func(): _show_message("Сохранение не читается. Слот защищён от перезаписи."))
		else:
			_add_button("СЛОТ %s  •  ПУСТО" % slot_id.right(1), func(): _show_message("Этот слот пока пуст. Создай новую игру."))
	_add_button("НАЗАД", _show_main_actions)

func _show_new_game_slots() -> void:
	_clear_menu()
	_add_section_label("НОВОЕ ПРОХОЖДЕНИЕ")
	var note := Label.new()
	note.text = "Новое прохождение займёт отдельный пустой слот. Существующие сохранения не будут перезаписаны."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(note)
	for slot in GameSave.list_slots():
		var slot_id: String = slot["id"]
		if not bool(slot["exists"]):
			_add_button("СОЗДАТЬ В СЛОТЕ %s" % slot_id.right(1), func(): _create_game(slot_id))
		else:
			_add_button("СЛОТ %s — ЗАНЯТ" % slot_id.right(1), func(): _show_message("Слот занят. Он защищён от перезаписи."))
	_add_button("НАЗАД", _show_main_actions)

func _create_game(slot_id: String) -> void:
	if not GameSave.create_new_game(slot_id):
		_show_message("Не удалось создать сохранение.")
		return
	get_tree().change_scene_to_file(WORLD_SCENE)

func _load_slot(slot_id: String) -> void:
	if not GameSave.select_slot(slot_id):
		_show_message("Сохранение повреждено или не читается. Исходный файл не удалён.")
		return
	get_tree().change_scene_to_file(WORLD_SCENE)

func _continue_game() -> void:
	var slot_id := GameSave.get_last_slot()
	_load_slot(slot_id)

func _show_statistics() -> void:
	_clear_menu()
	_add_section_label("СТАТИСТИКА ПРОХОЖДЕНИЯ")
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		state = GameSave.active_state.duplicate(true)
	var stats_value: Variant = state.get("world_stats", {})
	var stats: Dictionary = stats_value if stats_value is Dictionary else {}
	var play_seconds := maxi(0, int(float(stats.get("play_seconds", 0.0))))
	var hours := int(play_seconds / 3600)
	var minutes := int((play_seconds % 3600) / 60)
	_add_stat_line("ВРЕМЯ В ИГРЕ", "%d ч %02d мин" % [hours, minutes])
	_add_stat_line("ПЕШКОМ", "%.1f м" % maxf(0.0, float(stats.get("walking_distance_m", 0.0))))
	_add_stat_line("ЗА РУЛЁМ", "%.1f м" % maxf(0.0, float(stats.get("driving_distance_m", 0.0))))
	_add_stat_line("ВСЕГО ПРОЙДЕНО", "%.1f м" % maxf(0.0, float(stats.get("total_distance_m", 0.0))))
	_add_stat_line("ЗАРАБОТАНО", "$%d" % maxi(0, int(stats.get("money_earned", 0))))
	_add_stat_line("ПОТРАЧЕНО", "$%d" % maxi(0, int(stats.get("money_spent", 0))))
	_add_stat_line("ТРАНЗАКЦИЙ", "%d" % maxi(0, int(stats.get("transactions_count", 0))))
	_add_stat_line("ЗАДАНИЙ ВЫПОЛНЕНО", "%d" % _saved_entry_count(state.get("mission_history", [])))
	_add_stat_line("ОТКРЫТИЙ", "%d" % _saved_entry_count(state.get("discovery_history", [])))
	_add_stat_line("ДОСТИЖЕНИЙ", "%d" % _saved_entry_count(state.get("achievement_history", [])))
	_add_stat_line("ПОБОЧНЫХ ДЕЛ", "%d" % _saved_entry_count(state.get("completed_activities", [])))
	_add_button("НАЗАД", _show_main_actions)

func _saved_entry_count(value: Variant) -> int:
	if value is Array:
		return value.size()
	if value is Dictionary:
		var count := 0
		for entry in value.values():
			if (typeof(entry) == TYPE_BOOL and entry) or str(entry) == "completed":
				count += 1
		return count
	return 0

func _add_stat_line(caption: String, value: String) -> void:
	var line := HBoxContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = caption
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color", Color(0.67, 0.80, 0.87))
	line.add_child(name_label)
	var value_label := Label.new()
	value_label.name = "Stat_" + caption.replace(" ", "_")
	value_label.text = value
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", Color(0.96, 0.76, 0.43))
	line.add_child(value_label)
	root_box.add_child(line)

func _show_settings() -> void:
	_clear_menu()
	_add_section_label("НАСТРОЙКИ")
	var graphics := OptionButton.new()
	graphics.name = "GraphicsProfileSelector"
	graphics.add_item("Обычная графика", 0)
	graphics.add_item("Реалистичная графика", 1)
	graphics.select(1 if str(GameSave.settings.get("graphics_mode", "standard")) == "realistic" else 0)
	graphics.item_selected.connect(func(index: int):
		GameSave.settings["graphics_mode"] = "realistic" if index == 1 else "standard"
		if not GameSave.save_settings():
			_show_message("Не удалось сохранить настройки.")
	)
	root_box.add_child(graphics)
	var graphics_warning := Label.new()
	graphics_warning.name = "RealisticGraphicsWarning"
	graphics_warning.text = "РЕАЛИСТИЧНЫЙ РЕЖИМ: максимальное доступное качество может снизить FPS, увеличить нагрев и расход батареи. Выбирай его осознанно."
	graphics_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	graphics_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	graphics_warning.add_theme_font_size_override("font_size", 12)
	graphics_warning.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42))
	root_box.add_child(graphics_warning)
	_add_toggle("Субтитры", "subtitles")
	_add_toggle("Подсказки обучения", "tutorial_hints")
	_add_slider("Общая громкость", "master_volume")
	_add_slider("Громкость окружения", "ambience_volume")
	_add_slider("Громкость музыки", "music_volume")
	_add_slider("Громкость эффектов", "effects_volume")
	_add_slider("Громкость интерфейса", "ui_volume")
	_add_slider("Чувствительность камеры", "camera_sensitivity", 0.3, 2.0)
	_add_slider("Размер джойстика", "joystick_scale", 0.8, 1.3)
	_add_slider("Прозрачность сенсорных кнопок", "touch_control_opacity", 0.35, 1.0)
	_add_touch_layout_selector()
	_add_button("НАЗАД", _show_main_actions)

func _add_touch_layout_selector() -> void:
	var label := Label.new()
	label.text = "Раскладка сенсорного управления"
	root_box.add_child(label)
	var selector := OptionButton.new()
	selector.name = "TouchControlLayoutSelector"
	selector.add_item("Справа — правосторонняя", 0)
	selector.add_item("Слева — левосторонняя", 1)
	selector.select(1 if str(GameSave.settings.get("touch_layout", "right")) == "left" else 0)
	selector.item_selected.connect(func(index: int):
		GameSave.settings["touch_layout"] = "left" if index == 1 else "right"
		if not GameSave.save_settings():
			_show_message("Не удалось сохранить раскладку управления.")
		for hud in get_tree().get_nodes_in_group("mobile_hud"):
			if is_instance_valid(hud) and hud.has_method("apply_control_layout"):
				hud.call("apply_control_layout")
	)
	root_box.add_child(selector)

func _add_toggle(caption: String, key: String) -> void:
	var toggle := CheckBox.new()
	toggle.text = caption
	toggle.button_pressed = bool(GameSave.settings.get(key, true))
	toggle.toggled.connect(func(value: bool):
		GameSave.settings[key] = value
		GameSave.save_settings()
		if has_node("/root/AudioSystem"):
			AudioSystem.apply_settings()
	)
	root_box.add_child(toggle)

func _add_slider(caption: String, key: String, minimum: float = 0.0, maximum: float = 1.0) -> void:
	var label := Label.new()
	label.text = caption
	root_box.add_child(label)
	var slider := HSlider.new()
	slider.name = "Setting_%s" % key
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.05
	slider.value = float(GameSave.settings.get(key, 1.0))
	slider.value_changed.connect(func(value: float):
		GameSave.settings[key] = value
		GameSave.save_settings()
		if key == "camera_sensitivity":
			for player in get_tree().get_nodes_in_group("player"):
				if is_instance_valid(player) and player.has_method("set_camera_sensitivity"):
					player.call("set_camera_sensitivity", value)
		elif key == "joystick_scale":
			for hud in get_tree().get_nodes_in_group("mobile_hud"):
				if is_instance_valid(hud):
					if hud.has_method("_apply_joystick_scale"):
						hud.call("_apply_joystick_scale")
					if hud.has_method("apply_control_layout"):
						hud.call("apply_control_layout")
		elif key == "touch_control_opacity":
			for hud in get_tree().get_nodes_in_group("mobile_hud"):
				if is_instance_valid(hud) and hud.has_method("_apply_touch_control_opacity"):
					hud.call("_apply_touch_control_opacity")
		if has_node("/root/AudioSystem"):
			AudioSystem.apply_settings()
	)
	root_box.add_child(slider)

func _add_section_label(caption: String) -> void:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.91, 0.86, 0.72))
	root_box.add_child(label)

func _add_button(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(callback)
	root_box.add_child(button)
	return button

func _show_message(message: String) -> void:
	message_label.text = message

func _clear_menu() -> void:
	message_label.text = ""
	for child in root_box.get_children():
		if child == message_label or child.name == "BrandTitle" or child.name == "BrandSubtitle":
			continue
		child.queue_free()
