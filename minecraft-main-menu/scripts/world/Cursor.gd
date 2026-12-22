extends Node2D
## Draws the hovered-cell outline and the mining "crack" overlay in world space.

const T := Constants.TILE
var game


func _ready() -> void:
	z_index = 20


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var p = game.local_player
	if p == null or p.dead or game.ui_open or game.mouse_over_ui():
		return
	var cell := Grid.to_cell(get_global_mouse_position())
	var in_reach: bool = (p.position + Vector2(0, -14)).distance_to(Grid.cell_center(cell)) <= Constants.REACH * T
	var rect := Rect2(cell.x * T, cell.y * T, T, T)
	var col := Color(1, 1, 1, 0.85) if in_reach else Color(1, 1, 1, 0.18)
	draw_rect(rect, col, false, 1.0)
	if p.mine_progress > 0.0 and p.mine_cell == cell:
		var prog: float = p.mine_progress
		draw_rect(rect, Color(0, 0, 0, 0.35 * prog))
		var n := int(prog * 9.0) + 1
		for i in n:
			var a := Vector2(rect.position.x + 8 + cos(i * 2.4) * 7, rect.position.y + 8 + sin(i * 2.4) * 7)
			var b := Vector2(rect.position.x + 8 + cos(i * 2.4 + 3.1) * 5, rect.position.y + 8 + sin(i * 2.4 + 3.1) * 5)
			draw_line(a, b, Color(0, 0, 0, 0.8), 1.0)
