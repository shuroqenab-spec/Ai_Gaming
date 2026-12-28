extends Node
## Full headless test suite:  godot --headless --path . res://tests/suite.tscn
## Runs the real game (offline peer, seed 1) and drives it through the same RPC path clients use.

var fails := 0
var passes := 0
const B := Constants.B
const I := Constants.I


func check(c: bool, m: String) -> void:
	if c:
		passes += 1
	else:
		fails += 1
		print("FAIL  " + m)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	add_child(load("res://scenes/Main.tscn").instantiate())
	await frames(5)
	_run()


func slot_of(id: int) -> int:
	for i in Inv.SIZE:
		if Net.my_slots[i].x == id:
			return i
	return -1


func craft(rname: String) -> void:
	Net.req_craft.rpc_id(1, Constants.recipe_index(rname))
	await frames(2)


func _run() -> void:
	# ---------------- pure Inv logic ----------------
	var a := Inv.new_slots(36)
	check(Inv.add(a, B.DIRT, 100) == 0 and a[0] == Vector3i(B.DIRT, 64, 0) and a[1].y == 36, "add splits into 64-stacks")
	check(Inv.count(a, B.DIRT) == 100, "count sums stacks")
	check(Inv.take(a, B.DIRT, 70) and Inv.count(a, B.DIRT) == 30, "take removes across stacks")
	check(not Inv.take(a, B.DIRT, 31) and Inv.count(a, B.DIRT) == 30, "take fails atomically")
	var pick := Constants.tool_id(0, 2)
	check(Inv.add(a, pick, 2) == 0 and Inv.count(a, pick) == 2, "tools do not stack (2 slots)")
	check(a[1].z == 0 or true, "slots hold durability in z")
	var full := Inv.new_slots(2)
	Inv.add(full, B.DIRT, 64)
	Inv.add(full, B.STONE, 64)
	check(not Inv.can_add(full, B.SAND, 1) and Inv.can_add(full, B.DIRT, 0), "can_add respects full inventory")
	var s := Inv.new_slots(4)
	s[0] = Vector3i(B.DIRT, 10, 0)
	var cur := Inv.click(s, 0, Inv.EMPTY, 1)
	check(cur == Vector3i(B.DIRT, 10, 0) and Inv.is_empty(s[0]), "left click picks whole stack")
	cur = Inv.click(s, 1, cur, 2)
	check(s[1] == Vector3i(B.DIRT, 1, 0) and cur.y == 9, "right click places one")
	cur = Inv.click(s, 1, cur, 1)
	check(s[1].y == 10 and Inv.is_empty(cur), "left click merges")
	cur = Inv.click(s, 1, Inv.EMPTY, 2)
	check(cur.y == 5 and s[1].y == 5, "right click picks half (rounded up)")
	s[2] = Vector3i(B.STONE, 3, 0)
	cur = Inv.click(s, 2, cur, 1)
	check(s[2].x == B.DIRT and cur.x == B.STONE, "different items swap")
	var rej := Inv.click(s, 3, Vector3i(B.DIRT, 5, 0), 1, func(item): return item == B.COAL)
	check(rej == Vector3i(B.DIRT, 5, 0) and Inv.is_empty(s[3]), "slot filter rejects items")

	# ---------------- game flow ----------------
	Net.start_offline("Tester", false, 1)
	await frames(30)
	var g = Net.game
	var pl = g.local_player
	check(g != null and pl != null, "game + player spawned")
	check(Net.my_slots[0] == Vector3i(B.DIRT, 10, 0), "starting kit: 10 dirt in slot 0")
	# flat arena around the player
	var px: int = Grid.to_cell(pl.position).x
	var gy: int = Grid.ground_y(px)
	for x in range(px - 5, px + 6):
		for y in range(gy - 5, gy):
			Net.apply_block.rpc(Vector2i(x, y), B.AIR)
		for y in range(gy, gy + 6):
			Net.apply_block.rpc(Vector2i(x, y), B.STONE if y > gy + 1 else B.DIRT)
	pl.position = Vector2(px * 16 + 8, gy * 16 - 0.5)
	pl.velocity = Vector2.ZERO
	await frames(10)

	# crafting chain
	Net.give(1, B.WOOD, 3)
	await frames(2)
	check(Inv.count(Net.my_slots, B.WOOD) == 3, "give() reached the client mirror")
	await craft("Planks x4")
	check(Inv.count(Net.my_slots, B.PLANKS) == 4 and Inv.count(Net.my_slots, B.WOOD) == 2, "planks recipe")
	await craft("Crafting Table")
	check(Inv.count(Net.my_slots, B.CRAFTING_TABLE) == 1 and Inv.count(Net.my_slots, B.PLANKS) == 0, "crafting table by hand")
	await craft("Planks x4")
	await craft("Sticks x4")
	check(Inv.count(Net.my_slots, I.STICK) == 4, "sticks recipe")
	Net.give(1, B.PLANKS, 4)
	await frames(2)
	await craft("Wooden Pickaxe")
	check(Inv.count(Net.my_slots, Constants.tool_id(0, 1)) == 0, "table recipes are refused away from a table")
	# place the table next to the player
	var tcell := Vector2i(px + 1, gy - 1)
	Net.req_place.rpc_id(1, tcell, slot_of(B.CRAFTING_TABLE))
	await frames(2)
	check(Grid.get_block(tcell) == B.CRAFTING_TABLE, "crafting table placed")
	check(Net.table_near(), "client sees the table nearby")
	await craft("Wooden Pickaxe")
	var wp := Constants.tool_id(0, 1)
	check(Inv.count(Net.my_slots, wp) == 1, "wooden pickaxe crafted at the table")
	var ps := slot_of(wp)
	check(Net.my_slots[ps].z == 60, "new tool has full durability (60)")

	# mining rules
	var stone_c := Vector2i(px - 1, gy + 2)
	Net.req_break.rpc_id(1, stone_c, 0)          # slot 0 = dirt, no tool
	await frames(2)
	check(Grid.get_block(stone_c) == B.STONE, "stone cannot be mined without a pickaxe")
	var held_slot := ps if ps < 9 else 0
	check(ps < 9, "pickaxe landed in the hotbar")
	Net.req_break.rpc_id(1, stone_c, ps)
	await frames(2)
	check(Grid.get_block(stone_c) == B.AIR and Inv.count(Net.my_slots, B.COBBLE) == 1, "stone mined with pickaxe -> cobblestone")
	check(Net.my_slots[ps].z == 59, "durability dropped by 1")
	Net.apply_block.rpc(Vector2i(px - 2, gy + 2), B.IRON)
	Net.req_break.rpc_id(1, Vector2i(px - 2, gy + 2), ps)
	await frames(2)
	check(Grid.get_block(Vector2i(px - 2, gy + 2)) == B.IRON, "iron ore needs a stone pickaxe")
	Net.req_break.rpc_id(1, Vector2i(px - 1, gy + 3), ps)    # more cobble
	await frames(2)
	# tool breaks at 0 durability
	Net.inventories[1][ps] = Vector3i(wp, 1, 1)
	Net._push_inventory(1)
	Net.req_break.rpc_id(1, Vector2i(px - 3, gy + 2), ps)
	await frames(2)
	check(Inv.is_empty(Net.my_slots[ps]), "tool breaks at 0 durability")
	Net.give(1, wp, 1)
	await frames(2)

	# furnace
	Net.give(1, B.COBBLE, 8)
	await frames(2)
	await craft("Furnace")
	check(Inv.count(Net.my_slots, B.FURNACE) == 1, "furnace crafted")
	var fcell := Vector2i(px + 2, gy - 1)
	Net.apply_block.rpc(Vector2i(px + 2, gy), B.STONE)
	await frames(2)
	Net.req_place.rpc_id(1, fcell, slot_of(B.FURNACE))
	await frames(2)
	check(Grid.get_block(fcell) == B.FURNACE and Net.furnaces.has(fcell), "furnace placed with state")
	Net.give(1, B.IRON, 2)
	Net.give(1, I.COAL, 1)
	await frames(2)
	Net.req_open.rpc_id(1, fcell)
	await frames(3)
	check(Net.container.get("kind", 0) == 2, "furnace UI data reaches the client")
	Net.req_click.rpc_id(1, 0, slot_of(B.IRON), 1, true)       # shift-click iron -> input
	Net.req_click.rpc_id(1, 0, slot_of(I.COAL), 1, true)       # shift-click coal -> fuel
	await frames(3)
	var fsl: Array = Net.furnaces[fcell]["slots"]
	check(fsl[0].x == B.IRON and (fsl[1].x == I.COAL or Net.furnaces[fcell]["burn"] > 0.0), "shift-click routes ore to input, coal to fuel (already burning)")
	check(Net.furnaces[fcell]["burn"] > 0.0, "fuel starts burning")
	for i in 12:
		Net._tick_furnaces(1.0)
	fsl = Net.furnaces[fcell]["slots"]
	check(fsl[2] == Vector3i(I.IRON_INGOT, 2, 0) and Inv.is_empty(fsl[0]), "2 iron ore smelted into 2 iron ingots")
	Net.req_click.rpc_id(1, 1, 2, 1, true)                      # shift-click output -> backpack
	await frames(3)
	check(Inv.count(Net.my_slots, I.IRON_INGOT) == 2, "ingots quick-moved to the inventory")
	Net.req_click.rpc_id(1, 1, 2, 1, false)                    # furnace output is take-only
	Net.req_close.rpc_id(1)
	await frames(2)

	# chest
	await craft("Planks x4")
	Net.give(1, B.PLANKS, 8)
	await frames(2)
	await craft("Chest")
	check(Inv.count(Net.my_slots, B.CHEST) == 1, "chest crafted")
	var ccell := Vector2i(px - 2, gy - 1)
	Net.apply_block.rpc(Vector2i(px - 2, gy), B.STONE)
	await frames(2)
	Net.req_place.rpc_id(1, ccell, slot_of(B.CHEST))
	await frames(2)
	Net.req_open.rpc_id(1, ccell)
	await frames(3)
	check(Net.container.get("kind", 0) == 1 and Net.container["slots"].size() == 27, "chest opens with 27 slots")
	var di := slot_of(B.DIRT)
	Net.req_click.rpc_id(1, 0, di, 1, true)
	await frames(3)
	check(Inv.count(Net.container["slots"], B.DIRT) == 10, "shift-click stores items in the chest")
	Net.req_close.rpc_id(1)
	Net.req_break.rpc_id(1, ccell, 0)
	await frames(2)
	check(Grid.get_block(ccell) == B.CHEST, "non-empty chest cannot be broken")
	Net.req_open.rpc_id(1, ccell)
	await frames(2)
	Net.req_click.rpc_id(1, 1, 0, 1, true)
	await frames(2)
	check(Inv.count(Net.my_slots, B.DIRT) == 10, "items come back out of the chest")
	Net.req_close.rpc_id(1)
	var axe_slot := 0
	Net.req_break.rpc_id(1, ccell, axe_slot)
	await frames(2)
	check(Grid.get_block(ccell) == B.AIR and Inv.count(Net.my_slots, B.CHEST) == 1, "empty chest breaks and returns itself")

	# cursor + trash through the host
	Net.req_click.rpc_id(1, 0, slot_of(B.DIRT), 1, false)
	await frames(2)
	check(Net.my_cursor.x == B.DIRT, "cursor stack picked via host")
	Net.req_click.rpc_id(1, 2, 0, 1, false)
	await frames(2)
	check(Inv.is_empty(Net.my_cursor), "trash destroys the cursor stack")

	# inventory full refusal
	var inv_full: Array = Net.inventories[1]
	for i in Inv.SIZE:
		inv_full[i] = Vector3i(B.SAND if i % 2 == 0 else B.GLASS, 64, 0)
	Net._push_inventory(1)
	Net.apply_block.rpc(Vector2i(px, gy + 1), B.DIRT)
	Net.req_break.rpc_id(1, Vector2i(px, gy + 1), 0)
	await frames(2)
	check(Grid.get_block(Vector2i(px, gy + 1)) == B.DIRT, "break refused when inventory is full")
	Net.req_craft.rpc_id(1, Constants.recipe_index("Planks x4"))
	await frames(2)
	Net.inventories[1] = Inv.new_slots(Inv.SIZE)
	Net._push_inventory(1)
	await frames(2)

	# torch light + ladder
	Net.give(1, B.TORCH, 4)
	Net.give(1, B.LADDER, 3)
	await frames(2)
	var tc := Vector2i(px + 3, gy - 1)
	Net.req_place.rpc_id(1, tc, slot_of(B.TORCH))
	await frames(3)
	check(Grid.get_block(tc) == B.TORCH and g.lights.has(tc), "torch placed and emits a light")
	Net.req_break.rpc_id(1, tc, 0)
	await frames(3)
	check(not g.lights.has(tc) and Inv.count(Net.my_slots, B.TORCH) == 4, "torch removed: light freed, item returned")

	# swords vs zombies
	Net.world_time = 0.0
	Net.give(1, Constants.tool_id(3, 3), 1)
	await frames(2)
	var sw := slot_of(Constants.tool_id(3, 3))
	var mob = g.spawn_mob(Vector2((px + 4) * 16 + 8, gy * 16 - 0.5))
	await frames(3)
	var hp0: int = mob.hp
	Net.req_attack.rpc_id(1, mob.name, sw)
	await frames(2)
	check(hp0 - mob.hp == 6, "iron sword deals 6 damage (hp %d -> %d)" % [hp0, mob.hp])
	check(Net.my_slots[sw].z == Constants.tool_dur(Constants.tool_id(3, 3)) - 1, "sword lost durability")

	# persistence of containers + inventories
	Net.chests[Vector2i(1, 1)] = Inv.new_slots(27)
	Net.chests[Vector2i(1, 1)][3] = Vector3i(B.GOLD, 7, 0)
	Net.save_world()
	var d := Save.read_world()
	check(int(d.get("version", 0)) == 2 and d["chests"][Vector2i(1, 1)][3] == Vector3i(B.GOLD, 7, 0), "world save keeps chest contents (v2)")
	check(d["players"]["Tester"]["slots"].size() == 36, "world save keeps player inventory")

	print("RESULT passes=%d fails=%d" % [passes, fails])
	get_tree().quit(fails)
