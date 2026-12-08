extends SceneTree
## Dev-only asset bake (owner feedback of 7 Dec 2026, DL2 / CardIcons): the category icons the card filters
## draw (CardIcons.CATEGORY_GLYPH, the Gilt Lucide glyphs), rasterised from their SVGs at CardIcons.SIDE px
## in each category's colour (Gilt.CATEGORY_COLORS) with a soft top-to-bottom shade, on a transparent
## square, into assets/art/card_parts/category/<category>.png. CardIcons.category() loads them (an exported
## build has the imported textures, not the SVG sources, so the bake happens here, once).
## SUPERSEDED (owner, 8 Dec 2026): the category icons are now the owner's own pictures, baked by
## tools/bake_category_icons.py. Running this would put the old line glyphs back; it refuses unless given
## --old-glyphs.
## Run headless, then import:
##   godot --headless --path legion -s res://src/dev/fb1207_card_category_icons.gd
##   godot --headless --path legion --import

const OUT := "res://assets/art/card_parts/category/"


func _initialize() -> void:
	if not "--old-glyphs" in OS.get_cmdline_user_args():
		printerr("Superseded: bake the owner's icons with tools/bake_category_icons.py (pass -- --old-glyphs to force).")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for cat in CardIcons.CATEGORY_GLYPH:
		var img := bake(String(cat))
		if img == null:
			push_error("no glyph for " + String(cat))
			continue
		var path := ProjectSettings.globalize_path(OUT + String(cat) + ".png")
		img.save_png(path)
		print("baked ", path)
	quit()


## The glyph of `cat` as a CardIcons.SIDE px square image in its category colour.
static func bake(cat: String) -> Image:
	var svg := FileAccess.get_file_as_string(Gilt.ICON_DIR + String(CardIcons.CATEGORY_GLYPH[cat]) + ".svg")
	if svg == "":
		return null
	var src := Image.new()
	# The Gilt SVGs are 64 px; render the glyph at CardIcons.SIDE with a little margin.
	var inner := float(CardIcons.SIDE) * CardIcons.GLYPH_SHARE
	if src.load_svg_from_string(svg, inner / 64.0) != OK:
		return null
	src.convert(Image.FORMAT_RGBA8)
	var out := Image.create(CardIcons.SIDE, CardIcons.SIDE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var off := Vector2i((CardIcons.SIDE - src.get_width()) / 2, (CardIcons.SIDE - src.get_height()) / 2)
	var col := Gilt.category_color(cat)
	var top := col.lightened(0.18)
	var bot := col.darkened(0.12)
	for y in src.get_height():
		var c := top.lerp(bot, float(y) / maxf(1.0, float(src.get_height() - 1)))
		for x in src.get_width():
			var a := src.get_pixel(x, y).a
			if a > 0.0:
				out.set_pixel(x + off.x, y + off.y, Color(c, a))
	return out
