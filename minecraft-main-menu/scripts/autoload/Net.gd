extends Node
## Net.gd (autoload) - Godot high-level multiplayer (ENetMultiplayerPeer).
## Design: SERVER-AUTHORITATIVE.
##  * Terrain is generated from a shared seed on every peer; only edits travel over the wire.
##  * Clients *request* breaking/placing/crafting; the host validates (reach, tool tier, inventory,
##    overlap) and then broadcasts the result with call_local RPCs.
##  * Players are replicated with MultiplayerSpawner + MultiplayerSynchronizer (see Player.gd/Game.gd).
##  * Singleplayer uses OfflineMultiplayerPeer so the exact same RPC code path runs offline.

signal lobby_updated
signal game_started
signal connection_result(ok: bool, msg: String)
signal server_lost(reason: String)
signal chat_received(sender: String, text: String, kind: int)   # kind 0 = chat, 1 = system
signal inventory_changed
signal container_changed
signal toast(msg: String)

var players := {}            # peer id -> {"name": String}
var in_game := false
var is_online := false
var port := Constants.DEFAULT_PORT
var local_name := "Steve"
var world_time := 0.3 * Constants.DAY_LENGTH
var game = null            # the active Game node (set by Game.gd)

# local player's view of their server-side inventory
var my_slots: Array = Inv.new_slots(Inv.SIZE)
var my_cursor := Inv.EMPTY
var container := {}          # open chest/furnace mirror: {kind, cell, slots, burn, burn_max, prog}
var stats := {"mined": 0, "placed": 0, "crafted": 0, "deaths": 0, "time": 0.0}

# server-only state
var inventories := {}        # peer -> Array of Vector3i slots (server)
var cursors := {}            # peer -> Vector3i held by the mouse cursor (server)
var opened := {}             # peer -> cell of the container they have open (server)
var chests := {}             # cell -> Array(27) of slots
var furnaces := {}           # cell -> {slots, burn, burn_max, prog}
var ready_peers: Array = []
var saved_players := {}      # name -> {"slots": Array}
var pending_seed := -1
var pending_edits := PackedInt32Array()
var _time_sync := 0.0


func _ready() -> void:
	multiplayer.peer_connected.connect(func(_id): pass)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_ok)
	multiplayer.connection_failed.connect(_on_connect_fail)
	multiplayer.server_disconnected.connect(_on_server_gone)


func _process(delta: float) -> void:
	if not in_game:
		return
	world_time = fmod(world_time + delta, Constants.DAY_LENGTH)
	stats["time"] += delta
	if multiplayer.is_server():
		_tick_furnaces(delta)
	if multiplayer.is_server() and is_online:
		_time_sync += delta
		if _time_sync > 5.0:
			_time_sync = 0.0
			sync_time.rpc(world_time)


# ===== connection management ======================================================
func host_game(port_in: int, pname: String, load_saved := false) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port_in, Constants.MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_online = true
	port = port_in
	local_name = pname
	players = {1: {"name": pname}}
	_prepare_world(load_saved)
	lobby_updated.emit()
	return OK


