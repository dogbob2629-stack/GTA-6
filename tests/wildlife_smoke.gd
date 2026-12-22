extends Node

const WILDLIFE_SCRIPT = preload("res://scripts/ambient_wildlife.gd")


func _ready() -> void:
	var probe := Node3D.new()
	probe.set_script(WILDLIFE_SCRIPT)
	add_child(probe)

	if not is_equal_approx(float(probe.call("_get_activity_factor", 0.5, "clear")), 1.0):
		_fail("Coastal birds should be fully active around midday in clear weather.")
		return
	if float(probe.call("_get_activity_factor", 0.1, "clear")) > 0.001:
		_fail("Coastal birds should settle out of sight during the night.")
		return
	if float(probe.call("_get_activity_factor", 0.5, "cloudy")) >= 1.0:
		_fail("Cloud cover should reduce coastal bird activity.")
		return
	if float(probe.call("_get_activity_factor", 0.5, "rain")) >= float(probe.call("_get_activity_factor", 0.5, "cloudy")):
		_fail("Rain should reduce coastal bird activity more than cloud cover.")
		return
	if float(probe.call("_get_activity_factor", 0.5, "storm")) >= float(probe.call("_get_activity_factor", 0.5, "rain")):
		_fail("Storms should suppress coastal bird activity more than rain.")
		return
	var dawn_activity := float(probe.call("_get_activity_factor", 0.25, "clear"))
	if dawn_activity <= 0.0 or dawn_activity >= 1.0:
		_fail("Bird activity should transition smoothly around sunrise.")
		return
	if not is_equal_approx(float(probe.call("_get_activity_factor", 1.1, "clear")), float(probe.call("_get_activity_factor", 0.1, "clear"))):
		_fail("Bird activity should handle day-clock wraparound.")
		return

	probe.free()
	print("WILDLIFE SMOKE TEST: passed")
	call_deferred("_quit_with_code", 0)


func _fail(message: String) -> void:
	push_error("WILDLIFE SMOKE TEST: " + message)
	call_deferred("_quit_with_code", 1)


func _quit_with_code(exit_code: int) -> void:
	get_tree().quit(exit_code)
