class_name Gilt
extends RefCounted
## Gilt UI kit (UI redesign, owner 5 Dec 2026; spec design/ui-redesign-2026-12-05.md): the shared tokens of
## the designs in ~/Pictures/legion/screens (giltlib.js) and small factories every screen builds with.
## Thin gold lines, dark textured panels, Cinzel headings, Cormorant Garamond italic labels, EB Garamond body.
##
## Pieces live beside this file: GiltRule, GiltDiamond, GiltPanel, GiltModal, GiltDropdown, GiltPress (the base of every
## button), GiltButton, GiltIconButton, GiltRoundButton, GiltTab, GiltSelect, GiltCheck, GiltSlider, GiltTag, GiltPips,
## GiltField, GiltSearch, GiltTopBar, GiltBackdrop, GiltRulesBlock; drawing helpers are in GiltDraw.

# ---- colours (giltlib G) ----
const GOLD := Color("d4af6a")
const GOLD_L := Color("f3dda4")
const GOLD_D := Color("8a6e3e")
const GOLD_HI := Color("e6c886")
const IVORY := Color("efe5d2")
const PARCH := Color("e4d6ba")
const MUTED := Color("a89a82")
const DIM := Color("6e6353")
const BG := Color("0d0b0a")
const PANEL := Color("110e0c")
const LINE := Color(0.788, 0.631, 0.369, 0.4)        # #C9A15E66
const LINE_SOFT := Color(0.788, 0.631, 0.369, 0.2)   # #C9A15E33
const LINE_FAINT := Color(0.788, 0.631, 0.369, 0.15) # #C9A15E26 (inner trim)
const INK := Color(0.043, 0.035, 0.031, 0.8)         # #0B0908cc (inputs, wells)
const INK_SOFT := Color(0.043, 0.035, 0.031, 0.7)    # #0B0908b3 (stat boxes)
const PANEL_FILL := Color(0.067, 0.055, 0.047, 0.878)  # #110E0Ce0
const MODAL_FILL := Color(0.063, 0.051, 0.043, 0.949)  # #100D0Bf2
const DIM_SCRIM := Color(0.027, 0.024, 0.02, 0.78)     # #070605c7
## Gold gradient stops (diamonds, gems, logo): light top to dark bottom.
const GOLD_GRAD := [Color("f6e2a8"), Color("c99a4e"), Color("8a6230")]
const LOGO_GRAD := [Color("fbebc0"), Color("d9b26a"), Color("9c7136")]
## The fill of an empty pip.
const PIP_DARK := Color("2a221a")
const GOOD := Color("7bd08f")
const BAD := Color("e8564a")
## Pale blue glow of a card with an available effect or summon (owner, 5 Dec: not yellow).
const ACTION_GLOW := Color("9fd8ff")

## Type colours (giltlib TYPE).
const TYPE_COLORS := {
	"Water": Color("5aa8e6"), "Fire": Color("e8564a"), "Earth": Color("7db860"), "Lightning": Color("ebc64c"),
	"Light": Color("f3e3ae"), "Dark": Color("a77ce6"), "Physical": Color("cfc8bc"), "": Color("8a8072"),
}
## Category colours of card parts and chips (owner, 5 Dec): units gold; Spell green, Trap red, Spirit white;
## owner, 7 Dec 2026 (G9): Fusion purple; owner, 8 Dec 2026: Power dark blue, Arcane light blue (the two swapped).
const CATEGORY_COLORS := {
	"basic_unit": GOLD, "unit": GOLD, "spell": Color("3fb360"), "trap": Color("d0483c"), "power": Color("4668de"),
	"fusion": Color("9b5fe6"), "arcane": Color("6ec6f0"), "spirit": Color("e8eaf0"), "extra": Color("4668de"),
}
## Rules section colours and icons (giltlib RCOL), by section kind.
const SECTION_STYLE := {
	"On Summon": [Color("7bd08f"), "sparkles"], "On Play": [Color("7bd08f"), "sparkles"],
	"Once Per Turn": [Color("e8c25a"), "rotate-cw"], "Ongoing": [Color("8eb6f0"), "infinity"],
	"On Field": [Color("8eb6f0"), "infinity"], "On Leave": [Color("f07a6a"), "skull"],
	"On Destruction": [Color("f07a6a"), "skull"], "Transform": [Color("e58fd0"), "refresh-cw"],
	"Transformation": [Color("e58fd0"), "refresh-cw"], "Trigger": [Color("f09a6a"), "triangle-alert"],
	"Condition": [Color("f09a6a"), "triangle-alert"], "Effect": [Color("e9e2d2"), "wand-sparkles"],
	"Fusion Material": [Color("c4a3ff"), "git-merge"], "Start of Turn": [Color("f0a85a"), "rotate-ccw"],
	"Cost": [Color("e8c25a"), "gem"], "On Activation": [Color("e9e2d2"), "wand-sparkles"],
	"Tribute Materials": [Color("9fb0ff"), "git-merge"],
}

