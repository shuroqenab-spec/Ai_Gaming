extends Node
## Grid.gd (autoload) - the DATA GRID is the single source of truth for the world.
## The TileMapLayer is only a view of this data. Worlds are generated deterministically from a
## shared seed on every peer; only player edits are replicated (see Net.gd).

signal block_changed(cell: Vector2i, id: int, old_id: int)

const T := Constants.TILE
const W := Constants.WORLD_W
const H := Constants.WORLD_H

var cells := PackedByteArray()
var heights := PackedInt32Array()
var seed_value := 0
var edits := {}   # Vector2i -> block id (differences from the generated terrain)


func _init() -> void:
	cells.resize(W * H)
	heights.resize(W)


# ---- access -----------------------------------------------------------------
func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < W and c.y >= 0 and c.y < H


func get_block(c: Vector2i) -> int:
	if c.x < 0 or c.x >= W or c.y >= H:
		return Constants.B.BEDROCK
	if c.y < 0:
		return Constants.B.AIR
	return cells[c.y * W + c.x]


func set_block(c: Vector2i, id: int, record := true, emit := true) -> void:
	if not in_bounds(c):
		return
	var old := get_block(c)
	if old == id:
		return
	cells[c.y * W + c.x] = id
	if record:
		edits[c] = id
	if emit:
		block_changed.emit(c, id, old)


func box_collides(pos: Vector2, half_w: float, height: float) -> bool:
	## AABB (feet-centred at pos) against solid cells. Shared by players and mobs.
	var x0 := floori((pos.x - half_w) / T)
	var x1 := floori((pos.x + half_w - 0.01) / T)
	var y0 := floori((pos.y - height) / T)
	var y1 := floori((pos.y - 0.01) / T)
	for cx in range(x0, x1 + 1):
		for cy in range(y0, y1 + 1):
			if Constants.is_solid_id(get_block(Vector2i(cx, cy))):
				return true
	return false


func depth_at(pos: Vector2) -> int:
	## Blocks below the ORIGINAL terrain surface (digging a shaft doesn't change it).
	var c := to_cell(pos)
	return maxi(0, c.y - heights[clampi(c.x, 0, W - 1)])


func is_solid(c: Vector2i) -> bool:
	return Constants.is_solid_id(get_block(c))


func to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / T), floori(pos.y / T))


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * T + T * 0.5, c.y * T + T * 0.5)


func surface_y(x: int) -> int:
	x = clampi(x, 0, W - 1)
	for y in H:
		var id := get_block(Vector2i(x, y))
		if Constants.is_solid_id(id) and id != Constants.B.LEAVES:
			return y
	return H - 1


func ground_y(x: int) -> int:
	## First solid block that is not part of a tree (used for spawning).
	x = clampi(x, 0, W - 1)
	for y in H:
		var id := get_block(Vector2i(x, y))
		if Constants.is_solid_id(id) and id != Constants.B.LEAVES and id != Constants.B.WOOD:
			return y
	return H - 1


func block_near(pos: Vector2, block: int, radius_tiles: int) -> bool:
	var c := to_cell(pos + Vector2(0, -14))
	for dx in range(-radius_tiles, radius_tiles + 1):
		for dy in range(-radius_tiles, radius_tiles + 1):
			if get_block(c + Vector2i(dx, dy)) == block:
				return true
	return false


func can_place_at(c: Vector2i) -> bool:
	## Cell must be empty/liquid, inside the world and touch a non-empty block.
	if not in_bounds(c) or c.y < 1 or c.y >= H - 1:
		return false
	var cur := get_block(c)
	if cur != Constants.B.AIR and not Constants.is_liquid_id(cur):
		return false
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := get_block(c + d)
		if n != Constants.B.AIR and not Constants.is_liquid_id(n):
			return true
	return false


# ---- edit log (network + save) ------------------------------------------------
func edits_to_array() -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in edits:
		out.append(c.x)
		out.append(c.y)
		out.append(edits[c])
	return out


func apply_edits_array(arr: PackedInt32Array) -> void:
	for i in range(0, arr.size() - 2, 3):
		set_block(Vector2i(arr[i], arr[i + 1]), arr[i + 2], true, false)


# ---- terrain generation -------------------------------------------------------
func generate(s: int) -> void:
	var B := Constants.B
	seed_value = s
	edits.clear()
	cells.fill(0)
	var hill := FastNoiseLite.new()
	hill.seed = s
	hill.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hill.frequency = 0.013
	var cave := FastNoiseLite.new()
	cave.seed = s + 7
	cave.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave.frequency = 0.075
	var rng := RandomNumberGenerator.new()
	rng.seed = s

	for x in W:
		var h := int(Constants.SEA_LEVEL - 2 + hill.get_noise_1d(x) * 22.0)
		h = clampi(h, 12, H - 30)
		heights[x] = h
		for y in range(h, H):
			var depth := y - h
			var id := B.STONE
			if depth == 0:
				id = B.SAND if h >= Constants.SEA_LEVEL else B.GRASS
			elif depth < 4 + (x * 7 + y) % 2:
				id = B.SAND if h >= Constants.SEA_LEVEL else B.DIRT
			else:
				if depth > 6 and cave.get_noise_2d(x, y * 1.4) > 0.36:
					id = B.LAVA if y > H - 20 else B.AIR
				else:
					var r := rng.randf()
					if r < 0.020 and depth > 3:
						id = B.COAL
					elif r < 0.030 and depth > 12:
						id = B.IRON
					elif r < 0.0345 and y > H * 0.58:
						id = B.GOLD
					elif r < 0.0365 and y > H - 30:
						id = B.DIAMOND
			cells[y * W + x] = id
		# lakes / sea
		for y in range(Constants.SEA_LEVEL, h):
			cells[y * W + x] = B.WATER
		cells[(H - 1) * W + x] = B.BEDROCK
		if rng.randf() < 0.45:
			cells[(H - 2) * W + x] = B.BEDROCK

	# trees
	var last_tree := -10
	for x in range(3, W - 3):
		var top := heights[x]
		if cells[top * W + x] != B.GRASS or x - last_tree < 5:
			continue
		if rng.randf() < 0.14:
			last_tree = x
			var th := rng.randi_range(4, 6)
			for i in range(1, th + 1):
				cells[(top - i) * W + x] = B.WOOD
			var cy := top - th
			for dx in range(-2, 3):
				for dy in range(-2, 2):
					if abs(dx) == 2 and abs(dy) == 2:
						continue
					var px := x + dx
					var py := cy + dy
					if px >= 0 and px < W and py >= 0 and cells[py * W + px] == B.AIR:
						cells[py * W + px] = B.LEAVES


func spawn_point(index: int) -> Vector2:
	## Pick a dry column near the world centre (spread players out a little).
	var base := W / 2 + ((index % 5) - 2) * 3
	for off in range(0, 60):
		for sgn in [1, -1]:
			var x := clampi(base + off * sgn, 2, W - 3)
			var sy := ground_y(x)
			if get_block(Vector2i(x, sy - 1)) == Constants.B.AIR and get_block(Vector2i(x, sy - 2)) == Constants.B.AIR and sy < Constants.SEA_LEVEL:
				return Vector2(x * T + T * 0.5, sy * T - 0.5)
	var bx := W / 2
	return Vector2(bx * T + T * 0.5, surface_y(bx) * T - 0.5)
