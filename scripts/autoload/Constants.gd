extends Node
## Constants.gd (autoload) - shared numbers, block database, recipes, palette and the Input Map.
## Input actions are registered here in code (p1_*) so the whole team shares one source of truth.

const TILE := 16
const WORLD_W := 192
const WORLD_H := 96
const SEA_LEVEL := 36
const REACH := 5.5            # in tiles
const DAY_LENGTH := 240.0     # seconds for a full day/night cycle
const DEFAULT_PORT := 24565
const MAX_PLAYERS := 6
const MAX_HEALTH := 20

# Physics (pixels, seconds)
const GRAVITY := 900.0
const WALK_SPEED := 78.0
const JUMP_SPEED := 245.0
const TERMINAL_SPEED := 520.0

enum B { AIR, GRASS, DIRT, STONE, COBBLE, SAND, WOOD, LEAVES, PLANKS, COAL, IRON, GOLD, DIAMOND, WATER, LAVA, BEDROCK, GLASS,
	CRAFTING_TABLE, FURNACE, CHEST, TORCH, LADDER, STONE_BRICKS, IRON_BLOCK, GOLD_BLOCK, DIAMOND_BLOCK }
# Non-block items. Tools are generated: id = 110 + type*4 + (tier-1)
enum I { STICK = 100, COAL = 101, CHARCOAL = 102, IRON_INGOT = 103, GOLD_INGOT = 104, DIAMOND = 105 }

