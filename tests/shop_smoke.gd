extends Node

const SHOP_SCRIPT = preload("res://scripts/shop.gd")

func _ready() -> void:
	var shop := SHOP_SCRIPT.new()
	var valid_item := {"id": "water", "name": "Вода", "category": "consumable", "price": 12}
	if not shop.call("_is_purchase_item_valid", valid_item):
		_fail(shop, "Valid stock item was rejected.")
		return
	var free_item := {"id": "map", "name": "Карта", "category": "utility", "price": 0}
	if not shop.call("_is_purchase_item_valid", free_item):
		_fail(shop, "A free item was rejected.")
		return
	var invalid_items: Array[Dictionary] = [
		{"id": "bad", "name": "Товар", "category": "general", "price": -1},
		{"id": "bad", "name": "Товар", "category": "general", "price": 1.5},
		{"id": "bad", "name": "Товар", "category": "general", "price": "10"},
		{"id": "", "name": "Товар", "category": "general", "price": 10},
		{"id": "bad", "name": " ", "category": "general", "price": 10},
		{"id": "bad", "name": "Товар", "category": "", "price": 10},
		{"id": "bad", "name": "Товар", "category": "general", "price": 999999999999}
	]
	for item in invalid_items:
		if shop.call("_is_purchase_item_valid", item):
			_fail(shop, "Invalid stock item passed validation: %s" % str(item))
			return
	shop.free()
	print("SHOP SMOKE TEST: passed valid, free and malformed stock checks.")
	get_tree().quit(0)

func _fail(shop: Node, message: String) -> void:
	shop.free()
	push_error(message)
	get_tree().quit(1)
