extends Control
## Ashlar's standalone, event-driven Role 1 interface prototype.
## The demo simulates UI transitions only; gameplay, networking and NPC replies remain external.

signal play_local_requested
signal host_requested(settings: Dictionary)
signal join_requested(settings: Dictionary)
signal match_start_requested
signal ready_toggled(is_ready: bool)
signal leave_session_requested
signal retry_connection_requested
signal respawn_requested
signal dialogue_opened(npc_id: String)
signal npc_message_requested(npc_id: String, message: String)
signal settings_apply_requested(values: Dictionary)
signal ui_event(event_name: String, payload: Dictionary)

const ASHLAR_THEME: Theme = preload("res://assets/theme/ashlar_theme.tres")
const ASHLAR_TILE_SET: TileSet = preload("res://assets/tiles/ashlar_world_tileset.tres")
const ICON_ATLAS: Texture2D = preload("res://assets/icons/ashlar_icons.svg")
const BLOCK_ATLAS: Texture2D = preload("res://assets/tiles/ashlar_blocks.svg")

const C_CANVAS := Color("#101412")
const C_PANEL := Color("#1C2320")
const C_INSET := Color("#141917")
const C_RAISED := Color("#26302B")
const C_PRIMARY := Color("#2C6B3A")
const C_ACCENT := Color("#C4A15A")
const C_ACCENT_TEXT := Color("#E2D2A0")
const C_DANGER := Color("#8E3A3A")
const C_SUCCESS := Color("#6F9A62")
const C_TEXT := Color("#F2F4F0")
const C_SECONDARY_TEXT := Color("#B7C0B8")
const C_TERTIARY := Color("#8B978F")
const C_BORDER := Color("#3A443C")
const C_DISABLED := Color("#667068")

@export var ui_demo_mode := true
@export_range(0.2, 3.0, 0.1) var demo_transition_seconds := 1.0

@onready var screen_layer: Control = $UILayer/ScreenLayer
@onready var pixel_backdrop: Control = $BackgroundLayer/PixelBackdrop
@onready var game_world: Node2D = $GameWorld
@onready var world = $GameWorld/World
var current_screen := ""
var settings_return_screen := "main_menu"
var loading_return_screen := "main_menu"
var loading_action := ""
var confirmation_action := ""
var confirmation_return_screen := "main_menu"
var session_role := "host"
var session_name := "Greenhill"
var player_ready := false
var selected_hotbar_slot := 0
const HOTBAR_BLOCK_TYPES := [1, 5, 3, 4, 6, 7, 8, 2, 0]
var current_npc_id := "guide"
var settings := {
	"master_volume": 0.72,
	"music_enabled": true,
	"ui_sounds_enabled": true,
	"ui_scale": 1.0,
	"fullscreen": false,
	"reduced_motion": false,
}
var settings_snapshot: Dictionary = {}
var map_viewport: SubViewport
var loading_tween: Tween
var ambience_player: AudioStreamPlayer
var click_player: AudioStreamPlayer
var pending_message_label: Label
var chat_log: VBoxContainer
var ai_bridge: Node
var ai_input: LineEdit
var main_menu_compact := false
var lobby_compact := false
var settings_compact := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	theme = ASHLAR_THEME
	screen_layer.theme = ASHLAR_THEME

	_load_settings()
	_build_audio_feedback()
	ai_bridge = preload("res://scripts/ai/Role4Bridge.gd").new()
	add_child(ai_bridge)

	world.get_node("Inventory").inventory_changed.connect(
		_on_inventory_changed
	)

	print("Inventory connected successfully")

	_show_main_menu()

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	get_viewport().size_changed.connect(
		_on_viewport_size_changed
	)
