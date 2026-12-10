
extends Node

enum BlockType {
	AIR = 0,
	GRASS = 1,
	DIRT = 2,
	STONE = 3,
	SAND = 4,
	PLANKS = 5,
	WOOD = 6,
	LEAVES = 7,
	GLASS = 8
}

# Store all world blocks
var cells: Dictionary = {}

# Notify other systems when a block changes
signal block_changed(cell: Vector2i, block_type: int)


func get_block(cell: Vector2i) -> int:
	return cells.get(cell, BlockType.AIR)


func set_block(cell: Vector2i, block_type: int) -> void:
	if get_block(cell) == block_type:
		return

	if block_type == BlockType.AIR:
		cells.erase(cell)
	else:
		cells[cell] = block_type

	block_changed.emit(cell, block_type)


func remove_block(cell: Vector2i) -> void:
	set_block(cell, BlockType.AIR)


func has_block(cell: Vector2i) -> bool:
	return get_block(cell) != BlockType.AIR


func get_block_count() -> int:
	return cells.size()
	
func restore_cells(saved_cells: Dictionary) -> void:

	cells.clear()

	for cell in saved_cells:
		set_block(cell, saved_cells[cell])
