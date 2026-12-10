class_name CardStamps
extends RefCounted
## Card upgrade stamps (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): every upgrade a
## card copy carries is a wax seal with ribbon tails pressed over the left edge of its art, stacked
## down the side under the cost gem. They are deliberately unlike the round enamelled status badges on the art's
## lower edge (CardStatusIcons): a different place, an irregular wax edge, an impressed ring with a
## bead border, an embossed glyph and two ribbons. A used upgrade (its once-per-game trigger has
## fired) is drawn desaturated and dimmed until the next game.
##
## Art: `res://assets/art/upgrades/stamp_<key>.png` (transparent) replaces the procedural seal when it
## exists; until then the seal is drawn here, one wax colour and glyph per upgrade.
## Hovering a stamp names it with its one-line effect (StatusTip), from data/card_upgrades.json.
##
## A card view carries `upgrades` as [{key, used}] (match views) or as plain keys (series deck lists,
## all active); entries() reads both.

const DATA_PATH := "res://data/card_upgrades.json"
const ART_DIR := "res://assets/art/upgrades/"
## Seal radius (base units) on the tall faces (hand, mini, big) and on the 85x128 field faces. Owner
## (24 Nov, second look): a bit smaller than the first 16 / 11, about two thirds (21 px across on a
## hand-size card).
const R_TALL := 10.7
const R_FIELD := 7.3
## Base units between the card's left edge and the seal's left edge (it lies over the frame border).
const EDGE_IN := 1.0
## Largest step between neighbouring seals, as a share of the diameter (two sit side by side), and
## the smallest, as a share of the radius: more seals overlap like real ones, each showing at least
## this much, and shrink when even that does not fit.
const STEP_K := 0.96
const MIN_STEP_K := 1.3
## The PNG art (256 px square, a wax seal with two ribbon tails below): the seal's diameter as a share
## of the image width, and its centre's height as a share of the image height.
const ART_SEAL_K := 0.74
const ART_CENTRE_Y := 0.41
## Used stamps: saturation and alpha.
const USED_ALPHA := 0.72
## Names and effects used when data/card_upgrades.json cannot be read.
const FALLBACK := [
	{"key": "innate", "name": "Innate", "text": "Starts each game on top of your Draw pile.", "extra_deck": false},
	{"key": "economy", "name": "Economy", "text": "The first time this card is played each game: gain +1 AP."},
	{"key": "vitality", "name": "Vitality", "text": "The first time this card is played each game: Heal 10 HP."},
	{"key": "empower", "name": "Empower", "text": "The first time this card is played each game: every Unit you control permanently gains +4 ATK."},
]
## Wax, ribbon and glyph colours per upgrade.
## The fallback follows the owner's art (24 Nov): purple Innate, red Vitality, blue Empower.
const WAX := {"innate": Color("6a35b0"), "economy": Color("c98f1c"), "vitality": Color("c42828"), "empower": Color("2f62b4")}
const RIBBON := {"innate": Color("5a2c98"), "economy": Color("a87416"), "vitality": Color("a82020"), "empower": Color("28539a")}
const OTHER_WAX := Color("8a6a3a")

static var _defs: Array = []
static var _tex := {}
static var _tex_used := {}


# ---------------------------------------------------------------- data

## Every upgrade's definition in data order: [{key, name, text, extra_deck?}].
static func defs() -> Array:
	if _defs.is_empty():
		_defs = _load_defs()
	return _defs


## Re-reads the upgrade data on the next defs() (tests).
static func reset_cache() -> void:
	_defs = []
	_tex = {}
	_tex_used = {}