func _on_viewport_size_changed() -> void:
	var next_main_compact := get_viewport_rect().size.x < 1000.0
	if current_screen == "main_menu" and next_main_compact != main_menu_compact:
		_show_main_menu()
	var next_lobby_compact := get_viewport_rect().size.x < 900.0
	if current_screen == "lobby" and next_lobby_compact != lobby_compact:
		_show_lobby()
	var next_settings_compact := get_viewport_rect().size.x < 760.0
	if current_screen == "settings" and next_settings_compact != settings_compact:
		_open_settings(settings_return_screen, true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_handle_back()
			get_viewport().set_input_as_handled()
		elif current_screen == "gameplay" and event.keycode >= KEY_1 and event.keycode <= KEY_9:
			selected_hotbar_slot = event.keycode - KEY_1
			_update_hotbar_selection()
		elif current_screen == "gameplay" and event.keycode in [KEY_E, KEY_T]:
			_open_npc_chat("guide")
			get_viewport().set_input_as_handled()

func _handle_back() -> void:
	if _has_overlay():
		if current_screen == "confirm":
			_close_overlay()
		elif current_screen == "loading":
			_cancel_loading()
		else:
			_close_overlay()
		return
	match current_screen:
		"main_menu": _open_confirmation("Quit Ashlar?", "You will leave the application.", "Quit", "Cancel", "quit")
		"multiplayer_menu": _show_main_menu()
		"host_game", "join_game": _show_multiplayer_menu()
		"lobby": _open_confirmation("Leave the lobby?", "Your session will be closed.", "Leave", "Stay", "leave_lobby")
		"gameplay": _show_pause_menu()
		"pause_menu": _show_gameplay()
		"settings": _leave_settings()
		"npc_chat": _close_npc_chat()
		"game_over": _open_confirmation("Return to the main menu?", "Your current session will end.", "Leave", "Stay", "return_main")
		_: _show_main_menu()

func _has_overlay() -> bool:
	return current_screen in ["loading", "confirm", "error", "disconnected"]

func _clear_screen() -> void:
	for child in screen_layer.get_children():
		child.queue_free()
	if is_instance_valid(loading_tween):
		loading_tween.kill()
	loading_tween = null

func _set_screen(name: String, dim_world := true) -> void:
	_clear_screen()
	current_screen = name
	_sync_game_state(name)
	
	var in_world := name in ["gameplay", "pause_menu", "npc_chat"]

	game_world.visible = in_world

	game_world.process_mode = (
		Node.PROCESS_MODE_INHERIT
		if name == "gameplay"
		else Node.PROCESS_MODE_DISABLED
	)

	if pixel_backdrop:
		pixel_backdrop.visible = true
		pixel_backdrop.set("show_demo_ground", not in_world)

	if name == "gameplay":
		var world_tint := ColorRect.new()
		world_tint.color = Color(0.03, 0.05, 0.04, 0.04)
		world_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		world_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen_layer.add_child(world_tint)

	elif dim_world:
		var scrim := ColorRect.new()
		scrim.color = Color("#0709089E")
		scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		screen_layer.add_child(scrim)

	call_deferred("_focus_first_control")
func _focus_first_control() -> void:
	for node in screen_layer.find_children("*", "Control", true, false):
		if node is Button and not (node as Button).disabled and node.focus_mode != Control.FOCUS_NONE:
			(node as Button).grab_focus()
			return
		if node is LineEdit and (node as LineEdit).editable:
			(node as LineEdit).grab_focus()
			return

func _center_panel(title: String, subtitle: String, width: float = 520.0) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 24
	center.offset_right = -24
	center.offset_top = 20
	center.offset_bottom = -20
	screen_layer.add_child(center)
	var panel := PanelContainer.new()
	var available_width := maxf(320.0, get_viewport_rect().size.x - 48.0)
	panel.custom_minimum_size = Vector2(minf(width, available_width), 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	var title_label := Label.new()
	title_label.text = title
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	content.add_child(title_label)
	if not subtitle.is_empty():
		var sub := Label.new()
		sub.text = subtitle
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_color_override("font_color", C_SECONDARY_TEXT)
		sub.add_theme_font_size_override("font_size", 13)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(sub)
		_add_rule(content)
	return content

func _main_menu_content() -> void:
	_set_screen("main_menu")
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 24
	center.offset_right = -24
	center.offset_top = 20
	center.offset_bottom = -20
	screen_layer.add_child(center)
	var viewport_width := get_viewport_rect().size.x
	var compact := viewport_width < 1000.0
	main_menu_compact = compact
	var row: BoxContainer = VBoxContainer.new() if compact else HBoxContainer.new()
	row.custom_minimum_size = Vector2(minf(920.0, maxf(320.0, viewport_width - 48.0)), 0)
	row.add_theme_constant_override("separation", 16 if compact else 40)
	center.add_child(row)
	var hero := VBoxContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_theme_constant_override("separation", 10)
	row.add_child(hero)
	var mark := Label.new()
	mark.text = "ASHLAR"
	mark.add_theme_font_size_override("font_size", 42 if viewport_width < 720.0 else 56)
	mark.add_theme_color_override("font_color", C_TEXT)
	mark.add_theme_constant_override("outline_size", 4)
	mark.add_theme_color_override("font_outline_color", Color("#0C100E"))
	hero.add_child(mark)
	var strap := Label.new()
	strap.text = "BUILD  /  EXPLORE  /  CREATE"
	strap.add_theme_font_size_override("font_size", 16)
	strap.add_theme_color_override("font_color", C_ACCENT_TEXT)
	hero.add_child(strap)
	var description := Label.new()
	description.text = "A world shaped one block at a time.\nGather friends. Make something yours."
	description.add_theme_font_size_override("font_size", 16)
	description.add_theme_color_override("font_color", C_SECONDARY_TEXT)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero.add_child(description)
	var menu_panel := PanelContainer.new()
	menu_panel.custom_minimum_size = Vector2(minf(360.0, maxf(280.0, viewport_width - 48.0)), 0)
	row.add_child(menu_panel)
	var menu_margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		menu_margin.add_theme_constant_override(side, 16)
	menu_panel.add_child(menu_margin)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 8)
	menu_margin.add_child(menu)
	_add_button(menu, "Play Solo", Callable(self, "_start_local_world"), "primary", 0)
	_add_button(menu, "Multiplayer", Callable(self, "_show_multiplayer_menu"), "secondary", 1)
	_add_button(menu, "Settings", Callable(self, "_open_settings").bind("main_menu"), "secondary", 2)
	_add_button(menu, "Exit", Callable(self, "_open_confirmation").bind("Quit Ashlar?", "You will leave the application.", "Quit", "Cancel", "quit"), "ghost", 7)
	var footer := Label.new()
	footer.text = "ASHLAR UI PREVIEW     •     BUILD 0.1.0"
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", C_TERTIARY)
	menu.add_child(footer)

func _show_main_menu() -> void:
	_main_menu_content()

func _show_multiplayer_menu() -> void:
	_set_screen("multiplayer_menu")
	var body := _center_panel("MULTIPLAYER", "CHOOSE HOW YOU WANT TO PLAY", 480)
	_add_button(body, "Host a World", Callable(self, "_show_host_form"), "primary", 4)
	_add_button(body, "Join a World", Callable(self, "_show_join_form"), "secondary", 1)
	_add_button(body, "Back", Callable(self, "_show_main_menu"), "ghost")
	_add_caption(body, "Online services connect through the multiplayer role.")

func _show_host_form() -> void:
	_set_screen("host_game")
	var body := _center_panel("HOST GAME", "CREATE A WORLD FOR YOUR FRIENDS", 520)
	_add_label(body, "WORLD NAME", 13, C_SECONDARY_TEXT)
	var world_name := _line_edit("Greenhill", "World name")
	body.add_child(world_name)
	_add_label(body, "MAX PLAYERS", 13, C_SECONDARY_TEXT)
	var max_players := SpinBox.new()
	max_players.min_value = 2
	max_players.max_value = 16
	max_players.value = 8
	max_players.custom_minimum_size.y = 40
	body.add_child(max_players)
	_add_label(body, "PORT", 13, C_SECONDARY_TEXT)
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = 27015
	port.custom_minimum_size.y = 40
	body.add_child(port)
	_add_button(body, "Host World", func():
		var world := world_name.text.strip_edges()
		if world.is_empty():
			world_name.grab_focus()
			return
		var payload := {"world_name": world, "max_players": int(max_players.value), "port": int(port.value)}
		session_name = world
		host_requested.emit(payload)
		_begin_loading("Starting host world…", "host", "host_game")
	, "primary", 4)
	_add_button(body, "Back", Callable(self, "_show_multiplayer_menu"), "ghost")
	_add_caption(body, "World name is required. Your other settings are preserved when you go back.")

func _show_join_form() -> void:
	_set_screen("join_game")
	var body := _center_panel("JOIN GAME", "ENTER THE WORLD DETAILS", 520)
	_add_label(body, "SERVER ADDRESS", 13, C_SECONDARY_TEXT)
	var address := _line_edit("", "example.world.net")
	address.text = "127.0.0.1"
	body.add_child(address)
	_add_label(body, "PORT", 13, C_SECONDARY_TEXT)
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = 27015
	port.custom_minimum_size.y = 40
	body.add_child(port)
	_add_label(body, "JOIN CODE  (OPTIONAL)", 13, C_SECONDARY_TEXT)
	var code := _line_edit("", "Private code")
	code.secret = true
	body.add_child(code)
	_add_button(body, "Join World", func():
		if address.text.strip_edges().is_empty():
			address.grab_focus()
			return
		var payload := {"address": address.text.strip_edges(), "port": int(port.value), "code": code.text}
		join_requested.emit(payload)
		_begin_loading("Connecting to world…", "join", "join_game")
	, "primary", 1)
	_add_button(body, "Back", Callable(self, "_show_multiplayer_menu"), "ghost")
	_add_caption(body, "Your address and code stay in this form if you go back.")

func _show_lobby() -> void:
	_set_screen("lobby")
	var body := _center_panel(session_name.to_upper(), "SESSION LOBBY     /     " + ("HOST" if session_role == "host" else "GUEST"), 920)
	lobby_compact = get_viewport_rect().size.x < 900.0
	var columns: BoxContainer = VBoxContainer.new() if lobby_compact else HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	body.add_child(columns)
	var map_column := VBoxContainer.new()
	map_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_column.add_theme_constant_override("separation", 8)
	columns.add_child(map_column)
	_add_label(map_column, "WORLD OVERVIEW", 14, C_ACCENT_TEXT)
	var map_panel := PanelContainer.new()
	map_panel.custom_minimum_size = Vector2(360, 208)
	map_panel.add_theme_stylebox_override("panel", _style_box(C_INSET, C_BORDER, 1, 0))
	map_column.add_child(map_panel)
	var map_container := SubViewportContainer.new()
	map_container.stretch = true
	map_container.custom_minimum_size = Vector2(352, 200)
	map_panel.add_child(map_container)
	map_viewport = SubViewport.new()
	map_viewport.size = Vector2i(352, 200)
	map_viewport.transparent_bg = true
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	map_container.add_child(map_viewport)
	var map := TileMapLayer.new()
	map.name = "AshlarBlockMapPreview"
	map.tile_set = ASHLAR_TILE_SET
	map.position = Vector2(40, 20)
	map.scale = Vector2(1.35, 1.35)
	map_viewport.add_child(map)
	var terrain_map := [
		[7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7],
		[7, 0, 0, 0, 0, 0, 6, 6, 6, 0, 0, 7],
		[7, 0, 0, 0, 1, 0, 6, 6, 0, 0, 0, 7],
		[7, 0, 2, 0, 1, 0, 0, 0, 0, 4, 4, 7],
		[7, 0, 2, 0, 0, 0, 0, 3, 3, 4, 4, 7],
		[7, 0, 0, 0, 0, 5, 5, 0, 0, 0, 0, 7],
		[7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7],
	]
	for y in range(terrain_map.size()):
		for x in range(terrain_map[y].size()):
			map.set_cell(Vector2i(x, y), 0, Vector2i(terrain_map[y][x], 0))
	_add_caption(map_column, "Forest edge     •     Temperate biome     •     World seed hidden")
	var player_column := VBoxContainer.new()
	player_column.custom_minimum_size.x = 260
	player_column.add_theme_constant_override("separation", 8)
	columns.add_child(player_column)
	_add_label(player_column, "PLAYERS  2 / 8", 14, C_ACCENT_TEXT)
	_add_player_row(player_column, "You", session_role.to_upper(), C_SUCCESS)
	_add_player_row(player_column, "MossyMason", "CONNECTED", C_SUCCESS)
	_add_player_row(player_column, "Open slot", "WAITING", C_TERTIARY)
	_add_player_row(player_column, "Open slot", "WAITING", C_TERTIARY)
	var ready := CheckButton.new()
	ready.text = "Ready to play"
	ready.button_pressed = player_ready
	ready.custom_minimum_size.y = 40
	ready.toggled.connect(func(value: bool):
		player_ready = value
		ready_toggled.emit(value)
	)
	player_column.add_child(ready)
	if session_role == "host":
		_add_button(player_column, "Start World", Callable(self, "_start_match"), "primary", 0)
	else:
		var waiting := _make_button("Waiting for host", Callable(), "secondary", -1)
		waiting.disabled = true
		player_column.add_child(waiting)
	_add_button(body, "Settings", Callable(self, "_open_settings").bind("lobby"), "secondary", 2)
	_add_button(body, "Leave Lobby", Callable(self, "_confirm_leave_lobby"), "ghost")
	_add_caption(body, "Escape opens the leave confirmation. Your status stays here until the host starts.")

func _add_player_row(parent: VBoxContainer, player_name: String, status: String, status_color: Color) -> void:
	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", _style_box(C_INSET, C_BORDER, 1, 2))
	parent.add_child(row_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row_panel.add_child(row)
	var avatar := ColorRect.new()
	avatar.color = C_PRIMARY if status == "HOST" else C_RAISED
	avatar.custom_minimum_size = Vector2(32, 32)
	row.add_child(avatar)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(labels)
	_add_label(labels, player_name, 14, C_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	_add_label(labels, status, 12, status_color, HORIZONTAL_ALIGNMENT_LEFT)

func _show_gameplay() -> void:
	_set_screen("gameplay", false)
	_build_gameplay_hud()

func _build_gameplay_hud() -> void:
	var top_left := _hud_chip()
	top_left.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	top_left.position = Vector2(16, 16)
	top_left.custom_minimum_size = Vector2(270, 0)
	screen_layer.add_child(top_left)
	var vitals := VBoxContainer.new()
	vitals.add_theme_constant_override("separation", 2)
	top_left.get_meta("content").add_child(vitals)
	_add_label(vitals, "HEALTH", 12, C_SECONDARY_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	var hearts := _add_label(vitals, "♥  ♥  ♥  ♥  ♥  ♥  ♥  ♥  ♥  ♥", 18, Color("#D97772"), HORIZONTAL_ALIGNMENT_LEFT)
	hearts.name = "HealthHearts"
	hearts.autowrap_mode = TextServer.AUTOWRAP_OFF
	_update_health_hud()
	_add_label(vitals, "ARMOR  24", 13, C_ACCENT_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	
	var session_chip := _hud_chip()
	screen_layer.add_child(session_chip)
	session_chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	session_chip.offset_left = -330
	session_chip.offset_right = -80
	session_chip.offset_top = 16
	session_chip.offset_bottom = 72
	session_chip.custom_minimum_size = Vector2(250, 0)

	var session_info := VBoxContainer.new()
	session_info.add_theme_constant_override("separation", 2)
	session_chip.get_meta("content").add_child(session_info)

	_add_label(session_info, session_name.to_upper() + " / " + session_role.to_upper(), 12, C_ACCENT_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)

	if session_role == "solo":
		_add_label(session_info, "1 PLAYER  /  OFFLINE", 12, C_SECONDARY_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_add_label(session_info, "MULTIPLAYER", 12, C_SECONDARY_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)

	var pause := _make_button("Ⅱ", Callable(self, "_show_pause_menu"), "secondary", -1)
	pause.tooltip_text = "Pause (Esc)"
	pause.custom_minimum_size = Vector2(44, 40)
	screen_layer.add_child(pause)
	pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause.offset_left = -60
	pause.offset_right = -16
	pause.offset_top = 16
	pause.offset_bottom = 56

	var crosshair := CenterContainer.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_layer.add_child(crosshair)
	var cross := Control.new()
	cross.custom_minimum_size = Vector2(14, 14)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(func():
		cross.draw_rect(Rect2(0, 6, 14, 2), C_TEXT)
		cross.draw_rect(Rect2(6, 0, 2, 14), C_TEXT)
	)
	crosshair.add_child(cross)
	var controls := _hud_chip()
	screen_layer.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.offset_left = 16
	controls.offset_right = 350
	controls.offset_top = -54
	controls.offset_bottom = -16
	controls.custom_minimum_size = Vector2(334, 38)

	var controls_label := _add_label(controls.get_meta("content"), "LMB MINE  |  RMB PLACE  |  E TALK", 12, C_TEXT)
	controls_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var hotbar_wrap := CenterContainer.new()
	hotbar_wrap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hotbar_wrap.offset_top = -116
	hotbar_wrap.offset_bottom = -12
	hotbar_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	screen_layer.add_child(hotbar_wrap)
	var hotbar_column := VBoxContainer.new()
	hotbar_column.add_theme_constant_override("separation", 4)
	hotbar_wrap.add_child(hotbar_column)
	var selected_name := Label.new()
	selected_name.name = "SelectedBlockName"
	selected_name.text = _block_names()[selected_hotbar_slot]
	selected_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selected_name.add_theme_font_size_override("font_size", 13)
	selected_name.add_theme_color_override("font_color", C_TEXT)
	hotbar_column.add_child(selected_name)
	var hotbar := HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.add_theme_constant_override("separation", 4)
	hotbar_column.add_child(hotbar)
	var block_icons := [0, 4, 2, 3, 5, 6, 7, 1, -1]

	for i in range(9):
		var block_type: int = HOTBAR_BLOCK_TYPES[i]
		var count: int = world.get_inventory_count(block_type)

		var slot := _make_hotbar_slot(i, count, block_icons[i])
		hotbar.add_child(slot)

	world.select_block(HOTBAR_BLOCK_TYPES[selected_hotbar_slot])
	var talk := _make_button("E   Talk to Guide", Callable(self, "_open_npc_chat").bind("guide"), "secondary", 3)
	talk.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	talk.position = Vector2(-258, 28)
	talk.custom_minimum_size = Vector2(232, 40)
	screen_layer.add_child(talk)

func _block_names() -> Array[String]:
	return [
		"Grass Block",
		"Oak Planks",
		"Stone",
		"Sand",
		"Oak Log",
		"Leaves",
		"Glass",
		"Dirt",
		"Empty Slot"
	]

func _make_hotbar_slot(index: int, count: int, icon_index: int) -> Control:
	var slot := PanelContainer.new()
	slot.name = "HotbarSlot%d" % (index + 1)
	slot.custom_minimum_size = Vector2(52, 52)
	slot.add_theme_stylebox_override("panel", _style_box(C_INSET, C_BORDER, 1, 0))

	if index == selected_hotbar_slot:
		slot.add_theme_stylebox_override("panel", _style_box(Color("#2A3324"), C_ACCENT, 2, 0))

	var button := Button.new()
	button.name = "BlockButton"
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "%s  ·  %d" % [_block_names()[index], count]
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	button.pressed.connect(func():
		selected_hotbar_slot = index
		_update_hotbar_selection()
	)

	slot.add_child(button)

	if icon_index >= 0:
		var texture := AtlasTexture.new()
		texture.atlas = BLOCK_ATLAS
		texture.region = Rect2(Vector2(icon_index * 16, 0), Vector2(16, 16))
		button.icon = texture
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 32)

	var count_label := Label.new()
	count_label.name = "CountLabel"
	count_label.text = str(count) if icon_index >= 0 else ""
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_constant_override("outline_size", 3)
	count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	count_label.add_theme_color_override("font_color", C_TEXT)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count_label.offset_right = -3
	count_label.offset_bottom = -2
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	button.add_child(count_label)

	var key_label := Label.new()
	key_label.text = str(index + 1)
	key_label.add_theme_font_size_override("font_size", 11)
	key_label.add_theme_color_override("font_color", C_ACCENT_TEXT)
	key_label.position = Vector2(3, 1)
	key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	button.add_child(key_label)

	return slot



func _update_hotbar_selection() -> void:
	if current_screen != "gameplay":
		return

	var hotbar := screen_layer.find_child("Hotbar", true, false) as HBoxContainer

	if hotbar == null:
		return

	for i in range(hotbar.get_child_count()):
		var slot := hotbar.get_child(i) as PanelContainer

		var style := _style_box(Color("#2A3324"), C_ACCENT, 2, 0) if i == selected_hotbar_slot else _style_box(C_INSET, C_BORDER, 1, 0)

		slot.add_theme_stylebox_override("panel", style)

	var selected := screen_layer.find_child("SelectedBlockName", true, false) as Label

	if selected:
		selected.text = _block_names()[selected_hotbar_slot]

	# Update selected block in world
	var block_type: int = HOTBAR_BLOCK_TYPES[selected_hotbar_slot]

	world.select_block(block_type)

	ui_event.emit("hotbar_slot_selected", {
		"slot": selected_hotbar_slot,
		"block": _block_names()[selected_hotbar_slot]
	})

func _hud_chip() -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _style_box(Color("#101412C7"), C_BORDER, 1, 2))
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	chip.add_child(margin)
	chip.set_meta("content", margin)
	return chip

func _show_pause_menu() -> void:
	_set_screen("pause_menu", false)
	_build_gameplay_hud()
	var shade := ColorRect.new()
	shade.color = Color("#0709089E")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	screen_layer.add_child(shade)
	var body := _center_panel("PAUSED", "SESSION  ·  " + session_role.capitalize(), 440)
	_add_button(body, "Resume", Callable(self, "_show_gameplay"), "primary", 0)
	_add_button(body, "Settings", Callable(self, "_open_settings").bind("pause_menu"), "secondary", 2)
	if session_role == "solo":
		_add_button(
			body,
			"Save World",
			Callable(self, "_save_current_world"),
			"secondary"
		)
	_add_button(body, "Disconnect", Callable(self, "_confirm_leave_session"), "danger", 7)

func _show_game_over() -> void:
	_set_screen("game_over")
	var body := _center_panel("YOU FELL", "YOUR WORLD IS STILL HERE", 480)
	var grave := ColorRect.new()
	grave.color = Color("#343C38")
	grave.custom_minimum_size = Vector2(88, 8)
	grave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(grave)
	_add_caption(body, "Take a breath. Your teammates can keep building.")
	_add_button(body, "Respawn", Callable(self, "_respawn"), "primary", 0)
	_add_button(body, "Return to Main Menu", Callable(self, "_confirm_return_main"), "secondary", 1)

func _open_npc_chat(npc_id: String) -> void:
	current_npc_id = npc_id
	dialogue_opened.emit(npc_id)
	_set_screen("npc_chat", false)
	_build_gameplay_hud()
	var shade := ColorRect.new()
	shade.color = Color("#0709089E")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	screen_layer.add_child(shade)
	var body := _center_panel("GUIDE  /  GOLEM AI", "LOCAL BLOCKWORLD GUIDE", 640)
	var transcript_panel := PanelContainer.new()
	transcript_panel.custom_minimum_size.y = 208
	transcript_panel.add_theme_stylebox_override("panel", _style_box(Color("#242018"), C_BORDER, 1, 2))
	body.add_child(transcript_panel)
	var transcript_margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		transcript_margin.add_theme_constant_override(side, 12)
	transcript_panel.add_child(transcript_margin)
	var transcript_scroll := ScrollContainer.new()
	transcript_scroll.custom_minimum_size.y = 170
	transcript_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	transcript_margin.add_child(transcript_scroll)
	chat_log = VBoxContainer.new()
	chat_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_log.add_theme_constant_override("separation", 8)
	transcript_scroll.add_child(chat_log)
	_add_chat_line("GUIDE", "I am Golem. Ask about your blocks, health or how to build.", C_ACCENT_TEXT)
	ai_bridge.add_controls(body)
	var send_row := HBoxContainer.new()
	send_row.add_theme_constant_override("separation", 8)
	body.add_child(send_row)
	var input := _line_edit("", "Ask the guide…")
	ai_input = input
	input.max_length = 200
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send_row.add_child(input)
	input.text_submitted.connect(func(text: String): _send_npc_message(input, text))
	_add_button(send_row, "Send", func(): _send_npc_message(input, input.text), "primary")
	_add_button(body, "Close  ·  Esc", Callable(self, "_close_npc_chat"), "ghost")
	input.call_deferred("grab_focus")

func _add_chat_line(speaker: String, text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = speaker + "   " + text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 14)
	chat_log.add_child(label)
	var scroll := chat_log.get_parent() as ScrollContainer
	if scroll:
		scroll.get_v_scroll_bar().set_deferred("value", scroll.get_v_scroll_bar().max_value)
	return label

func _send_npc_message(input: LineEdit, text: String) -> void:
	var message := text.strip_edges()
	if message.is_empty():
		input.grab_focus()
		return
	if AIService.busy:
		return
	_add_chat_line("YOU", message, C_TEXT)
	pending_message_label = _add_chat_line("GUIDE", "Listening…", C_TERTIARY)
	input.clear()
	npc_message_requested.emit(current_npc_id, message)
	ui_event.emit("npc_message_requested", {"npc_id": current_npc_id, "message": message})

func _close_npc_chat() -> void:
	ai_bridge.stop_voice()
	ai_input = null
	chat_log = null
	pending_message_label = null
	_show_gameplay()

func _open_settings(return_to: String = "main_menu", preserve_snapshot: bool = false) -> void:
	settings_return_screen = return_to
	if not preserve_snapshot:
		settings_snapshot = settings.duplicate(true)
	_set_screen("settings")
	var body := _center_panel("SETTINGS", "MAKE ASHLAR FEEL RIGHT", 680)
	settings_compact = get_viewport_rect().size.x < 760.0
	var tabs: BoxContainer = VBoxContainer.new() if settings_compact else HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 16)
	body.add_child(tabs)
	var display_column := VBoxContainer.new()
	display_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display_column.add_theme_constant_override("separation", 8)
	tabs.add_child(display_column)
	var audio_column := VBoxContainer.new()
	audio_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_column.add_theme_constant_override("separation", 8)
	tabs.add_child(audio_column)
	_add_label(display_column, "DISPLAY", 14, C_ACCENT_TEXT)
	_add_label(display_column, "UI SCALE", 13, C_SECONDARY_TEXT)
	var scale_row := HBoxContainer.new()
	display_column.add_child(scale_row)
	var scale_slider := HSlider.new()
	scale_slider.min_value = 0.85
	scale_slider.max_value = 1.25
	scale_slider.step = 0.05
	scale_slider.value = float(settings["ui_scale"])
	scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_slider.custom_minimum_size.y = 40
	scale_row.add_child(scale_slider)
	var scale_value := _value_label("%.0f%%" % (float(settings["ui_scale"]) * 100.0), 56)
	scale_row.add_child(scale_value)
	scale_slider.value_changed.connect(func(value: float):
		settings["ui_scale"] = value
		scale_value.text = "%.0f%%" % (value * 100.0)
		_apply_ui_scale(value)
	)
	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = bool(settings["fullscreen"])
	fullscreen.custom_minimum_size.y = 40
	display_column.add_child(fullscreen)
	fullscreen.toggled.connect(func(value: bool):
		settings["fullscreen"] = value
		_apply_fullscreen(value)
	)
	var reduced := CheckButton.new()
	reduced.text = "Reduce motion"
	reduced.button_pressed = bool(settings["reduced_motion"])
	reduced.custom_minimum_size.y = 40
	display_column.add_child(reduced)
	reduced.toggled.connect(func(value: bool): settings["reduced_motion"] = value)
	_add_label(audio_column, "AUDIO", 14, C_ACCENT_TEXT)
	_add_label(audio_column, "MASTER VOLUME", 13, C_SECONDARY_TEXT)
	var volume_row := HBoxContainer.new()
	audio_column.add_child(volume_row)
	var volume_slider := HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.01
	volume_slider.value = float(settings["master_volume"])
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.custom_minimum_size.y = 40
	volume_row.add_child(volume_slider)
	var volume_value := _value_label("%d%%" % roundi(float(settings["master_volume"]) * 100.0), 56)
	volume_row.add_child(volume_value)
	volume_slider.value_changed.connect(func(value: float):
		settings["master_volume"] = value
		volume_value.text = "%d%%" % roundi(value * 100.0)
		_apply_master_volume(value)
	)
	var music := CheckButton.new()
	music.text = "Ambient music"
	music.button_pressed = bool(settings["music_enabled"])
	music.custom_minimum_size.y = 40
	audio_column.add_child(music)
	music.toggled.connect(func(value: bool):
		settings["music_enabled"] = value
		if ambience_player:
			ambience_player.stream_paused = not value
	)
	var sounds := CheckButton.new()
	sounds.text = "UI sounds"
	sounds.button_pressed = bool(settings["ui_sounds_enabled"])
	sounds.custom_minimum_size.y = 40
	audio_column.add_child(sounds)
	sounds.toggled.connect(func(value: bool): settings["ui_sounds_enabled"] = value)
	_add_rule(body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	body.add_child(actions)
	_add_button(actions, "Apply", Callable(self, "_apply_settings"), "primary")
	_add_button(actions, "Back", Callable(self, "_leave_settings"), "secondary")
	_add_caption(body, "Audio profile: soft blocky clicks with a low, looped forest-synth bed.")

func _leave_settings() -> void:
	if settings != settings_snapshot:
		_open_confirmation("Discard unsaved settings?", "Your changes have not been applied.", "Discard", "Keep editing", "discard_settings")
		return
	_return_from_settings()

func _apply_settings() -> void:
	settings_snapshot = settings.duplicate(true)
	_save_settings()
	_apply_master_volume(float(settings["master_volume"]))
	settings_apply_requested.emit(settings.duplicate(true))
	ui_event.emit("settings_apply_requested", settings.duplicate(true))
	_return_from_settings()

func _return_from_settings() -> void:
	match settings_return_screen:
		"pause_menu": _show_pause_menu()
		"lobby": _show_lobby()
		_: _show_main_menu()

func _apply_master_volume(value: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value, 0.001)))

func _apply_ui_scale(value: float) -> void:
	get_window().content_scale_factor = value

func _apply_fullscreen(enabled: bool) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("ashlar", key, settings[key])
	config.save("user://ashlar_settings.cfg")

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load("user://ashlar_settings.cfg") == OK:
		for key in settings:
			settings[key] = config.get_value("ashlar", key, settings[key])
	_apply_master_volume(float(settings["master_volume"]))
	_apply_fullscreen(bool(settings["fullscreen"]))
	_apply_ui_scale(float(settings["ui_scale"]))

func _start_local_world() -> void:

	session_role = "solo"

	if SaveManager.has_save():

		var data: Dictionary = SaveManager.load_game(world)

		if not data.is_empty():

			session_name = str(data["world_name"])

			selected_hotbar_slot = clampi(
				int(data["hotbar_slot"]),
				0,
				8
			)

	play_local_requested.emit()

	ui_event.emit("play_local_requested", {})

	_begin_loading(
		"Loading your world…",
		"solo",
		"main_menu"
	)
func _start_match() -> void:
	match_start_requested.emit()
	ui_event.emit("match_start_requested", {"world_name": session_name})
	_begin_loading("Preparing the world…", "start_match", "lobby")

func _respawn() -> void:
	world.respawn_player()

	respawn_requested.emit()
	ui_event.emit("respawn_requested", {})

	_show_gameplay()
	
func _begin_loading(message: String, action: String, return_to: String) -> void:
	loading_action = action
	loading_return_screen = return_to
	_set_screen("loading")
	var body := _center_panel("PLEASE WAIT", message, 440)
	var progress := ProgressBar.new()
	progress.min_value = 0
	progress.max_value = 100
	progress.value = 0
	progress.custom_minimum_size.y = 14
	progress.show_percentage = false
	body.add_child(progress)
	_add_button(body, "Cancel", Callable(self, "_cancel_loading"), "ghost")
	_add_caption(body, "The screen underneath is paused until this finishes.")
	loading_tween = create_tween()
	loading_tween.tween_property(progress, "value", 100.0, demo_transition_seconds)
	if ui_demo_mode:
		loading_tween.tween_callback(Callable(self, "_complete_demo_loading"))

func _complete_demo_loading() -> void:
	if current_screen != "loading":
		return
	match loading_action:
		"solo", "start_match", "respawn":
			_show_gameplay()
		"host":
			session_role = "host"
			player_ready = false
			_show_lobby()
		"join":
			session_role = "guest"
			player_ready = false
			_show_lobby()
		"leave_lobby": _show_multiplayer_menu()
		"leave_session", "return_main": _show_main_menu()
		"retry": _show_lobby() if session_role != "solo" else _show_multiplayer_menu()

func _cancel_loading() -> void:
	var cancelled_action := loading_action
	if is_instance_valid(loading_tween):
		loading_tween.kill()
	ui_event.emit("loading_cancelled", {"action": cancelled_action})
	if cancelled_action == "leave_lobby":
		_show_lobby()
	elif cancelled_action == "leave_session":
		_show_pause_menu()
	else:
		match loading_return_screen:
			"host_game": _show_host_form()
			"join_game": _show_join_form()
			"lobby": _show_lobby()
			"game_over": _show_game_over()
			_: _show_main_menu()

func _confirm_leave_lobby() -> void:
	_open_confirmation("Leave the lobby?", "Your session will be closed.", "Leave", "Stay", "leave_lobby")

func _confirm_leave_session() -> void:
	_open_confirmation("Leave this session?", "You will return to the main menu.", "Disconnect", "Stay", "leave_session")

func _confirm_return_main() -> void:
	_open_confirmation("Return to the main menu?", "Your current session will end.", "Leave", "Stay", "return_main")

func _open_confirmation(title: String, message: String, confirm_text: String, cancel_text: String, action: String) -> void:
	confirmation_return_screen = current_screen
	confirmation_action = action
	_set_screen("confirm")
	var body := _center_panel(title, message, 440)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	_add_button(row, cancel_text, Callable(self, "_cancel_confirmation"), "secondary")
	_add_button(row, confirm_text, Callable(self, "_confirm_action"), "danger" if action in ["quit", "leave_lobby", "leave_session", "return_main", "discard_settings"] else "primary")


func _confirm_action() -> void:
	var action := confirmation_action

	ui_event.emit("confirmation_accepted", {"action": action})

	match action:

		"quit":
			if GameManager.session_active and session_role == "solo":
				_save_current_world()

			ui_event.emit("quit_confirmed", {})
			get_tree().quit()

		"leave_lobby":
			leave_session_requested.emit()

			_begin_loading(
				"Leaving lobby…",
				"leave_lobby",
				"lobby"
			)

		"leave_session":
			if GameManager.session_active and session_role == "solo":
				_save_current_world()

			leave_session_requested.emit()

			_begin_loading(
				"Leaving session…",
				"leave_session",
				"pause_menu"
			)

		"return_main":
			if GameManager.session_active and session_role == "solo":
				_save_current_world()

			leave_session_requested.emit()

			_begin_loading(
				"Returning to the menu…",
				"return_main",
				"game_over"
			)

		"discard_settings":
			settings = settings_snapshot.duplicate(true)

			_apply_master_volume(float(settings["master_volume"]))
			_apply_ui_scale(float(settings["ui_scale"]))
			_apply_fullscreen(bool(settings["fullscreen"]))

			_return_from_settings()

func _cancel_confirmation() -> void:
	ui_event.emit("confirmation_cancelled", {"action": confirmation_action})
	var return_to := confirmation_return_screen
	match return_to:
		"main_menu": _show_main_menu()
		"multiplayer_menu": _show_multiplayer_menu()
		"host_game": _show_host_form()
		"join_game": _show_join_form()
		"lobby": _show_lobby()
		"gameplay": _show_gameplay()
		"pause_menu": _show_pause_menu()
		"settings": _open_settings(settings_return_screen, true)
		"game_over": _show_game_over()
		_: _show_main_menu()

func _close_overlay() -> void:
	if current_screen == "confirm":
		_cancel_confirmation()
	elif current_screen == "loading":
		_cancel_loading()
	elif current_screen == "error":
		_dismiss_connection_error()
	elif current_screen == "disconnected":
		_show_multiplayer_menu()

var error_return_screen := "host_game"
var disconnected_return_screen := "lobby"

func report_connection_failed(message: String, return_to: String = "") -> void:
	error_return_screen = return_to if not return_to.is_empty() else loading_return_screen
	_set_screen("error")
	var body := _center_panel("CONNECTION ERROR", message, 460)
	_add_button(body, "Dismiss", Callable(self, "_dismiss_connection_error"), "secondary")
	ui_event.emit("connection_error_shown", {"message": message})

func _dismiss_connection_error() -> void:
	match error_return_screen:
		"host_game": _show_host_form()
		"join_game": _show_join_form()
		"lobby": _show_lobby()
		_: _show_multiplayer_menu()

func report_connection_lost(reason: String) -> void:
	if session_role == "solo":
		return
	disconnected_return_screen = current_screen
	_set_screen("disconnected")
	var body := _center_panel("CONNECTION LOST", reason, 460)
	_add_label(body, "YOUR WORLD IS SAFE. YOU CAN TRY AGAIN.", 13, C_SECONDARY_TEXT)
	_add_button(body, "Try Again", func():
		retry_connection_requested.emit()
		_begin_loading("Reconnecting…", "retry", "disconnected")
	, "primary", 0)
	_add_button(body, "Multiplayer Menu", Callable(self, "_show_multiplayer_menu"), "secondary", 1)
	ui_event.emit("connection_lost", {"reason": reason, "from": disconnected_return_screen})

func report_player_died(cause: String = "A long way down") -> void:
	ui_event.emit("player_died", {"cause": cause})
	_show_game_over()

func report_npc_response(npc_id: String, message: String) -> void:
	if current_screen != "npc_chat" or npc_id != current_npc_id or not is_instance_valid(chat_log):
		return
	if is_instance_valid(pending_message_label):
		pending_message_label.queue_free()
		pending_message_label = null
	_add_chat_line("GUIDE", message, C_ACCENT_TEXT)

func report_host_ready(world: String, players: Array[String] = ["You", "MossyMason"]) -> void:
	session_role = "host"
	session_name = world
	ui_event.emit("session_ready", {"role": "host", "players": players})
	_show_lobby()

func report_join_ready(world: String, players: Array[String] = ["You", "MossyMason"]) -> void:
	session_role = "guest"
	session_name = world
	ui_event.emit("session_ready", {"role": "guest", "players": players})
	_show_lobby()

func report_world_ready() -> void:
	ui_event.emit("world_ready", {})
	_show_gameplay()

func _build_audio_feedback() -> void:
	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "AshlarAmbientMusic"
	ambience_player.stream = _make_ambient_stream()
	ambience_player.volume_db = -16.0
	add_child(ambience_player)
	if bool(settings["music_enabled"]):
		ambience_player.play()
	click_player = AudioStreamPlayer.new()
	click_player.name = "AshlarUISound"
	click_player.stream = _make_click_stream()
	click_player.volume_db = -8.0
	add_child(click_player)

func _make_ambient_stream() -> AudioStreamWAV:
	const rate := 11025
	const seconds := 6
	var data := PackedByteArray()
	data.resize(rate * seconds * 2)
	for i in range(rate * seconds):
		var time := float(i) / float(rate)
		var swell := 0.018 + 0.005 * sin(TAU * time / float(seconds))
		var sample := int((sin(TAU * 110.0 * time) * swell + sin(TAU * 165.0 * time) * 0.009) * 32767.0)
		data[i * 2] = sample & 0xff
		data[i * 2 + 1] = (sample >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = rate * seconds
	return stream

func _make_click_stream() -> AudioStreamWAV:
	const rate := 22050
	const seconds := 0.045
	var count := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var envelope := 1.0 - float(i) / float(count)
		var sample := int(sin(TAU * 680.0 * float(i) / float(rate)) * 0.12 * envelope * 32767.0)
		data[i * 2] = sample & 0xff
		data[i * 2 + 1] = (sample >> 8) & 0xff
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream

func _play_click() -> void:
	if bool(settings["ui_sounds_enabled"]) and click_player:
		click_player.play()

func _add_button(parent: Node, text: String, action: Callable, kind: String = "secondary", icon_index: int = -1) -> Button:
	var button := _make_button(text, action, kind, icon_index)
	parent.add_child(button)
	return button

func _make_button(text: String, action: Callable, kind: String = "secondary", icon_index: int = -1) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(96, 40)
	button.focus_mode = Control.FOCUS_ALL
	button.theme_type_variation = {
		"primary": &"AshlarPrimaryButton",
		"secondary": &"AshlarSecondaryButton",
		"danger": &"AshlarDangerButton",
		"ghost": &"AshlarGhostButton",
	}.get(kind, &"AshlarSecondaryButton")
	button.add_theme_font_size_override("font_size", 14)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if icon_index >= 0:
		var icon := AtlasTexture.new()
		icon.atlas = ICON_ATLAS
		icon.region = Rect2(Vector2(icon_index * 16, 0), Vector2(16, 16))
		button.icon = icon
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.expand_icon = false
	button.mouse_entered.connect(func(): _animate_button(button, true))
	button.mouse_exited.connect(func(): _animate_button(button, false))
	button.pressed.connect(_play_click)
	if action.is_valid():
		button.pressed.connect(action)
	return button

func _animate_button(button: Button, hovered: bool) -> void:
	if bool(settings["reduced_motion"]):
		button.self_modulate = Color.WHITE
		return
	var tween := create_tween()
	tween.tween_property(button, "self_modulate", Color(1.04, 1.04, 1.04, 1.0) if hovered else Color.WHITE, 0.08)

func _line_edit(value: String, placeholder: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.custom_minimum_size.y = 40
	edit.add_theme_font_size_override("font_size", 16)
	return edit

func _add_label(parent: Node, text: String, font_size: int = 16, color: Color = C_TEXT, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _add_caption(parent: Node, text: String) -> Label:
	return _add_label(parent, text, 13, C_TERTIARY)

func _add_rule(parent: Node) -> void:
	var line := ColorRect.new()
	line.color = C_BORDER
	line.custom_minimum_size.y = 1
	parent.add_child(line)

func _value_label(text: String, min_width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = min_width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", C_TEXT)
	return label

func _style_box(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style

func _on_inventory_changed(block_type: int, new_count: int) -> void:

	if current_screen != "gameplay":
		return

	var slot_index: int = HOTBAR_BLOCK_TYPES.find(block_type)

	if slot_index == -1:
		return

	var hotbar := screen_layer.find_child("Hotbar", true, false) as HBoxContainer

	if hotbar == null:
		return

	var slot := hotbar.get_child(slot_index)

	var button := slot.get_node("BlockButton") as Button

	var count_label := button.get_node("CountLabel") as Label

	count_label.text = str(new_count)

	button.tooltip_text = "%s  ·  %d" % [
		_block_names()[slot_index],
		new_count
	]
func _update_health_hud() -> void:
	var hearts := screen_layer.find_child(
		"HealthHearts", true, false
	) as Label

	if hearts == null:
		return

	var current_hp: int = world.get_player_health()
	var max_hp: int = world.get_player_max_health()

	var full_hearts: int = clampi(
		ceili(float(current_hp) / maxf(max_hp, 1) * 10),
		0,
		10
	)

	var hearts_text := ""

	for i in range(10):
		if i < full_hearts:
			hearts_text += "♥ "
		else:
			hearts_text += "♡ "

	hearts.text = hearts_text.strip_edges()
	
func _process(_delta: float) -> void:
	if current_screen != "gameplay":
		return

	_update_health_hud()

	if world.get_player_health() <= 0:
		report_player_died("Fall damage")


func _sync_game_state(screen_name: String) -> void:

	match screen_name:

		"main_menu":
			GameManager.end_session()

		"loading":
			GameManager.change_state(
				GameManager.GameState.LOADING
			)

		"gameplay":
			GameManager.world_name = session_name

			GameManager.start_session(
				session_role != "solo"
			)

		"pause_menu":
			GameManager.change_state(
				GameManager.GameState.PAUSED
			)

		"npc_chat":
			GameManager.change_state(
				GameManager.GameState.NPC_CHAT
			)

		"game_over":
			GameManager.change_state(
				GameManager.GameState.GAME_OVER
			)

		"lobby":
			GameManager.change_state(
				GameManager.GameState.MULTIPLAYER_LOBBY
			)

		_:
			GameManager.change_state(
				GameManager.GameState.MENU
			)
func _save_current_world() -> void:

	if session_role != "solo":
		return

	var success: bool = SaveManager.save_game(
		world,
		selected_hotbar_slot
	)

	if success:
		print("Save completed!")
	else:
		print("Save failed!")
		
func _notification(what: int) -> void:

	if what == NOTIFICATION_WM_CLOSE_REQUEST:

		if GameManager.session_active and session_role == "solo":

			SaveManager.save_game(
				world,
				selected_hotbar_slot
			)

		get_tree().quit()
