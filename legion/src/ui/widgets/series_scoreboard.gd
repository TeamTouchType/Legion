class_name SeriesScoreboard
extends Control
## The series at a glance, at the top of the in-game menu (GameMenu scales it to fit), on three lines: "BEST OF n",
## my name and the opponent's in their seat colours with a small "vs" between them, then one diamond per game (filled
## in the winner's colour, an empty pip for a game still to play; the game in play breathes). When a game is won its
## diamond grows in, with the series_point cue. Hidden in a single game (best of 1) and tutorials.
## It centres itself (at its scale) in its parent Control.
##
##     var sb := SeriesScoreboard.new()
##     sb.show_model(SeriesResults.model(view, me))       # no animation
##     sb.pop_point(0)                                    # seat 0's newest point pops in

## Emitted after it re-sized itself for a new series model (its holder refits it).
signal laid_out

const H := 84.0
const CAPTION_PX := 14
const CAPTION_BASE := 17.0
const NAME_PX := 22
const NAME_BASE := 48.0
const VS_PX := 13
## Room between a name and the "vs", and the clear space each side of the widest line.
const NAME_GAP := 12.0
const PAD := 15.0
## The room (px) a name is fitted into by default.
const NAME_MAX := 132.0
## The game diamonds' line (centre y), half-width (r; a diamond is 2.3 r across) and step.
const DOTS_Y := 69.0
const DOT_R := 5.8
const DOT_STEP := 24.0
## The gap from a diamond to the outline that breathes round the game in play.
const RING_GAP := 2.2
## A series of LONG_FROM games or more packs its diamonds closer (LONG_DOT_K of the step and radius), so their line
## stays no wider than the names' (the menu scales it no smaller).
const LONG_FROM := 8
const LONG_DOT_K := 0.86
## Seconds of the point pop.
const POP_TIME := 0.55

## The series shown (SeriesResults.model).
var m: Dictionary = {}
## Seconds clock (tests and frozen shots inject one).
var clock: Callable = func() -> float: return float(Time.get_ticks_msec()) / 1000.0
## The point being popped: its seat (-1: none) and progress 0..1 (tweened).
var pop_seat: int = -1
var pop_k: float = 1.0:
	set(v):
		pop_k = v
		queue_redraw()
## Points counted per seat (one held back by hold_point is counted once it has popped in).
var shown: Array = [0, 0]
## Identity of the series shown (a different series never animates).
var series_key: String = ""
## The room (px) each name is fitted into.
var name_max: float = NAME_MAX
var _breath: Control
var _pop_tw: Tween


func _init() -> void:
	name = "SeriesScoreboard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size = Vector2(320, 40)
	size = custom_minimum_size
	_breath = Control.new()
	_breath.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_breath.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_breath.draw.connect(_draw_breath)
	add_child(_breath, false, Node.INTERNAL_MODE_FRONT)


## Shows series `md` at once (no animation); `key` identifies the series.
func show_model(md: Dictionary, key: String = "") -> void:
	_kill_pop()
	m = md
	series_key = key
	shown = (md["scores"] as Array).duplicate()
	_relayout()


## Shows series `md` (same series as shown) with `seat`'s newest point not counted yet: pop_point counts it.
func hold_point(md: Dictionary, seat: int) -> void:
	m = md
	shown = (md["scores"] as Array).duplicate()
	shown[seat] = maxi(0, int(shown[seat]) - 1)
	_relayout()


