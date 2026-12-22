extends Node
## Renders every block tile + item icon into a PNG sheet for art review.
func _ready() -> void:
	var ids := []
	for id in Constants.BLOCKS: ids.append(id)
	for id in Constants.ITEMS: ids.append(id)
	var cols := 12
	var rows := int(ceil(ids.size() / float(cols)))
	var sheet := Image.create(cols * 72, rows * 72, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("5a7a9a"))
	for i in ids.size():
		var tex: Texture2D = TileFactory.icon(ids[i])
		var img := tex.get_image()
		if tex is AtlasTexture:
			img = tex.atlas.get_image().get_region(Rect2i(tex.region))
		img.resize(64, 64, Image.INTERPOLATE_NEAREST)
		sheet.blend_rect(img, Rect2i(0, 0, 64, 64), Vector2i((i % cols) * 72 + 4, (i / cols) * 72 + 4))
	sheet.save_png("/tmp/shots/icons.png")
	print("icons ", ids.size())
	get_tree().quit()
