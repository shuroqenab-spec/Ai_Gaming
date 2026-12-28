class_name HUD
extends CanvasLayer
## In-game UI: hearts, hotbar, clock, chat/AI panel, inventory, players list, pause, game over.

const HEART := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]

var game
var root: Control
var hearts: Control
var hotbar: HBoxContainer
var toast_label: Label
var debug_label: Label
var info_label: Label
var players_panel: PanelContainer
var players_list: VBoxContainer
var chat: ChatPanel
var inventory: InventoryPanel
var pause_overlay: Control
var pause_menu: PanelContainer
var settings_panel: SettingsPanel
var pause_stats: Label
var over_overlay: Control
var over_label: Label
var over_stats: Label
var hotbar_slots: Array[SlotUI] = []
var cursor_ui: SlotUI
var item_name_label: Label
var _name_tween: Tween
var block_ctrls: Array[Control] = []
var _last_health := -1
var _toast_tween: Tween
var _recording := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.make()
	add_child(root)
	UITheme.fill(root)
	_build_hearts()
	_build_hotbar()
	_build_info()
	_build_chat()
	_build_inventory()
	_build_players()
	_build_pause()
	_build_game_over()
	Net.inventory_changed.connect(_on_inventory_changed)
	Net.container_changed.connect(_on_container_changed)
	Net.toast.connect(show_toast)
	chat.ai_select.connect(select_by_name)
	_on_inventory_changed()
	show_toast("Welcome! Punch a tree (hold left click), then press E to craft planks and a crafting table.")


# ---------------------------------------------------------------------------------- building
func _build_hearts() -> void:
	hearts = Control.new()
	hearts.position = Vector2(16, 14)
	hearts.custom_minimum_size = Vector2(200, 16)
	hearts.size = Vector2(200, 16)
	hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hearts.draw.connect(_draw_hearts)
	root.add_child(hearts)


func _draw_hearts() -> void:
	var hp: int = game.local_player.health if game.local_player else Constants.MAX_HEALTH
	for i in 10:
		var o := Vector2(i * 20, 0)
		var val := hp - i * 2
		var col := Color("e8312a") if val >= 2 else (Color("e8a02a") if val == 1 else Color(0.2, 0.2, 0.25))
		for y in HEART.size():
			for x in 7:
				if HEART[y][x] == "1":
					hearts.draw_rect(Rect2(o + Vector2(x * 2.5, y * 2.5), Vector2(2.5, 2.5)), col)
		hearts.draw_rect(Rect2(o + Vector2(2.5, 2.5), Vector2(2.5, 2.5)), Color(1, 1, 1, 0.5) if val > 0 else Color(0, 0, 0, 0))


func _build_hotbar() -> void:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_name_label = UITheme.label("", 16, Constants.C_GOLD)
	item_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_name_label.modulate.a = 0.0
	col.add_child(item_name_label)
	hotbar = HBoxContainer.new()
	hotbar.add_theme_constant_override("separation", 3)
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(hotbar)
	for i in Inv.HOTBAR:
		var s := SlotUI.new()
		s.interactive = false
		hotbar.add_child(s)
		hotbar_slots.append(s)
	root.add_child(col)
	UITheme.place(col, Control.PRESET_CENTER_BOTTOM, 10)
	block_ctrls.append(hotbar)
	cursor_ui = SlotUI.new()
	cursor_ui.interactive = false
	cursor_ui.plain = true
	cursor_ui.custom_minimum_size = Vector2(40, 40)
	cursor_ui.size = Vector2(40, 40)
	cursor_ui.z_index = 100
	cursor_ui.visible = false
	root.add_child(cursor_ui)


func _build_info() -> void:
	info_label = UITheme.label("", 16)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(info_label)
	UITheme.place(info_label, Control.PRESET_TOP_RIGHT, 14)
	debug_label = UITheme.label("", 13, Constants.C_MUTED)
	debug_label.position = Vector2(16, 44)
	debug_label.visible = false
	root.add_child(debug_label)
	toast_label = UITheme.label("", 18, Constants.C_GOLD)
	toast_label.modulate.a = 0.0
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_label)
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast_label.offset_top = 56
	toast_label.offset_bottom = 90


func _build_chat() -> void:
	chat = ChatPanel.new()
	root.add_child(chat)
	UITheme.place(chat, Control.PRESET_BOTTOM_LEFT, 12)
	chat.offset_bottom = -70
	chat.opened.connect(_refresh_ui_open)
	chat.closed.connect(_refresh_ui_open)
	block_ctrls.append(chat)


func _build_inventory() -> void:
	inventory = InventoryPanel.new()
	inventory.visible = false
	root.add_child(inventory)
	UITheme.place(inventory, Control.PRESET_CENTER)
	block_ctrls.append(inventory)


