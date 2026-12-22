class_name TileFactory
extends RefCounted
## Procedural pixel-art tile atlas (no external assets needed) + TileSet with custom data layers.
## Atlas layout: one row, tile for block id N lives at atlas coords (N-1, 0).

const T := Constants.TILE
static var _tex: ImageTexture
static var _tileset: TileSet


static func BLOCKS_HAS(id: int) -> bool:
	return Constants.BLOCKS.has(id)


static func _h(x: int, y: int, s: int) -> float:
	var h := (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(absi(h) % 1000) / 1000.0


static func _shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1), c.a)


static func _noisy(c: Color, x: int, y: int, s: int, amount := 0.18) -> Color:
	return _shade(c, 1.0 + (_h(x, y, s) - 0.5) * amount * 2.0)


static func _speckles(img: Image, ox: int, col: Color, count: int, seed_i: int) -> void:
	for i in count:
		var px := int(_h(i, 3, seed_i) * (T - 3)) + 1
		var py := int(_h(i, 9, seed_i) * (T - 3)) + 1
		img.set_pixel(ox + px, py, col)
		if i % 2 == 0:
			img.set_pixel(ox + px + 1, py, col)


static func _paint(img: Image, id: int) -> void:
	var B := Constants.B
	var ox := (id - 1) * T
	var base: Color = Constants.BLOCKS[id]["color"]
	for y in T:
		for x in T:
			img.set_pixel(ox + x, y, _noisy(base, x, y, id))
	match id:
		B.GRASS:
			var dirt: Color = Constants.BLOCKS[B.DIRT]["color"]
			for y in T:
				for x in T:
					var edge := 4 + int(_h(x, 0, 5) * 3)
					if y >= edge:
						img.set_pixel(ox + x, y, _noisy(dirt, x, y, 2))
					elif y == edge - 1:
						img.set_pixel(ox + x, y, _shade(base, 0.8))
		B.DIRT:
			_speckles(img, ox, _shade(base, 0.7), 6, 11)
		B.STONE:
			_speckles(img, ox, _shade(base, 0.82), 5, 21)
		B.COBBLE:
			for y in T:
				for x in T:
					var row := y / 4
					var xo := (x + (row % 2) * 4) % 8
					if y % 4 == 0 or xo == 0:
						img.set_pixel(ox + x, y, _shade(base, 0.62))
		B.SAND:
			_speckles(img, ox, _shade(base, 0.88), 5, 31)
		B.WOOD:
			for y in T:
				for x in T:
					if x % 4 == 1 or (x % 4 == 2 and _h(x, y, 8) > 0.7):
						img.set_pixel(ox + x, y, _shade(base, 0.7))
					if x < 1 or x > 14:
						img.set_pixel(ox + x, y, _shade(base, 0.55))
		B.LEAVES:
			for y in T:
				for x in T:
					var r := _h(x, y, 41)
					if r > 0.82:
						img.set_pixel(ox + x, y, _shade(base, 0.6))
					elif r < 0.1:
						img.set_pixel(ox + x, y, _shade(base, 1.35))
		B.PLANKS:
			for y in T:
				for x in T:
					if y % 4 == 3:
						img.set_pixel(ox + x, y, _shade(base, 0.68))
					elif (x + (y / 4) * 5) % 16 == 0:
						img.set_pixel(ox + x, y, _shade(base, 0.8))
		B.COAL, B.IRON, B.GOLD, B.DIAMOND:
			var stone: Color = Constants.BLOCKS[B.STONE]["color"]
			for y in T:
				for x in T:
					img.set_pixel(ox + x, y, _noisy(stone, x, y, 21))
			var ore: Color = base
			if id == B.IRON:
				ore = Color("e0b08a")
			for i in 7:
				var px := int(_h(i, 1, id) * 12) + 1
				var py := int(_h(i, 2, id) * 12) + 1
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					if _h(px + d.x, py + d.y, id + 5) > 0.2:
						img.set_pixel(ox + px + d.x, py + d.y, _noisy(ore, px, py, id, 0.1))
		B.WATER:
			for y in T:
				for x in T:
					var c := _noisy(base, x, y, 51, 0.08)
					c.a = 0.72
					if y == 3 and x % 5 < 3:
						c = Color(0.75, 0.88, 1.0, 0.85)
					img.set_pixel(ox + x, y, c)
		B.LAVA:
			for y in T:
				for x in T:
					var n := _h(x / 2, y / 2, 61)
					var c := Color("ff7a1a") if n > 0.35 else Color("ffc030")
					if n < 0.12:
						c = Color("c83c0a")
					img.set_pixel(ox + x, y, c)
		B.BEDROCK:
			for y in T:
				for x in T:
					var r := _h(x, y, 71)
					var c := Color("1b1b1f") if r > 0.5 else Color("36363c")
					img.set_pixel(ox + x, y, c)
		B.CRAFTING_TABLE:
			var dark := _shade(base, 0.55)
			for y in T:
				for x in T:
					if y < 4:
						img.set_pixel(ox + x, y, _noisy(Color("c8a060"), x, y, 90, 0.08))
					elif x == 0 or x == 15 or y == 15 or x == 7 or x == 8 or y == 9:
						img.set_pixel(ox + x, y, dark)
			for p in [Vector2i(3, 1), Vector2i(4, 1), Vector2i(10, 2), Vector2i(11, 2), Vector2i(12, 1)]:
				img.set_pixel(ox + p.x, p.y, Color("5a3a1a"))
			for p in [Vector2i(2, 11), Vector2i(3, 12), Vector2i(11, 11), Vector2i(12, 12)]:
				img.set_pixel(ox + p.x, p.y, Color("d8d8e0"))
		B.FURNACE:
			var cob := _shade(base, 0.8)
			for y in T:
				for x in T:
					if x == 0 or x == 15 or y == 0 or y == 15 or y == 5:
						img.set_pixel(ox + x, y, _shade(base, 0.6))
					elif x >= 4 and x <= 11 and y >= 7 and y <= 13:
						img.set_pixel(ox + x, y, Color("141418"))
					elif (x + y) % 5 == 0:
						img.set_pixel(ox + x, y, cob)
			for p in [Vector2i(6, 12), Vector2i(8, 12), Vector2i(9, 11), Vector2i(7, 13)]:
				img.set_pixel(ox + p.x, p.y, Color("ff8a20"))
		B.CHEST:
			var band := _shade(base, 0.6)
			for y in T:
				for x in T:
					if x == 0 or x == 15 or y == 1 or y == 14 or y == 15 or y == 6:
						img.set_pixel(ox + x, y, band)
					elif y < 6 and y > 1:
						img.set_pixel(ox + x, y, _shade(base, 1.12))
			for p in [Vector2i(7, 5), Vector2i(8, 5), Vector2i(7, 6), Vector2i(8, 6), Vector2i(7, 7), Vector2i(8, 7)]:
				img.set_pixel(ox + p.x, p.y, Color("f0d050"))
		B.TORCH:
			for y in T:
				for x in T:
					img.set_pixel(ox + x, y, Color(0, 0, 0, 0))
			for y in range(7, 16):
				img.set_pixel(ox + 7, y, Color("7a5430"))
				img.set_pixel(ox + 8, y, Color("5a3a1c"))
			for p in [Vector2i(7, 4), Vector2i(8, 4), Vector2i(7, 5), Vector2i(8, 5), Vector2i(7, 6), Vector2i(8, 6), Vector2i(6, 5), Vector2i(9, 5)]:
				img.set_pixel(ox + p.x, p.y, Color("ffb020"))
			for p in [Vector2i(7, 3), Vector2i(8, 3), Vector2i(7, 4), Vector2i(8, 5)]:
				img.set_pixel(ox + p.x, p.y, Color("fff0a0"))
			img.set_pixel(ox + 7, 2, Color("ff7a10"))
		B.LADDER:
			for y in T:
				for x in T:
					img.set_pixel(ox + x, y, Color(0, 0, 0, 0))
			for y in T:
				for x in [3, 4, 11, 12]:
					img.set_pixel(ox + x, y, _noisy(Color("8a6a3a"), x, y, 5, 0.1))
			for y in [2, 6, 10, 14]:
				for x in range(5, 11):
					img.set_pixel(ox + x, y, Color("a88448"))
					img.set_pixel(ox + x, y + 1, Color("6a4a22"))
		B.STONE_BRICKS:
			for y in T:
				for x in T:
					var row := y / 4
					var xo := (x + (row % 2) * 4) % 8
					if y % 4 == 3 or xo == 7:
						img.set_pixel(ox + x, y, _shade(base, 0.62))
					elif y % 4 == 0:
						img.set_pixel(ox + x, y, _shade(base, 1.12))
		B.IRON_BLOCK, B.GOLD_BLOCK, B.DIAMOND_BLOCK:
			for y in T:
				for x in T:
					if x == 0 or y == 0:
						img.set_pixel(ox + x, y, _shade(base, 1.25))
					elif x == 15 or y == 15:
						img.set_pixel(ox + x, y, _shade(base, 0.7))
					elif (x + y) % 7 == 0 and x > 2 and y > 2:
						img.set_pixel(ox + x, y, _shade(base, 1.2))
		B.GLASS:
			for y in T:
				for x in T:
					var c := Color(0.75, 0.92, 0.97, 0.28)
					if x == 0 or y == 0 or x == 15 or y == 15:
						c = Color(0.9, 0.98, 1.0, 0.85)
					elif (x + y == 7 or x + y == 8 or x + y == 11) and x > 2 and y > 2:
						c = Color(1, 1, 1, 0.7)
					img.set_pixel(ox + x, y, c)