func join_game(ip: String, port: int, pname: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_online = true
	local_name = pname
	return OK


func start_offline(pname: String, load_saved: bool, force_seed := -1) -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_online = false
	local_name = pname
	players = {1: {"name": pname}}
	_prepare_world(load_saved)
	if force_seed >= 0:
		pending_seed = force_seed          # used by tests for reproducible worlds
	start_game()


func leave() -> void:
	if in_game and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		save_world()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	players.clear()
	inventories.clear()
	cursors.clear()
	opened.clear()
	chests.clear()
	furnaces.clear()
	ready_peers.clear()
	my_slots = Inv.new_slots(Inv.SIZE)
	my_cursor = Inv.EMPTY
	container = {}
	in_game = false
	is_online = false
	game = null
	stats = {"mined": 0, "placed": 0, "crafted": 0, "deaths": 0, "time": 0.0}


func _prepare_world(load_saved: bool) -> void:
	pending_seed = -1
	pending_edits = PackedInt32Array()
	saved_players = {}
	if load_saved and Save.has_world():
		var d := Save.read_world()
		pending_seed = int(d.get("seed", -1))
		pending_edits = d.get("edits", PackedInt32Array())
		world_time = float(d.get("time", world_time))
		if int(d.get("version", 1)) >= 2:
			saved_players = d.get("players", {})
			chests = d.get("chests", {})
			furnaces = d.get("furnaces", {})


func local_ips() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


func _on_connected_ok() -> void:
	register_player.rpc_id(1, local_name)
	connection_result.emit(true, "")


func _on_connect_fail() -> void:
	leave()
	connection_result.emit(false, "Could not reach the host.")


func _on_server_gone() -> void:
	server_lost.emit("Lost connection to the host.")   # Main frees the game, then calls leave()


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	var pname: String = players.get(id, {"name": "Player"})["name"]
	if inventories.has(id):
		saved_players[pname] = {"slots": _merged_inventory(id)}
	players.erase(id)
	ready_peers.erase(id)
	inventories.erase(id)
	cursors.erase(id)
	opened.erase(id)
	if game and game.has_method("remove_player"):
		game.remove_player(id)
	sync_lobby.rpc(players)
	announce("%s left the world." % pname)


# ===== lobby ======================================================================
@rpc("any_peer", "reliable")
func register_player(pname: String) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	pname = pname.strip_edges().left(16)
	if pname.is_empty():
		pname = "Player"
	var base := pname
	var n := 2
	var taken := true
	while taken:
		taken = false
		for p in players.values():
			if p["name"] == pname:
				taken = true
				pname = "%s%d" % [base, n]
				n += 1
	players[id] = {"name": pname}
	sync_lobby.rpc(players)
	if in_game:
		begin_game.rpc_id(id, Grid.seed_value, Grid.edits_to_array(), world_time)


@rpc("authority", "call_local", "reliable")
func sync_lobby(data: Dictionary) -> void:
	players = data
	lobby_updated.emit()


func start_game() -> void:
	if not multiplayer.is_server():
		return
	var s := pending_seed if pending_seed >= 0 else randi()
	begin_game.rpc(s, pending_edits, world_time)


@rpc("authority", "call_local", "reliable")
func begin_game(seed_value: int, edits: PackedInt32Array, t: float) -> void:
	Grid.generate(seed_value)
	Grid.apply_edits_array(edits)
	world_time = t
	in_game = true
	stats = {"mined": 0, "placed": 0, "crafted": 0, "deaths": 0, "time": 0.0}
	game_started.emit()


@rpc("authority", "unreliable")
func sync_time(t: float) -> void:
	world_time = t


# ===== spawning / inventory ===========================================================
@rpc("any_peer", "call_local", "reliable")
func client_ready() -> void:
	if not multiplayer.is_server() or game == null:
		return
	var id := _sender()
	_ensure_inventory(id)
	var old = game.get_player(id)
	var resync: bool = old != null and ready_peers.has(id)      # a repeat request = that peer never got its player
	if resync and id != 1:
		# Respawn the player from scratch at the same spot: a brand-new spawn packet always reaches the client.
		var keep_pos: Vector2 = old.position
		var keep_hp: int = old.health
		old.free()
		game.spawn_player(id, keep_pos)
		var fresh = game.get_player(id)
		if fresh:
			fresh.health = keep_hp
	else:
		game.spawn_player(id)
	if not ready_peers.has(id):
		ready_peers.append(id)
	for node in game.all_players():          # reveal every player/mob to every loaded peer
		reveal(node.sync)
	for node in game.mobs_node.get_children():
		reveal(node.sync)
	_push_inventory(id)
	if not resync:
		announce("%s joined the world." % players[id]["name"])


func reveal(sync: MultiplayerSynchronizer) -> void:
	for peer in ready_peers:
		if peer != 1:
			sync.set_visibility_for(peer, true)


func _ensure_inventory(id: int) -> void:
	if inventories.has(id):
		return
	var pname: String = players[id]["name"]
	var inv: Array
	if saved_players.has(pname) and saved_players[pname].has("slots"):
		inv = saved_players[pname]["slots"].duplicate()
	else:
		inv = Inv.new_slots(Inv.SIZE)
		inv[0] = Vector3i(Constants.B.DIRT, 10, 0)
	inventories[id] = inv
	cursors[id] = Inv.EMPTY


func _push_inventory(id: int) -> void:
	set_inventory.rpc_id(id, inventories[id], cursors.get(id, Inv.EMPTY))


@rpc("authority", "call_local", "reliable")
func set_inventory(slots: Array, cursor: Vector3i) -> void:
	my_slots = slots.duplicate()
	my_cursor = cursor
	inventory_changed.emit()


@rpc("authority", "call_local", "reliable")
func toast_peer(msg: String) -> void:
	toast.emit(msg)


func held_item() -> Vector3i:
	var sel: int = game.selected_slot if game else 0
	return my_slots[sel] if my_slots.size() == Inv.SIZE else Inv.EMPTY


func table_near() -> bool:
	return game != null and game.local_player != null and Grid.block_near(game.local_player.position, Constants.B.CRAFTING_TABLE, 5)


func give(id: int, item: int, n: int) -> int:
	## Server: add items to a player's inventory. Returns how many did not fit.
	var left := Inv.add(inventories[id], item, n)
	_push_inventory(id)
	return left


func _merged_inventory(id: int) -> Array:
	var inv: Array = inventories[id].duplicate()
	var cur: Vector3i = cursors.get(id, Inv.EMPTY)
	if not Inv.is_empty(cur):
		Inv.add(inv, cur.x, cur.y, cur.z)
	return inv


func _use_tool(id: int, slot: int, amount := 1) -> void:
	var inv: Array = inventories[id]
	var s: Vector3i = inv[slot]
	if not Constants.is_tool(s.x):
		return
	var d := s.z - amount
	if d <= 0:
		inv[slot] = Inv.EMPTY
		toast_peer.rpc_id(id, "Your %s broke!" % Constants.item_name(s.x))
	else:
		inv[slot] = Vector3i(s.x, s.y, d)


# ===== block requests (client -> server -> everyone) =================================
func _player_node(id: int):
	if game == null:
		return null
	return game.get_player(id)


func _in_reach(p, cell: Vector2i, extra := 1.5) -> bool:
	return (p.position + Vector2(0, -14)).distance_to(Grid.cell_center(cell)) <= (Constants.REACH + extra) * Constants.TILE


@rpc("any_peer", "call_local", "reliable")
func req_break(cell: Vector2i, slot: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p = _player_node(id)
	if p == null or p.dead or not inventories.has(id) or not _in_reach(p, cell):
		return
	slot = clampi(slot, 0, Inv.HOTBAR - 1)
	var b := Grid.get_block(cell)
	if b == Constants.B.AIR or not Constants.BLOCKS.has(b):
		return
	var info: Dictionary = Constants.BLOCKS[b]
	if info["hardness"] < 0.0:
		return
	var held: Vector3i = inventories[id][slot]
	if info["tier"] > 0:
		if not (Constants.tool_type(held.x) == "pickaxe" and Constants.tool_tier(held.x) >= info["tier"]):
			return
	var kind := _container_kind(cell)
	if kind != 0:
		for s in _container_slots(cell):
			if not Inv.is_empty(s):
				toast_peer.rpc_id(id, "Empty it first!")
				return
	var drop: int = info["drop"]
	if drop != Constants.B.AIR and not Inv.can_add(inventories[id], drop, 1):
		toast_peer.rpc_id(id, "Inventory full!")
		return
	if kind != 0:
		for peer in _viewers(cell):
			opened.erase(peer)
			container_closed.rpc_id(peer)
		chests.erase(cell)
		furnaces.erase(cell)
	apply_block.rpc(cell, Constants.B.AIR)
	if drop != Constants.B.AIR:
		Inv.add(inventories[id], drop, 1)
	if b == Constants.B.LEAVES and randf() < 0.2:
		Inv.add(inventories[id], Constants.I.STICK, 1)
	_use_tool(id, slot)
	_push_inventory(id)


@rpc("any_peer", "call_local", "reliable")
func req_place(cell: Vector2i, slot: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p = _player_node(id)
	if p == null or p.dead or not inventories.has(id):
		return
	slot = clampi(slot, 0, Inv.HOTBAR - 1)
	var s: Vector3i = inventories[id][slot]
	if Inv.is_empty(s) or not Constants.is_placeable(s.x):
		return
	if not Grid.can_place_at(cell) or not _in_reach(p, cell):
		return
	if Constants.is_solid_id(s.x) and overlaps_player(cell):
		return
	inventories[id][slot] = Vector3i(s.x, s.y - 1, s.z) if s.y > 1 else Inv.EMPTY
	apply_block.rpc(cell, s.x)
	if s.x == Constants.B.CHEST:
		chests[cell] = Inv.new_slots(27)
	elif s.x == Constants.B.FURNACE:
		furnaces[cell] = {"slots": Inv.new_slots(3), "burn": 0.0, "burn_max": 1.0, "prog": 0.0}
	_push_inventory(id)


func overlaps_player(cell: Vector2i) -> bool:
	if game == null:
		return false
	var cr := Rect2(cell.x * Constants.TILE, cell.y * Constants.TILE, Constants.TILE, Constants.TILE)
	for p in game.all_players():
		if p.dead:
			continue
		if cr.intersects(Rect2(p.position.x - 6, p.position.y - 28, 12, 28)):
			return true
	return false


@rpc("authority", "call_local", "reliable")
func apply_block(cell: Vector2i, id: int) -> void:
	Grid.set_block(cell, id)


var _attack_t := {}


@rpc("any_peer", "call_local", "reliable")
func req_attack(mob_name: String, slot: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p = _player_node(id)
	var m = game.mobs_node.get_node_or_null(mob_name) if game else null
	if p == null or p.dead or m == null or not inventories.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_attack_t.get(id, 0)) < 300:
		return
	if (p.position + Vector2(0, -14)).distance_to(m.position + Vector2(0, -13)) > (Constants.REACH + 1.5) * Constants.TILE:
		return
	_attack_t[id] = now
	slot = clampi(slot, 0, Inv.HOTBAR - 1)
	var held: Vector3i = inventories[id][slot]
	var dmg: int = Constants.TOOL_DAMAGE[0]
	if Constants.is_tool(held.x):
		var tier := Constants.tool_tier(held.x)
		dmg = Constants.SWORD_DAMAGE[tier] if Constants.tool_type(held.x) == "sword" else Constants.TOOL_DAMAGE[tier]
		_use_tool(id, slot)
		_push_inventory(id)
	m.damage(dmg, 1 if m.position.x >= p.position.x else -1)


# ===== crafting ==========================================================================
@rpc("any_peer", "call_local", "reliable")
func req_craft(index: int) -> void:
	if not multiplayer.is_server() or index < 0 or index >= Constants.RECIPES.size():
		return
	var id := _sender()
	var p = _player_node(id)
	if p == null or p.dead or not inventories.has(id):
		return
	var r: Dictionary = Constants.RECIPES[index]
	if r["station"] == "table" and not Grid.block_near(p.position, Constants.B.CRAFTING_TABLE, 5):
		toast_peer.rpc_id(id, "You need a crafting table nearby!")
		return
	var tmp: Array = inventories[id].duplicate()
	for item in r["in"]:
		if not Inv.take(tmp, item, r["in"][item]):
			return
	if Inv.add(tmp, r["out"], r["n"]) != 0:
		toast_peer.rpc_id(id, "Inventory full!")
		return
	inventories[id] = tmp
	_push_inventory(id)
	crafted_ok.rpc_id(id, r["name"])


@rpc("authority", "call_local", "reliable")
func crafted_ok(rname: String) -> void:
	stats["crafted"] += 1
	Sfx.play("craft", false)
	toast.emit("Crafted: %s" % rname)


# ===== containers (chest / furnace) + cursor clicks ======================================
func _container_kind(cell: Vector2i) -> int:
	var b := Grid.get_block(cell)
	return 1 if b == Constants.B.CHEST else (2 if b == Constants.B.FURNACE else 0)


func _container_slots(cell: Vector2i) -> Array:
	match _container_kind(cell):
		1:
			if not chests.has(cell):
				chests[cell] = Inv.new_slots(27)
			return chests[cell]
		2:
			if not furnaces.has(cell):
				furnaces[cell] = {"slots": Inv.new_slots(3), "burn": 0.0, "burn_max": 1.0, "prog": 0.0}
			return furnaces[cell]["slots"]
	return []


func _viewers(cell: Vector2i) -> Array:
	var out := []
	for peer in opened:
		if opened[peer] == cell:
			out.append(peer)
	return out


func _push_container_to(peer: int, cell: Vector2i) -> void:
	var slots := _container_slots(cell)
	var f = furnaces.get(cell, null)
	container_sync.rpc_id(peer, _container_kind(cell), cell, slots,
		f["burn"] if f else 0.0, f["burn_max"] if f else 1.0, f["prog"] if f else 0.0)


func _push_container(cell: Vector2i) -> void:
	for peer in _viewers(cell):
		_push_container_to(peer, cell)


@rpc("authority", "call_local", "reliable")
func container_sync(kind: int, cell: Vector2i, slots: Array, burn: float, burn_max: float, prog: float) -> void:
	container = {"kind": kind, "cell": cell, "slots": slots.duplicate(), "burn": burn, "burn_max": burn_max, "prog": prog}
	container_changed.emit()


@rpc("authority", "call_local", "reliable")
func container_closed() -> void:
	container = {}
	container_changed.emit()


@rpc("any_peer", "call_local", "reliable")
func req_open(cell: Vector2i) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p = _player_node(id)
	if p == null or p.dead or _container_kind(cell) == 0 or not _in_reach(p, cell):
		return
	opened[id] = cell
	_push_container_to(id, cell)


@rpc("any_peer", "call_local", "reliable")
func req_close() -> void:
	if multiplayer.is_server():
		opened.erase(_sender())


func _open_cell(id: int):
	if not opened.has(id):
		return null
	var cell: Vector2i = opened[id]
	var p = _player_node(id)
	if p == null or _container_kind(cell) == 0 or not _in_reach(p, cell, 3.5):
		opened.erase(id)
		container_closed.rpc_id(id)
		return null
	return cell


func _accepts(kind: int, idx: int) -> Callable:
	if kind == 2:
		match idx:
			0: return func(item): return Constants.SMELT.has(item)
			1: return func(item): return Constants.FUEL.has(item)
			_: return func(_item): return false
	return Callable()


func _into_container(kind: int, cont: Array, s: Vector3i) -> int:
	## Quick-move helper: returns how many of the stack did not fit.
	if kind == 1:
		return Inv.add(cont, s.x, s.y, s.z)
	var targets := []
	if Constants.SMELT.has(s.x):
		targets.append(0)
	if Constants.FUEL.has(s.x):
		targets.append(1)
	var left := s.y
	for t in targets:
		var cur: Vector3i = cont[t]
		if Inv.is_empty(cur):
			var m := mini(left, Constants.max_stack(s.x))
			cont[t] = Vector3i(s.x, m, s.z)
			left -= m
		elif cur.x == s.x and cur.y < Constants.max_stack(s.x):
			var m2 := mini(left, Constants.max_stack(s.x) - cur.y)
			cont[t] = Vector3i(cur.x, cur.y + m2, cur.z)
			left -= m2
		if left <= 0:
			break
	return left


@rpc("any_peer", "call_local", "reliable")
func req_click(kind: int, idx: int, button: int, shift: bool) -> void:
	## kind 0 = own inventory slot, 1 = open container slot, 2 = trash. Pure Minecraft cursor semantics.
	if not multiplayer.is_server():
		return
	var id := _sender()
	if not inventories.has(id):
		return
	var inv: Array = inventories[id]
	var cur: Vector3i = cursors.get(id, Inv.EMPTY)
	var cell = _open_cell(id)
	var ckind := _container_kind(cell) if cell != null else 0
	var cont: Array = _container_slots(cell) if cell != null else []
	match kind:
		0:
			if idx < 0 or idx >= Inv.SIZE or button < 1 or button > 2:
				return
			if shift:
				var s: Vector3i = inv[idx]
				if not Inv.is_empty(s):
					var left: int
					if cell != null:
						left = _into_container(ckind, cont, s)
					elif idx < Inv.HOTBAR:
						left = Inv.add(inv, s.x, s.y, s.z, Inv.HOTBAR, Inv.SIZE)
					else:
						left = Inv.add(inv, s.x, s.y, s.z, 0, Inv.HOTBAR)
					inv[idx] = Vector3i(s.x, left, s.z) if left > 0 else Inv.EMPTY
			else:
				cur = Inv.click(inv, idx, cur, button)
		1:
			if cell == null or idx < 0 or idx >= cont.size() or button < 1 or button > 2:
				return
			if shift:
				var s2: Vector3i = cont[idx]
				if not Inv.is_empty(s2):
					var left2 := Inv.add(inv, s2.x, s2.y, s2.z)
					cont[idx] = Vector3i(s2.x, left2, s2.z) if left2 > 0 else Inv.EMPTY
			else:
				cur = Inv.click(cont, idx, cur, button, _accepts(ckind, idx), ckind == 2 and idx == 2)
		2:
			cur = Inv.EMPTY
	cursors[id] = cur
	_push_inventory(id)
	if cell != null:
		_push_container(cell)


# ---- furnace simulation (host only) ----------------------------------------------------------
var _furn_push := 0.0


func _tick_furnaces(delta: float) -> void:
	_furn_push += delta
	var push := _furn_push >= 0.25
	if push:
		_furn_push = 0.0
	for cell in furnaces.keys():
		if Grid.get_block(cell) != Constants.B.FURNACE:
			furnaces.erase(cell)
			continue
		var f: Dictionary = furnaces[cell]
		var sl: Array = f["slots"]
		var inp: Vector3i = sl[0]
		var fuel: Vector3i = sl[1]
		var out: Vector3i = sl[2]
		var result := -1
		if not Inv.is_empty(inp) and Constants.SMELT.has(inp.x):
			result = Constants.SMELT[inp.x]
		var can: bool = result != -1 and (Inv.is_empty(out) or (out.x == result and out.y < Constants.max_stack(result)))
		if f["burn"] > 0.0:
			f["burn"] = maxf(0.0, f["burn"] - delta)
			f["dirty"] = true
		if can and f["burn"] <= 0.0 and not Inv.is_empty(fuel) and Constants.FUEL.has(fuel.x):
			f["burn"] = Constants.FUEL[fuel.x]
			f["burn_max"] = f["burn"]
			sl[1] = Vector3i(fuel.x, fuel.y - 1, 0) if fuel.y > 1 else Inv.EMPTY
			f["dirty"] = true
		if f["burn"] > 0.0 and can:
			f["prog"] += delta
			f["dirty"] = true
			if f["prog"] >= Constants.SMELT_TIME:
				f["prog"] = 0.0
				sl[0] = Vector3i(inp.x, inp.y - 1, 0) if inp.y > 1 else Inv.EMPTY
				sl[2] = Vector3i(result, 1 if Inv.is_empty(out) else out.y + 1, 0)
		elif f["prog"] > 0.0:
			f["prog"] = maxf(0.0, f["prog"] - delta * 2.0)
			f["dirty"] = true
		if push and f.get("dirty", false):
			f["dirty"] = false
			_push_container(cell)


# ===== chat / events ==================================================================
@rpc("any_peer", "call_local", "reliable")
func chat_to_server(text: String) -> void:
	if not multiplayer.is_server():
		return
	text = text.strip_edges().left(140)
	if text.is_empty():
		return
	var id := _sender()
	chat_msg.rpc(players.get(id, {"name": "?"})["name"], text, 0)


func announce(text: String) -> void:
	if multiplayer.is_server():
		chat_msg.rpc("", text, 1)


@rpc("authority", "call_local", "reliable")
func chat_msg(sender: String, text: String, kind: int) -> void:
	chat_received.emit(sender, text, kind)


@rpc("any_peer", "call_local", "reliable")
func report_death(cause: String) -> void:
	if multiplayer.is_server():
		announce("%s %s" % [players.get(_sender(), {"name": "Someone"})["name"], cause])


# ===== persistence ======================================================================
func save_world() -> void:
	if not in_game or not multiplayer.is_server():
		return
	var pl := saved_players.duplicate(true)
	for id in inventories:
		if players.has(id):
			pl[players[id]["name"]] = {"slots": _merged_inventory(id)}
	Save.write_world({
		"version": 2,
		"seed": Grid.seed_value,
		"edits": Grid.edits_to_array(),
		"time": world_time,
		"players": pl,
		"chests": chests.duplicate(true),
		"furnaces": furnaces.duplicate(true),
	})
