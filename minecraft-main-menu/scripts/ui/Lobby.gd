class_name Lobby
extends Control
## Lobby: shows connected players, host address, and (for the host) the Start button.

signal start_pressed
signal leave_pressed

var list: VBoxContainer
var start_btn: Button
var info: Label
var wait: Label


func _ready() -> void:
	UITheme.fill(self)
	theme = UITheme.make_ashlar()
	var bg := PixelBackdrop.new()
	add_child(bg)
	UITheme.fill(bg)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	UITheme.fill(dim)
	var center := CenterContainer.new()
	add_child(center)
	UITheme.fill(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UITheme.label("Lobby", 32, Constants.C_GOLD))
	info = UITheme.label("", 14, Constants.C_MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	v.add_child(HSeparator.new())
	list = VBoxContainer.new()
	v.add_child(list)
	v.add_child(HSeparator.new())
	wait = UITheme.label("Waiting for the host to start...", 15, Constants.C_ACCENT)
	v.add_child(wait)
	start_btn = Button.new()
	start_btn.text = "Start Game"
	start_btn.pressed.connect(func():
		Sfx.play("click", false)
		start_pressed.emit())
	v.add_child(start_btn)
	var leave := Button.new()
	leave.text = "Leave"
	leave.pressed.connect(func():
		Sfx.play("click", false)
		leave_pressed.emit())
	v.add_child(leave)
	Net.lobby_updated.connect(refresh)
	refresh()


func refresh() -> void:
	for c in list.get_children():
		c.queue_free()
	for id in Net.players:
		var row := UITheme.label("%s%s" % [Net.players[id]["name"], "   (host)" if id == 1 else ""], 18)
		list.add_child(row)
	var is_host := multiplayer.has_multiplayer_peer() and multiplayer.is_server()
	start_btn.visible = is_host
	wait.visible = not is_host
	if is_host:
		var ips := Net.local_ips()
		info.text = "Share your IP with friends (UDP port %d):  %s\nPlayers: %d / %d" % [
			Net.port, ", ".join(ips) if ips.size() > 0 else "127.0.0.1", Net.players.size(), Constants.MAX_PLAYERS]
	else:
		info.text = "Connected. Players: %d / %d" % [Net.players.size(), Constants.MAX_PLAYERS]