static func _load_defs() -> Array:
	var out: Array = []
	if FileAccess.file_exists(DATA_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		var list = parsed.get("upgrades", []) if parsed is Dictionary else []
		if list is Dictionary:
			for k in list:
				if list[k] is Dictionary:
					var d: Dictionary = (list[k] as Dictionary).duplicate()
					d["key"] = String(k)
					out.append(d)
		elif list is Array:
			for d in list:
				if d is Dictionary and d.has("key"):
					out.append(d)
	return out if not out.is_empty() else FALLBACK.duplicate(true)


## The upgrade keys in data order.
static func keys() -> Array:
	return defs().map(func(d): return String(d["key"]))


## Definition of upgrade `key` ({} when unknown).
static func def_of(key: String) -> Dictionary:
	for d in defs():
		if String(d["key"]) == key:
			return d
	return {}


## Display name of upgrade `key` (its key capitalised when unknown).
static func name_of(key: String) -> String:
	return String(def_of(key).get("name", key.capitalize()))


## One-line effect of upgrade `key` ("" when unknown).
static func text_of(key: String) -> String:
	return String(def_of(key).get("text", ""))


## The upgrades a card of `category` can carry: Innate (extra_deck false) never on an Extra Deck card, and none on a
## category its `not_on` lists (owner, 10 Dec 2026: no Economy on a Trap).
static func allowed_for(category: String) -> Array:
	var extra := category in Series.EXTRA_CATEGORIES
	var out: Array = []
	for d in defs():
		if extra and not bool(d.get("extra_deck", true)):
			continue
		if category in (d.get("not_on", []) as Array):
			continue
		out.append(String(d["key"]))
	return out


## True when a copy of `category` holding `have` (keys) can still gain an upgrade.
static func can_upgrade(category: String, have: Array) -> bool:
	for k in allowed_for(category):
		if not (k in have):
			return true
	return false


## The view's stamps as [{key, used}], in the upgrade data order (so every copy reads the same way).
static func entries(view: Dictionary) -> Array:
	var raw = view.get("upgrades", [])
	if not (raw is Array) or (raw as Array).is_empty():
		return []
	var found := {}
	for u in raw:
		if u is Dictionary:
			found[String(u.get("key", ""))] = bool(u.get("used", false))
		else:
			found[String(u)] = false
	var out: Array = []
	for k in keys():
		if found.has(k):
			out.append({"key": k, "used": found[k]})
			found.erase(k)
	for k in found:
		if String(k) != "":
			out.append({"key": String(k), "used": found[k]})
	return out


# ---------------------------------------------------------------- card face

## Lays the view's stamps down the left edge of the art of layout `g` (CardLayouts.FIELD / TALL), under
## the cost gem, overlapping when there are many; records a hit per stamp.
static func draw_row(pt: CardPainter, g: Dictionary) -> void:
	var list := entries(pt.view)
	if list.is_empty():
		return
	var tall := float(g["w"]) > 100.0
	var pos := column_layout(g, String(pt.view.get("cost_kind", "ap")), list.size(), R_TALL if tall else R_FIELD)
	var r: float = pos["r"]
	var centres: Array = pos["centres"]
	var s := pt.s
	# Top seal first: each lower seal lies over the ribbons of the one above it, like shingles.
	for i in list.size():
		var c: Vector2 = centres[i] * s
		pt.upright_begin(c)
		draw_seal(pt.ci, c, r * s, String(list[i]["key"]), bool(list[i]["used"]), true)
		pt.upright_end()
	# Hits lowest first: where two seals overlap, the one drawn on top answers the pointer.
	for i in range(list.size() - 1, -1, -1):
		var c: Vector2 = centres[i] * s
		var k := String(list[i]["key"])
		var face := Rect2(c - Vector2(r, r) * s * 1.05, Vector2(r, r) * s * 2.1)
		pt.hits.append({"rect": pt.face_xform() * face, "label": name_of(k), "detail": text_of(k), "key": "", "stamp": k})


## Where `n` stamps of radius `r` (base units) sit on layout `g` for a card of cost kind `kind`:
## {"r": radius, "centres": [Vector2 base units]}. Owner (24 Nov): to the side, not over the middle of
## the art. They stack down the art's left edge, pressed over the frame border, from just under the
## cost gem to the top of the ATK badge (tall faces) or of the status rows (field faces). They are
## `STEP_K` diameters apart at most, closer (overlapping) when the room runs out, and smaller when
## even MIN_STEP_K radii apart they would not fit.
static func column_layout(g: Dictionary, kind: String, n: int, r: float) -> Dictionary:
	var gc := CardLayouts.gem_center(g, kind)
	var top := gc.y + float(g["gem_r"]) * CardFaceParts.gem_reach(kind) + 1.0
	var bottom := column_bottom(g)
	var avail := bottom - top
	var rr := minf(r, avail / (2.0 + MIN_STEP_K * float(maxi(n - 1, 0))))
	var step := 2.0 * rr * STEP_K
	if n > 1:
		step = minf(step, (avail - 2.0 * rr) / float(n - 1))
	var x := rr + EDGE_IN
	var out: Array = []
	for i in n:
		out.append(Vector2(x, top + rr + step * float(i)))
	return {"r": rr, "centres": out}


## The lowest point (base units) the stamp column of layout `g` may reach: the ATK badge's top on the
## tall faces, the top of the two status rows on the field faces.
static func column_bottom(g: Dictionary) -> float:
	if float(g["w"]) > 100.0:
		return float(g["atk"][1])
	var ic: Array = g["icons"]
	return float(ic[2]) - float(ic[3]) * float(ic[4])


# ---------------------------------------------------------------- one stamp

## The stamp art of upgrade `key` (null when there is no PNG: the procedural seal is drawn).
static func texture(key: String) -> Texture2D:
	if not _tex.has(key):
		_tex[key] = _load_art(ART_DIR + "stamp_%s.png" % key)
	return _tex[key]


## The used (desaturated) copy of the stamp art of `key` (null without a PNG).
static func texture_used(key: String) -> Texture2D:
	if not _tex_used.has(key):
		var t := texture(key)
		var out: Texture2D = null
		if t != null:
			var img := t.get_image()
			if img != null:
				img = img.duplicate()
				if img.is_compressed():
					img.decompress()
				img.adjust_bcs(0.85, 1.0, 0.0)
				out = ImageTexture.create_from_image(img)
		_tex_used[key] = out
	return _tex_used[key]


## An imported texture when the editor has imported the file, else the raw PNG read from disk (a
## file the lead has just dropped in, before any import).
static func _load_art(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


## The colour `col` as a used stamp shows it: grey of the same lightness, a little darker, dimmed.
static func used_col(col: Color, used: bool) -> Color:
	if not used:
		return col
	var l := col.get_luminance() * 0.85
	return Color(l, l, l, col.a * USED_ALPHA)


## Wax colour of upgrade `key`.
static func wax(key: String) -> Color:
	return WAX.get(key, OTHER_WAX)


## The two ribbon tails hanging from behind a seal of radius `r` centred on `c`.
static func draw_ribbons(ci: CanvasItem, c: Vector2, r: float, key: String, used: bool) -> void:
	var col: Color = RIBBON.get(key, UIStyle.GOLD)
	for dir in [-1.0, 1.0]:
		var top := c + Vector2(dir * r * 0.28, r * 0.35)
		var tip := c + Vector2(dir * r * 0.78, r * 1.42)
		var along := (tip - top).normalized()
		var side := Vector2(-along.y, along.x) * r * 0.24
		var notch := tip - along * r * 0.22
		var pts := PackedVector2Array([top - side, top + side, tip + side, notch, tip - side])
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0, r * 0.08))
		ci.draw_colored_polygon(sh, used_col(Color(0, 0, 0, 0.4), used))
		ci.draw_colored_polygon(pts, used_col(col.darkened(0.12), used))
		ci.draw_line(top + side * 0.15, tip + side * 0.15, used_col(Color(col.lightened(0.35), 0.7), used), maxf(1.0, r * 0.08), true)
		var edge := pts.duplicate()
		edge.append(pts[0])
		ci.draw_polyline(edge, used_col(col.darkened(0.55), used), maxf(1.0, r * 0.06), true)


