class_name PhasePips
extends Control
## The turn panel's phase track (Gilt field, owner 5 Dec 2026; field.png "Phases"). O3 (owner, 7 Dec 2026):
## the Setup / Battle / Recovery marks read as an indicator, not as buttons: no boxes, a progress track
## instead. A thin gold rail runs through three diamond nodes, the phase names under them in Cinzel:
## - the current phase: a lit gold diamond in a fine diamond ring with a soft halo, its name gold-light;
## - phases already played this turn: a small filled gold diamond, the rail behind them gold, names muted;
## - phases still to come: a small hollow diamond on the dim rail, names dim.
## When the phase moves on, a light travels along the rail from the old node to the new one (`slide`,
## 320 ms) and the new node's ring opens out. The phase change's sound is the phase banner's ("phase",
## FxPlayer), so the track stays silent. Static: it redraws only on a change (no breathing); no travelling
## light under reduce motion. It never takes the mouse (no hover, no pointer cursor).
## FB-11 (owner, 3 Dec 2026): while the player cannot enter the Battle Phase this turn (Instant
## Gratification, 228) the Battle node is drawn blocked: a red diamond crossed out, its name red and struck
## through (`battle_blocked`). No text explains it.

## Turn phases in order: [phase id, label].
const PHASES := [["main1", "Setup"], ["battle", "Battle"], ["main2", "Recovery"]]
## Kept for callers: the gap between the phase cells (px; the cells are only hit areas now).
const GAP := 6.0
## Opacity of a played phase's name, the travelling light's time (s).
const DONE_A := 0.75
const TRAVEL_S := 0.32
## Rail height (y of the nodes, px from the top), node sizes (px) and the label size and baseline gap.
const RAIL_Y := 9.0
const NODE_CUR := 11.0
const NODE_RING := 19.0
const NODE_SMALL := 7.0
const LABEL_PX := 11
const LABEL_GAP := 9.0
## The rail: played (gold) and to come (the dim Gilt line).
const RAIL_DONE := Color(0.831, 0.686, 0.416, 0.75)
const RAIL_NEXT := Color(0.788, 0.631, 0.369, 0.28)

