class_name GiltCardFace
extends RefCounted
## The Gilt card (UI redesign, owner 5 Dec 2026; design ~/Pictures/legion/card-reference and giltlib.js
## buildCard / buildBack / rulesCard), composed of modular parts drawn from assets/art/card_parts:
##   full-bleed art (cover) under a dark foot gradient and an inner shadow;
##   the gilt border, the name banner and the category lines, tinted by category (CardParts, Gilt.part_for);
##   the race pennant (grey, owner 7 Dec 2026, O22; without an icon for a unit without race) with the race icon;
##   the cost gem (gold; the swirl gem for Fusion, the silver gem for Spirit, the grey stone rune with a blue
##   number for Arcane, O20), greyed out when the card cannot be paid for (G3, CardPainter.unaffordable);
##   the type ring with the type icon (an empty ring for a unit without type);
##   the ATK sword-diamond and DEF shield badges with Cinzel numbers.
## A "compact" face (field tokens) drops the category line and pennant, enlarges the badges (COMPACT_K) and
## shows the name in a wide banner just above them, sized to read at field size (owner, 5 Dec 2026: "the
## cards on the field should have the name as well").
## The rules back (hover flip off the field) shows name, race / type / category, the rules sections and
## upgrades, the text scaled to fill the back (owner, 6 Dec 2026: no ATK / DEF on the back). Owner, 7 Dec 2026:
## the name and race line always sit at the top, the name on one line (CA1); tighter spacing and a smaller
## margin round the back so long texts get room (CA3).
## Owner, 7 Dec 2026: the front's name sits a little higher and spans almost the full width (CA2); the cost,
## type, ATK and DEF icons are ICON_K larger (F9); a face-down Trap shows its owner its name (O13).
##
## Geometry is authored on a 764 x 1146 master (2:3) and scaled to the face (pt.ps.x / 764).

