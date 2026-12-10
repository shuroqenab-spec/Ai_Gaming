
extends Node

const SAVE_PATH: String = "user://ashlar_world.save"


func save_game(world, hotbar_slot: int) -> bool:

	var save_data: Dictionary = {
		"version": 1,
		"world_name": GameManager.world_name,
		"grid": world.grid.cells.duplicate(true),
		"player_position": world.player.global_position,
		"player_health": world.get_player_health(),
		"inventory": world.inventory.items.duplicate(true),
		"selected_block": world.selected_block_type,
		"hotbar_slot": hotbar_slot
	}

	var file := FileAccess.open(
		SAVE_PATH,
		FileAccess.WRITE
	)

	if file == null:
		push_error("Failed to save world")
		return false

	file.store_var(save_data)
	file.close()

	print("World saved successfully!")
	print("Saved blocks: ", world.grid.get_block_count())

	return true


func load_game(world) -> Dictionary:

	if not has_save():
		print("No saved world found")
		return {}

	var file := FileAccess.open(
		SAVE_PATH,
		FileAccess.READ
	)

	if file == null:
		push_error("Failed to load world")
		return {}

	var data: Variant = file.get_var(false)
	file.close()

	if not data is Dictionary:
		push_error("Invalid save file")
		return {}

	if data.get("version", 0) != 1:
		push_error("Unsupported save version")
		return {}

	for key in [
		"grid",
		"inventory",
		"player_position",
		"player_health",
		"selected_block",
		"hotbar_slot",
		"world_name"
	]:
		if not data.has(key):
			push_error("Incomplete save file")
			return {}

	if not data["grid"] is Dictionary:
		return {}

	if not data["inventory"] is Dictionary:
		return {}

	if not data["player_position"] is Vector2:
		return {}

	world.restore_saved_data(data)

	print("World loaded successfully!")
	print("Loaded blocks: ", world.grid.get_block_count())

	return data


func has_save() -> bool:

	return FileAccess.file_exists(SAVE_PATH)
