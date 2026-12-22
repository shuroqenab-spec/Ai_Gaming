extends Node2D
## Dark "cave wall" polygon under the terrain surface so caves don't show sky behind them.

const T := Constants.TILE


func _ready() -> void:
	z_index = -10


func _draw() -> void:
	var pts := PackedVector2Array()
	for x in Constants.WORLD_W:
		var y: float = Grid.heights[x] * T + T * 0.5
		pts.append(Vector2(x * T, y))
		pts.append(Vector2((x + 1) * T, y))
	pts.append(Vector2(Constants.WORLD_W * T, Constants.WORLD_H * T))
	pts.append(Vector2(0, Constants.WORLD_H * T))
	var cols := PackedColorArray()
	for p in pts:
		cols.append(Color("3a2e3d").lerp(Color("14101a"), clampf((p.y - 20 * T) / (70.0 * T), 0.0, 1.0)))
	draw_polygon(pts, cols)