const W := 764.0
## E2 (owner, 7 Dec 2026): cards a bit taller, 2:3. The face was the design's 764 x 1080 (0.707); it is now
## 764 x 1146, the shape of the gilt border art (985 x 1479) and of the card art (1000 x 1500), so the border is
## no longer squashed and the art shows uncropped. Every part anchored to the foot sits FOOT_DY lower than on
## the 1080 master; the parts anchored to the top (cost gem, type ring, pennant) stay.
const H := 1146.0
## Width / height of every Gilt card face (E2: exactly 2 / 3).
const ASPECT := W / H
## E2: how much lower (master units) the foot-anchored parts sit than on the old 764 x 1080 master.
const FOOT_DY := H - 1080.0
## E2: the gilt border's rect (master units): an even 12-unit inset all round (it was 12 x 10 on the 1080
## master, its art squashed 4.6% vertically; now within 1% of the art's own 985 x 1479).
const BORDER := Rect2(12, 12, 740, 1122)
## The foot gradient under the name and badges ([master y, alpha]; giltlib ART: clear, 70%, 92% at the
## bottom). E2: anchored to the foot (the 1080 master's 58% / 76% stops moved down FOOT_DY) so the taller art
## stays clear above it. The field token's starts higher and lighter (its 1080 stops were 50% / 66%).
const FOOT_STOPS := [[692.0, 0.0], [887.0, 0.702], [H, 0.922]]
const COMPACT_FOOT_STOPS := [[606.0, 0.0], [779.0, 0.55], [H, 0.86]]
const UNIT_CATS := ["basic_unit", "unit", "fusion", "arcane", "spirit"]
const COMPACT_K := 1.45
## F9 (owner, 7 Dec 2026: "card icons slightly larger"): the cost gem, type ring and ATK / DEF badges grow by
## this much about their corner, on every face (the field token's on top of COMPACT_K).
const ICON_K := 1.1
## CA2 (owner, 7 Dec 2026): the front's name banner (master units), higher than the design's (96, 796, 570,
## 108) and almost the card's full width; the name runs up to NAME_MAX_W wide, from NAME_PX down to NAME_MIN_PX,
## then condenses (never wraps, never ellipsises). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3: down
## FOOT_DY with the foot (y 760 on the 1080 master).
const NAME_BANNER := Rect2(36, 826, 692, 116)
const NAME_MAX_W := 640.0
const NAME_PX := 52.0
const NAME_MIN_PX := 36.0
## The field token's name banner (master units): full width above the badges (raised with the F9 badges),
## and its name sizes. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3: down FOOT_DY with the badges (y 634
## on the 1080 master).
const COMPACT_BANNER := Rect2(34, 700, 696, 122)
const COMPACT_NAME_PX := 84.0
const COMPACT_NAME_MIN := 64.0
const NAME_COL := Color("efe5d2")
const COST_INK := Color("2b1a04")
## A raised (green) and lowered (red) ATK / DEF number, and (owner, 9 Dec 2026) a cheaper (green) and dearer (red)
## cost: one pair, bright, on a dark outline (COST_OUTLINE) where it sits on a light gem.
const STAT_UP := Color("9ff0ae")
const STAT_DOWN := Color("ff9a8a")
## The combat preview's value when type advantage changes it (owner, 9 Dec 2026, batch 4: "a more obvious colour if
## it is changed"): vivid green raised, vivid red lowered; the bonus tag above wears the same colour, larger.
const PREVIEW_UP := Color("5dff86")
const PREVIEW_DOWN := Color("ff5d4d")
## A changed cost's number (owner, 10 Dec 2026: "The increased card cost should be a more obvious red/green"): fully
## saturated green when cheaper than printed, red when dearer (it shared the pale STAT_UP / STAT_DOWN before).
const COST_UP_INK := Color("1eff4a")
const COST_DOWN_INK := Color("ff2a1f")
## Outline under a changed cost's number (its share of the font size, and its colour), so the bright ink reads on
## the gold and silver gems.
const COST_OUTLINE_K := 0.2
const COST_OUTLINE := Color(0, 0, 0, 0.85)
## O20: the Arcane rune's number: bright rune blue on the grey stone (owner, 7 Dec 2026: no outline).
const ARCANE_INK := Color("8fd0ff")
## G3: an unpayable cost gem is drawn in grey, its number in UNPAID_INK. B25 (owner, 7 Dec 2026, second list): a
## lighter grey than the first 0.5 (luminance x UNPAID_GREY + UNPAID_LIFT), still plainly not gold.
const UNPAID_GREY := 0.78
const UNPAID_LIFT := 0.06
const UNPAID_INK := Color("2a2622")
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
## CA1 (owner, 7 Dec 2026): the name and race line always sit at the top of the back: a short text leaves its
## room below (0: none above).
const BACK_SLACK_TOP := 0.0
## CA1: the back's name is one line, from its head size down to this share of it, then condensed.
const BACK_NAME_MIN := 0.72
## CA3: the back's content boxes (master units: x, y, w, h), the first tried first; the second (wider, nearer
## the border) for a text that does not fit the first even at BACK_K_MIN. Smaller margins than the 6 Dec
## boxes (74, 82, 616, 908) and (46, 70, 672, 950). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3: the
## boxes keep their margins and take the extra FOOT_DY of height for text (952 / 984 tall on the 1080 master).
const BACK_BOXES := [[54.0, 66.0, 656.0, 952.0 + FOOT_DY], [40.0, 50.0, 684.0, 984.0 + FOOT_DY]]
## CA1: the share of the box's width the one-line name and race line may span (clear of the border).
const BACK_HEAD_W := 0.93
## CA3: the body's line pitch (master units at scale 1; 6 Dec: 52); at or under 39 x 1.25 the font's own.
const BACK_LEADING := 48.75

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

## View key: true draws the front in the neutral gold frame whatever the category (the activation spotlight).
const NEUTRAL_FRAME := "neutral_frame"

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
	# Owner, 10 Dec 2026: the Spell / Trap activation spotlight's big card wears the neutral gold frame, not its
	# category's coloured edge (view key NEUTRAL_FRAME, set by FxSpotlight only).
	var frame_cat := "" if bool(v.get(NEUTRAL_FRAME, false)) else cat
	GiltDraw.tex(pt.ci, Gilt.part_for("border", frame_cat), _rr(pt, BORDER.position.x, BORDER.position.y, BORDER.size.x, BORDER.size.y))
	if compact:
		_compact_name(pt, cat)
	else:
		_name_banner(pt, cat)
		_category_lines(pt, cat)
		if unit:
			_pennant(pt)
	var k := COMPACT_K if compact else 1.0
	# A Spell, Trap or Power with no cost (2026-12-09: a Domain Tesseract version is only ever transformed into, never
	# paid for) has no gem.
	if not (cat in ["spell", "trap", "power"] and pt.view.has("cost") and pt.view.get("cost") == null):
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
	# Foot gradient (FOOT_STOPS, anchored to the foot; the field token's COMPACT_FOOT_STOPS).
	var stops := []
	for st in (COMPACT_FOOT_STOPS if compact else FOOT_STOPS):
		stops.append([float(st[0]) / H, float(st[1])])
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
	var b := NAME_BANNER
	var r := _rr(pt, b.position.x, b.position.y, b.size.x, b.size.y)
	GiltDraw.tex(pt.ci, Gilt.part_for("name_bg", cat), r)
	var nm := String(pt.view.get("name", ""))
	var m := _m(pt)
	var font := Gilt.heading_font(maxf(0.0, 1.0 * m), 600)
	var fit := name_fit(nm, font, NAME_MAX_W * m, NAME_PX * m, NAME_MIN_PX * m)
	var fs := int(fit[0])
	var xk := float(fit[1])
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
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


