extends Node
## Main.gd - top-level screen flow:  MENU -> (LOBBY) -> PLAYING -> MENU
## Screens are built in code, the fade layer hides every switch.

enum State { MENU, LOBBY, PLAYING }

var state := State.MENU
var ui: CanvasLayer
var fade: ColorRect
var current: Node = null
var game: Node = null
var connecting_timer: Timer
var connecting_label: Label


func _ready() -> void:
	randomize()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl := CanvasLayer.new()
	fl.layer = 100
	fl.add_child(fade)
	add_child(fl)
	UITheme.fill(fade)

	connecting_timer = Timer.new()
	connecting_timer.one_shot = true
	connecting_timer.wait_time = 8.0
	connecting_timer.timeout.connect(_on_connect_timeout)
	add_child(connecting_timer)

	Net.game_started.connect(_on_game_started)
	Net.connection_result.connect(_on_connection_result)
	Net.server_lost.connect(func(reason): _return_to_menu(reason, true))
	_show_menu()


# ---- transitions -----------------------------------------------------------------
func _swap(builder: Callable, expected := -1) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.18)
	await tw.finished
	if expected != -1 and state != expected:
		return          # a newer transition superseded this one
	builder.call()
	create_tween().tween_property(fade, "color:a", 0.0, 0.3)


func _clear_ui() -> void:
	if current:
		current.queue_free()
		current = null


func _show_menu(message := "") -> void:
	state = State.MENU
	_swap(func():
		_clear_ui()
		if game:
			game.queue_free()
			game = null
		get_tree().paused = false
		var m := MainMenu.new()
		m.play_offline.connect(_on_play_offline)
		m.host_requested.connect(_on_host)
		m.join_requested.connect(_on_join)
		ui.add_child(m)
		current = m
		if message != "":
			m.show_message(message), State.MENU)


func _menu() -> MainMenu:
	return current as MainMenu


func _return_to_menu(message := "", immediate := false) -> void:
	if game:
		if immediate:
			game.free()
		else:
			game.queue_free()
		game = null
	Net.leave()
	_show_menu(message)


# ---- menu actions ---------------------------------------------------------------------
func _on_play_offline(load_saved: bool) -> void:
	Net.start_offline(str(Save.get_s("name")), load_saved)


func _on_host(port: int) -> void:
	Save.set_s("port", port)
	var err := Net.host_game(port, str(Save.get_s("name")), false)
	if err != OK:
		_menu().show_message("Could not host on port %d (%s)." % [port, error_string(err)])
		return
	_show_lobby()


func _on_join(ip: String, port: int) -> void:
	if ip.is_empty():
		_menu().show_message("Enter the host's IP address.")
		return
	Save.set_s("last_ip", ip)
	Save.set_s("port", port)
	var err := Net.join_game(ip, port, str(Save.get_s("name")))
	if err != OK:
		_menu().show_message("Invalid address (%s)." % error_string(err))
		return
	_menu().show_message("Connecting to %s:%d ..." % [ip, port])
	connecting_timer.start()


func _on_connection_result(ok: bool, msg: String) -> void:
	connecting_timer.stop()
	if ok:
		_show_lobby()
	elif state == State.MENU and _menu():
		_menu().show_message(msg)


func _on_connect_timeout() -> void:
	if state == State.MENU and not Net.players.has(multiplayer.get_unique_id()):
		Net.leave()
		if _menu():
			_menu().show_message("Connection timed out.")


func _show_lobby() -> void:
	state = State.LOBBY
	_swap(func():
		_clear_ui()
		var l := Lobby.new()
		l.start_pressed.connect(func(): Net.start_game())
		l.leave_pressed.connect(func(): _return_to_menu())
		ui.add_child(l)
		current = l, State.LOBBY)


# ---- gameplay --------------------------------------------------------------------------
func _on_game_started() -> void:
	state = State.PLAYING
	connecting_timer.stop()
	# Build immediately (no await): the host may spawn/replicate players as soon as we report ready.
	fade.color.a = 1.0
	_clear_ui()
	if game:
		game.queue_free()
	game = preload("res://scripts/world/Game.gd").new()
	game.name = "Game"
	game.quit_requested.connect(func(): _return_to_menu())
	add_child(game)
	create_tween().tween_property(fade, "color:a", 0.0, 0.5)
