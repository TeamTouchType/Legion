class_name GiltCardFace
extends RefCounted
## The Gilt card (UI redesign, owner 5 Dec 2026; design ~/Pictures/legion/card-reference and giltlib.js
## buildCard / buildBack / rulesCard), composed of modular parts drawn from assets/art/card_parts:
##   full-bleed art (cover) under a dark foot gradient and an inner shadow;
##   the gilt border, the name banner and the category lines, tinted by category (CardParts, Gilt.part_for);
##   the race pennant (crimson; grey with no icon for a unit without race) with the race icon;
##   the cost gem (gold; the swirl gem for Fusion, the silver gem for Spirit);
##   the type ring with the type icon (an empty ring for a unit without type);
##   the ATK sword-diamond and DEF shield badges with Cinzel numbers.
## A "compact" face (field tokens) drops the category line and pennant, enlarges the badges (COMPACT_K) and
## shows the name in a wide banner just above them, sized to read at field size (owner, 5 Dec 2026: "the
## cards on the field should have the name as well").
## The rules back (hover flip off the field) shows name, race / type / category, the rules sections and
## upgrades, the text scaled to fill the back (owner, 6 Dec 2026: no ATK / DEF on the back).
##
## Geometry is authored on the design's 764 x 1080 master and scaled to the face (pt.ps.x / 764).

const W := 764.0
const H := 1080.0
## Width / height of every Gilt card face.
const ASPECT := W / H
const UNIT_CATS := ["basic_unit", "unit", "fusion", "arcane", "spirit"]
const COMPACT_K := 1.45
## The field token's name banner (master units): full width above the badges, and its name sizes.
const COMPACT_BANNER := Rect2(34, 664, 696, 122)
const COMPACT_NAME_PX := 84.0
const COMPACT_NAME_MIN := 64.0
const NAME_COL := Color("efe5d2")
const COST_INK := Color("2b1a04")
const FOOT := Color("0c0a09")
const BACK_FILL := Color("100c0a")
## Corner radius of every Gilt card in master units (owner, 6 Dec 2026, C2: "cards are rounded everywhere";
## up from the design's 24, which read as nearly square at grid sizes), and its floor in px (cards 40 px and up).
const CORNER := 40.0
const CORNER_MIN_PX := 4.0
## Rules back type scale (C3): the text grows up to BACK_K_MAX to fill the back and shrinks down to
## BACK_K_MIN for long text; the name and the race / type line grow at BACK_HEAD_SHARE of the body's growth.
const BACK_K_MAX := 1.6
const BACK_K_MIN := 0.34
const BACK_HEAD_SHARE := 0.5
## Share of the room a short back leaves that goes above its text (the rest below it).
const BACK_SLACK_TOP := 0.38

## TextParagraph cache for the rules back: key -> {"paras": [...], "fs": px}.
static var _back_cache := {}


static func _m(pt: CardPainter) -> float:
	return pt.ps.x / W


static func _rr(pt: CardPainter, x: float, y: float, w: float, h: float) -> Rect2:
	var m := _m(pt)
	return Rect2(x * m, y * m, w * m, h * m)


static func is_unit(v: Dictionary) -> bool:
	return String(v.get("category", "")) in UNIT_CATS


## The card's corner radius (px) for a face `pt.ps` wide.
static func corner_radius(pt: CardPainter) -> float:
	return radius_for(pt.ps.x)


## The corner radius (px) of a Gilt card `width` px wide (portrait width; for a turned card its height).
## Every card-shaped thing (the face, the back, glows, highlights, a screen's own shadow under a card)
## should round with this so they all share one corner.
static func radius_for(width: float) -> float:
	# The floor (CORNER_MIN_PX) eases off below 40 px so a tiny card (the opponent's 26 px hand backs) is not
	# rounder than a big one.
	return maxf(minf(CORNER_MIN_PX, width * 0.1), CORNER * width / W)


## Segments per rounded corner for a radius `rad` px (smooth at every size, cheap at small ones).
static func corner_seg(rad: float) -> int:
	return clampi(ceili(rad / 1.5), 4, 16)


## `tex` stretched over `rect` and clipped to its rounded outline (corner `rad`): a full-rect overlay such as
## the inner shadow must not darken the corners outside the card (C2: they made the card read as square).
static func tex_rounded(ci: CanvasItem, tex: Texture2D, rect: Rect2, rad: float, modulate: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var pts := CardGeometry.round_rect_pts(rect, rad, corner_seg(rad))
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - rect.position) / rect.size)
	ci.draw_colored_polygon(pts, modulate, uvs, tex)


# ---------------------------------------------------------------- front