## A one-line name fitted to `maxw` px: [font size px, horizontal squeeze 0..1]. From `px` the size shrinks to
## `min_px`, then the line is condensed to fit (CA1 / CA2: the whole name on one line, never wrapped).
static func name_fit(nm: String, font: Font, maxw: float, px: float, min_px: float) -> Array:
	var fs := maxi(5, roundi(px))
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw > maxw:
		fs = maxi(5, roundi(maxf(min_px, px * maxw / maxf(1.0, tw))))
		tw = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return [fs, minf(1.0, maxw / maxf(1.0, tw))]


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


## The category word's size in face px (owner, 7 Dec 2026: up from 27), its floor on small cards, and the
## clear space (face px) between the word and each of its lines.
## CATEGORY_Y: the middle of the word and its lines (master units). E2 (owner, 7 Dec 2026): cards a bit
## taller, 2:3: down FOOT_DY with the name banner and the badges (912 on the 1080 master).
const CATEGORY_Y := 912.0 + FOOT_DY
const CATEGORY_PX := 32.0
const CATEGORY_MIN_PX := 9.0
const CATEGORY_GAP := 14.0


## The category word's width in face px at CATEGORY_PX (with its letter tracking).
static func category_word_width(word: String) -> float:
	var font := Gilt.font("l", 700, 8.0)
	return font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(CATEGORY_PX)).x