# ---- fonts ----
const FONT_CINZEL := "res://assets/fonts/Cinzel-Variable.ttf"
const FONT_CORMORANT_I := "res://assets/fonts/CormorantGaramond-Italic-Variable.ttf"
const FONT_CORMORANT := "res://assets/fonts/CormorantGaramond-Variable.ttf"
const FONT_GARAMOND := "res://assets/fonts/EBGaramond-Variable.ttf"
const FONT_GARAMOND_I := "res://assets/fonts/EBGaramond-Italic-Variable.ttf"
const FONT_SYMBOLS := "res://assets/fonts/LegionSymbols-Regular.ttf"
const WGHT := 2003265652   # OpenType 'wght'
const ICON_DIR := "res://assets/icons/gilt/"
const PARTS_DIR := "res://assets/art/card_parts/"
const LEATHER := "res://assets/art/gilt/leather_grey.jpg"

static var _fonts := {}
static var _icons := {}


static func _base(path: String) -> FontFile:
	if not _fonts.has(path):
		var f: FontFile = load(path)
		_fonts[path] = f
	return _fonts[path]


## A face of one family at a weight with `track` px of letter spacing (CSS tracking). Cached.
## family: "h" Cinzel, "l" Cormorant Garamond italic, "lr" Cormorant upright, "b" EB Garamond, "bi" EB italic.
static func font(family: String = "b", weight: int = 400, track: float = 0.0) -> FontVariation:
	var key := "%s|%d|%d" % [family, weight, roundi(track * 10.0)]
	if _fonts.has(key):
		return _fonts[key]
	var path: String = {"h": FONT_CINZEL, "l": FONT_CORMORANT_I, "lr": FONT_CORMORANT, "b": FONT_GARAMOND,
		"bi": FONT_GARAMOND_I}.get(family, FONT_GARAMOND)
	var fv := FontVariation.new()
	fv.base_font = _base(path)
	fv.variation_opentype = {WGHT: weight}
	fv.spacing_glyph = roundi(track)
	# Same fallback chain as the house faces: Cinzel and the Garamonds lack some UI symbols. Cinzel borrows
	# arrows from Alegreya Sans (its metrics are no taller than Cinzel's, so no heading line grows).
	var fb: Array[Font] = []
	if family == "h":
		fb.append(_base("res://assets/fonts/AlegreyaSans-Regular.ttf"))
	elif family != "b":
		fb.append(_base(FONT_GARAMOND))
	fb.append(_base(FONT_SYMBOLS))
	fv.fallbacks = fb
	_fonts[key] = fv
	return fv


## Heading face: Cinzel 600 (titles, names, buttons).
static func heading_font(track: float = 2.0, weight: int = 600) -> FontVariation:
	return font("h", weight, track)


## Label face: Cormorant Garamond semibold italic (eyebrows, captions, small labels).
static func label_font(track: float = 4.0, weight: int = 600) -> FontVariation:
	return font("l", weight, track)


## Body face: EB Garamond regular.
static func body_font(weight: int = 400) -> FontVariation:
	return font("b", weight, 0.0)


# ---- text factories ----
## Uppercase Cinzel heading with the soft drop shadow of the design (#000000d9, 0 2px 2px).
static func heading(text: String, size: int = 22, color: Color = IVORY, track: float = 2.0, shadow: bool = true,
		weight: int = 600) -> Label:
	var l := label(text, size, color, heading_font(track, weight))
	if shadow:
		text_shadow(l)
	return l


## Small italic eyebrow / caption in Cormorant Garamond (the design's `label`).
static func eyebrow(text: String, size: int = 13, color: Color = GOLD, track: float = 4.0) -> Label:
	return label(text, size, color, label_font(track))


