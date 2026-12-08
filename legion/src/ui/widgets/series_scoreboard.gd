class_name SeriesScoreboard
extends Control
## L26 (owner, 5 Nov): the series at a glance during a series game. M4 (owner, 9 Nov): it lives at
## the top of the in-game menu (GameMenu scales it to fit), no longer in the top strip, where it hid
## the opponent's hand. A dark leather plaque with each player's name and their wins as
## faceted gems in their seat colour (empty sockets for the wins still needed), my side on the left,
## and in the middle a raised cartouche with "BEST OF n" over one dot per game (the winner's colour;
## the game in play breathing). The leader's gems sit in a small gold laurel; the series winner's
## shine. When a game is won its gem pops into its socket with a burst and the series_point cue.
## No hover card (owner, 8 Dec 2026: the full SeriesResults tooltip was unnecessary). Hidden in a single game
## (best of 1) and tutorials.
## It centres itself (at its scale) in its parent Control.
##
##     var sb := SeriesScoreboard.new()
##     sb.show_model(SeriesResults.model(view, me))       # no animation
##     sb.pop_point(0)                                    # seat 0's newest point pops in

## Plaque height, the name room per side, the gem size and step, the cartouche (px).
## Final review #11: the plaque is 40 px (2 px clear of the 44 px top strip on each side) and the
## cartouche sizes itself to its caption and dots (CART_MIN_W at least, CART_PAD each side), so
## "BEST OF n" and the game dots no longer crowd each other or its rim.
const H := 40.0
const NAME_MAX := 132.0
const NAME_PX := 14
const GEM_R := 8.5
const GEM_STEP := 21.0
const CART_MIN_W := 112.0
const CART_PAD := 15.0
const DOT_R := 3.8
const DOT_STEP := 12.0
## The cartouche's top inset in the plaque, its caption size and baseline, the dots' centre line, and
## the gap from a dot to the ring that breathes round the game in play.
const CART_TOP := 2.0
const CAPTION_PX := 12
const CAPTION_BASE := 16.0
const DOT_Y := 27.0
const RING_GAP := 2.2
## Extra space between the caption's letters (px): Cinzel's capitals read apart at this size.
const CAPTION_TRACKING := 1
## Ink height of Cinzel's capitals as a share of the font size (the caption is all capitals;
## measured on a 4K capture).
const CAP_K := 0.8
const PAD := 12.0
## Room between the outermost gem (and its laurel) and the name.
const NAME_GAP := 14.0
## Room between the cartouche and the innermost gem.
const CART_GAP := 10.0
## The point pop: seconds, and how far it overshoots.
const POP_TIME := 0.55
const POP_OVERSHOOT := 1.45

## M batch (owner, 10 Nov), compact mode (the in-game menu): no plaque, gems, sockets or laurel; the names in
## their seat colours (gold / blue, as in chat and the lobby list) and each won game's diamond filled in its
## winner's colour. Owner, 8 Dec 2026: a bit bigger, on three lines: "BEST OF n", then [my name] vs [their
## name] (larger, a small "vs" between), then the game diamonds on their own line, larger and further apart.
const COMPACT_H := 84.0
const COMPACT_CAPTION_PX := 14
const COMPACT_CAPTION_BASE := 17.0
const COMPACT_NAME_PX := 22
const COMPACT_NAME_BASE := 48.0
const COMPACT_VS_PX := 13
## Room between a name and the "vs".
const COMPACT_NAME_GAP := 12.0
## The game diamonds' line (centre y), half-width (r; a diamond is 2.3 r across) and step.
const COMPACT_DOTS_Y := 69.0
const COMPACT_DOT_R := 5.8
const COMPACT_DOT_STEP := 24.0
## Q1 (owner, 6 Dec 2026: Best of 9 and 11): in compact mode (the in-game menu) a series of LONG_FROM
## games or more packs its dots closer (LONG_DOT_K of the step and radius), so the diamonds' line stays no
## wider than the names' (the menu scales it no smaller).
const LONG_FROM := 8
const LONG_DOT_K := 0.86

