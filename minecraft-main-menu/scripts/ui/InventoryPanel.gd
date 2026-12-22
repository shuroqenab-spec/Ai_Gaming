class_name InventoryPanel
extends PanelContainer
## Minecraft-style inventory: 9x3 main grid + hotbar row, trash, crafting list (inventory / crafting table),
## chest (27 slots) or furnace (input, fuel, output + progress). Every click is sent to the host
## (Net.req_click), which owns the real inventory and cursor stack.

var title: Label
var tool_label: Label
var main_slots: Array[SlotUI] = []     # 36 entries: index = inventory slot
var cont_slots: Array[SlotUI] = []
var cont_box: VBoxContainer
var chest_grid: GridContainer
var furnace_box: HBoxContainer
var flame: ProgressBar
var arrow: ProgressBar
var craft_col: VBoxContainer
var craft_buttons: Array = []          # [Button, recipe index]
var hint: Label
var furn_slots: Array = []


func _ready() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	title = UITheme.label("Inventory", 24, Constants.C_GOLD)
	root.add_child(title)
	tool_label = UITheme.label("", 14, Constants.C_ACCENT)
	root.add_child(tool_label)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	root.add_child(h)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	h.add_child(left)
	cont_box = VBoxContainer.new()
	left.add_child(cont_box)
	chest_grid = GridContainer.new()
	chest_grid.columns = 9
	_tight(chest_grid)
	for i in 27:
		cont_slots.append(_slot(chest_grid, 1, i))
	cont_box.add_child(chest_grid)
	furnace_box = HBoxContainer.new()
	furnace_box.add_theme_constant_override("separation", 14)
	var fl := VBoxContainer.new()
	var s_in := _slot(fl, 1, 0)
	flame = ProgressBar.new()
	flame.custom_minimum_size = Vector2(44, 10)
	flame.show_percentage = false
	flame.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	fl.add_child(flame)
	var s_fuel := _slot(fl, 1, 1)
	furnace_box.add_child(fl)
	arrow = ProgressBar.new()
	arrow.custom_minimum_size = Vector2(70, 14)
	arrow.show_percentage = false
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	furnace_box.add_child(arrow)
	var s_out := _slot(furnace_box, 1, 2)
	furn_slots = [s_in, s_fuel, s_out]
	cont_box.add_child(furnace_box)
	hint = UITheme.label("", 12, Constants.C_MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(400, 0)
	cont_box.add_child(hint)

	left.add_child(UITheme.label("Backpack", 14, Constants.C_MUTED))
	var main_grid := GridContainer.new()
	main_grid.columns = 9
	_tight(main_grid)
	main_slots.resize(Inv.SIZE)
	for i in range(Inv.HOTBAR, Inv.SIZE):
		main_slots[i] = _slot(main_grid, 0, i)
	left.add_child(main_grid)
	var hot_grid := GridContainer.new()
	hot_grid.columns = 9
	_tight(hot_grid)
	for i in Inv.HOTBAR:
		main_slots[i] = _slot(hot_grid, 0, i)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	left.add_child(gap)
	left.add_child(hot_grid)
	var bottom := HBoxContainer.new()
	var trash := SlotUI.new()
	trash.clicked.connect(func(b, s): Net.req_click.rpc_id(1, 2, 0, b, s))
	trash.tooltip_text = "Trash: click with an item on the cursor to destroy it"
	trash.custom_minimum_size = Vector2(44, 44)
	trash.set_meta("trash", true)
	bottom.add_child(trash)
	var tl := UITheme.label("<- Trash.  Left click: pick up / place.  Right click: half / one.  Shift+click: quick move.", 12, Constants.C_MUTED)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(360, 0)
	bottom.add_child(tl)
	left.add_child(bottom)

	craft_col = VBoxContainer.new()
	h.add_child(craft_col)
	craft_col.add_child(UITheme.label("Crafting", 16, Constants.C_MUTED))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	craft_col.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var last_cat := ""
	for i in Constants.RECIPES.size():
		var r: Dictionary = Constants.RECIPES[i]
		if r["cat"] != last_cat:
			last_cat = r["cat"]
			list.add_child(UITheme.label(last_cat, 14, Constants.C_GOLD))
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = TileFactory.icon(r["out"])
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 28)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func():
			Net.req_craft.rpc_id(1, i)
			Sfx.play("click", false))
		list.add_child(b)
		craft_buttons.append([b, i])
	root.add_child(UITheme.label("E / Esc: close", 12, Constants.C_MUTED))
	Net.inventory_changed.connect(refresh)
	Net.container_changed.connect(refresh)
	refresh()


func _tight(g: GridContainer) -> void:
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)


func _slot(parent: Control, kind: int, idx: int) -> SlotUI:
	var s := SlotUI.new()
	s.clicked.connect(func(button: int, shift: bool): Net.req_click.rpc_id(1, kind, idx, button, shift))
	parent.add_child(s)
	return s


func refresh() -> void:
	if not is_inside_tree():
		return
	for i in Inv.SIZE:
		main_slots[i].set_item(Net.my_slots[i])
		main_slots[i].set_selected(i == (Net.game.selected_slot if Net.game else 0) and i < Inv.HOTBAR)
	var held := Net.held_item()
	tool_label.text = "In hand: %s" % (Constants.item_name(held.x) if not Inv.is_empty(held) else "nothing")
	var c: Dictionary = Net.container
	var kind: int = c.get("kind", 0)
	cont_box.visible = kind != 0
	craft_col.visible = kind == 0
	chest_grid.visible = kind == 1
	furnace_box.visible = kind == 2
	hint.visible = kind == 2
	title.text = "Chest" if kind == 1 else ("Furnace" if kind == 2 else "Inventory & Crafting")
	if kind == 1:
		for i in 27:
			cont_slots[i].set_item(c["slots"][i])
	elif kind == 2:
		var sl: Array = c["slots"]
		for i in 3:
			furn_slots[i].set_item(sl[i])
		flame.max_value = maxf(c["burn_max"], 0.01)
		flame.value = c["burn"]
		arrow.max_value = Constants.SMELT_TIME
		arrow.value = c["prog"]
		hint.text = "Smelts: Iron Ore, Gold Ore, Sand, Cobblestone, Wood.\nFuel: Coal, Charcoal, Wood, Planks, Sticks."
	# crafting buttons
	var table := Net.table_near()
	for pair in craft_buttons:
		var r: Dictionary = Constants.RECIPES[pair[1]]
		var ok := true
		var parts := []
		for item in r["in"]:
			var have := 0
			for s in Net.my_slots:
				if s.x == item:
					have += s.y
			parts.append("%d %s" % [r["in"][item], Constants.item_name(item)])
			if have < r["in"][item]:
				ok = false
		var needs_table: bool = r["station"] == "table" and not table
		var b: Button = pair[0]
		b.text = "%s\n%s%s" % [r["name"], ", ".join(parts), "  (needs table)" if needs_table else ""]
		b.disabled = not ok or needs_table
		b.tooltip_text = "Needs a crafting table within 5 blocks" if needs_table else ""
