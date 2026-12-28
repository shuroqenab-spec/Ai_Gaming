class_name PixelBackdrop
extends Control

var camera_offset: float = 0.0

var show_demo_ground: bool = true:
	set(value):
		show_demo_ground = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if show_demo_ground:
		if camera_offset != 0.0:
			camera_offset = 0.0
			queue_redraw()
		return

	var camera := get_viewport().get_camera_2d()

	if camera != null:
		var new_offset := camera.get_screen_center_position().x

		if not is_equal_approx(camera_offset, new_offset):
			camera_offset = new_offset
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y

	if w <= 0.0 or h <= 0.0:
		return

	# Sky
	draw_rect(Rect2(Vector2.ZERO, size), Color("#7f9caf"))
	draw_rect(Rect2(0, h * 0.47, w, h * 0.53), Color("#81958c"))

	# Parallax speeds
	var sun_offset := camera_offset * 0.03
	var cloud_offset := camera_offset * 0.12
	var mountain_offset := camera_offset * 0.25

	# Mountains
	var ridge := PackedVector2Array([
		Vector2(0, h * 0.61),
		Vector2(0, h * 0.48),
		Vector2(w * 0.09, h * 0.48),
		Vector2(w * 0.09, h * 0.42),
		Vector2(w * 0.18, h * 0.42),
		Vector2(w * 0.18, h * 0.50),
		Vector2(w * 0.32, h * 0.50),
		Vector2(w * 0.32, h * 0.44),
		Vector2(w * 0.42, h * 0.44),
		Vector2(w * 0.42, h * 0.53),
		Vector2(w * 0.57, h * 0.53),
		Vector2(w * 0.57, h * 0.46),
		Vector2(w * 0.72, h * 0.46),
		Vector2(w * 0.72, h * 0.52),
		Vector2(w * 0.84, h * 0.52),
		Vector2(w * 0.84, h * 0.43),
		Vector2(w * 0.94, h * 0.43),
		Vector2(w * 0.94, h * 0.49),
		Vector2(w, h * 0.49),
		Vector2(w, h * 0.7)
	])

	for i in range(-1, 2):
		var shifted_ridge := PackedVector2Array()
		var offset := float(i) * w - fposmod(mountain_offset, w)

		for point in ridge:
			shifted_ridge.append(point + Vector2(offset, 0))

		draw_colored_polygon(shifted_ridge, Color("#526b68"))

	# Sun
	draw_rect(
		Rect2(w * 0.78 - sun_offset, h * 0.14, 44, 44),
		Color("#e2d2a0")
	)

	# Clouds
	for cloud in [
		Vector2(0.12, 0.2),
		Vector2(0.34, 0.15),
		Vector2(0.56, 0.26)
	]:
		var cloud_x := fposmod(
			w * cloud.x - cloud_offset + 56.0,
			w + 112.0
		) - 56.0

		var p := Vector2(cloud_x, h * cloud.y)

		draw_rect(
			Rect2(p, Vector2(56, 12)),
			Color("#c1d1d2")
		)

		draw_rect(
			Rect2(p + Vector2(12, -8), Vector2(28, 8)),
			Color("#c1d1d2")
		)

	# Hide placeholder ground during gameplay
	if not show_demo_ground:
		return

	# Original menu ground
	draw_rect(Rect2(0, h * 0.7, w, h * 0.3), Color("#5f8f46"))
	draw_rect(Rect2(0, h * 0.76, w, h * 0.24), Color("#8a6241"))
	draw_rect(Rect2(0, h * 0.91, w, h * 0.09), Color("#6b4e32"))

	# Original cubic ledges
	for i in range(12):
		var x := fmod(float(i * 173 + 41), maxf(w, 1.0))
		var y := h * (0.68 + float((i * 7) % 6) * 0.045)

		var block_color := Color("#5f8f46") if i % 3 != 0 else Color("#8e908c")

		draw_rect(Rect2(x, y, 36, 20), block_color)
		draw_rect(Rect2(x, y + 20, 36, 4), Color("#1a1e1b"))

	# Original mineral flecks
	for i in range(30):
		var x := fmod(float(i * 97 + 23), maxf(w, 1.0))
		var y := h * (0.78 + float((i * 13) % 18) / 100.0)

		draw_rect(
			Rect2(x, y, 3, 3),
			Color("#b58958") if i % 2 == 0 else Color("#c2b48a")
		)