## The card front in face space (call after pt.set_face_transform()).
static func draw_front(pt: CardPainter, compact: bool = false) -> void:
	var v := pt.view
	var m := _m(pt)
	var face := Rect2(Vector2.ZERO, pt.ps)
	var rad := corner_radius(pt)
	var cat := String(v.get("category", "unit"))
	var unit := is_unit(v)
	_art(pt, face, rad, compact)
	tex_rounded(pt.ci, Gilt.part("inner_shadow"), face, rad)
	GiltDraw.tex(pt.ci, Gilt.part_for("border", cat), _rr(pt, 12, 10, 740, 1060))
	if compact:
		_compact_name(pt, cat)
	else:
		_name_banner(pt, cat)
		_category_lines(pt, cat)
		if unit:
			_pennant(pt)
	var k := COMPACT_K if compact else 1.0
	_cost_gem(pt, k)
	if unit:
		_type_ring(pt, k)
		_stat(pt, true, k)
		_stat(pt, false, k)
	_stamps(pt, k, unit)
	_status_chips(pt, compact)


## Art window: the card art cover-fitted (centred; old square art is cropped at the sides, the new tall
## art fills the card) in the rounded face, then the dark foot gradient. No art: a dark type-tinted field.
static func _art(pt: CardPainter, face: Rect2, rad: float, compact: bool) -> void:
	var pts := CardGeometry.round_rect_pts(face, rad, corner_seg(rad))
	var t := CardArt.texture_for(pt.view)
	if t != null:
		var ts := Vector2(t.get_size())
		var kk := maxf(face.size.x / ts.x, face.size.y / ts.y)
		var vis := face.size / (ts * kk)
		var off := (Vector2.ONE - vis) / 2.0
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append(off + (p / face.size) * vis)
		pt.ci.draw_colored_polygon(pts, Color.WHITE, uvs, t)
	else:
		var tc := Gilt.type_color(String(pt.view.get("type", "")))
		pt.ci.draw_colored_polygon(pts, Color("0f0c0b"))
		pt.ci.draw_circle(face.get_center() - Vector2(0, face.size.y * 0.1), face.size.x * 0.42, Color(tc, 0.12))
	# Foot gradient (giltlib ART): clear to 58%, 70% at 76%, 92% at the bottom (compact: clear to 55%, 80%).
	var stops := [[0.5, 0.0], [0.66, 0.55], [1.0, 0.86]] if compact else [[0.58, 0.0], [0.76, 0.702], [1.0, 0.922]]
	_vgrad_in(pt, face, rad, stops, FOOT)


## Vertical alpha gradient of `col` over the rounded face, stops [[y fraction, alpha]...]. Each band between
## two stops is the face's rounded outline cut to that slab (C2: full-width bands squared the top corners off).
static func _vgrad_in(pt: CardPainter, face: Rect2, rad: float, stops: Array, col: Color) -> void:
	var h := face.size.y
	var w := face.size.x
	var outline := CardGeometry.round_rect_pts(face, rad, corner_seg(rad))
	for i in range(stops.size() - 1):
		var y0 := float(stops[i][0]) * h
		var y1 := float(stops[i + 1][0]) * h
		var a0 := float(stops[i][1])
		var a1 := float(stops[i + 1][1])
		if y1 - y0 < 0.01 or (a0 <= 0.0 and a1 <= 0.0):
			continue
		var slab := PackedVector2Array([Vector2(-1.0, y0), Vector2(w + 1.0, y0), Vector2(w + 1.0, y1), Vector2(-1.0, y1)])
		for poly in Geometry2D.intersect_polygons(outline, slab):
			var cols := PackedColorArray()
			for p in poly:
				cols.append(Color(col, lerpf(a0, a1, clampf((p.y - y0) / (y1 - y0), 0.0, 1.0))))
			pt.ci.draw_polygon(poly, cols)


