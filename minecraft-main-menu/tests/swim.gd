extends SceneTree
## Player must be able to leave a lake over a 1-block bank (hold right + jump). Seed 1 has water at x=91..93,y=36.
var f := 0
var t0 := 0
func _initialize(): root.add_child(load("res://scenes/Main.tscn").instantiate())
func _process(_d):
	f += 1
	var net = root.get_node("Net")
	if f == 30: net.start_offline("T", false, 1)
	if f == 90:
		var pl = net.game.local_player
		pl.position = Vector2(92 * 16 + 8, 37 * 16 - 1)
		pl.velocity = Vector2.ZERO
		Input.action_press("p1_right"); Input.action_press("p1_jump"); t0 = Time.get_ticks_msec()
	if f > 90 and Time.get_ticks_msec() - t0 > 3000:
		var pl = net.game.local_player
		var ok: bool = pl.position.x > 95 * 16
		print(("PASS" if ok else "FAIL"), "  swam out of the lake (x=", pl.position.x, ")")
		quit(0 if ok else 1)
	return false
