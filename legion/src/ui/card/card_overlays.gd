class_name CardOverlays
extends RefCounted
## State overlays drawn in widget space around the drawn card rect (painter.cr), after the face:
## FX flash / glow, the "can act now" ready glow and badge, hover glow, selection brackets, the
## pulsing target ring and the ordered multi-select badge. Badges are drawn last so combined
## states stay legible.
## Owner, 6 Dec 2026 (C2): the hover, selected and "can act" glows are one thin bright halo (halo()): a crisp
## line hugging the card's edge and a short soft falloff, a few px at hand size, every ring concentric with
## the card's rounded corner (GiltCardFace.radius_for). Every overlay rounds with that same corner.
## Owner, 7 Dec 2026 (F1): the "can act" outline glows more and is more obvious: a bolder pale blue line, a wider
## brighter falloff and a faint blue rim just inside the card edge, breathing (ready_glow).
## Owner, 7 Dec 2026, second list: selecting a card no longer changes its border, only the pulsing corner brackets
## show (B28, selected_mark); hovering a card that grows (the match hand and field, the lists' hover lift) changes
## no border either, the grow is the cue (B29, hover_halo_on). The blue "can act" outline is a different
## meaning and stays (F1).

## Period (ms) of the breathing selection brackets and of the pulsing target ring.
const SELECT_PERIOD_MS := 1600.0
const TARGET_PERIOD_MS := 900.0
## F03-21: period (ms) of the available-action glow pulse and of the chevron bounce.
const READY_PERIOD_MS := 1900.0
const BOUNCE_PERIOD_MS := 1100.0
## Height (base px) the chevron badge rises on each bounce (ready_bounce(); the badge itself no longer
## bounces, #25) and the badge radius (base px).
const BOUNCE_PX := 3.5
const BADGE_R := 9.0
const BADGE_RIM := Color(1.0, 0.97, 0.86)
const BADGE_SHADOW_READY := Color(0.09, 0.06, 0.02, 0.95)
const BADGE_SHADOW_ORDER := Color(0.04, 0.03, 0.03, 0.95)
const CHEVRON := Color(0.17, 0.10, 0.02)


## Draws every active overlay of `w` (whose state the painter snapshot was taken from).
static func draw(pt: CardPainter, w: CardWidget) -> void:
	var s := pt.s
	var rect := pt.cr
	# The Gilt card's corner (GiltCardFace.radius_for), whatever the size or turn.
	var rad := GiltCardFace.radius_for(minf(rect.size.x, rect.size.y))
	if w.fx_flash > 0.001:
		pt.round_rect(rect, Color(1, 1, 1, clampf(w.fx_flash, 0.0, 1.0) * 0.75), rad)
	var glow := w.fx_glow
	if glow.a > 0.001:
		pt.round_rect(rect, Color(glow, glow.a * 0.28), rad)
		pt.ring(Color(glow, glow.a), 3.0 * s, rect, rad)
		pt.ring(Color(glow, glow.a * 0.35), 3.0 * s, rect.grow(2.5 * s), rad + 2.5 * s)
	# An empty zone draws its own pick highlight and hover (CardLayouts.draw_empty, #28).
	var empty := w.view.is_empty()
	var mk := marks(w, pt.hover)
	# Owner, 6 Dec 2026 (C2): thin bright halos, all outside the card (its own frame colour stays visible).
	# "Can act" (pale blue) hugs the edge; the selection brackets / gold hover halo sit just outside it.
	var out := 0.0
	if w.picked:
		# Picked in a choice of several cards: the blue glow, steady at full strength (no corners, no target frame).
		ready_glow(pt.ci, rect, rad, s, 1.0)
		out = ready_line(rect)
	elif mk["ready"]:
		_ready_glow(pt, rect, rad, ready_pulse())
		out = ready_line(rect)
	elif mk["blocked"]:
		blocked_glow(pt.ci, rect, rad)
		out = ready_line(rect)
	if mk["brackets"]:
		selected_mark(pt.ci, rect, rad, s, out)
	elif mk["hover_halo"]:
		halo(pt.ci, rect, rad, HOVER_HALO, HOVER_STRENGTH, out)
	if w.highlighted and not empty and not w.picked:
		target_frame(pt.ci, rect, rad, s, target_glow(), true)
	elif w.preview_target:
		# D9: the hover preview of an effect's targets shares the target frame, toned down: a steady thin
		# border and a faint glow, no dash shimmer, no brackets and no pulse.
		target_frame(pt.ci, rect, rad, s, PREVIEW_GLOW, false)
	# Owner, 5 Dec 2026: an available action is the pale blue glow alone (no chevron badge).
	if w.order_no > 0:
		_order_badge(pt, rect, w.order_no)