## One stamp of upgrade `key` centred on `c` with seal radius `r` (px) on any CanvasItem: the PNG art
## when present, else the wax seal. `ribbons` also draws the ribbon tails (a lone stamp; the card row
## draws every ribbon first). `used` desaturates and dims it.
static func draw_seal(ci: CanvasItem, c: Vector2, r: float, key: String, used: bool, ribbons: bool = true) -> void:
	var t := texture_used(key) if used else texture(key)
	if t != null:
		ci.draw_texture_rect(t, art_rect(c, r), false, Color(1, 1, 1, USED_ALPHA if used else 1.0))
		return
	if ribbons:
		draw_ribbons(ci, c, r, key, used)
	var w := wax(key)
	var blob := _blob(c, r, key)
	var shadow := PackedVector2Array()
	for p in blob:
		shadow.append(p + Vector2(r * 0.05, r * 0.14))
	ci.draw_colored_polygon(shadow, used_col(Color(0, 0, 0, 0.5), used))
	ci.draw_colored_polygon(blob, used_col(w, used))
	# The raised outer lip: lit on the upper left, in shade on the lower right.
	var lw := maxf(1.0, r * 0.11)
	ci.draw_arc(c, r * 0.86, PI * 0.95, PI * 1.6, 14, used_col(Color(w.lightened(0.45), 0.55), used), lw, true)
	ci.draw_arc(c, r * 0.86, -PI * 0.05, PI * 0.6, 14, used_col(Color(w.darkened(0.45), 0.6), used), lw, true)
	var edge := blob.duplicate()
	edge.append(blob[0])
	ci.draw_polyline(edge, used_col(w.darkened(0.5), used), maxf(1.0, r * 0.05), true)
	# The impressed face: a slightly darker disc with a sharp ring and, when large enough, a bead border.
	var fr := r * 0.7
	ci.draw_circle(c, fr, used_col(w.darkened(0.14), used), true, -1.0, true)
	ci.draw_arc(c, fr, 0.0, TAU, 32, used_col(w.darkened(0.5), used), maxf(1.0, r * 0.07), true)
	ci.draw_arc(c + Vector2(r * 0.03, r * 0.04), fr + r * 0.05, PI * 0.05, PI * 0.75, 10, used_col(Color(w.lightened(0.35), 0.5), used), maxf(1.0, r * 0.04), true)
	if r >= 9.0:
		var beads := 14
		for i in beads:
			var a := TAU * float(i) / float(beads)
			ci.draw_circle(c + Vector2(cos(a), sin(a)) * fr * 0.86, maxf(0.6, r * 0.035), used_col(Color(w.lightened(0.3), 0.8), used), true, -1.0, true)
	# The embossed glyph: its shadow below right, its lit face on top.
	var gr := fr * 0.62
	draw_glyph(ci, key, c + Vector2(r * 0.04, r * 0.06), gr, used_col(Color(w.darkened(0.6), 0.9), used))
	draw_glyph(ci, key, c, gr, used_col(w.lightened(0.55), used))
	# A wet highlight on the wax.
	ci.draw_arc(c + Vector2(-r * 0.12, -r * 0.14), r * 0.5, PI * 1.05, PI * 1.45, 8, used_col(Color(1, 1, 1, 0.28), used), maxf(1.0, r * 0.09), true)


