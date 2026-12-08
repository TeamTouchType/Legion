class_name CardIcons
extends RefCounted
## The card's three icon families as bare glyphs (owner feedback of 7 Dec 2026, DL2: "race icons lose their
## pennant, type icons lose their background circle"; category icons are the filters' icons without their card
## border). One source for the filters, the deck composition charts and anything else that names a race, a
## type or a category by picture. Every texture is square, on a transparent background, and cached.
##   race(race)     the race glyph (ivory), no pennant: assets/art/card_parts/race/<race>.png (O23: the new God)
##   type(type)     the type glyph (in its own colours), no ring: assets/art/card_parts/type/<type>.png
##   category(cat)  the category icon in its own colours: assets/art/card_parts/category/<cat>.png, the owner's
##                  icons (8 Dec 2026, ~/Pictures/legion/card-elements/category-icons) baked to one size by
##                  tools/bake_category_icons.py (falls back to the tinted Gilt glyph of CATEGORY_GLYPH at runtime).
## Names are matched case-insensitively ("Warrior" / "warrior"); an unknown or empty name returns null.

## The category glyphs (Gilt icons; the card filters use these too).
const CATEGORY_GLYPH := {
	"basic_unit": "shield", "unit": "swords", "spell": "sparkles", "trap": "triangle-alert", "power": "crown",
	"fusion": "git-merge", "arcane": "star", "spirit": "flame",
}
## The categories CardIcons.category() knows, in the game's usual order.
const CATEGORIES := ["unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]
const RACES := ["Beast", "Dragon", "God", "Mage", "Monster", "Warrior"]
const TYPES := ["Dark", "Earth", "Fire", "Light", "Lightning", "Physical", "Water"]
## Side (px) of the baked category icons, and the share of it the glyph spans (the race and type icons are
## 256 px with the glyph touching two edges; the category glyphs are line icons, a little margin keeps their
## strokes clear of the edge).
const SIDE := 256
const GLYPH_SHARE := 0.86
const CATEGORY_DIR := "res://assets/art/card_parts/category/"

static var _cache := {}


## The race glyph of `race` (no pennant), or null.
static func race(race_name: String) -> Texture2D:
	var r := race_name.strip_edges().to_lower()
	if r == "":
		return null
	return _cached("race:" + r, func(): return Gilt.part("race/" + r))


## The type glyph of `type` (no ring), or null (typeless).
static func type(type_name: String) -> Texture2D:
	var t := type_name.strip_edges().to_lower()
	if t == "":
		return null
	return _cached("type:" + t, func(): return Gilt.part("type/" + t))


## The category glyph of `cat` in its colour (no card border), or null. "basic_unit" has its own shield glyph;
## "extra" (the Extra deck group) shows the Fusion glyph.
static func category(cat: String) -> Texture2D:
	var c := cat.strip_edges().to_lower()
	if c == "extra":
		c = "fusion"
	if not CATEGORY_GLYPH.has(c):
		return null
	return _cached("cat:" + c, func(): return _category_tex(c))


static func _cached(key: String, make: Callable) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


static func _category_tex(c: String) -> Texture2D:
	var p := CATEGORY_DIR + c + ".png"
	if ResourceLoader.exists(p):
		return load(p)
	# Not baked yet: the 64 px Gilt icon, tinted (same look, softer at large sizes).
	var ic := Gilt.icon(String(CATEGORY_GLYPH[c]))
	if ic == null:
		return null
	var img := ic.get_image()
	if img == null:
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var col := Gilt.category_color(c)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, Color(col, img.get_pixel(x, y).a))
	return ImageTexture.create_from_image(img)