static func atlas_texture() -> ImageTexture:
	if _tex == null:
		var n := Constants.BLOCKS.size()
		var img := Image.create(T * n, T, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for id in Constants.BLOCKS:
			_paint(img, id)
		_tex = ImageTexture.create_from_image(img)
	return _tex


static var _item_tex := {}

const TOOL_PATTERNS := {
	"pickaxe": ["................", "....mmmmmmm.....", "..mmmmmmmmmmm...", ".mmm....hmmmm...", ".mm....hh.mmm...", "........h..mm...",
		".......hh...m...", "......hh........", ".....hh.........", "....hh..........", "...hh...........", "..hh............",
		".hh.............", "hh..............", "................", "................"],
	"axe": ["................", "......mmmm......", ".....mmmmmm.....", "....mmmmmmmm....", "....mmmmmmhm....", ".....mmmm.hh....",
		"..........h.....", ".........hh.....", "........hh......", ".......hh.......", "......hh........", ".....hh.........",
		"....hh..........", "...hh...........", "................", "................"],
	"shovel": ["................", "..........mmm...", ".........mmmmm..", ".........mmmmm..", "..........mmm...", ".........hh.....",
		"........hh......", ".......hh.......", "......hh........", ".....hh.........", "....hh..........", "...hh...........",
		"..hh............", ".hh.............", "................", "................"],
	"sword": ["..............mm", ".............mmm", "............mmm.", "...........mmm..", "..........mmm...", ".........mmm....",
		"..h.....mmm.....", "..hh...mmm......", "...hh.mmm.......", "....hhmm........", ".....hh.........", "...hhhhh........",
		"..hh..hh........", ".hh.............", "hh..............", "................"],
}


static func _paint_item(id: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col: Color = Constants.item_color(id)
	if Constants.is_tool(id):
		var pat: Array = TOOL_PATTERNS[Constants.tool_type(id)]
		for y in T:
			for x in T:
				var ch: String = pat[y][x]
				if ch == "m":
					img.set_pixel(x, y, _noisy(col, x, y, id, 0.12))
				elif ch == "h":
					img.set_pixel(x, y, Color("7a5430") if (x + y) % 2 == 0 else Color("5e3f22"))
		return img
	match id:
		Constants.I.STICK:
			for k in 11:
				img.set_pixel(3 + k, 12 - k, Color("a07840"))
				img.set_pixel(4 + k, 12 - k, Color("7a5430"))
		Constants.I.COAL, Constants.I.CHARCOAL:
			var shape := ["......mm........", "....mmmmmm......", "...mmmmmmmm.....", "..mmmmmmmmmm....", "..mmmmmmmmmmm...", "..mmmmmmmmmmm...",
				"...mmmmmmmmm....", "....mmmmmmm.....", ".....mmmmm......"]
			for y in shape.size():
				for x in T:
					if shape[y][x] == "m":
						img.set_pixel(x, y + 3, _noisy(col, x, y, id, 0.35))
		Constants.I.IRON_INGOT, Constants.I.GOLD_INGOT:
			var ing := ["................", "................", "....mmmmmmmmm...", "...mmmmmmmmmmm..", "..mmmmmmmmmmmm..", "..mmmmmmmmmmm...",
				"..mmmmmmmmmm....", "..mmmmmmmmm.....", "................"]
			for y in ing.size():
				for x in T:
					if ing[y][x] == "m":
						var shade := 1.15 if y < 4 else 0.85
						img.set_pixel(x, y + 3, _shade(col, shade))
		Constants.I.DIAMOND:
			var dia := ["......mmmm......", "....mmmmmmmm....", "..mmmmmmmmmmmm..", "...mmmmmmmmmm...", "....mmmmmmmm....",
				".....mmmmmm.....", "......mmmm......", ".......mm......."]
			for y in dia.size():
				for x in T:
					if dia[y][x] == "m":
						img.set_pixel(x, y + 3, _shade(col, 1.25 if (x + y) % 4 == 0 else 0.95))
		_:
			for y in range(3, 13):
				for x in range(3, 13):
					img.set_pixel(x, y, col)
	return img


static func icon(id: int) -> Texture2D:
	if not BLOCKS_HAS(id):
		if not _item_tex.has(id):
			_item_tex[id] = ImageTexture.create_from_image(_paint_item(id))
		return _item_tex[id]
	var a := AtlasTexture.new()
	a.atlas = atlas_texture()
	a.region = Rect2((id - 1) * T, 0, T, T)
	return a


static func get_tileset() -> TileSet:
	if _tileset != null:
		return _tileset
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	var layers := [["name", TYPE_STRING], ["hardness", TYPE_FLOAT], ["solid", TYPE_BOOL], ["min_tier", TYPE_INT]]
	for i in layers.size():
		ts.add_custom_data_layer()
		ts.set_custom_data_layer_name(i, layers[i][0])
		ts.set_custom_data_layer_type(i, layers[i][1])
	var src := TileSetAtlasSource.new()
	src.texture = atlas_texture()
	src.texture_region_size = Vector2i(T, T)
	ts.add_source(src, 0)
	for id in Constants.BLOCKS:
		var coords := Vector2i(id - 1, 0)
		src.create_tile(coords)
		var td := src.get_tile_data(coords, 0)
		var info: Dictionary = Constants.BLOCKS[id]
		td.set_custom_data("name", info["name"])
		td.set_custom_data("hardness", info["hardness"])
		td.set_custom_data("solid", info["solid"])
		td.set_custom_data("min_tier", info["tier"])
	_tileset = ts
	return ts