func _build_players() -> void:
	players_panel = PanelContainer.new()
	players_panel.visible = false
	players_list = VBoxContainer.new()
	players_panel.add_child(players_list)
	root.add_child(players_panel)
	UITheme.place(players_panel, Control.PRESET_CENTER_TOP)
	players_panel.offset_top = 90
	players_panel.offset_bottom = 120


func _overlay() -> Control:
	var o := ColorRect.new()
	o.color = Color(0, 0, 0, 0.6)
	o.visible = false
	root.add_child(o)
	UITheme.fill(o)
	return o


func _centered(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(300, 0)
	p.add_child(v)
	parent.add_child(p)
	UITheme.place(p, Control.PRESET_CENTER)
	v.set_meta("panel", p)
	return v


func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func():
		Sfx.play("click", false)
		cb.call())
	parent.add_child(b)
	return b


func _build_pause() -> void:
	pause_overlay = _overlay()
	var v := _centered(pause_overlay)
	pause_menu = v.get_meta("panel")
	var t := UITheme.label("Paused", 30, Constants.C_GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	pause_stats = UITheme.label("", 14, Constants.C_MUTED)
	pause_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pause_stats)
	_btn(v, "Resume", _resume)
	_btn(v, "Settings", func():
		pause_menu.visible = false
		settings_panel.visible = true)
	_btn(v, "Save World", func():
		if multiplayer.is_server():
			Net.save_world()
			show_toast("World saved")
		else:
			show_toast("Only the host can save the world."))
	_btn(v, "Quit to Menu", func():
		get_tree().paused = false
		game.quit_requested.emit())
	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	settings_panel.closed.connect(func():
		settings_panel.visible = false
		pause_menu.visible = true)
	pause_overlay.add_child(settings_panel)
	UITheme.place(settings_panel, Control.PRESET_CENTER)


func _build_game_over() -> void:
	over_overlay = _overlay()
	over_overlay.color = Color(0.45, 0.02, 0.02, 0.65)
	var v := _centered(over_overlay)
	var t := UITheme.label("YOU DIED", 40, Constants.C_DANGER)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	over_label = UITheme.label("", 16)
	over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(over_label)
	over_stats = UITheme.label("", 14, Constants.C_MUTED)
	over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(over_stats)
	_btn(v, "Respawn", func():
		game.respawn_local()
		over_overlay.visible = false
		_refresh_ui_open())
	_btn(v, "Quit to Menu", func(): game.quit_requested.emit())


# ---------------------------------------------------------------------------------- state
func _refresh_ui_open() -> void:
	game.ui_open = chat.is_open or inventory.visible or pause_overlay.visible or over_overlay.visible


func mouse_over_ui() -> bool:
	var mp := get_viewport().get_mouse_position()
	for c in block_ctrls:
		if c == chat and not chat.is_open:
			continue
		if c.is_visible_in_tree() and c.get_global_rect().has_point(mp):
			return true
	return false


func _stats_text() -> String:
	var s: Dictionary = Net.stats
	return "Mined %d   Placed %d   Crafted %d   Deaths %d   Time %d:%02d" % [
		s["mined"], s["placed"], s["crafted"], s["deaths"], int(s["time"]) / 60, int(s["time"]) % 60]


func show_game_over(cause: String) -> void:
	over_label.text = "You %s" % cause
	over_stats.text = _stats_text()
	over_overlay.visible = true
	over_overlay.modulate.a = 0.0
	over_overlay.create_tween().tween_property(over_overlay, "modulate:a", 1.0, 0.5)
	chat.close()
	if inventory.visible:
		Net.req_close.rpc_id(1)
		Net.container = {}
		inventory.visible = false
	_refresh_ui_open()


func _resume() -> void:
	pause_overlay.visible = false
	get_tree().paused = false
	_refresh_ui_open()


func _toggle_pause() -> void:
	if pause_overlay.visible:
		_resume()
		return
	pause_stats.text = _stats_text()
	pause_menu.visible = true
	settings_panel.visible = false
	pause_overlay.visible = true
	get_tree().paused = not Net.is_online      # real pause only offline; multiplayer keeps running
	_refresh_ui_open()


func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------------------------- hotbar
func _on_inventory_changed() -> void:
	for i in Inv.HOTBAR:
		hotbar_slots[i].set_item(Net.my_slots[i])
		hotbar_slots[i].set_selected(i == game.selected_slot)
	cursor_ui.set_item(Net.my_cursor)
	cursor_ui.visible = not Inv.is_empty(Net.my_cursor)


func select_slot(i: int, announce := true) -> void:
	game.selected_slot = wrapi(i, 0, Inv.HOTBAR)
	Sfx.play("tick", false)
	_on_inventory_changed()
	inventory.refresh()
	if announce:
		var s: Vector3i = Net.my_slots[game.selected_slot]
		if not Inv.is_empty(s):
			item_name_label.text = Constants.item_name(s.x)
			item_name_label.modulate.a = 1.0
			if _name_tween:
				_name_tween.kill()
			_name_tween = create_tween()
			_name_tween.tween_interval(1.4)
			_name_tween.tween_property(item_name_label, "modulate:a", 0.0, 0.5)


