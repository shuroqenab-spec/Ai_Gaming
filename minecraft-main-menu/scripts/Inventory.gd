
extends Node

signal inventory_changed(block_type: int, new_count: int)

# Block ID -> Available quantity
var items: Dictionary = {
	1: 64, # Grass
	2: 1,  # Dirt
	3: 12, # Stone
	4: 8,  # Sand
	5: 32, # Planks
	6: 4,  # Wood
	7: 16, # Leaves
	8: 20  # Glass
}


func get_count(block_type: int) -> int:
	return items.get(block_type, 0)


func add_item(block_type: int, amount: int = 1) -> void:

	if not items.has(block_type) or amount <= 0:
		return

	items[block_type] = get_count(block_type) + amount

	inventory_changed.emit(
		block_type,
		get_count(block_type)
	)


func has_item(block_type: int, amount: int = 1) -> bool:
	return amount > 0 and get_count(block_type) >= amount


func remove_item(block_type: int, amount: int = 1) -> bool:

	if not has_item(block_type, amount):
		return false

	items[block_type] = get_count(block_type) - amount

	inventory_changed.emit(
		block_type,
		get_count(block_type)
	)

	return true
func restore_items(saved_items: Dictionary) -> void:

	items = saved_items.duplicate(true)

	for block_type in items:
		inventory_changed.emit(
			block_type,
			items[block_type]
		)