## Emitted after the plaque re-sized itself for a new series model (its holder refits it).
signal laid_out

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
## Points shown per seat (a point counted in `m` but not yet popped in is drawn as a socket).
var shown: Array = [0, 0]
## Identity of the series shown (a different series never animates).
var series_key: String = ""
## The room (px) each name is fitted into (M4: the menu gives it less than NAME_MAX).
var name_max: float = NAME_MAX
## M batch: draw only the cartouche with names beside the dots (the in-game menu). Set before the first
## show_model.
var compact: bool = false
var _breath: Control
var _pop_tw: Tween
var _name_w: Array = [0.0, 0.0]
## The cartouche's width for the series shown (see CART_MIN_W).
var cart_w: float = CART_MIN_W
static var _caption_font: FontVariation


func _init() -> void:
	name = "SeriesScoreboard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # owner, 8 Dec 2026: no hover card
	visible = false
	custom_minimum_size = Vector2(320, H)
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


## Shows series `md` (same series as shown) holding back `seat`'s newest point, which pop_point
## then fills in.
func hold_point(md: Dictionary, seat: int) -> void:
	m = md
	shown = (md["scores"] as Array).duplicate()
	shown[seat] = maxi(0, int(shown[seat]) - 1)
	_relayout()


## Pops `seat`'s newest point into its socket (with the series_point cue): it swells past its size
## with a ring of light in the seat's colour and settles. Under reduce motion it simply appears.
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
	# The popping gem is drawn in the socket after the points already shown.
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


## Sizes the plaque to the names and the series length, centred where it was.
func _relayout() -> void:
	if m.is_empty():
		return
	var f := name_font()
	var me: int = m["me"]
	var npx := name_px()
	for k in 2:
		var seat: int = me if k == 0 else 1 - me
		var nm := SeriesResults._fit(f, name_text(seat), name_room(), npx)
		_name_w[k] = f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, npx).x
	var cap_w := caption_font().get_string_size(caption_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_PX).x
	var dots_w := dots_width(int(m["best_of"]))
	var w := 0.0
	var h := H
	if compact:
		# Symmetric about the "vs": the longer name decides both sides; the caption and the diamonds have
		# lines of their own.
		cap_w = Gilt.label_font(3.0).get_string_size(caption_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_CAPTION_PX).x
		var row := 2.0 * (maxf(_name_w[0], _name_w[1]) + COMPACT_NAME_GAP + vs_width() / 2.0)
		cart_w = ceilf(maxf(maxf(cap_w, row), dots_w) + 2.0 * CART_PAD)
		w = cart_w
		h = COMPACT_H
	else:
		cart_w = ceilf(maxf(CART_MIN_W, maxf(cap_w, dots_w) + 2.0 * CART_PAD))
		var side := maxf(_name_w[0], _name_w[1]) + NAME_GAP + GEM_STEP * float(int(m["need"])) + 8.0 + (CART_GAP - 8.0)
		w = ceilf(2.0 * (PAD + side) + cart_w)
	custom_minimum_size = Vector2(w, h)
	size = custom_minimum_size
	place()
	queue_redraw()
	_breath.queue_redraw()
	laid_out.emit()


## Centres the plaque (at its scale) in its parent.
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


## Centre of the cartouche's dot for game `i`.
func dot_pos(i: int) -> Vector2:
	var n: int = m.get("best_of", 3)
	var x0 := size.x / 2.0 - dot_step() * float(n - 1) / 2.0
	return Vector2(x0 + dot_step() * i, dots_y())


## The game dots' centre line.
func dots_y() -> float:
	return COMPACT_DOTS_Y if compact else DOT_Y


## Width of the small "vs" between the names (compact mode).
func vs_width() -> float:
	return Gilt.label_font(1.0).get_string_size("vs", HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_VS_PX).x


## The game dots' radius and spacing (larger in compact mode; closer in a long series).
func dot_r() -> float:
	return (COMPACT_DOT_R if compact else DOT_R) * _long_k()


func dot_step() -> float:
	return (COMPACT_DOT_STEP if compact else DOT_STEP) * _long_k()


## The compact row packs a long series closer; the full plaque keeps its dot size (it grows instead).
func _long_k() -> float:
	return LONG_DOT_K if compact and int(m.get("best_of", 3)) >= LONG_FROM else 1.0


