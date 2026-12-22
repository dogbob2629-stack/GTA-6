extends Node3D
## Interactive store with persistent purchases in the active save slot.

@export var shop_name := "VICE MARKET"
@export var accent_color := Color(0.10, 0.48, 0.58)
var items: Array[Dictionary] = []

func _ready() -> void:
	add_to_group("shops")
	_build_storefront()

func configure(name_text: String, color: Color, stock: Array[Dictionary]) -> void:
	shop_name = name_text
	accent_color = color
	items = stock

func get_items() -> Array[Dictionary]:
	return items

func interact(actor: Node3D) -> String:
	var hud := actor.get_parent().get_node_or_null("MobileHUD")
	if hud and hud.has_method("open_shop"):
		hud.open_shop(self)
		return "Открыт магазин: " + shop_name
	return "Магазин временно недоступен."

func purchase(item_index: int) -> String:
	if item_index < 0 or item_index >= items.size():
		return "Этот товар больше недоступен."
	if not _is_purchase_item_valid(items[item_index]):
		return "Карточка товара повреждена. Покупка недоступна."
	if not has_node("/root/GameSave") or not GameSave.has_continue_game():
		return "Сначала начни новую игру, чтобы сохранять покупки."
	var state: Dictionary = GameSave.load_game_state()
	if state.is_empty():
		return "Не удалось загрузить сохранение."
	var item: Dictionary = items[item_index]
	var price := int(item.get("price", 0))
	var money := int(state.get("money", 0))
	if money < price:
		return "Не хватает денег. Нужно: $%d." % price
	state["money"] = money - price
	var inventory: Array = state.get("inventory", [])
	inventory.append({
		"id": str(item.get("id", "item")),
		"name": str(item.get("name", "Предмет")),
		"category": str(item.get("category", "general")),
		"purchased_at": int(Time.get_unix_time_from_system())
	})
	state["inventory"] = inventory
	if not GameSave.save_game_state(state):
		return "Не удалось сохранить покупку. Деньги не списаны."
	return "Куплено: %s за $%d. Остаток: $%d." % [str(item.get("name", "Предмет")), price, int(state["money"])]

func _build_storefront() -> void:
	var building := MeshInstance3D.new()
	var building_mesh := BoxMesh.new()
	building_mesh.size = Vector3(12.0, 5.2, 8.0)
	building.mesh = building_mesh
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.16, 0.19, 0.21)
	wall.roughness = 0.88
	building.material_override = wall
	building.position.y = 2.6
	add_child(building)
	var awning := MeshInstance3D.new()
	var awning_mesh := BoxMesh.new()
	awning_mesh.size = Vector3(12.4, 0.42, 1.15)
	awning.mesh = awning_mesh
	awning.position = Vector3(0, 4.0, -4.25)
	var awning_material := StandardMaterial3D.new()
	awning_material.albedo_color = accent_color
	awning_material.roughness = 0.62
	awning.material_override = awning_material
	add_child(awning)
	var sign := Label3D.new()
	sign.text = shop_name
	sign.font_size = 44
	sign.pixel_size = 0.006
	sign.modulate = Color(1.0, 0.91, 0.72)
	sign.position = Vector3(0, 4.8, -4.12)
	add_child(sign)
	var door := MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(1.45, 2.8, 0.12)
	door.mesh = door_mesh
	door.position = Vector3(0, 1.4, -4.08)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.22, 0.27, 0.78)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	door.material_override = glass
	add_child(door)


func _is_purchase_item_valid(item: Dictionary) -> bool:
	var item_id := str(item.get("id", "")).strip_edges()
	var item_name := str(item.get("name", "")).strip_edges()
	var category := str(item.get("category", "general")).strip_edges()
	var price_value: Variant = item.get("price", null)
	if item_id.is_empty() or item_name.is_empty() or category.is_empty():
		return false
	if typeof(price_value) != TYPE_INT and typeof(price_value) != TYPE_FLOAT:
		return false
	var price := float(price_value)
	return is_finite(price) and price >= 0.0 and price <= 2147483647.0 and is_equal_approx(price, roundf(price))
