
extends Node2D

# Nodes
@onready var player = $Player
@onready var spawn_point = $SpawnPoint
@onready var terrain: TileMapLayer = $Terrain
@onready var grid = $Grid
@onready var inventory = $Inventory
@onready var block_highlight: Line2D = $BlockHighlight
@onready var mine_sound: AudioStreamPlayer = $MineSound
@onready var place_sound: AudioStreamPlayer = $PlaceSound
# Block selection
var selected_cell: Vector2i
var can_interact: bool = false
var selected_block_type: int = 1

# Constants
const INTERACTION_RANGE: float = 80.0
const TILE_SOURCE_ID: int = 0
const WORLD_DEATH_Y: float = 1000.0
# Block ID -> TileSet atlas coordinates
const BLOCK_TO_ATLAS: Dictionary = {
	1: Vector2i(0, 0), # Grass
	2: Vector2i(1, 0), # Dirt
	3: Vector2i(2, 0), # Stone
	4: Vector2i(3, 0), # Sand
	5: Vector2i(4, 0), # Planks
	6: Vector2i(5, 0), # Wood
	7: Vector2i(6, 0), # Leaves
	8: Vector2i(7, 0)  # Glass
}


# ==========================================
# 1. World Initialization
# ==========================================

func _ready() -> void:

	player.global_position = spawn_point.global_position

	# Import existing world blocks
	_import_terrain_to_grid()

	# Connect Grid changes to Terrain
	grid.block_changed.connect(_on_block_changed)

	# Hide selection initially
	block_highlight.hide()

	print("Spawn Point: ", spawn_point.global_position)
	print("Player Position: ", player.global_position)
	print("Terrain Blocks: ", terrain.get_used_cells().size())
	print("Grid Blocks: ", grid.get_block_count())
	validate_world()

# ==========================================
# 2. Import Terrain into Grid
# ==========================================

func _import_terrain_to_grid() -> void:

	for cell in terrain.get_used_cells():

		var atlas_coords := terrain.get_cell_atlas_coords(cell)
		var source_id := terrain.get_cell_source_id(cell)

		if source_id != TILE_SOURCE_ID:
			push_warning("Unknown tile source at " + str(cell))
			continue

		var block_type := _atlas_to_block(atlas_coords)

		if block_type != 0:
			grid.set_block(cell, block_type)
		else:
			push_warning("Unknown block at " + str(cell))


func _atlas_to_block(atlas_coords: Vector2i) -> int:

	for block_type in BLOCK_TO_ATLAS:

		if BLOCK_TO_ATLAS[block_type] == atlas_coords:
			return block_type

	return 0


# ==========================================
# 3. Synchronize Grid and Terrain
# ==========================================

func _on_block_changed(cell: Vector2i, block_type: int) -> void:

	if block_type == 0:
		terrain.erase_cell(cell)

	elif BLOCK_TO_ATLAS.has(block_type):
		terrain.set_cell(
			cell,
			TILE_SOURCE_ID,
			BLOCK_TO_ATLAS[block_type]
		)


# ==========================================
# 4. Block Selection
# ==========================================

func _process(_delta: float) -> void:

	if not GameManager.is_playing():
		return

	_update_block_selection()

	_check_world_bounds()
	
func _update_block_selection() -> void:

	# Mouse position in world coordinates
	var mouse_pos := get_global_mouse_position()

	# Convert mouse position to grid coordinates
	selected_cell = terrain.local_to_map(
		terrain.to_local(mouse_pos)
	)

	# Get selected cell center
	var cell_center := terrain.to_global(
		terrain.map_to_local(selected_cell)
	)

	# Calculate distance from player
	var distance: float = player.global_position.distance_to(
		cell_center
	)

	can_interact = distance <= INTERACTION_RANGE

	# Hide highlight if block is too far
	if not can_interact:
		block_highlight.hide()
		return

	# Calculate tile dimensions
	var tile_size := Vector2(terrain.tile_set.tile_size)
	var half_size := tile_size / 2.0

	# Position the selection rectangle
	block_highlight.global_position = cell_center

	block_highlight.points = PackedVector2Array([
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y)
	])

	block_highlight.show()


# ==========================================
# 5. Mouse Input
# ==========================================

func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.is_playing():
		return
	if player.get_node("Health").is_dead:
		return
	# Left mouse button: Mining
	if event.is_action_pressed("mine_block"):
		_update_block_selection()
		_mine_block()

	# Right mouse button: Building
	elif event.is_action_pressed("place_block"):
		_update_block_selection()
		_place_block()


# ==========================================
# 6. Mining System
# ==========================================