# hardness = seconds to mine bare-handed (-1 = unbreakable); tier = pickaxe tier needed to harvest;
# tool = tool type that mines it faster; drop = item id dropped
const BLOCKS := {
	B.GRASS:   {"name": "Grass",   "hardness": 0.6,  "tier": 0, "tool": "shovel",  "drop": B.DIRT,    "solid": true,  "color": Color("5fa83a")},
	B.DIRT:    {"name": "Dirt",    "hardness": 0.5,  "tier": 0, "tool": "shovel",  "drop": B.DIRT,    "solid": true,  "color": Color("8a5a33")},
	B.STONE:   {"name": "Stone",   "hardness": 1.5,  "tier": 1, "tool": "pickaxe", "drop": B.COBBLE,  "solid": true,  "color": Color("7a7a82")},
	B.COBBLE:  {"name": "Cobblestone", "hardness": 1.6, "tier": 1, "tool": "pickaxe", "drop": B.COBBLE, "solid": true, "color": Color("6a6a72")},
	B.SAND:    {"name": "Sand",    "hardness": 0.5,  "tier": 0, "tool": "shovel",  "drop": B.SAND,    "solid": true,  "color": Color("e3d28f")},
	B.WOOD:    {"name": "Wood",    "hardness": 1.2,  "tier": 0, "tool": "axe",     "drop": B.WOOD,    "solid": true,  "color": Color("6b4a2a")},
	B.LEAVES:  {"name": "Leaves",  "hardness": 0.25, "tier": 0, "tool": "axe",     "drop": B.LEAVES,  "solid": true,  "color": Color("3f8f2f")},
	B.PLANKS:  {"name": "Planks",  "hardness": 1.0,  "tier": 0, "tool": "axe",     "drop": B.PLANKS,  "solid": true,  "color": Color("b8893f")},
	B.COAL:    {"name": "Coal Ore", "hardness": 2.0, "tier": 1, "tool": "pickaxe", "drop": I.COAL,    "solid": true,  "color": Color("2b2b2e")},
	B.IRON:    {"name": "Iron Ore", "hardness": 2.5, "tier": 2, "tool": "pickaxe", "drop": B.IRON,    "solid": true,  "color": Color("d8a47f")},
	B.GOLD:    {"name": "Gold Ore", "hardness": 3.0, "tier": 3, "tool": "pickaxe", "drop": B.GOLD,    "solid": true,  "color": Color("f5d442")},
	B.DIAMOND: {"name": "Diamond Ore", "hardness": 4.0, "tier": 3, "tool": "pickaxe", "drop": I.DIAMOND, "solid": true, "color": Color("4ad8e8")},
	B.WATER:   {"name": "Water",   "hardness": -1.0, "tier": 0, "tool": "", "drop": B.AIR,     "solid": false, "color": Color("3a74d8")},
	B.LAVA:    {"name": "Lava",    "hardness": -1.0, "tier": 0, "tool": "", "drop": B.AIR,     "solid": false, "color": Color("ff7a1a")},
	B.BEDROCK: {"name": "Bedrock", "hardness": -1.0, "tier": 0, "tool": "", "drop": B.AIR,     "solid": true,  "color": Color("222226")},
	B.GLASS:   {"name": "Glass",   "hardness": 0.3,  "tier": 0, "tool": "", "drop": B.GLASS,   "solid": true,  "color": Color("bfeaf5")},
	B.CRAFTING_TABLE: {"name": "Crafting Table", "hardness": 1.5, "tier": 0, "tool": "axe", "drop": B.CRAFTING_TABLE, "solid": true, "color": Color("a0703a")},
	B.FURNACE: {"name": "Furnace", "hardness": 2.0,  "tier": 1, "tool": "pickaxe", "drop": B.FURNACE, "solid": true, "color": Color("808088")},
	B.CHEST:   {"name": "Chest",   "hardness": 1.5,  "tier": 0, "tool": "axe",     "drop": B.CHEST,   "solid": true,  "color": Color("9a6a2a")},
	B.TORCH:   {"name": "Torch",   "hardness": 0.05, "tier": 0, "tool": "",        "drop": B.TORCH,   "solid": false, "color": Color("ffb030")},
	B.LADDER:  {"name": "Ladder",  "hardness": 0.4,  "tier": 0, "tool": "axe",     "drop": B.LADDER,  "solid": false, "color": Color("8a6a3a")},
	B.STONE_BRICKS: {"name": "Stone Bricks", "hardness": 1.8, "tier": 1, "tool": "pickaxe", "drop": B.STONE_BRICKS, "solid": true, "color": Color("8a8a92")},
	B.IRON_BLOCK:    {"name": "Iron Block",    "hardness": 3.0, "tier": 2, "tool": "pickaxe", "drop": B.IRON_BLOCK,    "solid": true, "color": Color("d8d8e0")},
	B.GOLD_BLOCK:    {"name": "Gold Block",    "hardness": 3.0, "tier": 3, "tool": "pickaxe", "drop": B.GOLD_BLOCK,    "solid": true, "color": Color("f8d84a")},
	B.DIAMOND_BLOCK: {"name": "Diamond Block", "hardness": 4.0, "tier": 3, "tool": "pickaxe", "drop": B.DIAMOND_BLOCK, "solid": true, "color": Color("5ae8f0")},
}

const TOOL_TYPES := ["pickaxe", "axe", "shovel", "sword"]
const TOOL_TYPE_NAMES := ["Pickaxe", "Axe", "Shovel", "Sword"]
const TIER_MATERIALS := ["Wooden", "Stone", "Iron", "Diamond"]
const TIER_DURABILITY := [60, 132, 251, 1562]
const TIER_NAMES := ["Bare hands", "Wooden", "Stone", "Iron", "Diamond"]
const TIER_SPEED := [1.0, 1.8, 2.8, 4.5, 7.0]
const TIER_COLORS := [Color("e0ac8b"), Color("b8893f"), Color("9a9aa2"), Color("e8e8f0"), Color("4ad8e8")]
const SWORD_DAMAGE := [2, 4, 5, 6, 8]
const TOOL_DAMAGE := [2, 3, 4, 5, 6]

# Furnace: smeltable input -> result; fuel -> burn seconds
const SMELT_TIME := 5.0
const SMELT := {B.IRON: I.IRON_INGOT, B.GOLD: I.GOLD_INGOT, B.SAND: B.GLASS, B.COBBLE: B.STONE, B.WOOD: I.CHARCOAL}
const FUEL := {I.COAL: 80.0, I.CHARCOAL: 80.0, B.WOOD: 15.0, B.PLANKS: 15.0, I.STICK: 5.0}

