extends Node
## Lightweight wanted level manager. Handles heat, decay and police alert state.

signal wanted_level_changed(level: int)
signal wanted_message_changed(message: String)

var wanted_level := 0
var heat := 0.0
var cooldown_time := 0.0
var last_reason := ""

func _process(delta: float) -> void:
	if wanted_level <= 0:
		return
	cooldown_time = maxf(0.0, cooldown_time - delta)
	if cooldown_time <= 0.0:
		heat = maxf(0.0, heat - delta * 1.8)
		var next_level := clampi(int(ceil(heat / 20.0)), 0, 5)
		if next_level != wanted_level:
			wanted_level = next_level
			wanted_level_changed.emit(wanted_level)
			if wanted_level == 0:
				wanted_message_changed.emit("Розыск прекращён")

func report_incident(severity: float, reason: String) -> void:
	if severity <= 0.0:
		return
	heat = clampf(heat + severity, 0.0, 100.0)
	cooldown_time = 18.0
	last_reason = reason
	var next_level := clampi(int(ceil(heat / 20.0)), 1, 5)
	if next_level != wanted_level:
		wanted_level = next_level
		wanted_level_changed.emit(wanted_level)
	wanted_message_changed.emit("Внимание полиции: " + reason)

func clear_wanted() -> void:
	heat = 0.0
	cooldown_time = 0.0
	if wanted_level != 0:
		wanted_level = 0
		wanted_level_changed.emit(0)
	wanted_message_changed.emit("Розыск прекращён")

func get_save_data() -> Dictionary:
	return {
		"wanted_level": wanted_level,
		"heat": heat,
		"cooldown_time": cooldown_time,
		"last_reason": last_reason
	}

func load_save_data(data: Dictionary) -> void:
	heat = clampf(float(data.get("heat", 0.0)), 0.0, 100.0)
	cooldown_time = maxf(0.0, float(data.get("cooldown_time", 0.0)))
	last_reason = str(data.get("last_reason", ""))
	wanted_level = clampi(int(data.get("wanted_level", ceil(heat / 20.0))), 0, 5)
	wanted_level_changed.emit(wanted_level)

func get_display_text() -> String:
	var heat_percent := int(round(heat))
	var response_name := "СПОКОЙНО" if wanted_level == 0 else ("НАБЛЮДЕНИЕ" if wanted_level <= 2 else ("ПОИСК" if wanted_level <= 4 else "УСИЛЕННЫЙ ПОИСК"))
	return "РОЗЫСК  " + "★".repeat(wanted_level) + "☆".repeat(5 - wanted_level) + "  •  " + response_name + "  •  " + str(heat_percent) + "%"