## #27: the valid-target glow breathes between these alphas (static at TARGET_GLOW_STILL under reduce
## motion); the D9 preview uses PREVIEW_GLOW. The dash shimmer runs once round the card per DASH_PERIOD_MS.
const TARGET_GLOW_MIN := 0.55
const TARGET_GLOW_MAX := 0.85
const TARGET_GLOW_STILL := 0.7
const PREVIEW_GLOW := 0.3
const DASH_PERIOD_MS := 1400.0
const DASH_PX := 7.0
const GAP_PX := 6.0


## The valid-target glow alpha now (the `breathe` loop between TARGET_GLOW_MIN and MAX).
static func target_glow() -> float:
	if UIStyle.reduce_motion:
		return TARGET_GLOW_STILL
	var t := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 / UIStyle.MOTION["breathe"][0] * TAU)
	return lerpf(TARGET_GLOW_MIN, TARGET_GLOW_MAX, t)


## #27 valid target: an outer glow in TARGET at alpha `glow` (no fill over the card), a 2 px border
## and, when `full`, a light dash shimmer travelling round the border (DASH_PERIOD_MS a lap) and gold
## corner brackets. `full` false is the D9 hover preview (the same path, quieter and static).
static func target_frame(ci: CanvasItem, rect: Rect2, rad: float, s: float, glow: float, full: bool) -> void:
	var col := UIStyle.TARGET
	_ring_on(ci, Color(col, 0.42 * glow), 2.5 * s, rect.grow(2.5 * s), rad + 2.5 * s)
	_ring_on(ci, Color(col, 0.2 * glow), 3.5 * s, rect.grow(5.5 * s), rad + 5.5 * s)
	_ring_on(ci, Color(col, 0.08 * glow), 4.0 * s, rect.grow(9.5 * s), rad + 9.5 * s)
	_ring_on(ci, Color(col, 0.55 + 0.4 * glow if full else 0.75), 2.0, rect, rad)
	if not full:
		return
	var ph := 0.0 if UIStyle.reduce_motion else fmod(float(Time.get_ticks_msec()) / DASH_PERIOD_MS, 1.0)
	_dashes(ci, rect.grow(-1.0), ph, Color(1.0, 0.97, 0.82, 0.75))
	_plain_brackets(ci, rect.grow(4.0 * s), maxf(7.0, 8.0 * s), UIStyle.GOLD_HI, maxf(1.6, 1.8 * s), rad + 4.0 * s)