static var ITEMS := _make_items()
static var RECIPES := _make_recipes()


static func tool_id(type_i: int, tier: int) -> int:
	return 110 + type_i * 4 + (tier - 1)


static func _make_items() -> Dictionary:
	var d := {
		I.STICK: {"name": "Stick", "color": Color("a07840")},
		I.COAL: {"name": "Coal", "color": Color("2b2b2e")},
		I.CHARCOAL: {"name": "Charcoal", "color": Color("4a3a30")},
		I.IRON_INGOT: {"name": "Iron Ingot", "color": Color("e0e0e8")},
		I.GOLD_INGOT: {"name": "Gold Ingot", "color": Color("f8d84a")},
		I.DIAMOND: {"name": "Diamond", "color": Color("4ad8e8")},
	}
	for ti in TOOL_TYPES.size():
		for tier in range(1, 5):
			d[tool_id(ti, tier)] = {"name": "%s %s" % [TIER_MATERIALS[tier - 1], TOOL_TYPE_NAMES[ti]], "tool": TOOL_TYPES[ti],
				"tier": tier, "dur": TIER_DURABILITY[tier - 1], "color": TIER_COLORS[tier]}
	return d


static func _make_recipes() -> Array:
	var r: Array = [
		{"name": "Planks x4", "in": {B.WOOD: 1}, "out": B.PLANKS, "n": 4, "station": "hand", "cat": "Basics"},
		{"name": "Sticks x4", "in": {B.PLANKS: 2}, "out": I.STICK, "n": 4, "station": "hand", "cat": "Basics"},
		{"name": "Crafting Table", "in": {B.PLANKS: 4}, "out": B.CRAFTING_TABLE, "n": 1, "station": "hand", "cat": "Basics"},
		{"name": "Torches x4 (coal)", "in": {I.COAL: 1, I.STICK: 1}, "out": B.TORCH, "n": 4, "station": "hand", "cat": "Basics"},
		{"name": "Torches x4 (charcoal)", "in": {I.CHARCOAL: 1, I.STICK: 1}, "out": B.TORCH, "n": 4, "station": "hand", "cat": "Basics"},
		{"name": "Furnace", "in": {B.COBBLE: 8}, "out": B.FURNACE, "n": 1, "station": "table", "cat": "Blocks"},
		{"name": "Chest", "in": {B.PLANKS: 8}, "out": B.CHEST, "n": 1, "station": "table", "cat": "Blocks"},
		{"name": "Ladders x3", "in": {I.STICK: 7}, "out": B.LADDER, "n": 3, "station": "table", "cat": "Blocks"},
		{"name": "Stone Bricks x4", "in": {B.STONE: 4}, "out": B.STONE_BRICKS, "n": 4, "station": "table", "cat": "Blocks"},
		{"name": "Iron Block", "in": {I.IRON_INGOT: 9}, "out": B.IRON_BLOCK, "n": 1, "station": "table", "cat": "Blocks"},
		{"name": "Gold Block", "in": {I.GOLD_INGOT: 9}, "out": B.GOLD_BLOCK, "n": 1, "station": "table", "cat": "Blocks"},
		{"name": "Diamond Block", "in": {I.DIAMOND: 9}, "out": B.DIAMOND_BLOCK, "n": 1, "station": "table", "cat": "Blocks"},
		{"name": "Iron Ingots x9", "in": {B.IRON_BLOCK: 1}, "out": I.IRON_INGOT, "n": 9, "station": "table", "cat": "Blocks"},
		{"name": "Gold Ingots x9", "in": {B.GOLD_BLOCK: 1}, "out": I.GOLD_INGOT, "n": 9, "station": "table", "cat": "Blocks"},
		{"name": "Diamonds x9", "in": {B.DIAMOND_BLOCK: 1}, "out": I.DIAMOND, "n": 9, "station": "table", "cat": "Blocks"},
	]
	var mats := [B.PLANKS, B.COBBLE, I.IRON_INGOT, I.DIAMOND]
	var cost := [3, 3, 1, 2]          # pickaxe, axe, shovel, sword material counts
	var sticks := [2, 2, 2, 1]
	for ti in TOOL_TYPES.size():
		for tier in range(1, 5):
			r.append({"name": "%s %s" % [TIER_MATERIALS[tier - 1], TOOL_TYPE_NAMES[ti]],
				"in": {mats[tier - 1]: cost[ti], I.STICK: sticks[ti]}, "out": tool_id(ti, tier), "n": 1,
				"station": "table", "cat": "Weapons" if ti == 3 else "Tools"})
	return r


