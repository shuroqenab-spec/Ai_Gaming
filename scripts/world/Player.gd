class_name Player
extends Node2D
## One player avatar. Authority = the owning peer. Movement/collision is done against the Grid data
## (AABB vs. tiles), not the TileMapLayer, so the data grid stays the source of truth.
## A MultiplayerSynchronizer replicates net_pos/velocity/facing/health/tier/mining/dead/name.

signal died(cause: String)

const T := Constants.TILE
const HALF_W := 6.0
const HEIGHT := 28.0

var peer_id := 1
var display_name := "Player"
var velocity := Vector2.ZERO
var facing := 1
var health := Constants.MAX_HEALTH
var held := 0               # item id in the selected hotbar slot (replicated so others see it)
var mining := false
var dead := false
var net_pos := Vector2.ZERO

var on_floor := false
var in_water := false
var coyote := 0.0
var fall_top := 0.0
var mine_cell := Vector2i(-99, -99)
var mine_progress := 0.0
var place_cd := 0.0
var lava_cd := 0.0
var regen_t := 0.0
var since_hurt := 99.0
var anim_t := 0.0
var hurt_flash := 0.0
var mine_sfx := 0.0
var camera: Camera2D
var shake := 0.0
var attack_cd := 0.0
var _body_color := Color.WHITE
var sync: MultiplayerSynchronizer


func setup(id: int, pname: String, pos: Vector2) -> void:
	peer_id = id
	display_name = pname
	name = str(id)
	position = pos
	net_pos = pos
	fall_top = pos.y
	_body_color = Color.from_hsv(fmod(id * 0.137 + 0.05, 1.0), 0.6, 0.85)
	_build_sync()
	set_multiplayer_authority(id)        # recursive: includes the synchronizer child