## Width of the row of `n` game dots, the breathing ring included, at this series' dot size.
func dots_width(n: int) -> float:
	return dot_step() * float(n - 1) + 2.0 * (dot_r() + RING_GAP + 0.7)


## The room each name is fitted into (the diamonds have their own line in compact mode, so a long series
## takes no room from the names).
func name_room() -> float:
	return name_max


## The names' font size.
func name_px() -> int:
	return COMPACT_NAME_PX if compact else NAME_PX


## The names' face: Cinzel capitals on the plaque; in compact mode (the in-game menu, Gilt redesign
## 5 Dec 2026) the narrower Cormorant italic in sentence case, so whole names fit beside the dots.
func name_font() -> Font:
	return Gilt.label_font(1.0) if compact else Gilt.heading_font(1.5)


func name_text(seat: int) -> String:
	var nm := String(m["names"][seat])
	return nm if compact else nm.to_upper()


## Seat `seat`'s colour on this plaque (the game's seat colours, gold / blue).
func seat_color(seat: int) -> Color:
	return SeriesResults.SEAT_COLORS[seat]


## The raised middle cartouche (local rect; the whole plaque in compact mode).
func cartouche_rect() -> Rect2:
	if compact:
		return Rect2(Vector2.ZERO, size)
	return Rect2(size.x / 2.0 - cart_w / 2.0, CART_TOP, cart_w, H - 2.0 * CART_TOP)


## The "BEST OF n" caption.
func caption_text() -> String:
	return "BEST OF %d" % int(m.get("best_of", 3))


## The caption's ink box (local rect): its width at CAPTION_PX and the capitals' height over the
## baseline.
func caption_rect() -> Rect2:
	var w := caption_font().get_string_size(caption_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_PX).x
	var cap := CAP_K * float(CAPTION_PX)
	return Rect2(size.x / 2.0 - w / 2.0, CAPTION_BASE - cap, w, cap)


## The caption's font: the display face, bold, tracked out by CAPTION_TRACKING.
func caption_font() -> Font:
	if _caption_font == null:
		# A copy of the bold display variation (a FontVariation over it would drop its weight axis).
		var base := Gilt.heading_font(1.5)
		_caption_font = (base as FontVariation).duplicate() if base is FontVariation else FontVariation.new()
		if not (base is FontVariation):
			_caption_font.base_font = base
		_caption_font.spacing_glyph = CAPTION_TRACKING
	return _caption_font


## The box the game dots take, the breathing ring round the game in play included (local rect).
func dots_rect() -> Rect2:
	var n: int = m.get("best_of", 3)
	var r := dot_r() + RING_GAP + 0.7
	var a := dot_pos(0)
	var b := dot_pos(n - 1)
	return Rect2(a.x - r, dots_y() - r, b.x - a.x + 2.0 * r, 2.0 * r)


## Centre of gem `i` (0 nearest the cartouche) of the side `left` or right.
func gem_pos(left: bool, i: int) -> Vector2:
	var cx := size.x / 2.0
	var inner := cart_w / 2.0 + CART_GAP + GEM_R
	return Vector2(cx + (-1.0 if left else 1.0) * (inner + GEM_STEP * i), H / 2.0)


func _draw() -> void:
	if m.is_empty():
		return
	if compact:
		_draw_compact()
		_draw_compact_names()
		return
	var r := Rect2(Vector2.ZERO, size)
	# The plaque: a drop shadow, dark leather, a gold hairline rim with a lit top edge.
	var sh := UIStyle.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 10)
	sh.shadow_color = Color(0, 0, 0, 0.45)
	sh.shadow_size = 6
	sh.shadow_offset = Vector2(0, 2)
	draw_style_box(sh, r)
	var plate := UIStyle.flat(Gilt.MODAL_FILL, Gilt.LINE, 1, 4)
	draw_style_box(plate, r)
	draw_line(Vector2(12, 1.5), Vector2(size.x - 12, 1.5), Color(Gilt.GOLD_L, 0.18), 1.0)
	var me: int = m["me"]
	var lead: int = int(m["winner"]) if bool(m["over"]) else int(m["leader"])
	for k in 2:
		var seat: int = me if k == 0 else 1 - me
		_draw_side(seat, k == 0, lead == seat)
	_draw_cartouche()


