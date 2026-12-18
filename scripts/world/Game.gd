extends Node2D
## Game.gd - the playing scene. Builds the world view from the data grid, owns the
## MultiplayerSpawner, drives day/night and hosts the HUD.

const T := Constants.TILE

var tilemap: TileMapLayer
var players_node: Node2D
var spawner: MultiplayerSpawner
var canvas_mod: CanvasModulate
var hud
var local_player: Player = null
var selected_slot := 0
var ui_open := false
var _autosave := 0.0
var _no_player_t := 0.0
var _retries := 0
var mobs_node: Node2D
var lights := {}                  # torch cell -> PointLight2D
var _light_tex: GradientTexture2D
var mob_spawner: MultiplayerSpawner
var _mob_seq := 0
var _mob_t := 4.0

signal quit_requested


func _ready() -> void:
	Net.game = self
	# --- sky (screen space) + world view
	var sky := SkyLayer.new()
	sky.name = "Sky"
	sky.game = self
	add_child(sky)
	canvas_mod = CanvasModulate.new()
	add_child(canvas_mod)
	add_child(preload("res://scripts/world/Backdrop.gd").new())
	tilemap = TileMapLayer.new()
	tilemap.name = "Terrain"
	tilemap.tile_set = TileFactory.get_tileset()
	add_child(tilemap)
	_fill_tilemap()
	_make_light_texture()
	for c in Grid.edits:
		if Grid.edits[c] == Constants.B.TORCH:
			_set_torch(c, true)
	players_node = Node2D.new()
	players_node.name = "Players"
	add_child(players_node)
	spawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.spawn_path = NodePath("../Players")
	spawner.spawn_function = _spawn_fn
	mobs_node = Node2D.new()
	mobs_node.name = "Mobs"
	add_child(mobs_node)
	mob_spawner = MultiplayerSpawner.new()
	mob_spawner.name = "MobSpawner"
	add_child(mob_spawner)
	mob_spawner.spawn_path = NodePath("../Mobs")
	mob_spawner.spawn_function = _mob_spawn_fn
	var cursor := preload("res://scripts/world/Cursor.gd").new()
	cursor.game = self
	add_child(cursor)
	players_node.child_entered_tree.connect(_on_player_added)

	hud = preload("res://scripts/ui/HUD.gd").new()
	hud.name = "HUD"
	hud.game = self
	add_child(hud)

	Grid.block_changed.connect(_on_block_changed)
	Sfx.start_music()
	# tell the host we're loaded so it can spawn us (works for the host itself too)
	Net.client_ready.rpc_id(1)


func _exit_tree() -> void:
	if Net.game == self:
		Net.game = null
	Sfx.stop_music()


func _fill_tilemap() -> void:
	for y in Constants.WORLD_H:
		for x in Constants.WORLD_W:
			var id := Grid.get_block(Vector2i(x, y))
			if id != Constants.B.AIR:
				tilemap.set_cell(Vector2i(x, y), 0, Vector2i(id - 1, 0))


func _make_light_texture() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	_light_tex = GradientTexture2D.new()
	_light_tex.gradient = grad
	_light_tex.fill = GradientTexture2D.FILL_RADIAL
	_light_tex.fill_from = Vector2(0.5, 0.5)
	_light_tex.fill_to = Vector2(1.0, 0.5)
	_light_tex.width = 192
	_light_tex.height = 192


func _set_torch(cell: Vector2i, on: bool) -> void:
	if on and not lights.has(cell):
		var l := PointLight2D.new()
		l.texture = _light_tex
		l.color = Color("ffc468")
		l.position = Grid.cell_center(cell) + Vector2(0, -2)
		l.energy = 0.0
		add_child(l)
		lights[cell] = l
	elif not on and lights.has(cell):
		lights[cell].queue_free()
		lights.erase(cell)


func _on_block_changed(cell: Vector2i, id: int, old_id: int) -> void:
	if id == Constants.B.TORCH:
		_set_torch(cell, true)
	elif old_id == Constants.B.TORCH:
		_set_torch(cell, false)
	if id == Constants.B.AIR:
		tilemap.erase_cell(cell)
	else:
		tilemap.set_cell(cell, 0, Vector2i(id - 1, 0))
	if DisplayServer.get_name() == "headless":
		return
	var info_id := old_id if id == Constants.B.AIR else id
	if info_id != Constants.B.AIR:
		_burst(cell, Constants.BLOCKS[info_id]["color"])
	var near: bool = local_player != null and local_player.position.distance_to(Grid.cell_center(cell)) < 12 * T
	if near:
		Sfx.play("break" if id == Constants.B.AIR else "place")