func _build_sync() -> void:
	sync = MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.public_visibility = false      # host reveals players only to peers that finished loading
	var cfg := SceneReplicationConfig.new()
	for prop in ["net_pos", "velocity"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop in ["facing", "health", "held", "mining", "dead"]:
		var p2 := NodePath(".:" + prop)
		cfg.add_property(p2)
		cfg.property_set_spawn(p2, true)
		cfg.property_set_replication_mode(p2, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	sync.root_path = NodePath("..")
	add_child(sync)


func _ready() -> void:
	if is_multiplayer_authority() and not multiplayer.is_server():
		# The owner is the one who SENDS this player's state, so it must be visible to others on the owner's side.
		# (The host's copy stays hidden until each peer finishes loading - that only gates the host's own sends/spawns.)
		sync.public_visibility = true
	if is_multiplayer_authority():
		camera = Camera2D.new()
		camera.position_smoothing_enabled = true
		camera.position_smoothing_speed = 10.0
		camera.zoom = Vector2.ONE * float(Save.get_s("zoom"))
		camera.limit_left = 0
		camera.limit_right = Constants.WORLD_W * T
		camera.limit_bottom = Constants.WORLD_H * T
		camera.limit_top = -40 * T
		camera.offset = Vector2(0, -14)
		add_child(camera)
		camera.make_current()


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	delta = minf(delta, 0.033)
	anim_t += delta
	hurt_flash = maxf(0.0, hurt_flash - delta)
	if is_multiplayer_authority():
		_local_update(delta)
		net_pos = position
	else:
		position = position.lerp(net_pos, 1.0 - exp(-20.0 * delta))
	queue_redraw()


# ---------------------------------------------------------------------------------------
func _blocked() -> bool:
	return dead or Net.game == null or Net.game.ui_open


func _local_update(delta: float) -> void:
	var held_slot := Net.held_item()
	held = held_slot.x if not Inv.is_empty(held_slot) else 0
	var blocked := _blocked()
	var dir := 0.0 if blocked else Input.get_axis("p1_left", "p1_right")
	var center := Grid.to_cell(position + Vector2(0, -10))
	in_water = Grid.get_block(center) == Constants.B.WATER

	var on_ladder := Grid.get_block(center) == Constants.B.LADDER or Grid.get_block(Grid.to_cell(position + Vector2(0, -2))) == Constants.B.LADDER
	var speed := Constants.WALK_SPEED * (0.55 if in_water else (0.6 if on_ladder else 1.0))
	velocity.x = move_toward(velocity.x, dir * speed, (900.0 if on_floor else 520.0) * delta)
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1

	var jump_down := (not blocked) and Input.is_action_pressed("p1_jump")
	var jump_pressed := (not blocked) and Input.is_action_just_pressed("p1_jump")
	if on_ladder:
		var climb := 0.0
		if not blocked:
			climb = (-1.0 if Input.is_action_pressed("p1_jump") else 0.0) + (1.0 if Input.is_action_pressed("p1_down") else 0.0)
		velocity.y = climb * 64.0
		fall_top = position.y
	elif in_water:
		velocity.y = move_toward(velocity.y, -70.0 if jump_down else 45.0, 700.0 * delta)
		fall_top = position.y
	else:
		velocity.y = minf(velocity.y + Constants.GRAVITY * delta, Constants.TERMINAL_SPEED)
	# leave the water over a one-block bank: hop out while holding jump and pushing toward it
	var wet := in_water or Grid.get_block(Grid.to_cell(position + Vector2(0, -2))) == Constants.B.WATER or Grid.get_block(Grid.to_cell(position + Vector2(0, 4))) == Constants.B.WATER
	if wet and jump_down and dir != 0.0 and Grid.box_collides(position + Vector2(dir * 3.0, 0), HALF_W, HEIGHT) \
			and not Grid.box_collides(position + Vector2(dir * 3.0, -T), HALF_W, HEIGHT):
		velocity.y = -175.0
	coyote = 0.1 if on_floor else maxf(0.0, coyote - delta)
	if jump_pressed and coyote > 0.0 and not in_water and not on_ladder:
		velocity.y = -Constants.JUMP_SPEED
		coyote = 0.0
		on_floor = false
		Sfx.play("jump")

	var was_floor := on_floor
	_move(delta)
	if not on_floor:
		fall_top = minf(fall_top, position.y)
	elif not was_floor:
		var dist := position.y - fall_top
		if dist > 4.6 * T and not in_water:
			take_damage(int(dist / T - 3.5), "fell from a high place")
			shake = 0.25
	if on_floor:
		fall_top = position.y

	_hazards(delta)
	if not blocked:
		_mine_and_place(delta)
	else:
		mine_progress = 0.0
		mining = false

	since_hurt += delta
	if health < Constants.MAX_HEALTH and since_hurt > 6.0 and not dead:
		regen_t += delta
		if regen_t > 3.0:
			regen_t = 0.0
			health += 1

	if camera:
		shake = maxf(0.0, shake - delta)
		camera.offset = Vector2(0, -14) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 6.0


func _collides() -> bool:
	var x0 := floori((position.x - HALF_W) / T)
	var x1 := floori((position.x + HALF_W - 0.01) / T)
	var y0 := floori((position.y - HEIGHT) / T)
	var y1 := floori((position.y - 0.01) / T)
	for cx in range(x0, x1 + 1):
		for cy in range(y0, y1 + 1):
			if Grid.is_solid(Vector2i(cx, cy)):
				return true
	return false


func _move(delta: float) -> void:
	var was_on_floor := on_floor
	var impact := velocity.y
	var dx := velocity.x * delta
	position.x += dx
	if _collides():
		var stepped := false
		if on_floor and dx != 0.0:
			position.y -= T
			if _collides():
				position.y += T
			else:
				stepped = true
		if not stepped:
			position.x -= dx
			velocity.x = 0.0
	var dy := velocity.y * delta
	position.y += dy
	on_floor = false
	if _collides():
		if dy > 0.0:
			position.y = floorf(position.y / T) * T - 0.001
			on_floor = true
		else:
			position.y = (floorf((position.y - HEIGHT) / T) + 1.0) * T + HEIGHT + 0.001
		velocity.y = 0.0
	elif dy >= 0.0:
		# ground probe so on_floor is stable while standing
		position.y += 0.05
		if _collides():
			on_floor = true
			velocity.y = 0.0
		position.y -= 0.05
	if on_floor and not was_on_floor and impact > 140.0 and is_multiplayer_authority():
		Sfx.play("land")   # Role 1 landing sound (assets/sounds/LandSound.ogg)


func _hazards(delta: float) -> void:
	lava_cd -= delta
	var feet := Grid.get_block(Grid.to_cell(position + Vector2(0, -2)))
	var mid := Grid.get_block(Grid.to_cell(position + Vector2(0, -14)))
	if (feet == Constants.B.LAVA or mid == Constants.B.LAVA) and lava_cd <= 0.0:
		lava_cd = 0.45
		take_damage(3, "tried to swim in lava")
		velocity.y = minf(velocity.y, -60.0)
	if position.y > (Constants.WORLD_H + 6) * T:
		take_damage(999, "fell out of the world")


func take_damage(amount: int, cause: String) -> void:
	if dead or amount <= 0:
		return
	health -= amount
	since_hurt = 0.0
	hurt_flash = 0.3
	shake = 0.2
	Sfx.play("hurt")
	if health <= 0:
		health = 0
		dead = true
		Net.stats["deaths"] += 1
		Sfx.play("death", false)
		Net.report_death.rpc_id(1, "%s." % cause)
		died.emit(cause)


@rpc("any_peer", "call_local", "reliable")
func take_hit(dmg: int, dir: int, cause: String) -> void:
	## Called by the host when a mob lands a hit; only the owning peer applies it to itself.
	var s := multiplayer.get_remote_sender_id()
	if (s != 0 and s != 1) or not is_multiplayer_authority():
		return
	velocity = Vector2(dir * 150.0, -140.0)
	on_floor = false
	take_damage(dmg, cause)


func respawn(pos: Vector2) -> void:
	position = pos
	net_pos = pos
	velocity = Vector2.ZERO
	health = Constants.MAX_HEALTH
	dead = false
	fall_top = pos.y
	since_hurt = 0.0


func _mine_and_place(delta: float) -> void:
	mining = false
	place_cd -= delta
	if Net.game.mouse_over_ui():
		mine_progress = 0.0
		return
	var mp := get_global_mouse_position()
	var cell := Grid.to_cell(mp)
	var in_reach := (position + Vector2(0, -14)).distance_to(Grid.cell_center(cell)) <= Constants.REACH * T
	var slot: int = Net.game.selected_slot
	var hs: Vector3i = Net.held_item()
	attack_cd -= delta
	var mob = Net.game.mob_at(mp)
	if mob != null and (position + Vector2(0, -14)).distance_to(mob.position + Vector2(0, -13)) <= Constants.REACH * T:
		mine_progress = 0.0
		if Input.is_action_pressed("p1_mine"):
			mining = true
			facing = 1 if mp.x >= position.x else -1
			if attack_cd <= 0.0:
				attack_cd = 0.4
				Net.req_attack.rpc_id(1, mob.name, slot)
				Sfx.play("place")
		return
	if Input.is_action_pressed("p1_mine") and in_reach:
		var b := Grid.get_block(cell)
		var info = Constants.BLOCKS.get(b)
		if info != null and info["hardness"] >= 0.0:
			var ttype := Constants.tool_type(hs.x)
			var ttier := Constants.tool_tier(hs.x)
			if info["tier"] > 0 and not (ttype == "pickaxe" and ttier >= info["tier"]):
				if Input.is_action_just_pressed("p1_mine") or cell != mine_cell:
					Net.toast.emit("Need a %s pickaxe or better for %s!" % [Constants.TIER_NAMES[info["tier"]].to_lower(), info["name"]])
					Sfx.play("error")
				mine_cell = cell
				mine_progress = 0.0
				return
			var drop: int = info["drop"]
			if drop != Constants.B.AIR and not Inv.can_add(Net.my_slots, drop, 1):
				if Input.is_action_just_pressed("p1_mine") or cell != mine_cell:
					Net.toast.emit("Inventory full!")
					Sfx.play("error")
				mine_cell = cell
				mine_progress = 0.0
				return
			mining = true
			facing = 1 if mp.x >= position.x else -1
			if cell != mine_cell:
				mine_cell = cell
				mine_progress = 0.0
			var speed: float = Constants.TIER_SPEED[ttier] if (ttype == info["tool"] and ttype != "") else 1.0
			mine_progress += delta * speed / maxf(info["hardness"], 0.05)
			mine_sfx -= delta
			if mine_sfx <= 0.0:
				mine_sfx = 0.22
				Sfx.play("tick")
			if mine_progress >= 1.0:
				mine_progress = 0.0
				Net.stats["mined"] += 1
				Net.req_break.rpc_id(1, cell, slot)
		else:
			mine_progress = 0.0
	else:
		mine_progress = 0.0
		mine_cell = Vector2i(-99, -99)

	if Input.is_action_just_pressed("p1_place") and in_reach:
		var b2 := Grid.get_block(cell)
		if b2 == Constants.B.CRAFTING_TABLE:
			Net.game.hud.open_crafting()
			return
		if b2 == Constants.B.CHEST or b2 == Constants.B.FURNACE:
			Net.req_open.rpc_id(1, cell)
			return
	if Input.is_action_pressed("p1_place") and in_reach and place_cd <= 0.0:
		if not Inv.is_empty(hs) and Constants.is_placeable(hs.x) and Grid.can_place_at(cell):
			if not (Constants.is_solid_id(hs.x) and Net.overlaps_player(cell)):
				place_cd = 0.18
				Net.stats["placed"] += 1
				Net.req_place.rpc_id(1, cell, slot)


# ---- rendering -----------------------------------------------------------------------------
func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	var rx := x if facing > 0 else -x - w
	draw_rect(Rect2(rx, y, w, h), c)


func _draw() -> void:
	if dead:
		return
	var moving := absf(velocity.x) > 8.0 and (on_floor or in_water)
	var swing := sin(anim_t * 12.0) * 3.0 if moving else 0.0
	var skin := Color("e0ac8b")
	var flash := hurt_flash > 0.0
	var shirt := Color(1, 0.3, 0.3) if flash else _body_color
	var pants := Color(1, 0.4, 0.4) if flash else Color("3b4a8a")
	# legs
	_r(-4, -10, 3.5, 10.0 - maxf(0.0, swing * 0.3), pants.darkened(0.15))
	_r(0.5 + swing * 0.2, -10, 3.5, 10.0, pants)
	# torso + arms
	_r(-4, -20, 8, 10, shirt)
	_r(-1.5 + swing * 0.4, -19, 3, 9, shirt.darkened(0.2))
	# head
	_r(-4, -28, 8, 8, skin)
	_r(-4, -28, 8, 3, Color("4a3020"))
	_r(1, -24.5, 2, 2, Color.WHITE)
	_r(2, -24.2, 1, 1.5, Color("203060"))
	# held item (tool or block), swings while mining
	if held > 0 and Constants.item_exists(held):
		var tex := TileFactory.icon(held)
		var is_block := Constants.BLOCKS.has(held)
		var sz := 7.0 if is_block else 12.0
		var ang := sin(anim_t * 16.0) * 0.8 if mining else 0.2
		draw_set_transform(Vector2(3.0 * facing, -12.0), ang * facing, Vector2(facing, 1))
		draw_texture_rect(tex, Rect2(-1.0, -sz + 3.0, sz, sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# name tag + health (remote players)
	var font := ThemeDB.fallback_font
	var fs := 7
	var w := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, Vector2(-w * 0.5, -33), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(-w * 0.5, -33), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if not is_multiplayer_authority() and health < Constants.MAX_HEALTH:
		draw_rect(Rect2(-8, -31, 16, 1.5), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-8, -31, 16.0 * health / Constants.MAX_HEALTH, 1.5), Constants.C_DANGER)
