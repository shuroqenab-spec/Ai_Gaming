extends SceneTree
## Builds the project's reusable Ashlar Theme and 16px map-preview TileSet.

const COLOR_PRIMARY := Color("#2C6B3A")
const COLOR_SECONDARY := Color("#343C38")
const COLOR_ACCENT := Color("#C4A15A")
const COLOR_ACCENT_TEXT := Color("#E2D2A0")
const COLOR_DANGER := Color("#8E3A3A")
const COLOR_BORDER := Color("#3A443C")
const COLOR_LIP := Color("#0A0C0B")
const COLOR_TEXT := Color("#F2F4F0")

func _initialize() -> void:
	var theme := _build_theme()
	var theme_error := ResourceSaver.save(theme, "res://assets/theme/ashlar_theme.tres")
	if theme_error != OK:
		push_error("Could not save Ashlar Theme: %s" % error_string(theme_error))
		quit(1)
		return
	var tile_set := _build_tile_set()
	var tile_error := ResourceSaver.save(tile_set, "res://assets/tiles/ashlar_world_tileset.tres")
	if tile_error != OK:
		push_error("Could not save Ashlar TileSet: %s" % error_string(tile_error))
		quit(1)
		return
	print("Ashlar Theme and TileSet resources generated.")
	quit(0)

func _build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	var panel := _flat(Color("#1C2320"), COLOR_BORDER, 1, 2)
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_color("font_color", "Label", COLOR_TEXT)
	theme.set_color("font_hover_color", "Label", COLOR_TEXT)
	theme.set_font_size("font_size", "Label", 16)
	var field := _flat(Color("#141917"), COLOR_BORDER, 1, 2)
	field.content_margin_left = 12
	field.content_margin_right = 12
	field.content_margin_top = 8
	field.content_margin_bottom = 8
	for type_name in ["LineEdit", "TextEdit", "OptionButton", "SpinBox"]:
		for state in ["normal", "hover", "pressed", "focus", "read_only", "disabled"]:
			var copy := field.duplicate() as StyleBoxFlat
			if state == "hover": copy.border_color = Color("#4E5A54")
			if state == "focus" or state == "pressed": copy.border_color = COLOR_ACCENT
			if state == "disabled":
				copy.bg_color = Color("#101412")
				copy.border_color = Color("#2A312D")
			theme.set_stylebox(state, type_name, copy)
		theme.set_color("font_color", type_name, COLOR_TEXT)
		theme.set_color("font_placeholder_color", type_name, Color("#8B978F"))
		theme.set_color("caret_color", type_name, COLOR_ACCENT_TEXT)
		theme.set_font_size("font_size", type_name, 16)
	_add_button_variation(theme, "AshlarPrimaryButton", Color("#2C6B3A"), Color("#347445"), Color("#245C32"), Color("#F4F7F2"), Color("#6FA56A"))
	_add_button_variation(theme, "AshlarSecondaryButton", Color("#343C38"), Color("#3E4843"), Color("#2A312D"), COLOR_TEXT, Color("#4E5A54"))
	_add_button_variation(theme, "AshlarDangerButton", COLOR_DANGER, Color("#9C4545"), Color("#762F2F"), Color("#F8F3F3"), Color("#C47A7A"))
	_add_button_variation(theme, "AshlarGhostButton", Color(0, 0, 0, 0), Color("#26302B"), Color("#1C2320"), Color("#B7C0B8"), Color(0, 0, 0, 0))
	for type_name in ["HSlider", "VSlider"]:
		theme.set_color("grabber_color", type_name, COLOR_ACCENT)
		theme.set_color("grabber_highlight_color", type_name, COLOR_ACCENT_TEXT)
		theme.set_color("grabber_disabled_color", type_name, Color("#667068"))
	for type_name in ["ProgressBar"]:
		theme.set_stylebox("background", type_name, _flat(Color("#141917"), COLOR_BORDER, 1, 0))
		theme.set_stylebox("fill", type_name, _flat(COLOR_ACCENT, COLOR_ACCENT, 0, 0))	
	return theme

func _add_button_variation(theme: Theme, name: String, resting: Color, hover: Color, pressed: Color, text: Color, edge: Color) -> void:
	theme.set_type_variation(name, "Button")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill := resting
		if state == "hover" or state == "focus": fill = hover
		if state == "pressed": fill = pressed
		if state == "disabled": fill = Color("#243028")
		var border := COLOR_BORDER if state == "disabled" else COLOR_LIP
		var copy_edge := edge if state == "normal" or state == "hover" else border
		var style := _flat(fill, border, 1, 2)
		style.border_color = copy_edge
		style.border_width_top = 1
		style.border_width_bottom = 2 if state != "pressed" else 1
		if state == "focus":
			style.border_color = COLOR_ACCENT_TEXT
			style.set_border_width_all(2)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		theme.set_stylebox(state, name, style)
	theme.set_color("font_color", name, Color("#B7C0B8") if name == "AshlarGhostButton" else text)
	theme.set_color("font_hover_color", name, text)
	theme.set_color("font_pressed_color", name, text)
	theme.set_color("font_disabled_color", name, Color("#667068"))
	theme.set_color("font_focus_color", name, text)
	theme.set_font_size("font_size", name, 14)

func _flat(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style

func _build_tile_set() -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	for layer in ["block_id", "biome", "is_solid"]:
		tile_set.add_custom_data_layer()
	var custom_names := ["block_id", "biome", "is_solid"]
	var custom_types := [TYPE_STRING, TYPE_STRING, TYPE_BOOL]
	for i in range(custom_names.size()):
		tile_set.set_custom_data_layer_name(i, custom_names[i])
		tile_set.set_custom_data_layer_type(i, custom_types[i])
	tile_set.add_terrain_set()
	tile_set.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	var block_names := ["grass", "dirt", "stone", "sand", "oak_planks", "oak_log", "leaves", "glass"]
	for i in range(block_names.size()):
		tile_set.add_terrain(0)
		tile_set.set_terrain_name(0, i, block_names[i].capitalize().replace("_", " "))
	var image := Image.new()
	var svg_error := image.load_svg_from_string(FileAccess.get_file_as_string("res://assets/tiles/ashlar_blocks.svg"))
	if svg_error != OK:
		push_error("Could not rasterize the Ashlar block atlas.")
		return tile_set
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(image)
	atlas.texture_region_size = Vector2i(16, 16)
	tile_set.add_source(atlas, 0)
	var biomes := ["forest", "forest", "mountain", "desert", "forest", "forest", "forest", "river"]
	for i in range(block_names.size()):
		var cell := Vector2i(i, 0)
		atlas.create_tile(cell)
		var data := atlas.get_tile_data(cell, 0)
		data.terrain_set = 0
		data.terrain = i
		data.set_custom_data("block_id", block_names[i])
		data.set_custom_data("biome", biomes[i])
		data.set_custom_data("is_solid", i != 7)
	return tile_set
