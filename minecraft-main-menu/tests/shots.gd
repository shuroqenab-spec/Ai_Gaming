extends Node
## Real rendering + REAL input. Needs a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/shots.tscn -- /tmp/shots
const B := Constants.B
const I := Constants.I
var out := "/tmp/shots"
var fails := 0


func check(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])


func key(code: int) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = p
		Input.parse_input_event(e)
		await frames(2)


func mouse_to(p: Vector2) -> void:
	get_viewport().warp_mouse(p)
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)
	await frames(2)


func click(p: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	await mouse_to(p)
	for pr in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = button
		e.pressed = pr
		e.shift_pressed = shift
		Input.parse_input_event(e)
		await frames(2)


func cell_to_screen(c: Vector2i) -> Vector2:
	return get_viewport().get_canvas_transform() * Grid.cell_center(c)


func slot_of(id: int) -> int:
	for i in Inv.SIZE:
		if Net.my_slots[i].x == id:
			return i
	return -1


func hold(id: int) -> void:
	## Select an item the way a player would: if it sits in the backpack, swap it into the hotbar with real clicks.
	var i := slot_of(id)
	if i >= Inv.HOTBAR:
		Net.game.hud._set_inventory(true)
		await frames(3)
		var ip: InventoryPanel = Net.game.hud.inventory
		await click(ip.main_slots[i].get_global_rect().get_center())
		await click(ip.main_slots[8].get_global_rect().get_center())
		Net.game.hud._set_inventory(false)
		await frames(3)
		i = slot_of(id)
	Net.game.hud.select_slot(i)
	await frames(2)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	add_child(load("res://scenes/Main.tscn").instantiate())
	await frames(25)
	await snap("01_menu")
	Net.start_offline("Tester", false, 5)
	await frames(60)
	var g = Net.game
	var pl = g.local_player
	var px: int = Grid.to_cell(pl.position).x
	var gy: int = Grid.ground_y(px)
	for x in range(px - 6, px + 7):          # flat arena
		for y in range(gy - 6, gy):
			Net.apply_block.rpc(Vector2i(x, y), B.AIR)
		for y in range(gy, gy + 8):
			Net.apply_block.rpc(Vector2i(x, y), B.GRASS if y == gy else (B.DIRT if y < gy + 3 else B.STONE))
	pl.position = Vector2(px * 16 + 8, gy * 16 - 0.5)
	pl.velocity = Vector2.ZERO
	await frames(30)

	# --- craft through the real UI: open inventory with E, click recipe buttons
	Net.give(1, B.WOOD, 6)
	Net.give(1, B.SAND, 3)
	Net.give(1, B.COBBLE, 10)
	Net.give(1, B.IRON, 3)
	Net.give(1, I.COAL, 4)
	await frames(3)
	await key(KEY_E)
	check(g.hud.inventory.visible, "E opens the inventory")
	await frames(3)
	await snap("02_inventory_crafting")
	for pair in g.hud.inventory.craft_buttons:
		if Constants.RECIPES[pair[1]]["name"] == "Planks x4":
			var btn: Button = pair[0]
			await click(btn.get_global_rect().get_center())
	check(Inv.count(Net.my_slots, B.PLANKS) == 4, "clicking the Planks recipe button crafts planks")
	# pick up a stack with a real mouse click on a slot, then put it back
	var inv_panel: InventoryPanel = g.hud.inventory
	var s0: SlotUI = inv_panel.main_slots[0]
	await click(s0.get_global_rect().get_center())
	check(Net.my_cursor.x == B.DIRT and Net.my_cursor.y == 10, "mouse click on a slot picks up the stack onto the cursor")
	await mouse_to(Vector2(700, 300))
	await snap("03_cursor_stack")
	await click(s0.get_global_rect().get_center())
	check(Inv.is_empty(Net.my_cursor), "second click puts it back")
	await key(KEY_E)
	check(not g.hud.inventory.visible, "E closes the inventory")

	for n in ["Crafting Table", "Planks x4", "Sticks x4"]:
		Net.req_craft.rpc_id(1, Constants.recipe_index(n))
		await frames(2)
	Net.give(1, B.PLANKS, 6)
	await frames(2)
	# place the table with a REAL right click
	var tcell := Vector2i(px + 2, gy - 1)
	await hold(B.CRAFTING_TABLE)
	await click(cell_to_screen(tcell), MOUSE_BUTTON_RIGHT)
	await frames(4)
	check(Grid.get_block(tcell) == B.CRAFTING_TABLE, "real right-click places the held block")
	Net.req_craft.rpc_id(1, Constants.recipe_index("Wooden Pickaxe"))
	Net.req_craft.rpc_id(1, Constants.recipe_index("Wooden Axe"))
	await frames(3)
	check(slot_of(Constants.tool_id(0, 1)) != -1, "pickaxe crafted next to the table")

	# --- mine stone with the held pickaxe (real held mouse)
	var ps := slot_of(Constants.tool_id(0, 1))
	await hold(Constants.tool_id(0, 1))
	ps = slot_of(Constants.tool_id(0, 1))
	var scell := Vector2i(px - 2, gy + 3)
	await mouse_to(cell_to_screen(scell))
	check(Grid.get_block(scell) == B.STONE, "stone below")
	Input.action_press("p1_mine")
	await frames(110)
	Input.action_release("p1_mine")
	check(Grid.get_block(scell) == B.AIR, "stone mined with the held wooden pickaxe (real input)")
	check(Net.my_slots[ps].z < 60, "pickaxe durability decreased")
	await snap("04_hotbar_tools")

	# --- furnace + chest via real right click, smelting UI
	Net.req_craft.rpc_id(1, Constants.recipe_index("Furnace"))
	Net.give(1, B.PLANKS, 8)
	await frames(2)
	Net.req_craft.rpc_id(1, Constants.recipe_index("Chest"))
	await frames(2)
	var fcell := Vector2i(px - 3, gy - 1)
	var ccell := Vector2i(px + 4, gy - 1)
	await hold(B.FURNACE)
	await click(cell_to_screen(fcell), MOUSE_BUTTON_RIGHT)
	await hold(B.CHEST)
	await click(cell_to_screen(ccell), MOUSE_BUTTON_RIGHT)
	await frames(3)
	check(Grid.get_block(fcell) == B.FURNACE and Grid.get_block(ccell) == B.CHEST, "furnace and chest placed")
	await click(cell_to_screen(fcell), MOUSE_BUTTON_RIGHT)     # right click the furnace -> opens UI
	await frames(4)
	check(g.hud.inventory.visible and Net.container.get("kind", 0) == 2, "right-click on a furnace opens its UI")
	var ip: InventoryPanel = g.hud.inventory
	await click(ip.main_slots[slot_of(B.IRON)].get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
	await click(ip.main_slots[slot_of(I.COAL)].get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
	await frames(5)
	await snap("05_furnace_smelting")
	check(Net.furnaces[fcell]["burn"] > 0.0, "furnace is burning after shift-clicks")
	for i in 7:
		Net._tick_furnaces(1.0)
	await frames(15)
	await snap("06_furnace_output")
	check(Net.container["slots"][2].x == I.IRON_INGOT, "iron ingot waiting in the output slot")
	await key(KEY_ESCAPE)
	check(not g.hud.inventory.visible, "Esc closes the furnace UI")
	await click(cell_to_screen(ccell), MOUSE_BUTTON_RIGHT)
	await frames(4)
	var cs: Array = ip.main_slots
	var cobble_before := Inv.count(Net.my_slots, B.COBBLE)
	await click(cs[slot_of(B.COBBLE)].get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
	await frames(3)
	await snap("07_chest")
	check(Inv.count(Net.container["slots"], B.COBBLE) == cobble_before and cobble_before > 0, "shift-click stores cobblestone in the chest")
	await key(KEY_ESCAPE)

	# --- night, torches in a cave
	Net.world_time = 0.0
	Net.give(1, B.TORCH, 6)
	await frames(2)
	await hold(B.TORCH)
	for c in [Vector2i(px - 1, gy - 1), Vector2i(px + 1, gy - 2), Vector2i(px - 5, gy - 1)]:
		Net.req_place.rpc_id(1, c, g.selected_slot)
		await frames(2)
	await frames(30)
	await snap("08_night_torches")
	check(g.lights.size() >= 2, "torches emit lights at night")
	# zombie + sword
	Net.give(1, Constants.tool_id(3, 2), 1)
	await frames(2)
	await hold(Constants.tool_id(3, 2))
	g.spawn_mob(Vector2((px + 5) * 16 + 8, gy * 16 - 0.5))
	await frames(40)
	await snap("09_zombie_sword")
	# death screen + respawn
	pl.take_damage(999, "was slain by a test")
	await frames(25)
	await snap("10_game_over")
	check(pl.dead, "game over appears")
	g.respawn_local()
	g.hud.over_overlay.visible = false
	g.hud._refresh_ui_open()
	await frames(3)
	check(not pl.dead and pl.health > 0, "respawn")
	print("RESULT fails=", fails)
	get_tree().quit(fails)