func select_by_name(bname: String) -> void:
	var key := bname.to_lower().get_slice(" ", 0)
	for i in Inv.HOTBAR:
		var s: Vector3i = Net.my_slots[i]
		if not Inv.is_empty(s) and Constants.item_name(s.x).to_lower().begins_with(key):
			select_slot(i)
			show_toast("Golem suggests: %s" % Constants.item_name(s.x))
			return


func _on_container_changed() -> void:
	var open: bool = not Net.container.is_empty()
	if open and not inventory.visible:
		_set_inventory(true)
	elif not open and inventory.visible and inventory.title.text != "Inventory & Crafting":
		_set_inventory(false)       # container was destroyed / out of reach


func _set_inventory(on: bool) -> void:
	if on == inventory.visible:
		return
	if not on:
		if not Inv.is_empty(Net.my_cursor) and not Inv.can_add(Net.my_slots, Net.my_cursor.x, Net.my_cursor.y):
			show_toast("No room for the held item - put it down first!")
			Sfx.play("error")
			return
		Net.req_close.rpc_id(1)
		Net.container = {}
	inventory.visible = on
	if on:
		inventory.refresh()
		UITheme.pop(inventory, 1.04)
	Sfx.play("click", false)
	_refresh_ui_open()


# ---------------------------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("p1_pause"):
		if over_overlay.visible:
			return
		if pause_overlay.visible:
			if settings_panel.visible:
				settings_panel.visible = false
				pause_menu.visible = true
			else:
				_resume()
		elif chat.is_open:
			chat.close()
		elif inventory.visible:
			_toggle_inventory()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if game.ui_open and not inventory.visible:
		return
	if event.is_action_pressed("p1_inventory"):
		_toggle_inventory()
	elif event.is_action_pressed("p1_chat") and not inventory.visible:
		chat.open(0)
		_refresh_ui_open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("p1_ai") and not inventory.visible:
		chat.open(1)
		_refresh_ui_open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("p1_debug"):
		debug_label.visible = not debug_label.visible
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		select_slot(event.keycode - KEY_1)
	elif event is InputEventMouseButton and event.pressed and not inventory.visible:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.ctrl_pressed:
				Save.set_s("zoom", clampf(float(Save.get_s("zoom")) + 0.25, 2.0, 5.0), false)
			else:
				select_slot(game.selected_slot - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.ctrl_pressed:
				Save.set_s("zoom", clampf(float(Save.get_s("zoom")) - 0.25, 2.0, 5.0), false)
			else:
				select_slot(game.selected_slot + 1)
	# push-to-talk
	if bool(Save.get_s("voice")) and event.is_action_pressed("p1_voice") and not _recording and not chat.is_open:
		if AIService.start_recording():
			_recording = true
			show_toast("Listening... release V to send")
	elif event.is_action_released("p1_voice") and _recording:
		_recording = false
		AIService.stop_recording_and_transcribe()


func _toggle_inventory() -> void:
	_set_inventory(not inventory.visible)


func open_crafting() -> void:
	_set_inventory(true)


func _held_name() -> String:
	var s := Net.held_item()
	return Constants.item_name(s.x) if not Inv.is_empty(s) else "Empty hand"


func _process(_d: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if cursor_ui.visible:
		cursor_ui.position = get_viewport().get_mouse_position() + Vector2(10, 10)
	var p = game.local_player
	if p and p.health != _last_health:
		_last_health = p.health
		hearts.queue_redraw()
	var t: float = Net.world_time / Constants.DAY_LENGTH
	var mins := int(fposmod(t * 24.0 + 6.0, 24.0) * 60.0)
	info_label.text = "%02d:%02d   %s\n%s" % [mins / 60, mins % 60, _held_name(),
		("Online: %d player(s)" % Net.players.size()) if Net.is_online else "Singleplayer"]
	players_panel.visible = Input.is_action_pressed("p1_players") and not game.ui_open
	if players_panel.visible:
		for c in players_list.get_children():
			c.queue_free()
		players_list.add_child(UITheme.label("Players", 18, Constants.C_GOLD))
		for id in Net.players:
			var l := UITheme.label("%s%s" % [Net.players[id]["name"], "  (host)" if id == 1 else ""], 15)
			players_list.add_child(l)
	if debug_label.visible and p:
		var c := Grid.to_cell(p.position)
		debug_label.text = "FPS %d  cell %s  depth %d\nvel %s  floor %s  water %s\nbackend: %s  peer id %d" % [
			Engine.get_frames_per_second(), c, Grid.depth_at(p.position), p.velocity.round(), p.on_floor,
			p.in_water, AIService.backend_name(), multiplayer.get_unique_id()]
