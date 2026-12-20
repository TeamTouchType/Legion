class_name FinishLook
extends RefCounted
## How each finish of a card looks around the card itself, in one place: its names, its drama tier, the colours of its
## lines, glows and titles, and its swatches. The card's own face is drawn by CardCosmetics.
##
## Keys are a finish ("common", "foil", "gilded", "holo") or, for the names, a variant key (CardCollection): the three
## alt arts "alt_rare", "alt_super" and "alt_ultra" wear the look of Foil, Gilded and Holographic (`of`).

## A variant's full name (the picker, the legend, the spin odds).
const NAMES := {"common": "Common", "foil": "Foil", "gilded": "Gilded", "holo": "Holographic",
	"alt_rare": "Alt art · Rare", "alt_super": "Alt art · Super", "alt_ultra": "Alt art · Ultra"}
## Its short name (the customise tiles).
const SHORT := {"common": "Common", "foil": "Foil", "gilded": "Gilded", "holo": "Holo", "alt_rare": "Rare",
	"alt_super": "Super", "alt_ultra": "Ultra"}
## The words before a card's name in the spin's result lines ("" for a plain Common).
const PREFIX := {"common": "", "foil": "Foil", "gilded": "Gilded", "holo": "Holographic",
	"alt_rare": "Rare Alt Art", "alt_super": "Super Alt Art", "alt_ultra": "Ultra Alt Art"}
## Finish -> drama tier (0 calm .. 3 full show).
const TIERS := {"common": 0, "foil": 1, "gilded": 2, "holo": 3}
## The holographic rainbow (title gradient, rims, sparks, swatches).
const RAINBOW := [Color("ff5a7a"), Color("ffb25a"), Color("f8f07a"), Color("6af0a0"), Color("5ad0ff"), Color("8a7aff"),
	Color("ff6ae0")]
## The outline of a customise tile.
const LINE := {"common": Color(0.788, 0.631, 0.369, 0.4), "foil": Color("dde6f0"), "gilded": Color("f3c95a"),
	"holo": Color("c9a6f5")}
## The frame line of a Common card back on the strip: a full line, where the tile's is faint.
const BACK_COMMON := Color("9a7a44")
## A card back's outer glow (alpha = strength; common has none).
const GLOW := {"common": Color(0, 0, 0, 0), "foil": Color(0.86, 0.91, 1.0, 0.38), "gilded": Color(0.96, 0.78, 0.35, 0.5),
	"holo": Color(0.85, 0.6, 1.0, 0.5)}
## The result title's fill: [top, middle, bottom] (Common ivory, Foil silver, Gilded gold; Holographic flows the rainbow
## over it).
const TITLE_GRAD := {
	"common": [Color("fbf6ea"), Color("e4d6ba"), Color("a89a82")],
	"foil": [Color("ffffff"), Color("d6e2ee"), Color("8f9cb0")],
	"gilded": [Color("fff4cf"), Color("f3d28a"), Color("b07a3a")],
	"holo": [Color("ffffff"), Color("f0e8ff"), Color("c9b8e8")],
}
## The title's soft glow.
const TITLE_GLOW := {"common": Color(0.83, 0.69, 0.42, 0.25), "foil": Color(0.75, 0.85, 1.0, 0.45),
	"gilded": Color(1.0, 0.78, 0.35, 0.55), "holo": Color(0.79, 0.65, 0.96, 0.6)}
## The flat colour of a small mark (the spin's dots, the picker's badge).
const FLAT := {"common": Color("6e6353"), "foil": Color("cfdbe8"), "gilded": Color("e8b45a")}
## The stops of the customise screen's diagonal swatch (Common is flat).
const SHEEN := {"common": [Color("6e6353")], "foil": [Color("8a96a8"), Color("f2f6ff"), Color("8a96a8")],
	"gilded": [Color("a87b3e"), Color("ffe9a0"), Color("a87b3e")], "holo": RAINBOW}
## The picker badge's six wedges for a Holographic look.
const WHEEL := [Color("ff7a8a"), Color("ffc46b"), Color("f6f08a"), Color("7be0a0"), Color("7ab8ff"), Color("c9a0ff")]

static var _rainbow: GradientTexture1D = null
static var _sheens := {}


## The finish whose look variant `key` wears (an alt art wears its rarity's).
static func of(key: String) -> String:
	return String(CardCollection.variant_parts(key)["finish"])