# Short light dashes along the straight runs of `r`'s edges, shifted by `ph` (0..1) of one dash
# period clockwise; the corners stay clear.
static func _dashes(ci: CanvasItem, r: Rect2, ph: float, col: Color) -> void:
	var step := DASH_PX + GAP_PX
	var edges := [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end],
		[r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	for e in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var ln := a.distance_to(b)
		var dir := (b - a) / maxf(ln, 0.001)
		var x := 10.0 + ph * step - step
		while x < ln - 10.0:
			var x0 := maxf(x, 10.0)
			var x1 := minf(x + DASH_PX, ln - 10.0)
			if x1 > x0:
				ci.draw_line(a + dir * x0, a + dir * x1, col, 1.5, true)
			x += step


# Gold L brackets on the four corners of `r` (no diamonds: those mark a selection). `radius`: the
# rounded corner they wrap (J12: each elbow is an arc concentric with it; 0 keeps square elbows).
static func _plain_brackets(ci: CanvasItem, r: Rect2, len_px: float, col: Color, w: float, radius: float = 0.0) -> void:
	for i in 2:
		for j in 2:
			var p := Vector2([r.position.x, r.end.x][i], [r.position.y, r.end.y][j])
			var ax := Vector2(1.0 if i == 0 else -1.0, 0.0)
			var ay := Vector2(0.0, 1.0 if j == 0 else -1.0)
			var arm := Ornate.bracket_points(p, ax, ay, len_px, radius)
			ci.draw_polyline(arm, Color(0, 0, 0, 0.45), w + 2.0, true)
			ci.draw_polyline(arm, col, w, true)


## The edge marks card `w` draws now (`hover`: the painter's hover state): {"ready": the blue can-act glow (F1,
## kept whatever else shows), "blocked": the steady red border of a card an effect forbids playing (10 Dec 2026), "brackets": the selection's pulsing corners (B28: a selection draws no halo or other
## border), "hover_halo": the gold hover halo (B29: only on a hovered card that does not grow, never with a
## selection)}.
static func marks(w: CardWidget, hover: bool) -> Dictionary:
	return {"ready": w.is_ready_on(), "blocked": w.blocked and not w.is_ready_on(), "brackets": w.selected and not w.picked,
		"hover_halo": not w.selected and not w.picked and hover_halo_on(hover, w.view.is_empty(), w.lift_k)}


## B29: true when a hovered card (`hover`) shows the gold hover halo: only a card that does not grow on hover
## (`lift_k` 1, e.g. a static offer tile). A card growing under the pointer keeps its border as it is.
static func hover_halo_on(hover: bool, empty: bool, lift_k: float) -> bool:
	return hover and not empty and lift_k <= 1.001


## A selected card's mark (C2), for a CardWidget and for anything drawn card-shaped (the pile stack): the corner
## brackets breathing slowly (~1.6 s period, still under reduced motion) on arcs concentric with the card's
## corner `rad`, just outside where a halo would sit. B28 (owner, 7 Dec 2026, second list): no halo or other
## border change, only the pulsing corners. `s`: the card's scale for the brackets' size; `out`: px the
## brackets' ring starts outside the edge (the can-act line inside it).
static func selected_mark(ci: CanvasItem, rect: Rect2, rad: float, s: float, out: float = 0.0) -> void:
	var ph := 0.0
	if not UIStyle.reduce_motion:
		ph = sin(float(Time.get_ticks_msec()) / SELECT_PERIOD_MS * TAU)
	var grow := out + halo_extent(rect) + (1.5 + 1.2 * ph) * maxf(0.7, s)
	# J12: each bracket turns on an arc concentric with the card's rounded corner.
	_corner_brackets(ci, rect.grow(grow), maxf(8.0, 9.0 * s), UIStyle.SELECT.lightened(0.3), maxf(2.0, 2.2 * s), rad + grow)


## C2 halo colours: hover is the design's warm gold (#E8B45A), a selection the brighter pale gold.
const HOVER_HALO := Color("e8b45a")
const HOVER_STRENGTH := 0.9
const SELECT_HALO := Color("ffe6a8")
## Halo geometry at hand size (152.8 px wide), scaled with the card's width and clamped (px): the crisp
## line's width and the soft falloff's reach beyond it.
const HALO_REF_W := 152.8
const HALO_LINE := 1.5
const HALO_LINE_MIN := 1.1
const HALO_LINE_MAX := 2.4
const HALO_REACH := 4.0
const HALO_REACH_MIN := 2.5
const HALO_REACH_MAX := 6.0
## Alpha of the falloff where it leaves the line, and at 35% of its reach (an ease-out, not a linear ramp).
const HALO_SOFT := 0.45
const HALO_SOFT_MID := 0.16


## Width (px) of the halo's crisp line round a card drawn in `rect`.
static func halo_line(rect: Rect2) -> float:
	return clampf(HALO_LINE * minf(rect.size.x, rect.size.y) / HALO_REF_W, HALO_LINE_MIN, HALO_LINE_MAX)


## How far (px) the halo reaches beyond the card edge: the line plus its soft falloff.
static func halo_extent(rect: Rect2) -> float:
	return halo_line(rect) + clampf(HALO_REACH * minf(rect.size.x, rect.size.y) / HALO_REF_W, HALO_REACH_MIN, HALO_REACH_MAX)


## Halos drawn so far (tests: a selection's mark draws none, B28).
static var halo_draws := 0


## Thin bright halo round a card drawn in `rect` with corner radius `rad` (owner, 6 Dec 2026, C2): a crisp line
## of `col` hugging the edge (anti-aliased on both sides) and a short soft falloff beyond it, `out` px further
## out (to sit outside another halo). `strength` (0..1) scales the alpha. Every ring is concentric with the
## card's corner; drawn as one triangle list, never over the card itself.
static func halo(ci: CanvasItem, rect: Rect2, rad: float, col: Color, strength: float = 1.0, out: float = 0.0) -> void:
	if strength <= 0.001:
		return
	halo_draws += 1
	var lw := halo_line(rect)
	var reach := halo_extent(rect) - lw
	var a := col.a * clampf(strength, 0.0, 1.0)
	# [offset from the card edge, alpha]
	var rings := [[out - 0.5, 0.0], [out + 0.5, a], [out + lw - 0.25, a], [out + lw + 0.6, a * HALO_SOFT],
		[out + lw + reach * 0.35, a * HALO_SOFT_MID], [out + lw + reach, 0.0]]
	ring_bands(ci, rect, rad, col, rings)


## Concentric rounded bands round `rect` (corner `rad`): `rings` lists [offset px, alpha] from the inside out;
## the colour runs smoothly between consecutive rings. One triangle list on `ci`'s canvas item.
static func ring_bands(ci: CanvasItem, rect: Rect2, rad: float, col: Color, rings: Array) -> void:
	var seg := GiltCardFace.corner_seg(rad + float(rings[rings.size() - 1][0]))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var n := 0
	for rg in rings:
		var d := float(rg[0])
		var ring := CardGeometry.round_rect_pts(rect.grow(d), maxf(0.0, rad + d), seg)
		n = ring.size()
		pts.append_array(ring)
		var c := Color(col, float(rg[1]))
		for _i in n:
			cols.append(c)
	var idx := PackedInt32Array()
	for b in rings.size() - 1:
		var i0 := b * n
		var i1 := (b + 1) * n
		for j in n:
			var j2 := (j + 1) % n
			idx.append_array([i0 + j, i0 + j2, i1 + j2, i0 + j, i1 + j2, i1 + j])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


## Slow breathing 0..1 of the available-action glow (a steady 1.0 under reduced motion).
static func ready_pulse() -> float:
	if UIStyle.reduce_motion:
		return 1.0
	return 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / READY_PERIOD_MS * TAU)


