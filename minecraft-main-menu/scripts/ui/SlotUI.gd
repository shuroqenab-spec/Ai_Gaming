class_name SlotUI
extends Control
## One inventory slot: draws the item icon, stack count and durability bar; emits clicks.

signal clicked(button: int, shift: bool)

var item := Inv.EMPTY
var selected := false
var interactive := true
var plain := false          # no background (used for the cursor stack)
var hovered := false


func _init() -> void:
	custom_minimum_size = Vector2(44, 44)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func():
		hovered = true
		queue_redraw())
	mouse_exited.connect(func():
		hovered = false
		queue_redraw())


func set_item(v: Vector3i) -> void:
	if v == item and tooltip_text != "":
		return
	item = v
	if Inv.is_empty(v):
		tooltip_text = ""
	else:
		tooltip_text = Constants.item_name(v.x)
		if Constants.is_tool(v.x):
			tooltip_text += "\nDurability: %d / %d" % [v.z, Constants.tool_dur(v.x)]
	queue_redraw()


func set_selected(on: bool) -> void:
	if selected != on:
		selected = on
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if interactive and e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT):
		clicked.emit(1 if e.button_index == MOUSE_BUTTON_LEFT else 2, e.shift_pressed)
		accept_event()


func _draw() -> void:
	if not plain:
		var bg := Constants.C_BG if not hovered else Constants.C_PANEL_LIGHT.darkened(0.2)
		draw_rect(Rect2(Vector2.ZERO, size), bg)
		var border := Constants.C_GOLD if selected else (Constants.C_ACCENT if hovered and interactive else Constants.C_PANEL_LIGHT)
		draw_rect(Rect2(Vector2.ZERO, size), border, false, 3.0 if selected else 2.0)
	if Inv.is_empty(item):
		return
	var tex := TileFactory.icon(item.x)
	draw_texture_rect(tex, Rect2(size.x * 0.5 - 16, size.y * 0.5 - 16, 32, 32), false)
	if item.y > 1:
		var font := ThemeDB.fallback_font
		var txt := str(item.y)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var pos := Vector2(size.x - w - 4, size.y - 5)
		draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	if Constants.is_tool(item.x):
		var mx := Constants.tool_dur(item.x)
		if item.z < mx:
			var f := clampf(float(item.z) / mx, 0.0, 1.0)
			draw_rect(Rect2(6, size.y - 7, size.x - 12, 3), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(6, size.y - 7, (size.x - 12) * f, 3), Color(1.0 - f, 0.3 + f * 0.7, 0.2))