## One side: the wins as gems from the cartouche outward (the leader's in a laurel), then the name.
func _draw_side(seat: int, left: bool, leading: bool) -> void:
	var col: Color = SeriesResults.SEAT_COLORS[seat]
	var need: int = m["need"]
	var have: int = int(shown[seat])
	var dir := -1.0 if left else 1.0
	if leading and (have > 0 or pop_seat == seat):
		# A laurel wreath around the leader's gems (brighter once the series is won).
		var a := gem_pos(left, 0)
		var b := gem_pos(left, need - 1)
		var mid := (a + b) / 2.0
		var rx := absf(b.x - a.x) / 2.0 + GEM_R + 5.0
		var gold := Color(Gilt.GOLD_L, 0.95 if bool(m["over"]) else 0.7)
		for sd in [-1.0, 1.0]:
			SeriesResults.Laurel.draw_half(self, mid + Vector2(0, 1), rx, H / 2.0 - 5.0, sd, gold, 4 + need)
	for i in need:
		var p := gem_pos(left, i)
		if i < have:
			SeriesResults.win_pip(self, p, GEM_R, col)
		elif i == have and pop_seat == seat:
			_draw_pop(p, col)
		else:
			SeriesResults.empty_pip(self, p, GEM_R)
	var f := Gilt.heading_font(1.5)
	var nm := SeriesResults._fit(f, String(m["names"][seat]).to_upper(), name_max, NAME_PX)
	var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX).x
	var edge := gem_pos(left, need - 1).x + dir * (GEM_R + NAME_GAP)
	var x := edge - nw if left else edge
	var y := H / 2.0 + 5.0
	var winner := bool(m["over"]) and int(m["winner"]) == seat
	draw_string(f, Vector2(x, y + 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, Color(0, 0, 0, 0.85))
	draw_string(f, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, Gilt.GOLD_L if winner else col.lightened(0.4))


## Compact mode (Gilt): my name left of a small "vs", the opponent's right, in the italic label face, each in
## its seat colour (gold once the series is theirs).
func _draw_compact_names() -> void:
	var f := name_font()
	var me: int = m["me"]
	var vw := vs_width()
	var half := vw / 2.0 + COMPACT_NAME_GAP
	var y := COMPACT_NAME_BASE
	draw_string(Gilt.label_font(1.0), Vector2(size.x / 2.0 - vw / 2.0, y - 2.0), "vs", HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_VS_PX, Gilt.MUTED)
	for k in 2:
		var seat: int = me if k == 0 else 1 - me
		var nm := SeriesResults._fit(f, name_text(seat), name_room(), COMPACT_NAME_PX)
		var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_NAME_PX).x
		var x := size.x / 2.0 - half - nw if k == 0 else size.x / 2.0 + half
		var winner := bool(m["over"]) and int(m["winner"]) == seat
		draw_string(f, Vector2(x, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_NAME_PX, Gilt.GOLD_L if winner else seat_color(seat).lerp(Gilt.IVORY, 0.35))


## Compact mode (Gilt): no box; "BEST OF n" as an italic gold eyebrow over one diamond per game (filled in
## the winner's seat colour, an empty pip for a game still to play).
func _draw_compact() -> void:
	var cap := caption_text()
	var lf := Gilt.label_font(3.0)
	var cw := lf.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_CAPTION_PX).x
	draw_string(lf, Vector2(size.x / 2.0 - cw / 2.0 + 1.5, COMPACT_CAPTION_BASE), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_CAPTION_PX, Gilt.GOLD)
	var res: Array = m["results"]
	var dark := Color("2a221a")
	for i in int(m["best_of"]):
		var p := dot_pos(i)
		var d := dot_r() * 2.3
		var popping_this := pop_seat != -1 and i == res.size() - 1
		if i < res.size():
			var c: Color = seat_color(int(res[i]))
			var k := clampf(pop_k * 1.6, 0.0, 1.0) if popping_this else 1.0
			GiltDraw.diamond(self, p, d * k, d * k, 1.0, [c.lightened(0.45), c, c.darkened(0.45)])
		else:
			GiltDraw.diamond(self, p, d, d, 0.4 if bool(m["over"]) else 1.0, [dark, dark, dark], Gilt.GOLD_D)


