extends SceneTree
## Two-process multiplayer test (see tests/run_net_test.sh).  Roles: host | client
## Covers: lobby, spawn replication, validated block edits, inventory sync, shared chest (host <-> client).
var role := "host"
var f := 0
var t0 := 0.0
var fails := 0
var target := Vector2i.ZERO
var start_remote_x := 0.0
var move_t := -1.0
const CHEST := 19
const GOLD := 11


func check(c: bool, m: String) -> void:
	print("[%s] %s %s" % [role, "PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func count_item(slots: Array, id: int) -> int:
	var t := 0
	for s in slots:
		if s.x == id:
			t += s.y
	return t


func _initialize() -> void:
	role = OS.get_cmdline_user_args()[0]
	root.add_child(load("res://scenes/Main.tscn").instantiate())


func _process(d: float) -> bool:
	f += 1
	t0 += d
	var net = root.get_node("Net")
	var grid = root.get_node("Grid")
	if net.in_game and not has_meta("cc"):
		set_meta("cc", grid.to_cell(grid.spawn_point(0)) + Vector2i(0, -3))      # fixed before any edits
	var cc: Vector2i = get_meta("cc", Vector2i.ZERO)
	if role == "host":
		if f == 30:
			check(net.host_game(24999, "Hosty") == OK, "hosting")
		if net.players.size() == 2 and not net.in_game and t0 > 1.0:
			net.start_game()
		if net.in_game and net.game and net.game.all_players().size() == 2 and not has_meta("ok"):
			set_meta("ok", true)
			check(true, "host sees 2 spawned players")
			net.apply_block.rpc(cc, CHEST)
			var slots := []
			slots.resize(27)
			slots.fill(Vector3i.ZERO)
			slots[0] = Vector3i(GOLD, 5, 0)
			net.chests[cc] = slots
		if has_meta("ok") and move_t < 0.0:
			move_t = t0
			var o = net.players.keys().filter(func(k): return k != 1)[0]
			start_remote_x = net.game.get_player(o).position.x
			net.game.local_player.position.x -= 80.0      # teleport: independent of terrain
		if move_t > 0.0 and not has_meta("hchecked") and t0 - move_t > 4.0:
			set_meta("hchecked", true)
			var o2 = net.players.keys().filter(func(k): return k != 1)[0]
			check(absf(net.game.get_player(o2).position.x - start_remote_x) > 40.0, "host sees the CLIENT's player move (x %.0f -> %.0f)" % [start_remote_x, net.game.get_player(o2).position.x])
		if t0 > 17.0:
			var others = net.players.keys().filter(func(k): return k != 1)
			check(others.size() == 1 and net.game.get_player(others[0]) != null, "remote player node exists on host")
			check(grid.edits.size() >= 1, "host applied client's validated block edit")
			check(net.chests[cc][0].y == 0, "client emptied the shared chest (host state updated)")
			quit(fails)
	else:
		if f == 60:
			check(net.join_game("127.0.0.1", 24999, "Clienty") == OK, "joining")
		if net.in_game and net.game and net.game.local_player and not has_meta("sent") and net.game.all_players().size() == 2:
			set_meta("sent", true)
			check(true, "client sees 2 spawned players (replicated)")
			var c = grid.to_cell(net.game.local_player.position) + Vector2i(0, 1)
			target = c
			net.req_break.rpc_id(1, c, 0)
		if has_meta("sent") and not has_meta("done") and grid.get_block(target) == 0:
			set_meta("done", true)
			check(true, "client received apply_block broadcast from host")
			check(count_item(net.my_slots, 2) >= 10, "client inventory synced from host (dirt)")
		if has_meta("done") and grid.get_block(cc) == CHEST and not has_meta("opened"):
			set_meta("opened", true)
			net.req_open.rpc_id(1, cc)
		if has_meta("opened") and not has_meta("looted") and net.container.get("kind", 0) == 1:
			set_meta("looted", true)
			check(net.container["slots"][0] == Vector3i(GOLD, 5, 0), "client sees the host's chest contents")
			net.req_click.rpc_id(1, 1, 0, 1, true)
		if has_meta("looted") and not has_meta("got") and count_item(net.my_slots, GOLD) == 5:
			set_meta("got", true)
			check(true, "client shift-clicked 5 gold out of the chest into its inventory")
		if has_meta("sent") and move_t < 0.0:
			move_t = t0
			start_remote_x = net.game.get_player(1).position.x
			net.game.local_player.position.x += 80.0
		if move_t > 0.0 and not has_meta("cchecked") and t0 - move_t > 4.0:
			set_meta("cchecked", true)
			check(absf(net.game.get_player(1).position.x - start_remote_x) > 40.0, "client sees the HOST's player move (x %.0f -> %.0f)" % [start_remote_x, net.game.get_player(1).position.x])
		if has_meta("got") and not has_meta("dropped") and net.game != null:
			set_meta("dropped", true)
			var lp = net.game.local_player
			lp.free()                                   # simulate: our player never arrived
			net.game.local_player = null
		if has_meta("dropped") and not has_meta("recovered") and net.game != null and net.game.local_player != null and t0 > 6.0:
			set_meta("recovered", true)
			check(net.game.local_player.camera != null, "client recovered its missing player via re-sync")
		if t0 > 16.0:
			check(has_meta("recovered"), "re-sync safety net respawned the player")
			check(has_meta("got"), "shared chest round-trip completed")
			quit(fails)
	return false