## How far (face px) each category line's inner end stands from the card's centre for `word`: CATEGORY_GAP
## clear of the word, at least the old 60.
static func category_half_gap(word: String) -> float:
	return maxf(60.0, (category_word_width(word) - 8.0) / 2.0 + CATEGORY_GAP)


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
	var word := category_word(pt.view)
	var fs := maxi(5, roundi(maxf(CATEGORY_MIN_PX, CATEGORY_PX * m)))
	var font := Gilt.font("l", 700, maxf(1.0, 8.0 * m))
	var tw := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cx := 381.0 * m
	var t := Gilt.part_for("category_line", cat)
	if t != null:
		# The lines keep their outer ends and stop CATEGORY_GAP short of the word (its trailing tracking
		# left out), never closer to the centre than their old inner ends (owner, 7 Dec 2026: larger word).
		var half_gap := category_half_gap(word)
		var ts := Vector2(t.get_size())
		var half := Rect2(0, 0, ts.x / 2.0, ts.y)
		var w := 381.0 - half_gap - 171.0
		pt.ci.draw_texture_rect_region(t, _rr(pt, 171, CATEGORY_Y - 6.0, w, 12), half)
		pt.ci.draw_texture_rect_region(t, _rr(pt, 381.0 + half_gap, CATEGORY_Y - 6.0, w, 12), Rect2(ts.x / 2.0, 0, ts.x / 2.0, ts.y))
	var asc := font.get_ascent(fs)
	var y := CATEGORY_Y * m - (asc + font.get_descent(fs)) / 2.0 + asc
	if pt.tracing:
		pt.trace.append(["line", word, fs, Vector2(cx - tw / 2.0, y), tw, HORIZONTAL_ALIGNMENT_CENTER, 1.0, "category"])
	pt.ci.draw_string(font, Vector2(cx - tw / 2.0 + 4.0 * m, y + maxf(0.6, 1.5 * m)), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Color(0, 0, 0, 0.5), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(cx - tw / 2.0 + 4.0 * m, y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gilt.PARCH,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)


## The grey race pennant (O22) hanging under the cost gem, centred on it, with the race glyph (CardIcons).
static func _pennant(pt: CardPainter) -> void:
	var race := String(pt.view.get("race", ""))
	var g := gem_rect_m(1.0)
	var w := 86.0
	var x := g.get_center().x - w / 2.0
	var y := g.end.y - 50.0
	var r := _rr(pt, x, y, w, 157)
	var icon := CardIcons.race(race)
	GiltDraw.tex(pt.ci, Gilt.part("pennant") if icon != null else Gilt.part("pennant_plain"), r)
	if icon != null:
		GiltDraw.tex_fit(pt.ci, icon, _rr(pt, x + 17.0, y + 60.0, 52, 52), Gilt.IVORY)


## The cost gem's hex footprint (master units) on a face whose icons scale by `k` (COMPACT_K on field tokens).
static func gem_rect_m(k: float) -> Rect2:
	var ik := k * ICON_K
	return Rect2(31.0 * k, 30.0 * k, 112.0 * ik, 131.0 * ik)


## The type ring's rect (master units).
static func ring_rect_m(k: float) -> Rect2:
	var ik := k * ICON_K
	return Rect2(W - 36.0 * k - 106.0 * ik, 40.0 * k, 106.0 * ik, 107.0 * ik)


## The ATK (sword and diamond) badge's rect (master units).
static func atk_rect_m(k: float) -> Rect2:
	var ik := k * ICON_K
	return Rect2(37.0 * k, H - 41.0 * k - 163.0 * ik, 140.0 * ik, 163.0 * ik)


## The DEF (shield) badge's rect (master units).
static func def_rect_m(k: float) -> Rect2:
	var ik := k * ICON_K
	return Rect2(W - 47.0 * k - 118.0 * ik, H - 47.0 * k - 140.0 * ik, 118.0 * ik, 140.0 * ik)


## Which cost gem a card shows: "fusion" (the swirl), "arcane" (the grey stone rune, O20), "spirit" (the
## silver hex) or "ap" (the gold hex).
static func gem_kind(v: Dictionary) -> String:
	var kind := String(v.get("cost_kind", "ap"))
	var cat := String(v.get("category", ""))
	if kind == "fusion" or cat == "fusion":
		return "fusion"
	if kind == "arcane" or cat == "arcane":
		return "arcane"
	if kind == "spirit" or cat == "spirit":
		return "spirit"
	return "ap"


## The cost gem: gold hex with the cost; Fusion's swirl gem (no number: the swirl says Fusion); Spirit's
## silver hex with the number (the silver says Spirit); Arcane's grey stone rune with the number in rune blue
## (owner, 7 Dec 2026, O20: the stone says Arcane). G3: a card that cannot be paid for has its gem in grey.
static func _cost_gem(pt: CardPainter, k: float) -> void:
	var v := pt.view
	var gk := gem_kind(v)
	var label := cost_label(v)
	var r := _rr(pt, gem_rect_m(k).position.x, gem_rect_m(k).position.y, gem_rect_m(k).size.x, gem_rect_m(k).size.y)
	var tex := Gilt.part("cost_gem")
	var show_text := true
	match gk:
		"fusion", "arcane":
			tex = Gilt.part("cost_gem_" + gk)
			# The swirl gem and the rune stone are round: centre them on the hex's footprint.
			var sd := r.size.x * (1.02 if gk == "fusion" else 1.1)
			r = Rect2(r.get_center() - Vector2(sd, sd) / 2.0, Vector2(sd, sd))
			show_text = gk == "arcane"
		"spirit":
			tex = Gilt.part("cost_gem_spirit")
	if pt.unaffordable:
		tex = grey_texture(tex)
	GiltDraw.tex(pt.ci, tex, r)
	if not show_text or label == "":
		return
	var m := _m(pt)
	var ik := k * ICON_K
	var fs := maxi(5, roundi((68.0 if label.length() < 2 else 50.0) * ik * m))
	var font := Gilt.heading_font(0.0, 700)
	var c := r.get_center() - Vector2(0, 1.0 * k * m)
	pt.upright_begin(c)
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var y := c.y - (asc + font.get_descent(fs)) / 2.0 + asc
	if pt.tracing:
		pt.trace.append(["centred", label, fs, Vector2(c.x - tw / 2.0, y), "cost"])
	var ink := cost_ink(v)
	# Owner (7 Dec 2026): the Arcane rune's blue number has no outline or glow, the bright blue alone. A changed cost's
	# bright green / red sits on a dark outline (9 Dec 2026).
	if cost_outlined(v) and not pt.unaffordable:
		pt.ci.draw_string_outline(font, Vector2(c.x - tw / 2.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			maxi(2, roundi(fs * COST_OUTLINE_K)), COST_OUTLINE, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO,
			TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(c.x - tw / 2.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink if not pt.unaffordable else UNPAID_INK,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.upright_end()


## Greyed copies of the gem textures (G3), by source texture.
static var _grey_cache := {}


## `tex` in greyscale at UNPAID_GREY brightness lifted by UNPAID_LIFT (its alpha kept), cached: an unpayable
## card's cost gem.
static func grey_texture(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var key := tex.get_rid().get_id()
	if _grey_cache.has(key):
		return _grey_cache[key]
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	for yy in img.get_height():
		for xx in img.get_width():
			var c := img.get_pixel(xx, yy)
			if c.a <= 0.0:
				continue
			var l := minf(1.0, (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) * UNPAID_GREY + UNPAID_LIFT)
			img.set_pixel(xx, yy, Color(l, l, l * 1.02, c.a))
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_grey_cache[key] = out
	return out


## The cost as the gem shows it (CardFaceParts.cost_text: the live cost, "F" for Fusion). Arcane's rune stone
## and Spirit's silver gem show the number alone (owner, 7 Dec 2026, O20: the stone says Arcane; it was "nA").
static func cost_label(v: Dictionary) -> String:
	return CardFaceParts.cost_text(v)


## Ink of the cost number: dark on the gems (rune blue on Arcane's stone); a cost below the printed cost reads in
## saturated green and one above it in saturated red (COST_UP_INK / COST_DOWN_INK, owner 10 Dec 2026; the pale stat
## green / red on 9 Dec, deep green / red before), on a dark outline (cost_changed).
static func cost_ink(v: Dictionary) -> Color:
	var c := CardFaceParts.cost_color(v)
	if c == CardFaceParts.COST_CHEAP:
		return COST_UP_INK
	if c == CardFaceParts.COST_DEAR:
		return COST_DOWN_INK
	return ARCANE_INK if gem_kind(v) == "arcane" else COST_INK


## True when the live cost differs from the printed one (cost_ink is then COST_UP_INK or COST_DOWN_INK).
static func cost_changed(v: Dictionary) -> bool:
	var c := CardFaceParts.cost_color(v)
	return c == CardFaceParts.COST_CHEAP or c == CardFaceParts.COST_DEAR


## True when the cost number is drawn on a dark outline (COST_OUTLINE): a changed cost on the light gold or silver
## gem. Never on Arcane's dark stone (owner, 7 Dec 2026: its number has no outline; the bright ink reads there).
static func cost_outlined(v: Dictionary) -> bool:
	return cost_changed(v) and gem_kind(v) != "arcane"


## True when card view `v` draws the Type socket: a unit with a known Type (a glyph to put in it).
static func shows_type_ring(v: Dictionary) -> bool:
	var t = v.get("type")
	return t != null and CardIcons.type(String(t)) != null


## The Type socket at the top right with its glyph. A typeless unit (e.g. The Illusionist) has no socket at all: an
## empty dark ring read as a missing icon (design review m16, owner 9 Dec 2026, batch 4).
static func _type_ring(pt: CardPainter, k: float) -> void:
	if not shows_type_ring(pt.view):
		return
	var icon := CardIcons.type(String(pt.view["type"]))
	var m := _m(pt)
	var rm := ring_rect_m(k)
	var r := _rr(pt, rm.position.x, rm.position.y, rm.size.x, rm.size.y)
	GiltDraw.tex(pt.ci, Gilt.part("type_ring"), r)
	var s := 68.0 * k * ICON_K * m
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
		col = Color("ffe08a") if pt.pv_bonus == 0 else (PREVIEW_UP if pt.pv_bonus > 0 else PREVIEW_DOWN)
	else:
		var tr := CardStatBadge.trend(v, atk)
		if tr > 0:
			col = STAT_UP
		elif tr < 0:
			col = STAT_DOWN
	return [val, col]


static func _stat(pt: CardPainter, atk: bool, k: float) -> void:
	var m := _m(pt)
	var r: Rect2
	var box: Rect2
	var fs0: float
	var ik := k * ICON_K
	if atk:
		var am := atk_rect_m(k)
		r = _rr(pt, am.position.x, am.position.y, am.size.x, am.size.y)
		box = Rect2(r.position + Vector2(37, 49) * ik * m, Vector2(80, 80) * ik * m)
		fs0 = 58.0
		GiltDraw.tex(pt.ci, Gilt.part("atk_badge"), r)
	else:
		var dm := def_rect_m(k)
		r = _rr(pt, dm.position.x, dm.position.y, dm.size.x, dm.size.y)
		box = Rect2(r.position + Vector2(19, 28) * ik * m, Vector2(80, 80) * ik * m)
		fs0 = 62.0
		GiltDraw.tex(pt.ci, Gilt.part("def_badge"), r)
	var sv := stat_value(pt, atk)
	var s := str(sv[0])
	var fs := maxi(5, roundi(fs0 * ik * m * (0.86 if s.length() >= 3 else 1.0)))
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
		var tfs := maxi(10, roundi(50.0 * k * m))   # batch 4: larger (was 30)
		var tf := Gilt.heading_font(0.0, 700)
		var tc := PREVIEW_UP if pt.pv_bonus > 0 else PREVIEW_DOWN
		# Beside the badge, towards the card's middle (above it the name bar would cover it): right of ATK, left of DEF,
		# level with the number.
		var ttw := tf.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		var gap := 10.0 * k * m
		var tx := (box.end.x + gap) if atk else (box.position.x - gap - ttw)
		var tpos := Vector2(tx, y - (asc - font.get_ascent(tfs)) * 0.5)
		pt.ci.draw_string_outline(tf, tpos, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, maxi(3, roundi(9.0 * m * k)), Color(0, 0, 0, 0.85))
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
	var ring := ring_rect_m(k)
	var x := ring.get_center().x * m
	var y := (ring.end.y + 18.0 * k if unit else 40.0 * k) * m + r
	var bottom := (def_rect_m(k).position.y - 10.0 * k) * m - r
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
	# Above the name banner, never over the name (owner, 7 Dec 2026, O10: in the details modal the chips sat on
	# the name), on the front as on the field token.
	var y_bottom := (NAME_BANNER.position.y - 8.0) * m
	if compact:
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
static func draw_card_back(pt: CardPainter, back: String = "") -> void:
	draw_back_in(pt.ci, Rect2(Vector2.ZERO, pt.ps), corner_radius(pt), 0.6, back)


## The card back in `r` on any canvas item (piles, the opponent's hand fan): the chosen back cover-fitted in
## the card's rounded outline (corner `rad`; < 0: radius_for the rect's width), the inner shadow and a thin
## gold line of alpha `line_a`. `back`: the back's id ("" = the player's chosen back; #33, the opponent's own).
static func draw_back_in(ci: CanvasItem, r: Rect2, rad: float = -1.0, line_a: float = 0.6, back: String = "") -> void:
	if rad < 0.0:
		rad = radius_for(minf(r.size.x, r.size.y))
	var seg := corner_seg(rad)
	ci.draw_colored_polygon(CardGeometry.round_rect_pts(r, rad, seg), Color("0f0c0b"))
	cover_rounded(ci, CardBack.texture(back), r, rad, CardBack.style(back).get("tint", Color.WHITE))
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


## A face-down card lying in a Trap / Spell zone (the design's "Set Card"): the back with a gold line and a fine
## inner trim 3 px inside. Drawn in widget space into `r`. Owner, 7 Dec 2026, second list (B19): a landscape
## `r` is the portrait back turned 90 degrees clockwise, lying along the sideways zone (the whole back shows, its
## frame and corners included, as on a card turned for Defense), for both players. Owner, 7 Dec 2026 (O13): the
## owner (who sees view `v`) reads its name in a category-tinted banner across its lower part, kept level so it
## reads. `xf`: the canvas transform the caller draws under (the card's lift scale), kept by the name's squeeze.
## Returns the name's layout ({} without a name): {"text", "fs", "xk", "rect": the banner}.
static func draw_set_card(ci: CanvasItem, r: Rect2, v: Dictionary = {}, text_os: float = 0.0,
		xf: Transform2D = Transform2D.IDENTITY, back: String = "") -> Dictionary:
	var rad := radius_for(minf(r.size.x, r.size.y))
	var seg := corner_seg(rad)
	var pts := CardGeometry.round_rect_pts(r, rad, seg)
	ci.draw_colored_polygon(pts, Color("0f0c0b"))
	var t := CardBack.texture(back)
	if t != null:
		ci.draw_colored_polygon(pts, CardBack.style(back).get("tint", Color.WHITE), set_back_uvs(pts, r, Vector2(t.get_size())), t)
	tex_rounded(ci, Gilt.part("inner_shadow"), r, rad, Color(1, 1, 1, 0.9))
	ci.draw_polyline(CardGeometry.closed(CardGeometry.round_rect_pts(r.grow(-0.5), rad - 0.5, seg)), Color(0.831, 0.686, 0.416, 0.7), 1.0, true)
	ci.draw_polyline(CardGeometry.closed(CardGeometry.round_rect_pts(r.grow(-3.0), maxf(1.0, rad - 3.0), seg)), Color(0.831, 0.686, 0.416, 0.35), 0.75, true)
	var nm := String(v.get("name", ""))
	if nm == "":
		return {}
	return set_card_name(ci, r, nm, String(v.get("category", "trap")), text_os, xf)


## B19: true when a set card drawn into `r` lies on its side (a landscape rect: the portrait back turned).
static func set_card_turned(r: Rect2) -> bool:
	return r.size.x > r.size.y


## B19: texture UVs (0..1) of the card back of size `ts` cover-fitted on the set card's outline `pts` (widget
## space, in `r`). Landscape `r`: the portrait back turned 90 degrees clockwise (the face's turn, see
## CardPainter.face_xform), so a widget point p reads the back at (p.y - top, right - p.x).
static func set_back_uvs(pts: PackedVector2Array, r: Rect2, ts: Vector2) -> PackedVector2Array:
	var turned := set_card_turned(r)
	var fsz := Vector2(r.size.y, r.size.x) if turned else r.size
	var kk := maxf(fsz.x / ts.x, fsz.y / ts.y)
	var vis := fsz / (ts * kk)
	var off := (Vector2.ONE - vis) / 2.0
	var uvs := PackedVector2Array()
	for p in pts:
		var q := Vector2(p.y - r.position.y, r.end.x - p.x) if turned else p - r.position
		uvs.append(off + (q / fsz) * vis)
	return uvs


## The set card's name banner rect inside the card rect `r` (widget space): almost the full width, across the
## lower part so the back's emblem stays in view.
static func set_name_rect(r: Rect2) -> Rect2:
	var h := clampf(r.size.y * 0.34, 16.0, 70.0)
	var w := r.size.x * 0.98
	return Rect2(r.position.x + (r.size.x - w) / 2.0, r.position.y + r.size.y * 0.72 - h / 2.0, w, h)


## O13: the face-down card's name, in Cinzel on the category's name banner, fitted on one line. Returns its
## layout {"text", "fs", "xk", "rect"}.
static func set_card_name(ci: CanvasItem, r: Rect2, nm: String, cat: String, text_os: float = 0.0,
		xf: Transform2D = Transform2D.IDENTITY) -> Dictionary:
	var b := set_name_rect(r)
	# A dark band under the banner (fading out at both ends) so the name reads on any back's art.
	var band := Rect2(b.position.x, b.position.y + b.size.y * 0.16, b.size.x, b.size.y * 0.68)
	var dark := Color(0.04, 0.03, 0.03, 0.86)
	var clear := Color(dark, 0.0)
	var mid := band.size.x * 0.18
	ci.draw_polygon(PackedVector2Array([band.position, band.position + Vector2(mid, 0), band.position + Vector2(mid, band.size.y),
		band.position + Vector2(0, band.size.y)]), PackedColorArray([clear, dark, dark, clear]))
	ci.draw_rect(Rect2(band.position.x + mid, band.position.y, band.size.x - 2.0 * mid, band.size.y), dark)
	var e := band.end.x - mid
	ci.draw_polygon(PackedVector2Array([Vector2(e, band.position.y), Vector2(band.end.x, band.position.y), band.end,
		Vector2(e, band.end.y)]), PackedColorArray([dark, clear, clear, dark]))
	GiltDraw.tex(ci, Gilt.part_for("name_bg", cat), b)
	var font := Gilt.heading_font(0.0, 600)
	var px := maxf(8.0, b.size.y * 0.44)
	var fit := name_fit(nm, font, b.size.x * 0.88, px, px * 0.8)
	var fs := int(fit[0])
	var xk := float(fit[1])
	var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var y := b.position.y + (b.size.y - (asc + font.get_descent(fs))) / 2.0 + asc + b.size.y * 0.02
	var x := b.position.x + (b.size.x - tw * xk) / 2.0
	if xk < 0.999:
		ci.draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(xk, 1.0), 0.0, Vector2(x, 0)))
		x = 0.0
	ci.draw_string(font, Vector2(x, y + maxf(1.0, fs * 0.08)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7),
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, text_os)
	ci.draw_string(font, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NAME_COL,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, text_os)
	if xk < 0.999:
		ci.draw_set_transform_matrix(xf)
	return {"text": nm, "fs": fs, "xk": xk, "rect": b}


## The rules back shown when a card flips on hover (giltlib rulesCard): the art faint under a dark wash,
## the tinted border, the name, "Race · Type · Category", a small Gilt Rule and the rules sections (their
## status names, categories, AP costs and races in bold and colour: CardKeywords, owner 7 Dec 2026). Owner,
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
	GiltDraw.tex(pt.ci, Gilt.part_for("border", cat), _rr(pt, BORDER.position.x, BORDER.position.y, BORDER.size.x, BORDER.size.y))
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
				# CA1: one line each, shrunk then condensed to the box's width.
				pt.text_squeezed(item["font"], String(item["text"]), Vector2(content.position.x, y), content.size.x,
					int(item["fs"]), item["col"], float(item["xk"]), float(item["h"]))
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
				# Status names, categories, AP costs and races in bold and their colours (CardKeywords).
				var marks: Array = item.get("marks", [])
				if marks.is_empty() or pt.tracing:
					pt.para(tp, Vector2(content.position.x, y), Gilt.PARCH)
				else:
					CardKeywords.draw(pt.ci, tp, Vector2(content.position.x, y), Gilt.PARCH, marks, pt.text_os)
		y += float(item["h"]) + float(item["gap"])


## How the rules back of a face `ps` px is laid out: {"rect": content box (face space), "lay": the layout}.
## The box runs from under the top of the border to above its foot (no ATK / DEF badges: owner, 6 Dec 2026);
## a text that does not fit even at BACK_K_MIN gets a wider box reaching towards the border.
static func back_plan(v: Dictionary, ps: Vector2) -> Dictionary:
	var m := ps.x / W
	var out := {}
	for b in BACK_BOXES:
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
	# CA1: the name on one line (shrunk to BACK_NAME_MIN of its size, then condensed), as on the front.
	var nm_text := String(v.get("name", ""))
	var nfont := Gilt.heading_font(0.0, 600)
	var nfit := name_fit(nm_text, nfont, w * BACK_HEAD_W, 48.0 * hs, 48.0 * hs * BACK_NAME_MIN)
	var name_fs := maxi(6, int(nfit[0]))
	var name_h := nfont.get_height(name_fs)
	# CA3: tighter header: the race line close under the name, the rule close under both.
	var gap7 := 26.0 * hs
	items.append({"kind": "name", "text": nm_text, "font": nfont, "xk": float(nfit[1]), "h": name_h, "gap": 1.0 * hs,
		"col": NAME_COL, "fs": name_fs})
	# The race / type / category line: one line as well.
	var sub_text := sub_line(v)
	var sfont := Gilt.font("l", 600, maxf(0.5, 4.4 * hs))
	var sfit := name_fit(sub_text, sfont, w * BACK_HEAD_W, 37.0 * hs, 37.0 * hs * 0.8)
	var sub_fs := maxi(5, int(sfit[0]))
	items.append({"kind": "sub", "text": sub_text, "font": sfont, "xk": float(sfit[1]), "h": sfont.get_height(sub_fs),
		"gap": gap7 * 0.4, "col": Gilt.MUTED, "fs": sub_fs})
	items.append({"kind": "rule", "h": 26.0 * hs, "d": maxf(4.0, 20.0 * hs), "gap": 20.0 * s, "hs": hs / maxf(m, 1e-6)})
	# Section titles (tracked italic capitals) grow with the head scale: at the body's scale they wrapped.
	var head_fs := maxi(4, roundi(37.0 * hs))
	var text_fs := maxi(4, roundi(39.0 * s))
	var hf := Gilt.font("l", 700, maxf(0.5, 6.7 * hs))
	var bf := Gilt.body_font()
	var bold := Gilt.body_font(CardKeywords.BOLD)
	for sec in sections:
		var title := String(sec.get("title", ""))
		if title != "":
			var st := GiltRulesBlock.style_for(title) if not sec.get("stamp", false) else [Gilt.GOLD, "circle-arrow-up"]
			var htp := _para(title.to_upper(), hf, head_fs, w - 48.0 * hs, HORIZONTAL_ALIGNMENT_LEFT)
			# CA3: the trigger sits right on its text.
			items.append({"kind": "head", "tp": htp, "h": htp.get_size().y, "gap": 3.0 * s, "col": st[0],
				"icon": st[1], "isz": 33.0 * hs, "igap": 15.0 * hs, "fs": head_fs})
		var txt := String(sec.get("text", ""))
		if txt != "":
			# CA3: the font's own leading (the 6 Dec extra line spacing is gone), so long texts get room.
			# Owner (7 Dec 2026): the keywords in bold (shaped bold, so the lines wrap at their real width).
			var marks := CardKeywords.spans(txt)
			var ttp := CardKeywords.paragraph(txt, marks, bf, bold, text_fs, w, maxf(0.0, (BACK_LEADING - 39.0 * 1.25) * s))
			items.append({"kind": "text", "tp": ttp, "h": ttp.get_size().y, "gap": 28.0 * s, "fs": text_fs, "marks": marks})
	for it in items:
		total += float(it["h"]) + float(it["gap"])
	return {"items": items, "h": total}
