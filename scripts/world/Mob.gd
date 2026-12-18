class_name Mob
extends Node2D
## Zombie. The HOST simulates it (authority = peer 1); every peer renders it from replicated
## net_pos/velocity/facing/hp. Spawns at night near players, burns in daylight.

const T := Constants.TILE
const HALF_W := 6.0
const HEIGHT := 27.0
const MAX_HP := 10

var mob_id := 0
var velocity := Vector2.ZERO
var net_pos := Vector2.ZERO
var facing := 1
var hp := MAX_HP
var on_floor := false
var attack_cd := 1.0
var hurt_flash := 0.0
var anim_t := 0.0
var knock := 0.0
var burn_t := 0.0
var sync: MultiplayerSynchronizer
var _last_hp := MAX_HP


func setup(id: int, pos: Vector2) -> void:
	mob_id = id
	name = "mob%d" % id
	position = pos
	net_pos = pos
	sync = MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.public_visibility = false
	var cfg := SceneReplicationConfig.new()
	for prop in ["net_pos", "velocity"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop in ["facing", "hp"]:
		var p2 := NodePath(".:" + prop)
		cfg.add_property(p2)
		cfg.property_set_spawn(p2, true)
		cfg.property_set_replication_mode(p2, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	sync.root_path = NodePath("..")
	add_child(sync)
	set_multiplayer_authority(1)


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	delta = minf(delta, 0.033)
	anim_t += delta
	hurt_flash = maxf(0.0, hurt_flash - delta)
	if hp < _last_hp:
		hurt_flash = 0.25
		if Net.game and Net.game.local_player and Net.game.local_player.position.distance_to(position) < 14 * T:
			Sfx.play("hurt")
	_last_hp = hp
	if multiplayer.is_server():
		_think(delta)
		net_pos = position
	else:
		position = position.lerp(net_pos, 1.0 - exp(-20.0 * delta))
	queue_redraw()


func damage(amount: int, dir: int) -> void:
	if not multiplayer.is_server():
		return
	hp -= amount
	hurt_flash = 0.25
	knock = 0.25
	velocity = Vector2(dir * 130.0, -110.0)
	on_floor = false
	if hp <= 0:
		queue_free()


func _think(delta: float) -> void:
	var tries := 0
	while Grid.box_collides(position, HALF_W, HEIGHT) and tries < 8:     # never stay embedded in terrain
		position.y -= T
		tries += 1
	if SkyLayer.daylight() > 0.55:                       # burn in sunlight
		burn_t += delta
		if burn_t >= 1.0:
			burn_t = 0.0
			damage(2, 0)
			if hp <= 0:
				return
	var target = Net.game.nearest_player(position, 24 * T)
	var dir := 0.0
	if target and absf(target.position.x - position.x) > 5.0:
		dir = signf(target.position.x - position.x)
	if knock > 0.0:
		knock -= delta
	else:
		velocity.x = move_toward(velocity.x, dir * 34.0, 600.0 * delta)
	if dir != 0.0:
		facing = int(dir)
	var wet := Grid.get_block(Grid.to_cell(position + Vector2(0, -10))) == Constants.B.WATER or Grid.get_block(Grid.to_cell(position + Vector2(0, -2))) == Constants.B.WATER or Grid.get_block(Grid.to_cell(position + Vector2(0, 4))) == Constants.B.WATER
	if wet:     # wade / float
		var blocked_ahead := dir != 0.0 and Grid.box_collides(position + Vector2(dir * 3.0, 0), HALF_W, HEIGHT)
		velocity.y = move_toward(velocity.y, -120.0 if blocked_ahead else -35.0, 900.0 * delta)
		if blocked_ahead and not Grid.box_collides(position + Vector2(dir * 3.0, -T), HALF_W, HEIGHT):
			velocity.x = dir * 30.0     # climb out onto the bank
	else:
		velocity.y = minf(velocity.y + Constants.GRAVITY * delta, Constants.TERMINAL_SPEED)
	# hop over obstacles
	if on_floor and dir != 0.0 and Grid.box_collides(position + Vector2(dir * 3.0, 0), HALF_W, HEIGHT) and knock <= 0.0:
		velocity.y = -Constants.JUMP_SPEED
	_move(delta)
	# melee
	attack_cd -= delta
	if target and attack_cd <= 0.0 and absf(target.position.x - position.x) < 14.0 and absf(target.position.y - position.y) < 22.0:
		attack_cd = 1.1
		target.take_hit.rpc_id(target.peer_id, 3, 1 if target.position.x >= position.x else -1, "was slain by a zombie")
	if position.y > (Constants.WORLD_H + 6) * T:
		queue_free()


func _move(delta: float) -> void:
	var dx := velocity.x * delta
	position.x += dx
	if Grid.box_collides(position, HALF_W, HEIGHT):
		position.x -= dx
		velocity.x = 0.0
	var dy := velocity.y * delta
	position.y += dy
	on_floor = false
	if Grid.box_collides(position, HALF_W, HEIGHT):
		if dy > 0.0:
			position.y = floorf(position.y / T) * T - 0.001
			on_floor = true
		else:
			position.y = (floorf((position.y - HEIGHT) / T) + 1.0) * T + HEIGHT + 0.001
		velocity.y = 0.0
	elif dy >= 0.0:
		position.y += 0.05
		if Grid.box_collides(position, HALF_W, HEIGHT):
			on_floor = true
			velocity.y = 0.0
		position.y -= 0.05


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x if facing > 0 else -x - w, y, w, h), c)


func _draw() -> void:
	var swing := sin(anim_t * 9.0) * 2.0 if absf(velocity.x) > 5.0 else 0.0
	var f := hurt_flash > 0.0
	var skin := Color("ff6a6a") if f else Color("4f9a45")
	var shirt := Color("ff5050") if f else Color("2f6fa8")
	var pants := Color("ff5050") if f else Color("3a3a78")
	_r(-4, -10, 3.5, 10, pants)
	_r(0.5 + swing * 0.3, -10, 3.5, 10, pants.darkened(0.15))
	_r(-4, -19, 8, 9, shirt)
	_r(1, -18 + swing * 0.2, 7, 3, skin)          # arms stretched forward
	_r(-4, -27, 8, 8, skin)
	_r(0.5, -24.5, 2, 2, Color("d02020"))
	_r(-2.5, -24.5, 2, 2, Color("d02020"))
	if hp < MAX_HP:
		draw_rect(Rect2(-8, -31, 16, 1.5), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-8, -31, 16.0 * hp / MAX_HP, 1.5), Constants.C_DANGER)
