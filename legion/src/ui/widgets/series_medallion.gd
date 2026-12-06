class_name SeriesMedallion
extends Control
## The series medallion of the sidebar between games (design review #49; Gilt 5 Dec 2026, the series
## pages' dial): a dark disc in a gold ring shading from pale gold to bronze, "BEST OF" in Cormorant
## italic over the length in Cinzel, and under it one gold diamond per game: filled in my colour for a
## game I won, in my opponent's for one they won, an empty diamond for a game still to play. The socket of
## the game about to be played breathes on the 2.4 s loop (one static bright rim under reduce
## motion). Display only: it reads what the series view already shows.
##
##     var med := SeriesMedallion.new()
##     med.setup(3, [0, 1], 2)    # best of 3; I won game 1, they won game 2; game 3 is next

## Coin radius, the socket radius and the distance between socket centres (px).
const COIN_R := 62.0
const SOCKET_R := 13.0
const SOCKET_STEP := 40.0
## Space between the coin and the sockets row, and the row's height.
const ROW_GAP := 22.0
const ROW_H := 30.0
## Q1 (owner, 6 Dec 2026: Best of 9 and 11): the row always fits the medallion's width. When SOCKET_STEP
## would not fit, the pitch shrinks and each socket with it (radius SOCKET_FIT x pitch), keeping EDGE px
## clear at each end, breathing ring included (BREATH_PAD beyond the socket).
const SOCKET_FIT := 0.42
const EDGE := 4.0
const BREATH_PAD := 3.0
const EMBER := Color("e8605a")

## Games in the series.
var best_of: int = 3
## Winner of each finished game from my side: 0 = I won, 1 = my opponent won.
var results: Array = []
## Index of the next game (its socket breathes); -1 for none (the series is over).
var current: int = -1
## L26: the gem colours [my games, my opponent's] (default: gold and ember); the sidebar passes the
## players' seat colours, as the top strip scoreboard and the lobby list use.
var colors: Array = []:
	set(v):
		colors = v
		queue_redraw()
## Seconds clock (tests and frozen shots inject one).
var clock: Callable = func() -> float: return float(Time.get_ticks_msec()) / 1000.0


var _breath: Breath


## The breathing rings of the next game's socket, on their own small canvas item: only they redraw
## every frame, not the whole coin (H7, 21 Oct). Drawn over the medallion, as the rings were.
class Breath extends Control:
	var m: SeriesMedallion

	func _init(owner_medallion: SeriesMedallion) -> void:
		m = owner_medallion
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(_d: float) -> void:
		if m.current >= 0 and is_visible_in_tree() and not UIStyle.reduce_motion:
			queue_redraw()

	func _draw() -> void:
		if m.current < 0 or m.current >= m.best_of or m.socket_state(m.current) != "next":
			return
		var p := m.socket_pos(m.current)
		var r := m.socket_r()
		var t := float(m.clock.call())
		var k := 0.75 if UIStyle.reduce_motion else 0.55 + 0.35 * (0.5 + 0.5 * sin(t / 2.4 * TAU))
		draw_circle(p, r + BREATH_PAD, Color(Gilt.GOLD_HI, 0.16 * k), true, -1.0, true)
		GiltDraw.diamond(self, p, r * 1.4, r * 1.4, 0.35 + 0.5 * k)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, COIN_R * 2.0 + 16.0 + ROW_GAP + ROW_H)
	_breath = Breath.new(self)
	add_child(_breath, false, Node.INTERNAL_MODE_BACK)


## Sets the series shown: `n` games, the finished `res` (0 mine, 1 theirs) and the next game `cur`.
func setup(n: int, res: Array, cur: int) -> SeriesMedallion:
	best_of = maxi(1, n)
	results = res.duplicate()
	current = cur
	tooltip_text = "Best of %d: first to %d wins the series" % [best_of, best_of / 2 + 1]
	mouse_filter = Control.MOUSE_FILTER_PASS
	queue_redraw()
	_breath.queue_redraw()
	return self


## The state of socket `i`: "won", "lost", "next" or "empty".
func socket_state(i: int) -> String:
	if i < results.size():
		return "won" if int(results[i]) == 0 else "lost"
	return "next" if i == current else "empty"


