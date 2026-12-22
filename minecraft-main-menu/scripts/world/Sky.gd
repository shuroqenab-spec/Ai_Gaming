class_name SkyLayer
extends CanvasLayer
## Day/night sky: gradient, stars, sun/moon arc and parallax clouds (screen space).

var game
var _canvas: Control
var _clouds: Array = []


func _ready() -> void:
	layer = -5
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	UITheme.fill(_canvas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 9:
		_clouds.append(Vector3(rng.randf() * 1600.0, rng.randf_range(40, 260), rng.randf_range(60, 130)))


func _process(_d: float) -> void:
	_canvas.queue_redraw()


static func daylight() -> float:
	var t: float = Net.world_time / Constants.DAY_LENGTH
	return clampf(0.5 + 0.75 * sin(TAU * (t - 0.25)), 0.0, 1.0)


func _paint() -> void:
	var size := _canvas.size
	var dl := daylight()
	var top := Color("0a0e2a").lerp(Color("4aa3ee"), dl)
	var bottom := Color("1a1f45").lerp(Color("bfe6ff"), dl)
	var dusk := 1.0 - absf(dl - 0.5) * 2.0
	bottom = bottom.lerp(Color("ff9a5a"), clampf(dusk - 0.35, 0.0, 1.0) * 0.8)
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), size, Vector2(0, size.y)])
	_canvas.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))
	# stars
	if dl < 0.6:
		var a := (0.6 - dl) / 0.6
		for i in 70:
			var sx := fmod(i * 197.0, size.x)
			var sy := fmod(i * 91.0, size.y * 0.6)
			_canvas.draw_rect(Rect2(sx, sy, 2, 2), Color(1, 1, 1, a * (0.5 + 0.5 * sin(i + Time.get_ticks_msec() / 700.0))))
	# sun & moon
	var t: float = Net.world_time / Constants.DAY_LENGTH
	var ang := TAU * (t - 0.25)
	var cx := size.x * 0.5 + cos(ang + PI) * size.x * 0.42
	var cy := size.y * 0.75 + sin(ang + PI) * size.y * 0.65
	_canvas.draw_circle(Vector2(cx, cy), 26, Color("ffe27a"))
	_canvas.draw_circle(Vector2(cx, cy), 20, Color("fff3b0"))
	var mx := size.x * 0.5 - cos(ang + PI) * size.x * 0.42
	var my := size.y * 0.75 - sin(ang + PI) * size.y * 0.65
	_canvas.draw_circle(Vector2(mx, my), 18, Color("dfe6f5"))
	_canvas.draw_circle(Vector2(mx + 6, my - 3), 14, Color("c4cde0"))
	# clouds (parallax with player)
	var camx := 0.0
	if game and game.local_player:
		camx = game.local_player.position.x
	var cloud_col := Color(1, 1, 1, 0.85).lerp(Color(0.35, 0.4, 0.6, 0.7), 1.0 - dl)
	for c in _clouds:
		var x := fposmod(c.x - camx * 0.15 + Time.get_ticks_msec() * 0.004, size.x + 400.0) - 200.0
		var w: float = c.z
		_canvas.draw_rect(Rect2(x, c.y, w, 22), cloud_col)
		_canvas.draw_rect(Rect2(x + 14, c.y - 12, w * 0.55, 16), cloud_col)