static func recipe_index(rname: String) -> int:
	for i in RECIPES.size():
		if RECIPES[i]["name"] == rname:
			return i
	return -1


# ---- item helpers (blocks and items share one id space) ----------------------------------
static func item_exists(id: int) -> bool:
	return BLOCKS.has(id) or ITEMS.has(id)


static func item_name(id: int) -> String:
	if BLOCKS.has(id):
		return BLOCKS[id]["name"]
	if ITEMS.has(id):
		return ITEMS[id]["name"]
	return "Air" if id == B.AIR else "Unknown"


static func item_color(id: int) -> Color:
	if BLOCKS.has(id):
		return BLOCKS[id]["color"]
	return ITEMS[id]["color"] if ITEMS.has(id) else Color.WHITE


static func is_tool(id: int) -> bool:
	return ITEMS.has(id) and ITEMS[id].has("tool")


static func tool_type(id: int) -> String:
	return ITEMS[id]["tool"] if is_tool(id) else ""


static func tool_tier(id: int) -> int:
	return int(ITEMS[id]["tier"]) if is_tool(id) else 0


static func tool_dur(id: int) -> int:
	return int(ITEMS[id]["dur"]) if is_tool(id) else 0


static func max_stack(id: int) -> int:
	return 1 if is_tool(id) else 64


static func is_placeable(id: int) -> bool:
	return BLOCKS.has(id) and id != B.WATER and id != B.LAVA and id != B.BEDROCK


# UI palette (art direction)
const C_BG := Color("14142b")
const C_PANEL := Color("23233f")
const C_PANEL_LIGHT := Color("34345c")
const C_ACCENT := Color("5fd068")
const C_ACCENT_DARK := Color("3a9a46")
const C_GOLD := Color("f5c542")
const C_TEXT := Color("f1f1f1")
const C_MUTED := Color("9a9ac0")
const C_DANGER := Color("e8524a")


func _ready() -> void:
	_setup_input()


static func block_name(id: int) -> String:
	return item_name(id)


static func is_solid_id(id: int) -> bool:
	return id != B.AIR and BLOCKS[id]["solid"]


static func is_liquid_id(id: int) -> bool:
	return id == B.WATER or id == B.LAVA


func _setup_input() -> void:
	var keys := {
		"p1_left": [KEY_A, KEY_LEFT],
		"p1_right": [KEY_D, KEY_RIGHT],
		"p1_jump": [KEY_SPACE, KEY_W, KEY_UP],
		"p1_down": [KEY_S, KEY_DOWN],
		"p1_inventory": [KEY_E, KEY_I],
		"p1_chat": [KEY_ENTER, KEY_KP_ENTER],
		"p1_ai": [KEY_T],
		"p1_voice": [KEY_V],
		"p1_players": [KEY_TAB],
		"p1_debug": [KEY_F3],
		"p1_pause": [KEY_ESCAPE],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var mouse := {"p1_mine": MOUSE_BUTTON_LEFT, "p1_place": MOUSE_BUTTON_RIGHT}
	for action in mouse:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var mev := InputEventMouseButton.new()
		mev.button_index = mouse[action]
		InputMap.action_add_event(action, mev)