## 0..1 hop of the chevron badge: a gentle bounce that rests between hops (0 under reduced motion).
static func ready_bounce() -> float:
	if UIStyle.reduce_motion:
		return 0.0
	var ph := fmod(float(Time.get_ticks_msec()) / BOUNCE_PERIOD_MS, 1.0)
	return sin(minf(ph / 0.6, 1.0) * PI)


## "Can act now" glow (owner, 6 Dec 2026, C2; stronger 7 Dec 2026, F1): a crisp pale blue READY line
## READY_LINE_K times the hover halo's, a soft falloff READY_REACH_K times as far and brighter, and a faint rim
## of the same blue just inside the card edge, all concentric with its corner. `pulse` (0..1, ready_pulse())
## breathes the brightness only, never the width; a constant 1.0 is static. `_s` is kept for callers.
static func ready_glow(ci: CanvasItem, rect: Rect2, rad: float, _s: float, pulse: float) -> void:
	var a := READY_MIN + (1.0 - READY_MIN) * clampf(pulse, 0.0, 1.0)
	var col := UIStyle.READY
	var lw := ready_line(rect)
	var reach := ready_extent(rect) - lw
	# [offset from the card edge, alpha]: inner rim, crisp line, wide falloff.
	ring_bands(ci, rect, rad, col, [[-READY_RIM_PX, 0.0], [-0.5, READY_RIM_A * a], [0.5, a], [lw - 0.25, a],
		[lw + 0.8, a * READY_SOFT], [lw + reach * 0.4, a * READY_SOFT_MID], [lw + reach, 0.0]])


