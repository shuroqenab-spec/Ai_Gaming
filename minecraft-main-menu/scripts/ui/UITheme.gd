class_name UITheme
extends RefCounted
## Art direction in one file: palette lives in Constants, the Theme resource is built here.

static var _theme: Theme
static var _ashlar: Theme


static func box(bg: Color, border: Color, bw := 2, radius := 4, pad := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	return s


static func make() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Trebuchet MS", "Verdana", "DejaVu Sans", "Noto Sans", "sans-serif"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	t.default_font = font
	t.default_font_size = 16

	t.set_color("font_color", "Label", Constants.C_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.5))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	for type in ["Button", "OptionButton", "CheckBox"]:
		t.set_color("font_color", type, Constants.C_TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Constants.C_GOLD)
		t.set_color("font_disabled_color", type, Color(0.5, 0.5, 0.6))
	t.set_stylebox("normal", "Button", box(Constants.C_PANEL_LIGHT, Constants.C_PANEL, 2, 4, 14))
	t.set_stylebox("hover", "Button", box(Constants.C_PANEL_LIGHT.lightened(0.15), Constants.C_ACCENT, 2, 4, 14))
	t.set_stylebox("pressed", "Button", box(Constants.C_PANEL.darkened(0.2), Constants.C_GOLD, 2, 4, 14))
	t.set_stylebox("disabled", "Button", box(Constants.C_PANEL.darkened(0.3), Constants.C_PANEL, 2, 4, 14))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), Constants.C_GOLD, 2, 4, 14))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "OptionButton", t.get_stylebox(state, "Button"))

	t.set_stylebox("panel", "PanelContainer", box(Constants.C_PANEL, Constants.C_PANEL_LIGHT, 2, 6, 14))
	t.set_stylebox("panel", "Panel", box(Constants.C_PANEL, Constants.C_PANEL_LIGHT, 2, 6, 14))
	t.set_stylebox("panel", "PopupMenu", box(Constants.C_PANEL, Constants.C_ACCENT, 2, 4, 8))
	t.set_stylebox("normal", "LineEdit", box(Constants.C_BG, Constants.C_PANEL_LIGHT, 2, 4, 8))
	t.set_stylebox("focus", "LineEdit", box(Constants.C_BG, Constants.C_ACCENT, 2, 4, 8))
	t.set_color("font_color", "LineEdit", Constants.C_TEXT)
	t.set_color("caret_color", "LineEdit", Constants.C_GOLD)

	var track := box(Constants.C_BG, Constants.C_PANEL_LIGHT, 1, 3, 2)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(Constants.C_ACCENT_DARK, Constants.C_ACCENT_DARK, 1, 3, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(Constants.C_ACCENT, Constants.C_ACCENT, 1, 3, 2))
	t.set_stylebox("background", "ProgressBar", box(Constants.C_BG, Constants.C_PANEL_LIGHT, 1, 3, 2))
	t.set_stylebox("fill", "ProgressBar", box(Color("ff9a2a"), Color("ff9a2a"), 1, 3, 2))
	t.set_color("default_color", "RichTextLabel", Constants.C_TEXT)
	_theme = t
	return t


static func make_ashlar() -> Theme:
	## Blockforge theme + the Role 1 "Ashlar" theme (assets/theme/ashlar_theme.tres) layered on top.
	## Gives menu screens the Ashlar panels/fields and the AshlarPrimary/Secondary/Danger/GhostButton
	## type variations. Falls back to the plain Blockforge theme if the resource can't be loaded.
	if _ashlar != null:
		return _ashlar
	var base := make()
	var path := "res://assets/theme/ashlar_theme.tres"
	if not ResourceLoader.exists(path):
		return base
	var ash := load(path) as Theme
	if ash == null:
		return base
	_ashlar = base.duplicate() as Theme
	_ashlar.merge_with(ash)
	return _ashlar


# ---- layout helpers --------------------------------------------------------------
static func fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func place(c: Control, preset: int, margin := 0) -> void:
	## Anchor + offset a control to a screen edge/corner/centre and let it grow away from that edge.
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	match preset:
		Control.PRESET_CENTER:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BOTH
		Control.PRESET_CENTER_BOTTOM:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_TOP:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
		Control.PRESET_BOTTOM_LEFT:
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_TOP_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN


# ---- animation helpers ---------------------------------------------------------
static func pop(c: Control, strength := 1.18) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * strength
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func slide_in(c: Control, from := Vector2(-40, 0), delay := 0.0) -> void:
	c.modulate.a = 0.0
	var target := c.position
	c.position = target + from
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.35).set_delay(delay)
	tw.tween_property(c, "position", target, 0.35).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func label(text: String, size := 16, color := Constants.C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