## Current phase id (one of PHASES). Setting a later phase of the same turn starts the travelling light.
var phase: String = "":
	set(v):
		if v == phase:
			return
		var a := index_of(phase)
		var b := index_of(v)
		phase = v
		if a >= 0 and b > a and is_inside_tree() and not UIStyle.reduce_motion:
			_from = a
			_travel = 0.0
			if _tw != null and _tw.is_valid():
				_tw.kill()
			_tw = create_tween()
			_tw.tween_property(self, "_travel", 1.0, UIStyle.dur(TRAVEL_S)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		else:
			_travel = -1.0
		queue_redraw()
## Travelling light: 0..1 along the line from capsule `_from` to the current one (< 0: none).
var _travel: float = -1.0:
	set(v):
		_travel = v
		queue_redraw()
var _from: int = -1
var _tw: Tween
## FB-11: the Battle capsule is struck out in red (the Battle Phase is skipped this turn).
var battle_blocked: bool = false:
	set(v):
		if v != battle_blocked:
			battle_blocked = v
			queue_redraw()
## Red of the blocked Battle capsule: its rim, label and strike.
const BLOCKED_COL := Color("e8605a")
const BLOCKED_TEXT := Color("ff8a7a")
const BLOCKED_FILL := Color("4a1714")
const BLOCKED_STRIKE_PX := 2.5


func _init() -> void:
	custom_minimum_size = Vector2(0, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_ARROW


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		set_process(false)   # static: redrawn only when the phase (or the travelling light) changes


## Index of phase id `id` in PHASES (-1 when unknown).
static func index_of(id: String) -> int:
	for i in PHASES.size():
		if PHASES[i][0] == id:
			return i
	return -1


## FB-11: true when capsule `i` is drawn blocked (the Battle capsule while `battle_blocked`).
func is_blocked(i: int) -> bool:
	return battle_blocked and i >= 0 and i < PHASES.size() and PHASES[i][0] == "battle"


## State of capsule `i` while the current phase is `cur`: "done", "current" or "next".
static func state_of(i: int, cur: String) -> String:
	var c := index_of(cur)
	if c < 0:
		return "next"
	return "done" if i < c else ("current" if i == c else "next")


## The cell of phase `i` (a third of the width): its node sits on the rail at the cell's centre.
func _rect(i: int) -> Rect2:
	var n := PHASES.size()
	var w := (size.x - GAP * (n - 1)) / n
	return Rect2(i * (w + GAP), 0.0, w, size.y)


## Centre of phase `i`'s node on the rail.
func node_pos(i: int) -> Vector2:
	return Vector2(_rect(i).get_center().x, RAIL_Y)


func _draw() -> void:
	var n := PHASES.size()
	var font := Gilt.heading_font(2.0, 600)
	var cur := index_of(phase)
	var fs := LABEL_PX
	# The rail: faded ends beyond the first and last nodes, gold between played nodes, dim ahead.
	var x0 := node_pos(0).x
	var x1 := node_pos(n - 1).x
	var y := RAIL_Y
	GiltDraw.hline(self, Vector2(0.0, y), Vector2(x0, y), Color(RAIL_NEXT, 0.0), RAIL_DONE if cur > 0 else RAIL_NEXT)
	GiltDraw.hline(self, Vector2(x1, y), Vector2(size.x, y), RAIL_NEXT, Color(RAIL_NEXT, 0.0))
	for i in n - 1:
		var a := node_pos(i).x
		var b := node_pos(i + 1).x
		var lit := cur >= 0 and i < cur
		GiltDraw.hline(self, Vector2(a, y), Vector2(b, y), RAIL_DONE if lit else RAIL_NEXT, RAIL_DONE if lit else RAIL_NEXT)
	# The light travelling along the rail to the new phase.
	if _travel >= 0.0 and _travel < 1.0 and _from >= 0 and cur > _from:
		var p := Vector2(lerpf(node_pos(_from).x, node_pos(cur).x, _travel), y)
		var fade := sin(_travel * PI)
		GiltDraw.hline(self, Vector2(node_pos(_from).x, y), p, Color(Gilt.GOLD_HI, 0.0), Color(Gilt.GOLD_HI, 0.9 * fade), 1.5)
		draw_circle(p, 8.0, Color(Gilt.GOLD_HI, 0.16 * fade), true, -1.0, true)
		draw_circle(p, 3.0, Color(Gilt.GOLD_HI, 0.55 * fade), true, -1.0, true)
		draw_circle(p, 1.5, Color(1, 1, 0.95, 0.95 * fade), true, -1.0, true)
	for i in n:
		var c := node_pos(i)
		var st := state_of(i, phase)
		var blocked := is_blocked(i)
		var ring_k := 1.0
		if st == "current" and _travel >= 0.0 and _travel < 1.0:
			ring_k = clampf((_travel - 0.6) / 0.4, 0.0, 1.0)
		if blocked:
			_draw_blocked_node(c)
		elif st == "current":
			draw_circle(c, 12.0, Color(Gilt.GOLD_HI, 0.12), true, -1.0, true)
			draw_circle(c, 7.0, Color(Gilt.GOLD_HI, 0.16), true, -1.0, true)
			var rs := lerpf(NODE_CUR, NODE_RING, ring_k)
			_diamond_outline(c, rs, Color(Gilt.GOLD_HI, 0.85 * ring_k), 1.0)
			GiltDraw.diamond(self, c, NODE_CUR)
		elif st == "done":
			GiltDraw.diamond(self, c, NODE_SMALL, -1.0, 0.85)
		else:
			var ink := Color("15110d")
			GiltDraw.diamond(self, c, NODE_SMALL, -1.0, 1.0, [ink, ink, ink], Gilt.GOLD_D)
			_diamond_outline(c, NODE_SMALL, Color(Gilt.GOLD_D, 0.9), 1.0)
		var txt: String = String(PHASES[i][1]).to_upper()
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var tx := c.x - sz.x / 2.0 + 1.0
		var base := RAIL_Y + NODE_RING / 2.0 + LABEL_GAP + font.get_ascent(fs) * 0.5
		var col: Color = Gilt.GOLD_L if st == "current" else (Color(Gilt.MUTED, DONE_A) if st == "done" else Gilt.DIM)
		if blocked:
			col = BLOCKED_TEXT
		GiltDraw.text(self, font, Vector2(tx, base), txt, fs, col, 0.7 if st == "current" else 0.0)
		if blocked:
			# The strike: one red bar through the name.
			var sy := base - font.get_ascent(fs) * 0.36
			draw_line(Vector2(tx - 3.0, sy), Vector2(tx + sz.x + 2.0, sy), BLOCKED_COL, BLOCKED_STRIKE_PX, true)


## A hollow diamond of width `w` centred on `c`.
func _diamond_outline(c: Vector2, w: float, col: Color, thick: float) -> void:
	if col.a <= 0.0:
		return
	var h := w / 2.0
	draw_polyline(PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0), c + Vector2(0, -h)]), col, thick, true)


## FB-11: the blocked Battle node: a red diamond with a dark cross.
func _draw_blocked_node(c: Vector2) -> void:
	draw_circle(c, 10.0, Color(BLOCKED_COL, 0.14), true, -1.0, true)
	GiltDraw.diamond(self, c, NODE_CUR, -1.0, 1.0, [BLOCKED_TEXT, BLOCKED_COL, BLOCKED_FILL], Color("2a0806"))
	var k := 2.4
	draw_line(c + Vector2(-k, -k), c + Vector2(k, k), Color("2a0806"), 1.6, true)
	draw_line(c + Vector2(k, -k), c + Vector2(-k, k), Color("2a0806"), 1.6, true)