## The popping gem: it swells past its size and settles, with a ring of light spreading and fading.
func _draw_pop(p: Vector2, col: Color) -> void:
	SeriesResults.empty_pip(self, p, GEM_R)
	var t := pop_k
	var s := 0.0
	if t < 0.6:
		s = POP_OVERSHOOT * ease(t / 0.6, 0.4)
	else:
		s = lerpf(POP_OVERSHOOT, 1.0, ease((t - 0.6) / 0.4, 0.5))
	if t > 0.0:
		SeriesResults.win_pip(self, p, GEM_R * s, Color(col, clampf(t * 3.0, 0.0, 1.0)))
	var ring := GEM_R + 4.0 + 18.0 * t
	draw_arc(p, ring, 0.0, TAU, 36, Color(col.lightened(0.4), 0.8 * (1.0 - t)), 2.5 * (1.0 - t) + 0.5, true)
	draw_circle(p, GEM_R * 2.2 * (1.0 - t * 0.5), Color(1, 1, 1, 0.22 * (1.0 - t)), true, -1.0, true)


## The raised middle cartouche: "BEST OF n" over one dot per game.
func _draw_cartouche() -> void:
	var cx := size.x / 2.0
	var cr := cartouche_rect()
	var box := UIStyle.flat(Color("1c150d"), Color(Gilt.GOLD_HI, 0.85), 1, 3)
	box.shadow_color = Color(Gilt.GOLD, 0.12)
	box.shadow_size = 3
	draw_style_box(box, cr)
	draw_line(cr.position + Vector2(8, 1.5), Vector2(cr.end.x - 8, cr.position.y + 1.5), Color(Gilt.GOLD_L, 0.3), 1.0)
	SeriesResults.Txt.centred(self, caption_font(), caption_text(), Vector2(cx, CAPTION_BASE), CAPTION_PX, Gilt.GOLD_L)
	var res: Array = m["results"]
	for i in int(m["best_of"]):
		var p := dot_pos(i)
		var dr := dot_r()
		var popping_this := pop_seat != -1 and i == res.size() - 1
		if i < res.size() and not popping_this:
			var c: Color = seat_color(int(res[i]))
			draw_circle(p, dr + 1.0, Color(0, 0, 0, 0.6), true, -1.0, true)
			draw_circle(p, dr, c, true, -1.0, true)
			draw_circle(p + Vector2(-0.9, -1.0), 1.0, Color(1, 1, 1, 0.6), true, -1.0, true)
		elif popping_this:
			var c2: Color = seat_color(int(res[i]))
			draw_circle(p, dr + 1.0, Color(0, 0, 0, 0.6), true, -1.0, true)
			draw_circle(p, dr * clampf(pop_k * 1.6, 0.0, 1.0), c2, true, -1.0, true)
		else:
			var dim := bool(m["over"])
			draw_circle(p, dr, Color(0.05, 0.04, 0.03), true, -1.0, true)
			draw_arc(p, dr, 0.0, TAU, 16, Color(Gilt.GOLD_D, 0.4 if dim else 0.8), 1.0, true)


# The game in play's dot breathes (its own canvas item, H7).
func _draw_breath() -> void:
	if m.is_empty() or int(m["current"]) < 0:
		return
	var p := dot_pos(int(m["current"]))
	var k := 0.75 if UIStyle.reduce_motion else UIStyle.breathe(float(clock.call()), 0.35)
	var col := Color(Gilt.GOLD_L, clampf(0.75 * k, 0.0, 1.0))
	if compact:
		# A diamond outline round the game in play's diamond (Gilt).
		var h := dot_r() * 1.15 + RING_GAP + 1.0
		var pts := PackedVector2Array([p + Vector2(0, -h), p + Vector2(h, 0), p + Vector2(0, h), p + Vector2(-h, 0), p + Vector2(0, -h)])
		_breath.draw_polyline(pts, col, 1.2, true)
		return
	_breath.draw_arc(p, dot_r() + RING_GAP, 0.0, TAU, 20, col, 1.4, true)
