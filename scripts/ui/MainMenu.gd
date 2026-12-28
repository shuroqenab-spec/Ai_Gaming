class_name MainMenu
extends Control
## Main menu: animated procedural background, play / host / join / settings / help / quit.

signal play_offline(load_saved: bool)
signal host_requested(port: int)
signal join_requested(ip: String, port: int)

var t := 0.0
var name_edit: LineEdit
var ip_edit: LineEdit
var port_edit: LineEdit
var menu_box: VBoxContainer
var settings: SettingsPanel
var help_panel: PanelContainer
var message: Label
var title: Label
var center: CenterContainer
var backdrop: PixelBackdrop   # Role 1 (Ashlar) pixel-art sky / mountains / ground


func _ready() -> void:
	UITheme.fill(self)
	theme = UITheme.make_ashlar()
	backdrop = PixelBackdrop.new()
	add_child(backdrop)
	UITheme.fill(backdrop)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 8)
	menu_box.custom_minimum_size = Vector2(340, 0)
	center = CenterContainer.new()
	add_child(center)
	UITheme.fill(center)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	center.add_child(outer)

	title = UITheme.label("BLOCKFORGE", 64, Constants.C_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 4)
	outer.add_child(title)
	var sub := UITheme.label("a 2D multiplayer sandbox with an AI guide", 16, Color.WHITE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(sub)

	var panel := PanelContainer.new()
	panel.add_child(menu_box)
	var pc := CenterContainer.new()
	pc.add_child(panel)
	outer.add_child(pc)

	name_edit = LineEdit.new()
	name_edit.text = str(Save.get_s("name"))
	name_edit.max_length = 16
	name_edit.placeholder_text = "Your name"
	menu_box.add_child(name_edit)
	_btn("New World (Singleplayer)", func(): play_offline.emit(false)).theme_type_variation = &"AshlarPrimaryButton"
	var cont := _btn("Continue Saved World", func(): play_offline.emit(true))
	cont.theme_type_variation = &"AshlarSecondaryButton"
	cont.disabled = not Save.has_world()
	_btn("Host Multiplayer Game", func(): host_requested.emit(_port())).theme_type_variation = &"AshlarSecondaryButton"
	var jr := HBoxContainer.new()
	ip_edit = LineEdit.new()
	ip_edit.text = str(Save.get_s("last_ip"))
	ip_edit.placeholder_text = "Host IP"
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_edit = LineEdit.new()
	port_edit.text = str(Save.get_s("port"))
	port_edit.custom_minimum_size = Vector2(80, 0)
	jr.add_child(ip_edit)
	jr.add_child(port_edit)
	menu_box.add_child(jr)
	_btn("Join Game", func(): join_requested.emit(ip_edit.text.strip_edges(), _port())).theme_type_variation = &"AshlarSecondaryButton"
	menu_box.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	menu_box.add_child(row)
	for def in [["Settings", _open_settings], ["How to Play", _open_help], ["Quit", func(): get_tree().quit()]]:
		var b := Button.new()
		b.text = def[0]
		b.theme_type_variation = &"AshlarDangerButton" if def[0] == "Quit" else &"AshlarGhostButton"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Sfx.play("click", false)
			def[1].call())
		row.add_child(b)
	message = UITheme.label("", 15, Constants.C_DANGER)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(message)

	settings = SettingsPanel.new()
	settings.visible = false
	settings.closed.connect(func():
		settings.visible = false
		center.visible = true
		name_edit.text = str(Save.get_s("name")))
	add_child(settings)
	UITheme.place(settings, Control.PRESET_CENTER)
	_build_help(center)
	center.modulate.a = 0.0
	create_tween().tween_property(center, "modulate:a", 1.0, 0.6)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func():
		Sfx.play("click", false)
		Save.set_s("name", name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Steve")
		cb.call())
	menu_box.add_child(b)
	return b


func _port() -> int:
	var p := port_edit.text.to_int() if port_edit else Constants.DEFAULT_PORT
	return clampi(p if p > 0 else Constants.DEFAULT_PORT, 1024, 65535)


func _open_settings() -> void:
	center.visible = false
	settings.visible = true


func _open_help() -> void:
	center.visible = false
	help_panel.visible = true


func _build_help(center: Control) -> void:
	help_panel = PanelContainer.new()
	help_panel.visible = false
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(520, 0)
	v.add_theme_constant_override("separation", 8)
	help_panel.add_child(v)
	v.add_child(UITheme.label("How to Play", 26, Constants.C_GOLD))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.text = """[b]Move[/b]  A / D or arrows    [b]Jump / swim[/b]  Space / W
[b]Mine[/b]  hold Left Click    [b]Place[/b]  Right Click
[b]Hotbar[/b]  1-9 or mouse wheel    [b]Zoom[/b]  Ctrl + wheel
[b]Inventory & crafting[/b]  E    [b]Players[/b]  hold Tab
[b]Team chat[/b]  Enter    [b]Ask Golem (AI)[/b]  T    [b]Voice[/b]  hold V
[b]Pause[/b]  Esc    [b]Debug[/b]  F3

[b]Goal:[/b] chop wood, craft a pickaxe, mine deeper for iron, gold and diamonds.
Avoid lava and big falls. Build a base with friends - the host validates every block change.

[b]Multiplayer:[/b] one player picks 'Host', others 'Join' with the host's IP (port 24565, UDP).
To test alone: Debug > Customize Run Instances > 2 in the editor."""
	v.add_child(rt)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func():
		help_panel.visible = false
		center.visible = true)
	v.add_child(back)
	add_child(help_panel)
	UITheme.place(help_panel, Control.PRESET_CENTER)


func show_message(msg: String) -> void:
	message.text = msg


func _process(delta: float) -> void:
	t += delta
	title.position.y += sin(t * 2.0) * 0.1