## Pops `seat`'s newest point in (with the series_point cue): its diamond grows to size. Under reduce motion it simply
## appears.
func pop_point(seat: int) -> void:
	if m.is_empty():
		return
	_kill_pop()
	var full := (m["scores"] as Array).duplicate()
	Sfx.play("series_point")
	if UIStyle.reduce_motion or not is_inside_tree():
		shown = full
		queue_redraw()
		return
	shown = full.duplicate()
	shown[seat] = maxi(0, int(full[seat]) - 1)
	pop_seat = seat
	pop_k = 0.0
	_pop_tw = create_tween()
	_pop_tw.tween_property(self, "pop_k", 1.0, UIStyle.dur(POP_TIME)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pop_tw.tween_callback(func():
		pop_seat = -1
		shown = full
		queue_redraw())


## True while a point is popping in (tests).
func popping() -> bool:
	return pop_seat != -1


func _kill_pop() -> void:
	if _pop_tw != null and _pop_tw.is_valid():
		_pop_tw.kill()
	_pop_tw = null
	if pop_seat != -1 and not m.is_empty():
		shown = (m["scores"] as Array).duplicate()   # a pop cut short ends with its point shown
	pop_seat = -1
	pop_k = 1.0


## Sizes itself to the names and the series length, centred where it was. Symmetric about the "vs": the longer name
## decides both sides.
func _relayout() -> void:
	if m.is_empty():
		return
	var widest := 0.0
	for seat in 2:
		widest = maxf(widest, _text_w(name_font(), _shown_name(seat), NAME_PX))
	var cap_w := _text_w(_caption_font(), caption_text(), CAPTION_PX)
	var row := 2.0 * (widest + NAME_GAP + vs_width() / 2.0)
	custom_minimum_size = Vector2(ceilf(maxf(maxf(cap_w, row), dots_width(int(m["best_of"]))) + 2.0 * PAD), H)
	size = custom_minimum_size
	place()
	queue_redraw()
	_breath.queue_redraw()
	laid_out.emit()


## Centres itself (at its scale) in its parent.
func place() -> void:
	var p := get_parent() as Control
	if p == null:
		return
	position = ((p.size - size * scale) / 2.0).round()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED:
		var p := get_parent() as Control
		if p != null and not p.resized.is_connected(place):
			p.resized.connect(place)


func _process(_d: float) -> void:
	if is_visible_in_tree() and not m.is_empty() and int(m["current"]) >= 0 and not UIStyle.reduce_motion:
		_breath.queue_redraw()


## Centre of game `i`'s diamond.
func dot_pos(i: int) -> Vector2:
	var n: int = m.get("best_of", 3)
	var x0 := size.x / 2.0 - dot_step() * float(n - 1) / 2.0
	return Vector2(x0 + dot_step() * i, DOTS_Y)


## Width of the small "vs" between the names.
func vs_width() -> float:
	return _text_w(Gilt.label_font(1.0), "vs", VS_PX)


## The game diamonds' radius and spacing (closer in a long series).
func dot_r() -> float:
	return DOT_R * _long_k()


func dot_step() -> float:
	return DOT_STEP * _long_k()


func _long_k() -> float:
	return LONG_DOT_K if int(m.get("best_of", 3)) >= LONG_FROM else 1.0


## Width of the row of `n` game diamonds, the breathing outline included.
func dots_width(n: int) -> float:
	return dot_step() * float(n - 1) + 2.0 * (dot_r() + RING_GAP + 0.7)


## The names' font size.
func name_px() -> int:
	return NAME_PX


## The names' face: the narrow Cormorant italic in sentence case, so whole names fit.
func name_font() -> Font:
	return Gilt.label_font(1.0)


static func _caption_font() -> Font:
	return Gilt.label_font(3.0)


static func _text_w(f: Font, text: String, px: int) -> float:
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _shown_name(seat: int) -> String:
	return Gilt.fit_text(name_font(), String(m["names"][seat]), NAME_PX, name_max)


## Seat `seat`'s colour (the game's seat colours, gold / blue).
func seat_color(seat: int) -> Color:
	return SeriesResults.SEAT_COLORS[seat]


## The "BEST OF n" caption.
func caption_text() -> String:
	return "BEST OF %d" % int(m.get("best_of", 3))


## The box the game diamonds take, the breathing outline round the game in play included (local rect).
func dots_rect() -> Rect2:
	var n: int = m.get("best_of", 3)
	var r := dot_r() + RING_GAP + 0.7
	var a := dot_pos(0)
	var b := dot_pos(n - 1)
	return Rect2(a.x - r, DOTS_Y - r, b.x - a.x + 2.0 * r, 2.0 * r)


func _draw() -> void:
	if m.is_empty():
		return
	_draw_games()
	_draw_names()


## My name left of a small "vs", the opponent's right, in the italic label face, each in its seat colour (gold once the
## series is theirs).
func _draw_names() -> void:
	var f := name_font()
	var me: int = m["me"]
	var vw := vs_width()
	var half := vw / 2.0 + NAME_GAP
	var y := NAME_BASE
	draw_string(Gilt.label_font(1.0), Vector2(size.x / 2.0 - vw / 2.0, y - 2.0), "vs", HORIZONTAL_ALIGNMENT_LEFT, -1, VS_PX, Gilt.MUTED)
	for k in 2:
		var seat: int = me if k == 0 else 1 - me
		var nm := _shown_name(seat)
		var x := size.x / 2.0 - half - _text_w(f, nm, NAME_PX) if k == 0 else size.x / 2.0 + half
		var winner := bool(m["over"]) and int(m["winner"]) == seat
		draw_string(f, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, Gilt.GOLD_L if winner else seat_color(seat).lerp(Gilt.IVORY, 0.35))


## "BEST OF n" as an italic gold eyebrow, and one diamond per game.
func _draw_games() -> void:
	var cap := caption_text()
	var cw := _text_w(_caption_font(), cap, CAPTION_PX)
	draw_string(_caption_font(), Vector2(size.x / 2.0 - cw / 2.0 + 1.5, CAPTION_BASE), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_PX, Gilt.GOLD)
	var res: Array = m["results"]
	for i in int(m["best_of"]):
		var p := dot_pos(i)
		var d := dot_r() * 2.3
		if i < res.size():
			var k := clampf(pop_k * 1.6, 0.0, 1.0) if pop_seat != -1 and i == res.size() - 1 else 1.0
			var c := seat_color(int(res[i]))
			GiltDraw.diamond(self, p, d * k, d * k, 1.0, [c.lightened(0.45), c, c.darkened(0.45)])
		else:
			GiltDraw.empty_pip(self, p, d, 0.4 if bool(m["over"]) else 1.0)


# The outline breathing round the game in play's diamond (its own canvas item: only it redraws each frame).
func _draw_breath() -> void:
	if m.is_empty() or int(m["current"]) < 0:
		return
	var p := dot_pos(int(m["current"]))
	var k := 0.75 if UIStyle.reduce_motion else UIStyle.breathe(float(clock.call()), 0.35)
	var h := dot_r() * 1.15 + RING_GAP + 1.0
	var pts := PackedVector2Array([p + Vector2(0, -h), p + Vector2(h, 0), p + Vector2(0, h), p + Vector2(-h, 0), p + Vector2(0, -h)])
	_breath.draw_polyline(pts, Color(Gilt.GOLD_L, clampf(0.75 * k, 0.0, 1.0)), 1.2, true)
