extends Node
## Two RENDERED instances (host + client) going through the real lobby/start flow; saves a screenshot from each.
##   usage: godot --path . res://tests/net_visual.tscn -- host|client /tmp/shots
var role := "host"
var out := "/tmp/shots"
var LATE := OS.get_cmdline_user_args().has("late")


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	if a.size() > 1:
		out = a[1]
	add_child(load("res://scenes/Main.tscn").instantiate())
	Net.server_lost.connect(func(r): print("[%s] SERVER_LOST %s t=%d" % [role, r, Time.get_ticks_msec()]))
	Net.connection_result.connect(func(ok, m): print("[%s] connection_result %s t=%d" % [role, ok, Time.get_ticks_msec()]))
	Net.game_started.connect(func(): print("[%s] game_started t=%d" % [role, Time.get_ticks_msec()]))
	multiplayer.peer_disconnected.connect(func(id): print("[%s] peer_disconnected %d t=%d" % [role, id, Time.get_ticks_msec()]))
	Net.game_started.connect(func(): print("[%s] after game_started handler t=%d" % [role, Time.get_ticks_msec()]), CONNECT_DEFERRED)
	await frames(20)
	if role == "host":
		Net.host_game(24777, "Hosty")
		get_child(0)._show_lobby()
		if LATE:
			await get_tree().create_timer(1.0).timeout
			Net.start_game()                       # host starts alone, friend joins afterwards
		else:
			while Net.players.size() < 2:
				await frames(5)
			await get_tree().create_timer(1.0).timeout
			Net.start_game()
	else:
		await get_tree().create_timer(4.0 if LATE else 1.5).timeout
		Net.join_game("127.0.0.1", 24777, "Clienty")
	await get_tree().create_timer((6.0 if role == "client" else 14.0) if LATE else 5.0).timeout
	var g = Net.game
	var lp = g.local_player if g else null
	print("[%s] in_game=%s game=%s local_player=%s players=%d" % [role, Net.in_game, g != null, lp != null, g.all_players().size() if g else -1])
	if lp:
		var cam: Camera2D = lp.camera
		print("[%s] camera current=%s zoom=%s pos=%s hp=%d dead=%s" % [role, cam.is_current(), cam.zoom, lp.position, lp.health, lp.dead])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/net_%s.png" % [out, role])
	await get_tree().create_timer(6.0 if (LATE and role == "host") else 2.0).timeout
	get_tree().quit()