## Owner, 10 Dec 2026: "any card you can't play because of an effect ... should have a glowing red border like the
## blue one but red, and it should not be pulsing". The ready glow's shape at its full brightness, in BLOCKED red.
const BLOCKED := Color(1.0, 0.16, 0.12)


static func blocked_glow(ci: CanvasItem, rect: Rect2, rad: float) -> void:
	var lw := ready_line(rect)
	var reach := ready_extent(rect) - lw
	ring_bands(ci, rect, rad, BLOCKED, [[-READY_RIM_PX, 0.0], [-0.5, READY_RIM_A], [0.5, 1.0], [lw - 0.25, 1.0],
		[lw + 0.8, READY_SOFT], [lw + reach * 0.4, READY_SOFT_MID], [lw + reach, 0.0]])


## Width (px) of the ready glow's crisp line round a card drawn in `rect`.
static func ready_line(rect: Rect2) -> float:
	return halo_line(rect) * READY_LINE_K


## How far (px) the ready glow reaches beyond the card edge.
static func ready_extent(rect: Rect2) -> float:
	return ready_line(rect) + (halo_extent(rect) - halo_line(rect)) * READY_REACH_K


## The ready glow's brightness at the bottom of its breath.
const READY_MIN := 0.6
## F1: the ready line is this much bolder than the hover halo's, its falloff reaches this much further, the
## falloff's alpha where it leaves the line and at 40% of its reach, and the inner rim's width (px) and alpha.
const READY_LINE_K := 1.6
const READY_REACH_K := 2.3
const READY_SOFT := 0.7
const READY_SOFT_MID := 0.3
const READY_RIM_PX := 3.0
const READY_RIM_A := 0.45


static func _ready_glow(pt: CardPainter, rect: Rect2, rad: float, pulse: float) -> void:
	ready_glow(pt.ci, rect, rad, pt.s, pulse)


## J31 (performance): the one ring style box every _ring_on call reuses (draw_style_box tessellates it
## on the spot, so mutating it for the next ring never changes one already drawn). A new StyleBoxFlat
## per ring per frame was most of a pulsing card's overlay cost.
static var _ring_sb: StyleBoxFlat


static func _ring_on(ci: CanvasItem, col: Color, w: float, r: Rect2, radius: float) -> void:
	if _ring_sb == null:
		_ring_sb = StyleBoxFlat.new()
	var sb := _ring_sb
	sb.draw_center = false
	sb.border_color = col
	sb.set_border_width_all(maxi(1, roundi(w)))
	sb.set_corner_radius_all(maxi(1, roundi(radius)))
	ci.draw_style_box(sb, r)


## Yellow circle with a bold dark double up-chevron, set just inside the card's top border (#25: 18 px
## at board size, so it no longer pokes into the zone above): "can act now" by shape, not colour alone.
## `glow` (0..1, ready_pulse()) breathes the soft halo round it; the badge itself never moves.
static func ready_badge_draw(ci: CanvasItem, rect: Rect2, s: float, glow: float) -> void:
	_ready_badge(ci, rect, s, glow)


## Badge radius at card scale `s` (base 9 px: an 18 px badge on a board card).
static func ready_badge_radius(s: float) -> float:
	return maxf(8.0, BADGE_R * s)


## Badge centre on the drawn card `rect`: inside the top border, a little below the top edge.
static func ready_badge_center(rect: Rect2, s: float) -> Vector2:
	return Vector2(rect.get_center().x, rect.position.y + ready_badge_radius(s) * 0.35)