func _mine_block() -> void:

	if not can_interact:
		return

	if not grid.has_block(selected_cell):
		return

	var block_type: int = grid.get_block(selected_cell)

	# Remove block from world
	grid.remove_block(selected_cell)

	# Add block to inventory
	inventory.add_item(block_type)
	mine_sound.pitch_scale = randf_range(0.9, 1.1)
	mine_sound.play()
	print("Mined Block: ", block_type)
	print("Block Position: ", selected_cell)
	print("Remaining Blocks: ", grid.get_block_count())
	print("Inventory Count: ", inventory.get_count(block_type))

# ==========================================
# 7. Building System
# ==========================================



func _place_block() -> void:

	if selected_block_type == 0:
		return

	if not can_interact:
		return

	if grid.has_block(selected_cell):
		return

	if _is_cell_overlapping_player(selected_cell):
		return

	if not _has_neighbor_block(selected_cell):
		print("Cannot place a floating block!")
		return

	if not inventory.has_item(selected_block_type):
		print("Not enough blocks!")
		return

	if not inventory.remove_item(selected_block_type):
		return

	grid.set_block(selected_cell, selected_block_type)

	place_sound.pitch_scale = randf_range(0.9, 1.1)
	place_sound.play()

	print("Placed Block: ", selected_block_type)
	print("Block Position: ", selected_cell)
	print("Total Blocks: ", grid.get_block_count())
	print("Inventory Count: ", inventory.get_count(selected_block_type))

# ==========================================
# 8. Player Collision Protection
# ==========================================

func _is_cell_overlapping_player(cell: Vector2i) -> bool:

	var tile_size := Vector2(terrain.tile_set.tile_size)

	var cell_center := terrain.to_global(
		terrain.map_to_local(cell)
	)

	var block_rect := Rect2(
		cell_center - tile_size / 2.0,
		tile_size
	)

	var collision: CollisionShape2D = player.get_node(
		"CollisionShape2D"
	)

	var shape := collision.shape as RectangleShape2D

	var player_rect := Rect2(
		collision.global_position - shape.size / 2.0,
		shape.size
	)

	return block_rect.intersects(player_rect)
	
func select_block(block_type: int) -> void:
	if block_type == 0 or BLOCK_TO_ATLAS.has(block_type):
		selected_block_type = block_type


func get_inventory_count(block_type: int) -> int:
	return inventory.get_count(block_type)
func respawn_player() -> void:

	player.velocity = Vector2.ZERO

	player.global_position = spawn_point.global_position

	player.get_node("Health").reset_health()

	player.get_node("Camera2D").reset_smoothing()

	print("Player Respawned")
	print("Health Restored")
	
func get_player_health() -> int:
	return player.get_node("Health").current_health


func get_player_max_health() -> int:
	return player.get_node("Health").max_health

func restore_saved_data(data: Dictionary) -> void:

	# Restore terrain and grid
	terrain.clear()
	grid.restore_cells(data["grid"])

	# Restore inventory
	inventory.restore_items(data["inventory"])

	# Restore selected block
	select_block(int(data["selected_block"]))

	# Restore player position
	player.velocity = Vector2.ZERO
	player.global_position = data["player_position"]

	# Restore health
	player.get_node("Health").restore_health(
		int(data["player_health"])
	)

	# Respawn if the saved player was dead
	if player.get_node("Health").is_dead:
		respawn_player()

	# Reset camera
	player.get_node("Camera2D").reset_smoothing()

	print("World data restored successfully")
	validate_world()
func _check_world_bounds() -> void:

	var health = player.get_node("Health")

	if health.is_dead:
		return

	if player.global_position.y > WORLD_DEATH_Y:

		health.take_damage(health.current_health)

		print("Player fell outside the world")

func _has_neighbor_block(cell: Vector2i) -> bool:

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	for direction in directions:

		if grid.has_block(cell + direction):
			return true

	return false
	

func validate_world() -> bool:

	var grid_count: int = grid.get_block_count()
	var terrain_count: int = terrain.get_used_cells().size()

	print("Grid Blocks: ", grid_count)
	print("Terrain Blocks: ", terrain_count)

	if grid_count != terrain_count:

		push_error("Grid and Terrain are not synchronized!")

		return false

	for cell in grid.cells:

		var block_type: int = grid.get_block(cell)

		if not BLOCK_TO_ATLAS.has(block_type):
			push_error("Invalid block type")
			return false

		if terrain.get_cell_source_id(cell) != TILE_SOURCE_ID:
			push_error("Invalid tile source at " + str(cell))
			return false

		if terrain.get_cell_atlas_coords(cell) != BLOCK_TO_ATLAS[block_type]:
			push_error("Block mismatch at " + str(cell))
			return false

	print("World validation passed!")

	return true