func _burst(cell: Vector2i, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = Grid.cell_center(cell)
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 10
	p.lifetime = 0.5
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 80.0
	p.spread = 180.0
	p.gravity = Vector2(0, 300)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = color
	p.z_index = 10
	add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


# ---- players ----------------------------------------------------------------------------------
func _spawn_fn(data: Dictionary) -> Node:
	var p := Player.new()
	p.setup(int(data["id"]), str(data["name"]), data["pos"])
	return p


func spawn_player(id: int, at := Vector2.INF) -> void:
	if get_player(id) != null:
		return
	spawner.spawn({
		"id": id,
		"name": Net.players[id]["name"],
		"pos": at if at != Vector2.INF else Grid.spawn_point(players_node.get_child_count()),
	})


func remove_player(id: int) -> void:
	var p = get_player(id)
	if p:
		p.queue_free()


func get_player(id: int):
	return players_node.get_node_or_null(str(id))


func all_players() -> Array:
	return players_node.get_children()


func _on_player_added(node: Node) -> void:
	var p := node as Player
	if p and p.is_multiplayer_authority():
		local_player = p
		p.died.connect(func(cause): hud.show_game_over(cause))


# ---- mobs (host simulates, everyone renders) -------------------------------------------------
func _mob_spawn_fn(data: Dictionary) -> Node:
	var m := Mob.new()
	m.setup(int(data["id"]), data["pos"])
	return m


func spawn_mob(pos: Vector2) -> Node:
	if not multiplayer.is_server():
		return null
	_mob_seq += 1
	var m = mob_spawner.spawn({"id": _mob_seq, "pos": pos})
	if m:
		Net.reveal(m.sync)
	return m


func nearest_player(pos: Vector2, max_dist: float):
	var best = null
	var bd := max_dist
	for p in players_node.get_children():
		if p.dead:
			continue
		var d: float = p.position.distance_to(pos)
		if d < bd:
			bd = d
			best = p
	return best


func mob_at(point: Vector2):
	for m in mobs_node.get_children():
		if Rect2(m.position.x - 9, m.position.y - Mob.HEIGHT - 3, 18, Mob.HEIGHT + 6).has_point(point):
			return m
	return null


func _server_mobs(delta: float) -> void:
	_mob_t -= delta
	if _mob_t > 0.0:
		return
	_mob_t = 2.5
	if SkyLayer.daylight() > 0.35:
		return
	var alive := []
	for p in players_node.get_children():
		if not p.dead:
			alive.append(p)
	if alive.is_empty() or mobs_node.get_child_count() >= mini(3 + alive.size() * 2, 10):
		return
	var p = alive.pick_random()
	var x := clampi(int(p.position.x / T) + (1 if randf() < 0.5 else -1) * randi_range(16, 26), 2, Constants.WORLD_W - 3)
	var gy := Grid.ground_y(x)
	if Grid.get_block(Vector2i(x, gy - 1)) != Constants.B.AIR or Grid.get_block(Vector2i(x, gy - 2)) != Constants.B.AIR:
		return
	spawn_mob(Vector2(x * T + T * 0.5, gy * T - 0.5))


func respawn_local() -> void:
	if local_player:
		local_player.respawn(Grid.spawn_point(0))


func mouse_over_ui() -> bool:
	return hud != null and hud.mouse_over_ui()


func _held_name() -> String:
	var s := Net.held_item()
	return Constants.item_name(s.x) if not Inv.is_empty(s) else "bare hands"


# ---- AI context ----------------------------------------------------------------------------------
func ai_context() -> Dictionary:
	var inv := {}
	for s in Net.my_slots:
		if not Inv.is_empty(s):
			inv[Constants.item_name(s.x)] = inv.get(Constants.item_name(s.x), 0) + s.y
	var depth := 0
	var health := Constants.MAX_HEALTH
	if local_player:
		var c := Grid.to_cell(local_player.position)
		depth = Grid.depth_at(local_player.position)
		health = local_player.health
	return {
		"depth": depth,
		"time": "day" if SkyLayer.daylight() > 0.4 else "night",
		"inventory": inv,
		"tool": _held_name(),
		"health": health,
		"players_online": Net.players.size(),
	}


# ---- per-frame --------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	# Safety net: if our own player never showed up, ask the host to send it again.
	if local_player == null or not is_instance_valid(local_player):
		local_player = null
		_no_player_t += delta
		if _no_player_t > 4.0 and _retries < 5:
			_no_player_t = 0.0
			_retries += 1
			Net.toast.emit("Re-syncing your player...")
			Net.client_ready.rpc_id(1)
	else:
		_no_player_t = 0.0
	var dl := SkyLayer.daylight()
	var tint := Color(0.32, 0.36, 0.62).lerp(Color.WHITE, dl)
	if local_player:
		var c := Grid.to_cell(local_player.position)
		var depth := Grid.depth_at(local_player.position)
		tint = tint.lerp(tint * 0.42, clampf((depth - 6) / 30.0, 0.0, 1.0))
		if local_player.camera:
			local_player.camera.zoom = local_player.camera.zoom.lerp(Vector2.ONE * float(Save.get_s("zoom")), 0.2)
	canvas_mod.color = tint
	var bright := (tint.r + tint.g + tint.b) / 3.0
	var energy := clampf(1.0 - bright, 0.0, 1.0) * 1.7
	var flick := 1.0 + sin(Time.get_ticks_msec() / 110.0) * 0.04
	for l in lights.values():
		l.energy = energy * flick
	if multiplayer.is_server() and Net.in_game:
		_server_mobs(delta)
		_autosave += delta
		if _autosave > 45.0:
			_autosave = 0.0
			Net.save_world()
			Net.toast.emit("World saved")
