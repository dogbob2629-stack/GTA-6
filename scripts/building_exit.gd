extends Node3D
## Interior-side interaction point that returns the player to the exterior door.

var building_ref: Node3D

func _ready() -> void:
	add_to_group("buildings")

func interact(actor: Node3D) -> String:
	if is_instance_valid(building_ref) and building_ref.has_method("exit_building"):
		return str(building_ref.call("exit_building", actor))
	return "Выход сейчас недоступен."