## The tier of `finish` (0..3).
static func tier(finish: String) -> int:
	return int(TIERS.get(finish, 0))


## The rainbow as a repeating 1D texture (cached), for the shaders.
static func rainbow_tex() -> GradientTexture1D:
	if _rainbow == null:
		var g := Gradient.new()
		var cols := PackedColorArray(RAINBOW)
		cols.append(RAINBOW[0])
		var offs := PackedFloat32Array()
		for i in cols.size():
			offs.append(float(i) / float(cols.size() - 1))
		g.colors = cols
		g.offsets = offs
		_rainbow = GradientTexture1D.new()
		_rainbow.gradient = g
		_rainbow.width = 256
	return _rainbow


## The rainbow's colour at `h` (0..1, wraps).
static func rainbow_at(h: float) -> Color:
	h = fposmod(h, 1.0) * float(RAINBOW.size())
	var i := int(floor(h)) % RAINBOW.size()
	return (RAINBOW[i] as Color).lerp(RAINBOW[(i + 1) % RAINBOW.size()], h - floor(h))


## The frame line of a card back of `finish` at clock `t` (Holographic turns through the rainbow).
static func edge(finish: String, t: float) -> Color:
	if finish == "holo":
		return rainbow_at(t * 0.25).lerp(Color.WHITE, 0.25)
	return BACK_COMMON if tier(finish) == 0 else LINE[finish]


## A small dot of `finish`, `px` across centred at `c` (the spin's legend and pills): a flat square with a glint;
## Holographic is stripes of the rainbow, drifting with clock `t`.
static func draw_dot(ci: CanvasItem, c: Vector2, px: float, finish: String, t: float = 0.0) -> void:
	var r := Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px))
	match finish:
		"foil", "gilded":
			var foil := finish == "foil"
			GiltDraw.box(ci, r, FLAT[finish], Color(1, 1, 1, 0.4) if foil else Color(1, 0.95, 0.8, 0.5), px * 0.3)
			ci.draw_line(r.position + Vector2(px * 0.25, px * 0.85), r.position + Vector2(px * 0.75, px * 0.15),
				Color(1, 1, 1, 0.8) if foil else Color(1, 0.97, 0.85, 0.85), maxf(1.0, px * 0.18), true)
		"holo":
			var n := 6
			for i in n:
				var a := Rect2(r.position + Vector2(r.size.x * float(i) / n, 0.0), Vector2(r.size.x / n + 0.5, r.size.y))
				ci.draw_rect(a, rainbow_at(float(i) / n + t * 0.1))
			GiltDraw.box(ci, r, Color.TRANSPARENT, Color(1, 1, 1, 0.5), px * 0.3)
		_:
			GiltDraw.box(ci, r, FLAT["common"], Color(1, 1, 1, 0.3), px * 0.3)


## The swatch of `finish` filling `rect` (the customise screen): its diagonal sheen in a rounded square with a faint
## white rim.
static func draw_swatch(ci: CanvasItem, rect: Rect2, finish: String, alpha: float = 1.0, radius: float = 3.0) -> void:
	var pts := CustomiseParts.rounded(rect, radius, 3)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - rect.position) / rect.size)
	ci.draw_colored_polygon(pts, Color(1, 1, 1, alpha), uvs, _sheen(finish))
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	ci.draw_polyline(closed, Color(1, 1, 1, 0.33 * alpha), 1.0, true)


## SHEEN as a diagonal gradient texture, cached.
static func _sheen(finish: String) -> Texture2D:
	if _sheens.has(finish):
		return _sheens[finish]
	var cols: Array = SHEEN.get(finish, SHEEN["common"])
	var g := Gradient.new()
	if cols.size() == 1:
		g.colors = PackedColorArray([cols[0], cols[0]])
		g.offsets = PackedFloat32Array([0.0, 1.0])
	else:
		var cs := PackedColorArray()
		var os := PackedFloat32Array()
		# The stops sit between 14.6 % and 85.4 % of the diagonal.
		for i in cols.size():
			cs.append(cols[i])
			os.append(lerpf(0.146, 0.854, float(i) / float(cols.size() - 1)))
		g.colors = cs
		g.offsets = os
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill_from = Vector2(1, 0)
	t.fill_to = Vector2(0, 1)
	_sheens[finish] = t
	return t