## Body text in EB Garamond; `wrap` word-wraps.
static func body(text: String, size: int = 15, color: Color = PARCH, wrap_text: bool = false) -> Label:
	var l := label(text, size, color, body_font())
	if wrap_text:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A label in any face of the kit (`font`); click-through, like every label here.
static func label(text: String, size: int, color: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## The design's text drop shadow (0 2px 2px #000000d9) on a Label.
static func text_shadow(l: Label, alpha: float = 0.85, dy: int = 2) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, alpha))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", dy)
	l.add_theme_constant_override("shadow_outline_size", 2)
	return l


# ---- icons ----
## Lucide icon texture (white, tint with modulate), from assets/icons/gilt/<name>.svg.
static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var p := ICON_DIR + name + ".svg"
		_icons[name] = load(p) if ResourceLoader.exists(p) else null
	return _icons[name]


## A small baked ImageTexture of an icon at `px` square, tinted `color` (for theme slots that draw a texture
## at its own size: PopupMenu checks, OptionButton arrows). Prefer drawing Gilt.icon() scaled elsewhere.
static func icon_tex(name: String, px: int, color: Color = Color.WHITE) -> Texture2D:
	var key := "tex:%s:%d:%s" % [name, px, color.to_html()]
	if _icons.has(key):
		return _icons[key]
	var src := icon(name)
	if src == null:
		return null
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	if color != Color.WHITE:
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r * color.r, c.g * color.g, c.b * color.b, c.a * color.a))
	var t := ImageTexture.create_from_image(img)
	_icons[key] = t
	return t


## A centred, tinted icon of `px` square.
static func icon_rect(name: String, px: float = 16.0, color: Color = GOLD) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = icon(name)
	t.custom_minimum_size = Vector2(px, px)
	t.size = Vector2(px, px)
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Card part texture (assets/art/card_parts/<name>.png), or null.
static func part(name: String) -> Texture2D:
	var key := "part:" + name
	if not _icons.has(key):
		var p := PARTS_DIR + name + ".png"
		_icons[key] = load(p) if ResourceLoader.exists(p) else null
	return _icons[key]


## The category-coloured variant of a tintable part (border, name_bg, category_line): gold for units.
static func part_for(base: String, category: String) -> Texture2D:
	var cat := category
	if cat in ["unit", "basic_unit", ""]:
		return part(base)
	var t := part(base + "_" + cat)
	return t if t != null else part(base)


## Race icon texture (race/<race>.png) or null (no race: none).
static func race_icon(race: String) -> Texture2D:
	return part("race/" + race.to_lower()) if race != "" else null


## Type icon texture (type/<type>.png) or null (no type).
static func type_icon(type: String) -> Texture2D:
	return part("type/" + type.to_lower()) if type != "" else null


## Greyscale leather texture the panels blend in at low opacity (giltlib TEXB).
static func leather() -> Texture2D:
	if not _icons.has("leather"):
		_icons["leather"] = load(LEATHER) if ResourceLoader.exists(LEATHER) else null
	return _icons["leather"]


## The gold gradient's colour at `t` (0 light top .. 1 dark bottom).
static func gold_at(t: float) -> Color:
	if t < 0.55:
		return GOLD_GRAD[0].lerp(GOLD_GRAD[1], t / 0.55)
	return GOLD_GRAD[1].lerp(GOLD_GRAD[2], (t - 0.55) / 0.45)


## `text` cut with an ellipsis to fit `width` px at size `px` in `f`.
static func fit_text(f: Font, text: String, px: int, width: float) -> String:
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
		return text
	var t := text
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"


static func category_color(cat: String) -> Color:
	return CATEGORY_COLORS.get(cat, GOLD)


static func type_color(t: String) -> Color:
	return TYPE_COLORS.get(t, TYPE_COLORS[""])


## Horizontal gold gradient (left -> right) as a GradientTexture2D, for rules and bars.
static func hgrad(colors: Array, offsets: Array = []) -> GradientTexture2D:
	var g := Gradient.new()
	var offs := offsets
	if offs.is_empty():
		for i in colors.size():
			offs.append(float(i) / maxf(1.0, float(colors.size() - 1)))
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 1
	return t


## Vertical gradient (top -> bottom).
static func vgrad(colors: Array, offsets: Array = []) -> GradientTexture2D:
	var t := hgrad(colors, offsets)
	t.width = 1
	t.height = 256
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	return t
