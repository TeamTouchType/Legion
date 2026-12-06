class_name PhasePips
extends Control
## The turn panel's phase track (Gilt field, owner 5 Dec 2026; field.png "Phases"): three Gilt segment
## tiles SETUP / BATTLE / RECOVERY, 6 px apart. The current phase is the lit segment (warm #2A1F12 with the
## gold wash, a gold-hi line, a soft glow and gold-light label), the others are dark ink tiles with the thin
## gold line and muted labels; phases already played this turn are dimmed to DONE_A. When the phase moves
## on, a light travels along the tiles' foot from the old segment to the new one (`slide`, 320 ms). The
## phase change's sound is the phase banner's ("phase", FxPlayer), so the track stays silent. Static: it
## redraws only on a change (no breathing); no travelling light under reduce motion.
## FB-11 (owner, 3 Dec 2026): while the player cannot enter the Battle Phase this turn (Instant
## Gratification, 228) the Battle capsule is drawn blocked: a red rim, red label and a red strike
## across it (`battle_blocked`). No text explains it.

## Turn phases in order: [phase id, label].
const PHASES := [["main1", "Setup"], ["battle", "Battle"], ["main2", "Recovery"]]
## Gap between capsules (px), the done phases' opacity, the travelling light's length (share of a gap).
const GAP := 6.0
const DONE_A := 0.6
const GLOW_PX := 7
const TRAVEL_S := 0.32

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


func _rect(i: int) -> Rect2:
	var n := PHASES.size()
	var w := (size.x - GAP * (n - 1)) / n
	return Rect2(i * (w + GAP), 0.0, w, size.y)


func _draw() -> void:
	var n := PHASES.size()
	var font := Gilt.heading_font(1.5, 600)
	var cur := index_of(phase)
	var fs := 12
	for i in n:
		var r := _rect(i)
		var st := state_of(i, phase)
		var blocked := is_blocked(i)
		var a := DONE_A if st == "done" else 1.0
		if st == "current" and not blocked:
			GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.25), 12.0, 0.0, 3.0)
			GiltDraw.box(self, r, Color("2a1f12"), Color.TRANSPARENT, 3.0)
			var c0 := Color(Gilt.GOLD, 0.2)
			var c1 := Color(Gilt.GOLD, 0.08)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
			GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.GOLD_HI, 3.0)
		elif blocked:
			GiltDraw.box(self, r, Color(BLOCKED_FILL, 0.92), BLOCKED_COL, 3.0, 2.0)
		else:
			GiltDraw.box(self, r, Color(Gilt.INK, Gilt.INK.a * a), Color(Gilt.LINE, Gilt.LINE.a * a), 3.0)
		var txt: String = String(PHASES[i][1]).to_upper()
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var x := r.position.x + (r.size.x - sz.x) / 2.0 + 0.75
		var base := r.position.y + (r.size.y - (font.get_ascent(fs) + font.get_descent(fs))) / 2.0 + font.get_ascent(fs)
		var col: Color = Gilt.GOLD_L if st == "current" else Color(Gilt.MUTED, a)
		if blocked:
			col = BLOCKED_TEXT
		draw_string(font, Vector2(x, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		if blocked:
			# The strike: one red bar through the label, from rim to rim.
			var sy := r.get_center().y
			draw_line(Vector2(r.position.x + 8.0, sy), Vector2(r.end.x - 8.0, sy), BLOCKED_COL, BLOCKED_STRIKE_PX, true)
	# The light travelling along the tiles' foot to the new phase.
	if _travel >= 0.0 and _travel < 1.0 and _from >= 0 and cur > _from:
		var x0 := _rect(_from).get_center().x
		var x1 := _rect(cur).get_center().x
		var p := Vector2(lerpf(x0, x1, _travel), size.y - 1.0)
		var fade := sin(_travel * PI)
		draw_circle(p, 8.0, Color(Gilt.GOLD_HI, 0.16 * fade), true, -1.0, true)
		draw_circle(p, 3.0, Color(Gilt.GOLD_HI, 0.55 * fade), true, -1.0, true)
		draw_circle(p, 1.5, Color(1, 1, 0.95, 0.95 * fade), true, -1.0, true)