static func _name_banner(pt: CardPainter, cat: String) -> void:
	var r := _rr(pt, 96, 796, 570, 108)
	GiltDraw.tex(pt.ci, Gilt.part_for("name_bg", cat), r)
	var nm := String(pt.view.get("name", ""))
	var m := _m(pt)
	# giltlib card(): the name shrinks to fit the banner, base 50 (1.394 x banner width / letters).
	var f := minf(50.0, 1.394 * 570.0 / maxf(1.0, float(nm.length())))
	var fs := maxi(5, roundi(f * m))
	var font := Gilt.heading_font(maxf(0.0, 1.0 * m), 600)
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var maxw := 520.0 * m
	var xk := minf(1.0, maxw / maxf(1.0, tw))
	var asc := font.get_ascent(fs)
	var y := r.position.y + 2.0 * m + (r.size.y - (asc + font.get_descent(fs))) / 2.0 + asc
	var x := r.position.x + (r.size.x - tw * xk) / 2.0
	if pt.tracing:
		pt.trace.append(["line", nm, fs, Vector2(x, y), tw * xk, HORIZONTAL_ALIGNMENT_CENTER, xk, "name", r])
	var back := pt._xf
	if xk < 0.999:
		pt.ci.draw_set_transform_matrix(back * Transform2D(0.0, Vector2(xk, 1.0), 0.0, Vector2(x, 0)))
		x = 0.0
	var sh := Color(0, 0, 0, 0.85)
	pt.ci.draw_string(font, Vector2(x, y + maxf(1.0, 2.0 * m)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(sh, 0.55),
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NAME_COL,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	if xk < 0.999:
		pt.ci.draw_set_transform_matrix(back)


## The field token's name: the tinted banner across the card above the badges, the name in Cinzel at
## COMPACT_NAME_PX (master units, ~10 px on the board), shrunk to COMPACT_NAME_MIN and then condensed to fit.
static func _compact_name(pt: CardPainter, cat: String) -> void:
	var b := COMPACT_BANNER
	var r := _rr(pt, b.position.x, b.position.y, b.size.x, b.size.y)
	GiltDraw.tex(pt.ci, Gilt.part_for("name_bg", cat), r)
	var nm := String(pt.view.get("name", ""))
	var m := _m(pt)
	var font := Gilt.heading_font(0.0, 600)
	var maxw := (b.size.x - 70.0) * m
	var fsf := COMPACT_NAME_PX
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(5, roundi(fsf * m))).x
	if tw > maxw:
		fsf = maxf(COMPACT_NAME_MIN, fsf * maxw / maxf(1.0, tw))
	var fs := maxi(5, roundi(fsf * m))
	tw = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var xk := minf(1.0, maxw / maxf(1.0, tw))
	var asc := font.get_ascent(fs)
	var y := r.position.y + (r.size.y - (asc + font.get_descent(fs))) / 2.0 + asc + 1.0 * m
	var x := r.position.x + (r.size.x - tw * xk) / 2.0
	if pt.tracing:
		pt.trace.append(["line", nm, fs, Vector2(x, y), tw * xk, HORIZONTAL_ALIGNMENT_CENTER, xk, "name", r])
	var back := pt._xf
	if xk < 0.999:
		pt.ci.draw_set_transform_matrix(back * Transform2D(0.0, Vector2(xk, 1.0), 0.0, Vector2(x, 0)))
		x = 0.0
	pt.ci.draw_string(font, Vector2(x, y + maxf(1.0, 2.0 * m)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6),
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NAME_COL,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	if xk < 0.999:
		pt.ci.draw_set_transform_matrix(back)


## "— UNIT —": the category word between two short tinted lines.
static func category_word(v: Dictionary) -> String:
	var cat := String(v.get("category", "unit"))
	match cat:
		"basic_unit", "unit": return "UNIT"
		"fusion": return "FUSION"
		"arcane": return "ARCANE"
		"spirit": return "SPIRIT"
	return cat.to_upper()


static func _category_lines(pt: CardPainter, cat: String) -> void:
	var m := _m(pt)
	var t := Gilt.part_for("category_line", cat)
	if t != null:
		var ts := Vector2(t.get_size())
		var half := Rect2(0, 0, ts.x / 2.0, ts.y)
		pt.ci.draw_texture_rect_region(t, _rr(pt, 171, 906, 150, 12), half)
		pt.ci.draw_texture_rect_region(t, _rr(pt, 441, 906, 150, 12), Rect2(ts.x / 2.0, 0, ts.x / 2.0, ts.y))
	var word := category_word(pt.view)
	var fs := maxi(5, roundi(maxf(7.5, 27.0 * m)))
	var font := Gilt.font("l", 700, maxf(1.0, 8.0 * m))
	var tw := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cx := 381.0 * m
	var asc := font.get_ascent(fs)
	var y := 912.0 * m - (asc + font.get_descent(fs)) / 2.0 + asc
	if pt.tracing:
		pt.trace.append(["line", word, fs, Vector2(cx - tw / 2.0, y), tw, HORIZONTAL_ALIGNMENT_CENTER, 1.0, "category"])
	pt.ci.draw_string(font, Vector2(cx - tw / 2.0 + 4.0 * m, y + maxf(0.6, 1.5 * m)), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Color(0, 0, 0, 0.5), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(cx - tw / 2.0 + 4.0 * m, y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gilt.PARCH,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)


static func _pennant(pt: CardPainter) -> void:
	var race := String(pt.view.get("race", ""))
	var r := _rr(pt, 44, 111, 86, 157)
	var icon := Gilt.race_icon(race)
	GiltDraw.tex(pt.ci, Gilt.part("pennant") if icon != null else Gilt.part("pennant_plain"), r)
	if icon != null:
		GiltDraw.tex_fit(pt.ci, icon, _rr(pt, 62, 173, 50, 50), Gilt.IVORY)


## The cost gem: gold hex with the cost; Fusion's swirl gem (no number: the swirl says Fusion); Spirit's
## silver hex with the number (the silver says Spirit); Arcane keeps "nA" on the gold hex.
static func _cost_gem(pt: CardPainter, k: float) -> void:
	var v := pt.view
	var kind := String(v.get("cost_kind", "ap"))
	var cat := String(v.get("category", ""))
	var label := cost_label(v)
	var r := _rr(pt, 31 * k, 30 * k, 112 * k, 131 * k)
	var tex := Gilt.part("cost_gem")
	var show_text := true
	if kind == "fusion" or cat == "fusion":
		tex = Gilt.part("cost_gem_fusion")
		# The swirl gem is round: centre it on the hex's footprint.
		var s := r.size.x * 1.02
		r = Rect2(r.get_center() - Vector2(s, s) / 2.0, Vector2(s, s))
		show_text = false
	elif kind == "spirit" or cat == "spirit":
		tex = Gilt.part("cost_gem_spirit")
	GiltDraw.tex(pt.ci, tex, r)
	if not show_text or label == "":
		return
	var m := _m(pt)
	var fs := maxi(5, roundi((68.0 if label.length() < 2 else 48.0) * k * m))
	var font := Gilt.heading_font(0.0, 700)
	var c := r.get_center() - Vector2(0, 1.0 * k * m)
	pt.upright_begin(c)
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var y := c.y - (asc + font.get_descent(fs)) / 2.0 + asc
	if pt.tracing:
		pt.trace.append(["centred", label, fs, Vector2(c.x - tw / 2.0, y), "cost"])
	pt.ci.draw_string(font, Vector2(c.x - tw / 2.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, cost_ink(v),
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.upright_end()


## The cost as the gem shows it (CardFaceParts.cost_text: the live cost, "F" for Fusion): Arcane adds
## its "A" (the design's "4A"); Spirit's silver gem shows the number alone.
static func cost_label(v: Dictionary) -> String:
	var t := CardFaceParts.cost_text(v)
	if String(v.get("cost_kind", "ap")) == "arcane" and t != "?":
		return t + "A"
	return t


## Ink of the cost number: dark on the gems, deep green when the cost is below the printed cost and deep
## red above it (the game's cheaper / dearer cue).
static func cost_ink(v: Dictionary) -> Color:
	var c := CardFaceParts.cost_color(v)
	if c == CardFaceParts.COST_CHEAP:
		return Color("0f5a1c")
	if c == CardFaceParts.COST_DEAR:
		return Color("8a1010")
	return COST_INK


static func _type_ring(pt: CardPainter, k: float) -> void:
	var m := _m(pt)
	var w := 106.0 * k
	var r := _rr(pt, W - 36.0 * k - w, 40.0 * k, w, 107.0 * k)
	GiltDraw.tex(pt.ci, Gilt.part("type_ring"), r)
	var icon := Gilt.type_icon(String(pt.view.get("type", "")))
	if icon != null:
		var s := 68.0 * k * m
		var c := r.get_center()
		pt.upright_begin(c)
		GiltDraw.tex_fit(pt.ci, icon, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)))
		pt.upright_end()


## The value a stat badge shows and its colour: the combat preview, else the view's value, green above
## its base and red below (the game's buff / debuff colours).
static func stat_value(pt: CardPainter, atk: bool) -> Array:
	var v := pt.view
	var key := "atk" if atk else "def"
	var raw = v.get(key)
	var val := int(raw) if raw != null else 0
	var col := NAME_COL
	if pt.pv_stat == key:
		val = pt.pv_value
		col = Color("ffe08a")
	else:
		var tr := CardStatBadge.trend(v, atk)
		if tr > 0:
			col = Color("9ff0ae")
		elif tr < 0:
			col = Color("ff9a8a")
	return [val, col]


static func _stat(pt: CardPainter, atk: bool, k: float) -> void:
	var m := _m(pt)
	var r: Rect2
	var box: Rect2
	var fs0: float
	if atk:
		r = _rr(pt, 37 * k, H - 41 * k - 163 * k, 140 * k, 163 * k)
		box = Rect2(r.position + Vector2(37, 49) * k * m, Vector2(80, 80) * k * m)
		fs0 = 58.0
		GiltDraw.tex(pt.ci, Gilt.part("atk_badge"), r)
	else:
		r = _rr(pt, W - 47 * k - 118 * k, H - 47 * k - 140 * k, 118 * k, 140 * k)
		box = Rect2(r.position + Vector2(19, 28) * k * m, Vector2(80, 80) * k * m)
		fs0 = 62.0
		GiltDraw.tex(pt.ci, Gilt.part("def_badge"), r)
	var sv := stat_value(pt, atk)
	var s := str(sv[0])
	var fs := maxi(5, roundi(fs0 * k * m * (0.86 if s.length() >= 3 else 1.0)))
	var font := Gilt.heading_font(0.0, 700)
	var c := box.get_center()
	pt.upright_begin(c)
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var y := c.y - (asc + font.get_descent(fs)) / 2.0 + asc
	if pt.tracing:
		pt.trace.append(["centred", s, fs, Vector2(c.x - tw / 2.0, y), "atk" if atk else "def"])
	var sh := maxf(0.6, 2.0 * k * m)
	pt.ci.draw_string(font, Vector2(c.x - tw / 2.0, y + sh), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6),
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(c.x - tw / 2.0, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, sv[1],
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	# Combat preview bonus tag ("+6" / "-4") above the badge.
	if pt.pv_stat == ("atk" if atk else "def") and pt.pv_bonus != 0:
		var tag := ("+%d" if pt.pv_bonus > 0 else "%d") % pt.pv_bonus
		var tfs := maxi(6, roundi(30.0 * k * m))
		var tf := Gilt.heading_font(0.0, 700)
		var tc := Color("9ff0ae") if pt.pv_bonus > 0 else Color("ff9a8a")
		var tpos := Vector2(c.x - tf.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x / 2.0, r.position.y - 4.0 * m)
		pt.ci.draw_string_outline(tf, tpos, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, maxi(2, roundi(6.0 * m * k)), Color(0, 0, 0, 0.8))
		pt.ci.draw_string(tf, tpos, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, tc)
	pt.upright_end()


## A copy's upgrade stamps (wax seals, CardStamps) down the right edge under the type ring (units) or
## the top right (Spells, Traps, Powers); each records a hit naming the upgrade.
static func _stamps(pt: CardPainter, k: float, unit: bool) -> void:
	var list := CardStamps.entries(pt.view)
	if list.is_empty():
		return
	var m := _m(pt)
	var r := 46.0 * k * m
	var x := pt.ps.x - (36.0 * k + 53.0 * k) * m
	var y := ((40.0 + 107.0 + 18.0) * k if unit else 40.0 * k) * m + r
	var bottom := (H - (41.0 + 163.0 + 10.0) * k) * m - r
	var step := 2.0 * r * 0.96
	if list.size() > 1:
		step = minf(step, (bottom - y) / float(list.size() - 1))
	for i in list.size():
		var c := Vector2(x, y + step * float(i))
		pt.upright_begin(c)
		CardStamps.draw_seal(pt.ci, c, r, String(list[i]["key"]), bool(list[i]["used"]), true)
		pt.upright_end()
	for i in range(list.size() - 1, -1, -1):
		var c := Vector2(x, y + step * float(i))
		var kk := String(list[i]["key"])
		var face := Rect2(c - Vector2(r, r) * 1.05, Vector2(r, r) * 2.1)
		pt.hits.append({"rect": pt.face_xform() * face, "label": CardStamps.name_of(kk), "detail": CardStamps.text_of(kk),
			"key": "", "stamp": kk})


# ---------------------------------------------------------------- statuses

## Status / Rune chips (draw-pile design "Status Chip"): dark pills with a thin gold line, the status's
## enamelled badge and its count, in a row along the foot of the art (above the ATK/DEF badges); records a
## hit per chip so the status can be hovered (CardPainter.hits).
static func _status_chips(pt: CardPainter, compact: bool) -> void:
	var list := CardStatusIcons.entries(pt.view)
	if list.is_empty():
		return
	var m := _m(pt)
	var chip_h := (138.0 if compact else 92.0) * m
	chip_h = maxf(chip_h, 13.0)
	var icon := chip_h * 0.74
	var font := Gilt.heading_font(0.0, 700)
	var fs := maxi(6, roundi(chip_h * 0.56))
	var gap := chip_h * 0.16
	var widths: Array = []
	var total := 0.0
	for e in list:
		var cw := icon + chip_h * 0.32
		if int(e["n"]) > 1 or String(e["key"]) == "rune":
			cw += font.get_string_size(str(e["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + chip_h * 0.14
		widths.append(cw)
		total += cw + gap
	total -= gap
	var maxw := pt.ps.x - 2.0 * 30.0 * m
	# Rows: wrap to a second row above when there is no room.
	var rows: Array = [[]]
	var row_w := 0.0
	for i in list.size():
		if row_w > 0.0 and row_w + float(widths[i]) > maxw:
			rows.append([])
			row_w = 0.0
		(rows[rows.size() - 1] as Array).append(i)
		row_w += float(widths[i]) + gap
	var y_bottom := (H - (330.0 if compact else 214.0)) * m
	if compact:
		# Above the field token's name banner.
		y_bottom = (COMPACT_BANNER.position.y - 6.0) * m
	for ri in rows.size():
		var idxs: Array = rows[ri]
		var rw := 0.0
		for i in idxs:
			rw += float(widths[i]) + gap
		rw -= gap
		var x := (pt.ps.x - rw) / 2.0
		var y := y_bottom - chip_h - float(ri) * (chip_h + gap)
		for i in idxs:
			var e: Dictionary = list[i]
			var r := Rect2(x, y, float(widths[i]), chip_h)
			GiltDraw.box(pt.ci, r, Color(0.051, 0.043, 0.039, 0.92), Gilt.LINE, chip_h / 2.0, maxf(0.6, chip_h / 20.0))
			var key := String(e["key"])
			var ic := CardStatusIcons.badge(key)
			if ic == null:
				ic = CardStatusIcons.texture(key)
			var ir := Rect2(Vector2(r.position.x + chip_h * 0.16, r.position.y + (chip_h - icon) / 2.0), Vector2(icon, icon))
			GiltDraw.tex_fit(pt.ci, ic, ir)
			if int(e["n"]) > 1 or key == "rune":
				var s := str(e["n"])
				var asc := font.get_ascent(fs)
				var ty := r.position.y + (chip_h - (asc + font.get_descent(fs))) / 2.0 + asc
				pt.ci.draw_string(font, Vector2(ir.end.x + chip_h * 0.1, ty), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NAME_COL,
					TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
			pt.hits.append({"rect": pt.face_xform() * r.grow(1.0), "label": String(e["label"]),
				"detail": StatusHelp.describe(key) if key != "rune" else "", "key": key})
			x += float(widths[i]) + gap


# ---------------------------------------------------------------- backs

## Face-down card (opponent hand, piles, face-down field cards): the chosen card back cover-fitted in the
## rounded face with a thin gold line (giltlib Pile Card / Opp Hand Card).
static func draw_card_back(pt: CardPainter) -> void:
	draw_back_in(pt.ci, Rect2(Vector2.ZERO, pt.ps), corner_radius(pt))


## The card back in `r` on any canvas item (piles, the opponent's hand fan): the chosen back cover-fitted in
## the card's rounded outline (corner `rad`; < 0: radius_for the rect's width), the inner shadow and a thin
## gold line of alpha `line_a`.
static func draw_back_in(ci: CanvasItem, r: Rect2, rad: float = -1.0, line_a: float = 0.6) -> void:
	if rad < 0.0:
		rad = radius_for(minf(r.size.x, r.size.y))
	var seg := corner_seg(rad)
	ci.draw_colored_polygon(CardGeometry.round_rect_pts(r, rad, seg), Color("0f0c0b"))
	cover_rounded(ci, CardBack.texture(), r, rad, CardBack.style().get("tint", Color.WHITE))
	tex_rounded(ci, Gilt.part("inner_shadow"), r, rad, Color(1, 1, 1, 0.8))
	ci.draw_polyline(CardGeometry.closed(CardGeometry.round_rect_pts(r.grow(-0.5), maxf(0.5, rad - 0.5), seg)),
		Color(0.831, 0.686, 0.416, line_a), 1.0, true)


## `tex` cover-fitted into `r` (centred on `focus`, 0..1 of the texture) and clipped to its rounded outline.
static func cover_rounded(ci: CanvasItem, tex: Texture2D, r: Rect2, rad: float, modulate: Color = Color.WHITE,
		focus: Vector2 = Vector2(0.5, 0.5)) -> void:
	if tex == null:
		return
	var pts := CardGeometry.round_rect_pts(r, rad, corner_seg(rad))
	var ts := Vector2(tex.get_size())
	var kk := maxf(r.size.x / ts.x, r.size.y / ts.y)
	var vis := r.size / (ts * kk)
	var off := (Vector2.ONE - vis) * focus
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(off + ((p - r.position) / r.size) * vis)
	ci.draw_colored_polygon(pts, modulate, uvs, tex)


## A face-down card lying in a Trap / Spell zone (the design's "Set Card"): the back, landscape, with a
## gold line and a fine inner trim 3 px inside. Drawn in widget space into `r`.
static func draw_set_card(ci: CanvasItem, r: Rect2) -> void:
	var rad := radius_for(minf(r.size.x, r.size.y))
	var seg := corner_seg(rad)
	var pts := CardGeometry.round_rect_pts(r, rad, seg)
	ci.draw_colored_polygon(pts, Color("0f0c0b"))
	var t := CardBack.texture()
	if t != null:
		var ts := Vector2(t.get_size())
		var kk := maxf(r.size.x / ts.x, r.size.y / ts.y)
		var vis := r.size / (ts * kk)
		var off := (Vector2.ONE - vis) / 2.0
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append(off + ((p - r.position) / r.size) * vis)
		ci.draw_colored_polygon(pts, CardBack.style().get("tint", Color.WHITE), uvs, t)
	tex_rounded(ci, Gilt.part("inner_shadow"), r, rad, Color(1, 1, 1, 0.9))
	ci.draw_polyline(CardGeometry.closed(CardGeometry.round_rect_pts(r.grow(-0.5), rad - 0.5, seg)), Color(0.831, 0.686, 0.416, 0.7), 1.0, true)
	ci.draw_polyline(CardGeometry.closed(CardGeometry.round_rect_pts(r.grow(-3.0), maxf(1.0, rad - 3.0), seg)), Color(0.831, 0.686, 0.416, 0.35), 0.75, true)


## The rules back shown when a card flips on hover (giltlib rulesCard): the art faint under a dark wash,
## the tinted border, the name, "Race · Type · Category", a small Gilt Rule and the rules sections. Owner,
## 6 Dec 2026 (C3): no ATK / DEF badges on the back, and the text is set at the largest size that fits the
## back (BACK_K_MAX for a short text, down to BACK_K_MIN for a long one).
static func draw_rules_back(pt: CardPainter) -> void:
	var v := pt.view
	var m := _m(pt)
	var face := Rect2(Vector2.ZERO, pt.ps)
	var rad := corner_radius(pt)
	var pts := CardGeometry.round_rect_pts(face, rad, corner_seg(rad))
	pt.ci.draw_colored_polygon(pts, BACK_FILL)
	var t := CardArt.texture_for(v)
	if t != null:
		var ts := Vector2(t.get_size())
		var kk := maxf(face.size.x / ts.x, face.size.y / ts.y)
		var vis := face.size / (ts * kk)
		var off := (Vector2.ONE - vis) / 2.0
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append(off + (p / face.size) * vis)
		pt.ci.draw_colored_polygon(pts, Color(0.9, 0.84, 0.78, 0.46), uvs, t)
	_vgrad_in(pt, face, rad, [[0.0, 0.651], [0.6, 0.922], [1.0, 0.922]], BACK_FILL)
	var cat := String(v.get("category", "unit"))
	GiltDraw.tex(pt.ci, Gilt.part_for("border", cat), _rr(pt, 12, 10, 740, 1060))
	var plan := back_plan(v, pt.ps)
	var content: Rect2 = plan["rect"]
	var lay: Dictionary = plan["lay"]
	# A text that does not fill the back even at BACK_K_MAX sits a little above the middle of it.
	var y := content.position.y + maxf(0.0, content.size.y - float(lay["h"])) * BACK_SLACK_TOP
	for item in lay["items"]:
		var kind := String(item["kind"])
		var tp: TextParagraph = item.get("tp")
		match kind:
			"name", "sub":
				pt.para(tp, Vector2(content.position.x, y), item["col"])
			"rule":
				var hs := float(item["hs"])
				GiltDraw.rule(pt.ci, Rect2(content.position.x, y, content.size.x, float(item["h"])), true, true, float(item["d"]), 24.0 * m * hs)
			"head":
				var ic := Gilt.icon(String(item["icon"]))
				var isz := float(item["isz"])
				if ic != null:
					pt.ci.draw_texture_rect(ic, Rect2(Vector2(content.position.x, y + (float(item["h"]) - isz) / 2.0), Vector2(isz, isz)), false, item["col"])
				pt.para(tp, Vector2(content.position.x + isz + float(item["igap"]), y), item["col"])
			"text":
				pt.para(tp, Vector2(content.position.x, y), Gilt.PARCH)
		y += float(item["h"]) + float(item["gap"])


## How the rules back of a face `ps` px is laid out: {"rect": content box (face space), "lay": the layout}.
## The box runs from under the top of the border to above its foot (no ATK / DEF badges: owner, 6 Dec 2026);
## a text that does not fit even at BACK_K_MIN gets a wider box reaching towards the border.
static func back_plan(v: Dictionary, ps: Vector2) -> Dictionary:
	var m := ps.x / W
	var boxes: Array = [[74.0, 82.0, 616.0, H - 82.0 - 90.0], [46.0, 70.0, 672.0, H - 70.0 - 60.0]]
	var out := {}
	for b in boxes:
		var r := Rect2(float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m)
		var lay := _back_layout(v, r.size.x, r.size.y, m)
		out = {"rect": r, "lay": lay}
		if float(lay["h"]) <= r.size.y + 0.5:
			break
	return out


## "Warrior · Light · Unit" (units) or the category name.
static func sub_line(v: Dictionary) -> String:
	var cat := String(v.get("category", ""))
	var cname := String(UIStyle.CATEGORY_NAMES.get(cat, cat.capitalize())).replace(" Unit", "")
	if cat == "basic_unit":
		cname = "Unit"
	var parts: Array = []
	if String(v.get("race", "")) != "":
		parts.append(String(v["race"]))
	if is_unit(v) and String(v.get("type", "")) != "":
		parts.append(String(v["type"]))
	parts.append(cname)
	return " · ".join(parts)


## Lays out the rules back for a content box `w` x `h` (px) at the largest type scale k (BACK_K_MIN ..
## BACK_K_MAX) whose layout fits the box: a short text grows to fill the back, a long one shrinks (to
## BACK_K_MIN at the least). The layout's "k" is the scale chosen. Cached by card and box size.
static func _back_layout(v: Dictionary, w: float, h: float, m: float) -> Dictionary:
	var key := hash([v.get("id"), v.get("name"), v.get("text_parts"), v.get("upgrades"), roundi(w), roundi(h)])
	if _back_cache.has(key):
		return _back_cache[key]
	var sections := GiltRulesBlock.sections_of(v)
	for u in CardStamps.entries(v):
		sections.append({"title": CardStamps.name_of(String(u["key"])), "text": CardStamps.text_of(String(u["key"])),
			"stamp": true})
	var out := _layout_k(v, sections, w, m, BACK_K_MAX)
	if float(out["h"]) > h:
		# Bisect on the scale between a size that fits and one that does not (font sizes are whole px, so
		# ~1% steps are as fine as the type gets).
		var lo := BACK_K_MIN
		var hi := BACK_K_MAX
		var at1 := _layout_k(v, sections, w, m, 1.0)
		if float(at1["h"]) <= h:
			lo = 1.0
			out = at1
		else:
			hi = 1.0
			out = _layout_k(v, sections, w, m, BACK_K_MIN)
		for _i in 7:
			var mid := (lo + hi) / 2.0
			var lay := _layout_k(v, sections, w, m, mid)
			if float(lay["h"]) <= h:
				lo = mid
				out = lay
			else:
				hi = mid
	if _back_cache.size() > 240:
		_back_cache.clear()
	_back_cache[key] = out
	return out


## The back laid out at type scale `k`: the rules at k, the name / race line at the damped head scale.
static func _layout_k(v: Dictionary, sections: Array, w: float, m: float, k: float) -> Dictionary:
	var hk := k if k <= 1.0 else 1.0 + (k - 1.0) * BACK_HEAD_SHARE
	var lay := _layout_at(v, sections, w, m * k, m, m * hk)
	lay["k"] = k
	return lay


static func _para(text: String, font: Font, fs: int, w: float, align: HorizontalAlignment, line_sp: float = 0.0) -> TextParagraph:
	var tp := TextParagraph.new()
	tp.width = w
	tp.alignment = align
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.add_string(text, font, fs)
	if line_sp > 0.0:
		tp.line_spacing = line_sp
	return tp


## The back's items at body scale `s` (px per master unit) and head scale `hs` (the name, the race line, the
## rule and the section titles; < 0: the same as `s`). Each item: kind, tp (TextParagraph), h, gap, and the font size "fs" of text.
static func _layout_at(v: Dictionary, sections: Array, w: float, s: float, m: float, hs: float = -1.0) -> Dictionary:
	if hs < 0.0:
		hs = s
	var items: Array = []
	var total := 0.0
	var name_fs := maxi(6, roundi(48.0 * hs))
	var nm := _para(String(v.get("name", "")), Gilt.heading_font(0.0, 600), name_fs, w, HORIZONTAL_ALIGNMENT_CENTER)
	var gap7 := 26.0 * hs
	items.append({"kind": "name", "tp": nm, "h": nm.get_size().y, "gap": gap7 * 0.6, "col": NAME_COL, "fs": name_fs})
	var sub_fs := maxi(5, roundi(39.0 * hs))
	var sub := _para(sub_line(v), Gilt.font("l", 600, maxf(0.5, 4.4 * hs)), sub_fs, w, HORIZONTAL_ALIGNMENT_CENTER)
	items.append({"kind": "sub", "tp": sub, "h": sub.get_size().y, "gap": gap7, "col": Gilt.MUTED, "fs": sub_fs})
	items.append({"kind": "rule", "h": 30.0 * hs, "d": maxf(4.0, 22.0 * hs), "gap": 26.0 * s * 1.2, "hs": hs / maxf(m, 1e-6)})
	# Section titles (tracked italic capitals) grow with the head scale: at the body's scale they wrapped.
	var head_fs := maxi(4, roundi(37.0 * hs))
	var text_fs := maxi(4, roundi(39.0 * s))
	var hf := Gilt.font("l", 700, maxf(0.5, 6.7 * hs))
	var bf := Gilt.body_font()
	for sec in sections:
		var title := String(sec.get("title", ""))
		if title != "":
			var st := GiltRulesBlock.style_for(title) if not sec.get("stamp", false) else [Gilt.GOLD, "circle-arrow-up"]
			var htp := _para(title.to_upper(), hf, head_fs, w - 48.0 * hs, HORIZONTAL_ALIGNMENT_LEFT)
			items.append({"kind": "head", "tp": htp, "h": htp.get_size().y, "gap": 10.0 * s, "col": st[0],
				"icon": st[1], "isz": 33.0 * hs, "igap": 15.0 * hs, "fs": head_fs})
		var txt := String(sec.get("text", ""))
		if txt != "":
			var ttp := _para(txt, bf, text_fs, w, HORIZONTAL_ALIGNMENT_LEFT, maxf(0.0, (52.0 - 39.0 * 1.25) * s))
			items.append({"kind": "text", "tp": ttp, "h": ttp.get_size().y, "gap": 33.0 * s, "fs": text_fs})
	for it in items:
		total += float(it["h"]) + float(it["gap"])
	return {"items": items, "h": total}