static func _ready_badge(ci: CanvasItem, rect: Rect2, s: float, glow: float) -> void:
	var rr := ready_badge_radius(s)
	var c := ready_badge_center(rect, s)
	ci.draw_circle(c, rr + 5.0 * s, Color(UIStyle.READY, 0.06 + 0.12 * glow), true, -1.0, true)
	ci.draw_circle(c, rr + 2.5 * s, Color(UIStyle.READY, 0.1 + 0.14 * glow), true, -1.0, true)
	ci.draw_circle(c, rr + 1.6 * s, BADGE_SHADOW_READY, true, -1.0, true)
	ci.draw_circle(c, rr, UIStyle.READY, true, -1.0, true)
	ci.draw_arc(c, rr, 0.0, TAU, 24, BADGE_RIM, maxf(1.2, 1.3 * s), true)
	var w := rr * 0.52
	for y in [c.y + rr * 0.42, c.y - rr * 0.12]:
		ci.draw_polyline(PackedVector2Array([Vector2(c.x - w, y), Vector2(c.x, y - w * 0.9), Vector2(c.x + w, y)]), CHEVRON, maxf(2.2, 2.4 * s), true)


## Four L-shaped corner brackets on `r`, each arm `len_px` long.
## Selection brackets (#29): a gold filigree L at each corner of `r` with a soft glow under it and
## a small diamond set on the corner.
## H12: every part glows the same way: the arms AND the corner diamond each get the two soft halo
## passes (BRACKET_GLOW wide / near), then the solid part and a bright core line.
## J12 (owner, 22 Oct): `radius` is the rounded corner the brackets wrap (the card's, grown to `r`); each
## elbow is then an arc concentric with it and the diamond sits on the arc's middle. 0: square elbows.
static func _corner_brackets(ci: CanvasItem, r: Rect2, len_px: float, col: Color, w: float, radius: float = 0.0) -> void:
	var xs := [r.position.x, r.end.x]
	var ys := [r.position.y, r.end.y]
	var hot := col.lightened(0.55)
	for i in 2:
		for j in 2:
			var p := Vector2(xs[i], ys[j])
			var ax := Vector2(1.0 if i == 0 else -1.0, 0.0)
			var ay := Vector2(0.0, 1.0 if j == 0 else -1.0)
			var arm := Ornate.bracket_points(p, ax, ay, len_px, radius)
			var d := w * 1.25 + 0.5
			var q := Ornate.bracket_apex(p, ax, ay, radius, len_px) - (ax + ay) * (w * 0.9)
			var dia := CardGeometry.poly(q, d, 4, 0.0)
			# Halo passes first, under every solid part, so the arms and the diamond glow as one shape.
			for g in BRACKET_GLOW:
				var gc := Color(col, col.a * float(g[1]))
				ci.draw_polyline(arm, gc, w + float(g[0]), true)
				ci.draw_colored_polygon(CardGeometry.poly(q, d + float(g[0]) * 0.5, 4, 0.0), gc)
			ci.draw_polyline(arm, Color(0, 0, 0, 0.35), w + 1.2, true)
			ci.draw_polyline(arm, col, w, true)
			ci.draw_polyline(arm, Color(hot, 0.85), maxf(0.8, w * 0.35), true)
			ci.draw_colored_polygon(dia, col)
			ci.draw_colored_polygon(CardGeometry.poly(q, d * 0.45, 4, 0.0), Color(hot, 0.95))


## Selection bracket halo passes: [extra width px, alpha share], widest first (C2: one tight pass).
const BRACKET_GLOW := [[3.0, 0.28]]


## Numbered circle (`order_no`) on the top-right corner for ordered multi-select.
static func _order_badge(pt: CardPainter, rect: Rect2, order_no: int) -> void:
	var ci := pt.ci
	var s := pt.s
	var rr := maxf(9.5, 10.5 * s)
	var c := Vector2(rect.end.x - 3.0 * s, rect.position.y + 3.0 * s)
	ci.draw_circle(c, rr + 1.8 * s, BADGE_SHADOW_ORDER, true, -1.0, true)
	ci.draw_circle(c, rr, UIStyle.SELECT.darkened(0.1), true, -1.0, true)
	ci.draw_arc(c, rr, 0.0, TAU, 24, UIStyle.ON_GOLD, maxf(1.3, 1.5 * s), true)
	pt.text_c(UIStyle.font_display(700), str(order_no), c, maxi(10 if order_no < 10 else 8, roundi(rr * (1.1 if order_no < 10 else 0.85))), UIStyle.ON_GOLD, 0.0)