## Where the PNG art of a seal of radius `r` centred on `c` is drawn (its ribbons hang below).
static func art_rect(c: Vector2, r: float) -> Rect2:
	var side := 2.0 * r / ART_SEAL_K
	return Rect2(c - Vector2(side / 2.0, side * ART_CENTRE_Y), Vector2(side, side))


## The seal's irregular wax outline (the same wobble every time for one key).
static func _blob(c: Vector2, r: float, key: String) -> PackedVector2Array:
	var seed := float(absi(hash(key)) % 1000) / 1000.0 * TAU
	var n := 22
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var k := 1.0 + 0.055 * sin(3.0 * a + seed) + 0.035 * sin(7.0 * a + seed * 2.0) + 0.02 * sin(11.0 * a + seed * 3.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r * k)
	return pts


## The glyph of upgrade `key` centred on `c`, `g` px from centre to tip, filled with `col`.
static func draw_glyph(ci: CanvasItem, key: String, c: Vector2, g: float, col: Color) -> void:
	match key:
		"innate":
			# A dawn star: the card is there from the first light of the game.
			var pts := PackedVector2Array()
			for i in 8:
				var a := -PI / 2.0 + TAU * float(i) / 8.0
				var rr := g if i % 2 == 0 else g * 0.3
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			ci.draw_colored_polygon(pts, col)
			var small := PackedVector2Array()
			for i in 8:
				var a := -PI / 2.0 + PI / 4.0 + TAU * float(i) / 8.0
				var rr := g * 0.55 if i % 2 == 0 else g * 0.2
				small.append(c + Vector2(cos(a), sin(a)) * rr)
			ci.draw_colored_polygon(small, col)
		"economy":
			# A faceted AP gem.
			var hex := PackedVector2Array()
			for i in 6:
				var a := -PI / 2.0 + TAU * float(i) / 6.0
				hex.append(c + Vector2(cos(a), sin(a)) * g)
			ci.draw_colored_polygon(hex, col)
			var dark := Color(col.darkened(0.35), col.a)
			ci.draw_colored_polygon(PackedVector2Array([hex[1], hex[2], hex[3], c]), dark)
			ci.draw_colored_polygon(PackedVector2Array([hex[5], hex[0], c]), Color(col.lightened(0.3), col.a))
			ci.draw_line(c + Vector2(-g * 0.36, 0), c + Vector2(g * 0.36, 0), dark, maxf(1.0, g * 0.16), true)
			ci.draw_line(c + Vector2(0, -g * 0.36), c + Vector2(0, g * 0.36), dark, maxf(1.0, g * 0.16), true)
		"vitality":
			# A heart.
			var pts := PackedVector2Array()
			for i in 28:
				var t := TAU * float(i) / 28.0
				var x := 16.0 * pow(sin(t), 3.0)
				var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				pts.append(c + Vector2(x, -y - 2.0) * (g / 16.5))
			ci.draw_colored_polygon(pts, col)
		"empower":
			# A raised sword.
			var bw := g * 0.24
			var blade := PackedVector2Array([c + Vector2(0, -g), c + Vector2(bw, -g * 0.72), c + Vector2(bw, g * 0.3),
				c + Vector2(-bw, g * 0.3), c + Vector2(-bw, -g * 0.72)])
			ci.draw_colored_polygon(blade, col)
			ci.draw_rect(Rect2(c + Vector2(-g * 0.62, g * 0.3), Vector2(g * 1.24, g * 0.2)), col)
			ci.draw_rect(Rect2(c + Vector2(-g * 0.12, g * 0.5), Vector2(g * 0.24, g * 0.32)), col)
			ci.draw_circle(c + Vector2(0, g * 0.9), g * 0.14, col, true, -1.0, true)
		_:
			var f := UIStyle.font_bold()
			var fs := maxi(6, roundi(g * 1.5))
			var txt := key.substr(0, 1).to_upper()
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(f, c + Vector2(-tw / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## One stamp as a Control (the rewards screen's upgrade choices, the reward list's icon): the seal
## with its ribbons centred in the rect, sized to it. Hover warms a soft halo behind it.
class Icon extends Control:
	var key: String = "":
		set(v):
			key = v
			queue_redraw()
	var used: bool = false:
		set(v):
			used = v
			queue_redraw()
	## 0..1: a gold halo behind the seal (hover / selection).
	var glow: float = 0.0:
		set(v):
			glow = v
			queue_redraw()

	func _init(k: String = "", px: float = 48.0, is_used: bool = false) -> void:
		key = k
		used = is_used
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## The seal radius that fits the rect with its ribbons (the art's square: the seal is ART_SEAL_K of it).
	func seal_r() -> float:
		return minf(size.x, size.y) * CardStamps.ART_SEAL_K / 2.0

	func _draw() -> void:
		var r := seal_r()
		var side := minf(size.x, size.y)
		var c := Vector2(size.x / 2.0, (size.y - side) / 2.0 + side * CardStamps.ART_CENTRE_Y)
		if glow > 0.001:
			draw_circle(c, r * 1.35, Color(UIStyle.GOLD_HI, 0.10 * glow), true, -1.0, true)
			draw_circle(c, r * 1.18, Color(UIStyle.GOLD_HI, 0.16 * glow), true, -1.0, true)
		CardStamps.draw_seal(self, c, r, key, used, true)
