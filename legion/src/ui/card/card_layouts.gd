class_name CardLayouts
extends RefCounted
## The empty board zones: a dark translucent tile with a thin line in the colour of what goes in it, the kind's mark in
## its middle, and over them the animated pick while the zone can be chosen. Drawn in widget space on a CardPainter.

## Zone pick (#28): the target fill, the inner glow (px, alpha at rest / hovered).
const PICK_FILL_A := 0.08
const PICK_GLOW_PX := 12.0
const PICK_GLOW_A := 0.34
const PICK_GLOW_HOVER_A := 0.62
## A mote rising over the hovered zone pick: its loop (s) and rise (share of the zone height).
const MOTE_PERIOD := 1.6
const MOTE_RISE := 0.55


## An empty zone `size` px large. `highlighted` = it can be picked now: a light target fill, a breathing inner glow and a
## gold border; the zone under the pointer (`pt.hover`) lifts its glow to PICK_GLOW_HOVER_A and sends a mote up.
static func draw_empty(pt: CardPainter, size: Vector2, highlighted: bool) -> void:
	draw_empty_base(pt, size)
	if highlighted:
		draw_empty_pick(pt, size)
	draw_empty_mark(pt, size, highlighted)


## The painter scale of an empty zone `size` px (CardWidget sets pt.s to this).
static func empty_scale(size: Vector2) -> float:
	return clampf(minf(size.x, size.y) / 85.0, 0.5, 1.3)


## The zone role ("unit" / "trap" / "power") of a card size kind.
static func _empty_role(kind: String) -> String:
	match kind:
		"trap": return "trap"
		"power": return "power"
	return "unit"


## Test seam: when valid, the zone pick's breathing and mote read this clock (ms) instead of Time.get_ticks_msec(), so a
## pixel comparison can freeze them.
static var clock_ms: Callable = Callable()


static func _now_ms() -> float:
	return float(clock_ms.call()) if clock_ms.is_valid() else float(Time.get_ticks_msec())


## The static body of an empty zone, Gilt field (UI redesign, 5 Dec 2026; field.png zoneF): a dark
## translucent tile (#0B09087a) with a thin gold line (#D4AF6A47), corner radius 5.
const ZONE_GILT_FILL := Color(0.043, 0.035, 0.031, 0.478)
const ZONE_GILT_RIM := Color(0.831, 0.686, 0.416, 0.28)
## Owner (7 Dec 2026): the zone lines carry a slight colour of what goes in them: the Power zones (dark) blue, the
## Trap / Spell zones red (the categories' colours, Gilt.CATEGORY_COLORS), the unit zones the gold line.
const ZONE_RIM_BY_ROLE := {
	"unit": Color(0.831, 0.686, 0.416, 0.3),
	"trap": Color(0.816, 0.282, 0.235, 0.42),
	"power": Color(0.275, 0.408, 0.871, 0.5),
}
const ZONE_GILT_RADIUS := 5.0
## The empty zone's Lucide mark: 18 px, gold at 35% (field.png).
const ZONE_MARK_PX := 18.0
const ZONE_MARK_A := 0.349


static func draw_empty_base(pt: CardPainter, size: Vector2) -> void:
	var r := Rect2(Vector2.ZERO, size)
	pt.round_rect(r, ZONE_GILT_FILL, ZONE_GILT_RADIUS)
	pt.ring(zone_rim(_empty_role(pt.size_kind)), 1.0, r.grow(-0.5), ZONE_GILT_RADIUS)


## The line colour of an empty zone of `role` ("unit" / "trap" / "power"; ZONE_RIM_BY_ROLE).
static func zone_rim(role: String) -> Color:
	return ZONE_RIM_BY_ROLE.get(role, ZONE_GILT_RIM)


## The animated zone pick over the recess (#28): target fill, breathing inner glow, gold border and,
## on the hovered zone, a rising mote.
static func draw_empty_pick(pt: CardPainter, size: Vector2) -> void:
	var s := pt.s
	var r := Rect2(Vector2.ZERO, size)
	var rad := ZONE_GILT_RADIUS
	var k := UIStyle.breathe(_now_ms() / 1000.0, 0.12)
	var ga := (PICK_GLOW_HOVER_A if pt.hover else PICK_GLOW_A) * k
	pt.round_rect(r, Color(UIStyle.TARGET, PICK_FILL_A), rad)
	inner_shadow(pt.ci, r, rad, PICK_GLOW_PX, minf(1.0, ga), UIStyle.TARGET)
	pt.ring(UIStyle.GOLD_HI if pt.hover else UIStyle.GOLD, 2.0, r, rad)
	if pt.hover and not UIStyle.reduce_motion:
		var ph := fmod(_now_ms() / 1000.0 / MOTE_PERIOD, 1.0)
		var mp := Vector2(r.get_center().x + sin(ph * TAU) * 4.0 * s, r.end.y - 10.0 * s - ph * r.size.y * MOTE_RISE)
		var ma := sin(ph * PI)
		pt.ci.draw_circle(mp, 5.0 * s, Color(UIStyle.GOLD_HI, 0.18 * ma), true, -1.0, true)
		pt.ci.draw_circle(mp, 2.0 * s, Color(1.0, 0.95, 0.8, 0.85 * ma), true, -1.0, true)


## The empty zone's mark (Gilt field): the Lucide sword (unit), eye (Trap / Spell) or crown (Power) in faint
## gold at the centre, stronger on a zone pick.
static func draw_empty_mark(pt: CardPainter, size: Vector2, highlighted: bool) -> void:
	var icon := Gilt.icon({"unit": "sword", "trap": "eye", "power": "crown"}[_empty_role(pt.size_kind)])
	if icon == null:
		return
	var px := ZONE_MARK_PX
	var c := Rect2(Vector2.ZERO, size).get_center()
	var a := ZONE_MARK_A * (1.8 if highlighted else 1.0)
	pt.ci.draw_texture_rect(icon, Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false, Color(Gilt.GOLD, minf(1.0, a)))


## Inner shadow (or inner glow in `col`) `px` deep inside the rounded rect `r`: concentric 1 px rings
## fading inwards, each a little lower than the last so the top edge carries more of it.
static func inner_shadow(ci: Object, r: Rect2, rad: float, px: float, a: float, col: Color = Color.BLACK) -> void:
	var n := maxi(2, ceili(px))
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(1)
	sb.anti_aliasing = true
	for i in n:
		var t := float(i) / float(n)
		var rr := Rect2(r.position + Vector2(i, i * 1.25), r.size - Vector2(2.0 * i, i * 1.5))
		if rr.size.x < 4.0 or rr.size.y < 4.0:
			break
		sb.border_color = Color(col, a * (1.0 - t) * (1.0 - t))
		sb.set_corner_radius_all(maxi(1, roundi(rad - i * 0.5)))
		ci.draw_style_box(sb, rr)