## Centre of socket `i` in the medallion's space.
func socket_pos(i: int) -> Vector2:
	var c := Vector2(size.x / 2.0, COIN_R + 8.0)
	var y := c.y + COIN_R + ROW_GAP + ROW_H / 2.0 - 6.0
	var step := socket_step()
	var x0 := size.x / 2.0 - step * float(best_of - 1) / 2.0
	return Vector2(x0 + step * i, y)


## Distance between socket centres: SOCKET_STEP, or less so the row (breathing ring included) fits the
## width. Before the medallion has a width it is SOCKET_STEP.
func socket_step() -> float:
	if best_of <= 1 or size.x <= 0.0:
		return SOCKET_STEP
	var room := size.x - 2.0 * EDGE
	var full := (room - 2.0 * (SOCKET_R + BREATH_PAD)) / float(best_of - 1)
	if full * SOCKET_FIT >= SOCKET_R:
		return minf(SOCKET_STEP, full)
	# Smaller sockets: room = step * (n - 1) + 2 * (SOCKET_FIT * step + BREATH_PAD).
	return (room - 2.0 * BREATH_PAD) / (float(best_of - 1) + 2.0 * SOCKET_FIT)


## Socket radius: SOCKET_R, smaller when the pitch had to shrink (Best of 9 and 11 in the sidebar).
func socket_r() -> float:
	return minf(SOCKET_R, SOCKET_FIT * socket_step()) if best_of > 1 else SOCKET_R


## The sockets row's box, breathing rings included (local rect; tests check it fits the width).
func sockets_rect() -> Rect2:
	var r := socket_r() + BREATH_PAD
	var a := socket_pos(0)
	var b := socket_pos(best_of - 1)
	return Rect2(a.x - r, a.y - r, b.x - a.x + 2.0 * r, 2.0 * r)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _breath != null:
		_breath.queue_redraw()


func _draw() -> void:
	_draw_coin(Vector2(size.x / 2.0, COIN_R + 8.0))
	var mine: Color = colors[0] if colors.size() == 2 else Gilt.GOLD
	var theirs: Color = colors[1] if colors.size() == 2 else EMBER
	var dark := Color("2a221a")
	var d := socket_r() * 1.4
	for i in best_of:
		var p := socket_pos(i)
		match socket_state(i):
			"won":
				GiltDraw.diamond(self, p, d, d, 1.0, [mine.lightened(0.4), mine, mine.darkened(0.4)])
			"lost":
				GiltDraw.diamond(self, p, d, d, 1.0, [theirs.lightened(0.3), theirs, theirs.darkened(0.45)])
			_:
				GiltDraw.diamond(self, p, d, d, 1.0, [dark, dark, dark], Gilt.GOLD_D)   # "next" breathes on Breath


## The dial: a dark disc in a 2 px gold ring (pale gold at the top shading to bronze), a faint inner ring,
## "BEST OF" in Cormorant italic and the length in Cinzel gold-light (the series pages' SeriesDial).
func _draw_coin(c: Vector2) -> void:
	var r := COIN_R
	for i in 5:
		draw_circle(c + Vector2(0, 3), r + 1.0 + i * 2.5, Color(0, 0, 0, 0.08), true, -1.0, true)
	draw_circle(c, r, Color(0.043, 0.035, 0.031, 0.94), true, -1.0, true)
	var n := 96
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		var col := Gilt.GOLD_L.lerp(Color("8a6230"), clampf((sin((a0 + a1) / 2.0) + 1.0) / 2.0, 0.0, 1.0))
		draw_arc(c, r - 1.0, a0, a1 + 0.002, 2, col, 2.0, true)
	draw_arc(c, r - 9.0, 0, TAU, 96, Color(0.788, 0.631, 0.369, 0.25), 1.0, true)
	var lf := Gilt.label_font(3.0)
	var lw := lf.get_string_size("BEST OF", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(lf, Vector2(c.x - lw / 2.0 + 1.5, c.y - 14.0), "BEST OF", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.MUTED)
	_shadowed(Gilt.heading_font(0.0, 700), str(best_of), c + Vector2(0, 28), 42, Gilt.GOLD_L)


## `text` centred on x = `at.x` with its baseline at `at.y`, over a hard 2 px dark shadow.
func _shadowed(f: Font, text: String, at: Vector2, px: int, col: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := Vector2(at.x - w / 2.0, at.y)
	draw_string(f, p + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.85))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
