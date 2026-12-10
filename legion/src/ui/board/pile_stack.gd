class_name PileStack
extends Control
## A card pile of the Gilt field (owner 5 Dec 2026; fieldlib `pileZ`; owner 7 Dec F2 / O1 / O14). The pile's
## zone is exactly a card (FieldGeo.CARD at the board's scale), so a card back fills it. Every pile (Draw,
## Extra, Spent, Exhaust) holding cards is a stack of backs as thick as its card count (stack_height: the top
## back rises STACK_PER_CARD px per card, up and a little right, to STACK_MAX px; the cards under it show as
## fine edges), its name on a small plate at the top card's foot (Cormorant italic capitals). The count sits
## in a round 40 px well on the top card and shows only while the pointer is over the pile (fades in and out,
## `hover` token). An empty pile is the zone's fill and line with its name plate. Clicking emits `pressed`
## when `clickable`. The number counts to a new value (`count` token) and the well pulses when it changes.

signal pressed(zone: String)

## O1: the rise (px at scale 1) of the top back per card under it, and the most it rises (the row gap).
const STACK_PER_CARD := 0.3
const STACK_MAX := 8.0
## Share of the rise that goes right (the stack leans a little, so its left and bottom edges show).
const STACK_LEAN := 0.5
## Kept for callers: the step (px) between drawn edges.
const LAYER_STEP := 1.0
## Base size of the zone the geometry is authored on: a card (F2).
const BACK := FieldGeo.CARD
const BACK_AT := Vector2.ZERO
const RADIUS := 5
const BACK_BASE_W := FieldGeo.CARD.x
## The count well: diameter 40 at the top card's centre.
const WELL_D := 40.0
const COUNT_FS := 17
## The name plate: 20 px tall, PLATE_INSET from the top card's sides, PLATE_FOOT above its foot.
const PLATE_H := 20.0
const PLATE_INSET := 7.0
const PLATE_FOOT := 8.0
const PLATE_FS := 10.5
## The edges of the cards under the top back, alternating (a gilt-edged deck seen from the side): the gilt
## edge (darker at the foot of the stack, brighter towards the top) and the dark seam between two cards.
const EDGE_GILT_LO := Color(0.42, 0.31, 0.16, 1.0)
const EDGE_GILT_HI := Color(0.78, 0.62, 0.36, 1.0)
const EDGE_SEAM := Color(0.10, 0.075, 0.05, 1.0)

## Pile zone id ("draw", "extra", "spent", "exhaust").
var zone: String = "draw"
## Name on the plate.
var title: String = "Deck"
var count: int = 0
## Clicks open the pile (my own piles only).
var clickable: bool = false
## Owner, 10 Dec 2026 b (#33): the back the pile's cards show ("" = the player's chosen back; the opponent's piles
## show the opponent's, GameBoardView.apply_cosmetics).
var back_id: String = "":
	set(v):
		if v != back_id:
			back_id = v
			queue_redraw()
## The pale blue "can act" glow (an Arcane / Spirit summon or a Fusion is available from it).
var ready_mark: bool = false
## Selected (the card's pulsing corner brackets alone, CardOverlays.selected_mark; B28: no border change) while
## this pile's list is open in the side panel.
var selected: bool = false
## The number shown (counts towards `count`).
var shown_count: float = 0.0:
	set(v):
		shown_count = v
		queue_redraw()
var _hover: bool = false
## O14: how much the count well shows, 0 (at rest) -> 1 (pointer over the pile).
var count_a: float = 0.0:
	set(v):
		count_a = v
		queue_redraw()
## Change pulse 1 -> 0.
var _pop: float = 0.0: set = _set_pop
var _pop_tw: Tween
var _count_tw: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # painted card backs (L31)
	set_process(false)   # only while the ready glow animates
	mouse_entered.connect(func() -> void: set_hovered(true))
	mouse_exited.connect(func() -> void: set_hovered(false))


## O14: the pointer entered (true) or left the pile: its count fades in or out (at once under reduce motion).
func set_hovered(on: bool) -> void:
	_hover = on
	var want := 1.0 if on else 0.0
	if UIStyle.reduce_motion or not is_inside_tree():
		count_a = want
		return
	var tw := UIStyle.restart_tween(self, "count_tw")
	UIStyle.tween_token(tw, self, "count_a", want, "hover" if on else "hover_out")


## Updates the count, clickability and ready glow; a changed count counts up or down on the medallion and
## pops it (the number jumps straight to the new value under reduce motion).
func set_pile(n: int, can_open: bool, is_ready: bool = false) -> void:
	if n == count and can_open == clickable and is_ready == ready_mark:
		return
	if n != count:
		if is_inside_tree() and not UIStyle.reduce_motion:
			if _pop_tw != null and _pop_tw.is_valid():
				_pop_tw.kill()
			_pop = 1.0
			_pop_tw = create_tween()
			_pop_tw.tween_property(self, "_pop", 0.0, UIStyle.dur(0.35)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			if _count_tw != null and _count_tw.is_valid():
				_count_tw.kill()
			_count_tw = create_tween()
			UIStyle.tween_token(_count_tw, self, "shown_count", float(n), "count")
		else:
			shown_count = float(n)
	count = n
	clickable = can_open
	ready_mark = is_ready
	_update_process()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	tooltip_text = ""   # N batch (owner, 16 Nov): no tooltip on pile hover
	queue_redraw()


## The number the medallion shows now (the count while it is still counting).
func displayed_count() -> int:
	return roundi(shown_count)


## Shows (or drops) the selected brackets while this pile's list is open in the side panel.
func set_selected(on: bool) -> void:
	if on == selected:
		return
	selected = on
	_update_process()
	queue_redraw()


## Redraw every frame only while something animates (the ready glow, the breathing brackets).
func _update_process() -> void:
	set_process((ready_mark or selected) and not UIStyle.reduce_motion)


func _notification(what: int) -> void:
	# Godot turns processing on at ready because _process exists, undoing _init's set_process(false):
	# without this every pile redrew its whole stack every frame (H7, 21 Oct).
	if what == NOTIFICATION_READY:
		_update_process()


func _process(_d: float) -> void:
	queue_redraw()


func _set_pop(v: float) -> void:
	_pop = v
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if clickable and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(zone)
		accept_event()


## Centre of the top card (where cards fly to/from).
func top_center() -> Vector2:
	return get_global_transform() * top_rect().get_center()


## Scale of the zone geometry for a pile `w` px wide (1 at a scale-1 card).
static func back_scale(w: float) -> float:
	return w / BACK_BASE_W


## O1: the rise (px at scale 1) of the top back of a pile of `n` cards: none for one card or none at all,
## STACK_PER_CARD per card under the top one, at most STACK_MAX.
static func stack_height(n: int) -> float:
	if n <= 1:
		return 0.0
	return minf(STACK_MAX, float(n - 1) * STACK_PER_CARD)


## Radius of the count well in a pile drawn in `card` (the zone rect).
static func medal_radius(card: Rect2) -> float:
	return WELL_D / 2.0 * back_scale(card.size.x)


## The zone rect.
func zone_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size)


## The top card's rect: the zone risen by the stack's height (O1), or the zone itself (empty, one card).
func top_rect() -> Rect2:
	var t := stack_height(count) * back_scale(size.x)
	return Rect2(Vector2(t * STACK_LEAN, -t), size)


## Local centre and radius of the count well: {"c": Vector2, "r": float}, on the top card's centre.
func medal_geometry() -> Dictionary:
	var k := back_scale(size.x)
	return {"c": top_rect().get_center(), "r": WELL_D / 2.0 * k}


## Local rect of the name plate at the foot of the top card.
func plate_rect() -> Rect2:
	var k := back_scale(size.x)
	var top := top_rect()
	return Rect2(top.position.x + PLATE_INSET * k, top.end.y - (PLATE_FOOT + PLATE_H) * k, top.size.x - 2.0 * PLATE_INSET * k, PLATE_H * k)


## Number of card edges drawn under the top back (one per px of rise; 0 for an empty or one-card pile).
func _layers() -> int:
	return ceili(stack_height(count) * back_scale(size.x) / LAYER_STEP - 0.001)


func _draw() -> void:
	var zr := zone_rect()
	var k := back_scale(size.x)
	GiltDraw.box(self, zr, FieldGeo.ZONE_FILL, Color.TRANSPARENT, FieldGeo.ZONE_R)
	if count <= 0:
		GiltDraw.box(self, zr, Color.TRANSPARENT, FieldGeo.ZONE_LINE.lerp(Color(Gilt.GOLD_HI, 0.8), 1.0 if (_hover and clickable) else 0.0), FieldGeo.ZONE_R)
	var top := top_rect()
	var trad := back_radius(top)
	if count > 0:
		# O1: the stack. Its shadow, the edges of the cards under the top back (bottom up), then the top back.
		GiltDraw.shadow(self, zr, Color(0, 0, 0, 0.6), 4.0 * k, 2.0 * k, trad)
		var n := _layers()
		var seg := GiltCardFace.corner_seg(trad)
		for i in n:
			var f := float(i) / float(maxi(n, 1))
			var r := Rect2(top.position * f, size)
			var gilt := EDGE_GILT_LO.lerp(EDGE_GILT_HI, f)
			draw_colored_polygon(CardGeometry.round_rect_pts(r, trad, seg), EDGE_SEAM if i % 2 == 1 else gilt)
		if CardBack.texture(back_id) != null:
			GiltCardFace.draw_back_in(self, top, trad, 0.6, back_id)
		else:
			GiltDraw.box(self, top, Color("0f0c0b"), Color(0.831, 0.686, 0.416, 0.6), trad)
		if _hover and clickable:
			draw_polyline(CardGeometry.closed(CardGeometry.round_rect_pts(top.grow(-0.75), maxf(0.5, trad - 0.75), GiltCardFace.corner_seg(trad))),
				Color(Gilt.GOLD_HI, 0.85), 1.5, true)
	# The card's own overlays (CardOverlays): the "can act" glow on the edge, the selection brackets outside it.
	var out := 0.0
	if ready_mark:
		CardOverlays.ready_glow(self, top, trad, 1.0, CardOverlays.ready_pulse())
		out = CardOverlays.ready_line(top)   # F1: the selection brackets sit outside the bolder can-act line
	if selected:
		CardOverlays.selected_mark(self, top, trad, k, out)
	_draw_plate()
	if count_a > 0.001:
		var mg := medal_geometry()
		medallion(self, mg["c"], mg["r"], displayed_count(), roundi(COUNT_FS * k), 1.0 + 0.16 * _pop, count <= 0, count_a)


## The corner radius of a back drawn in `r`: every card's (GiltCardFace.radius_for its width).
static func back_radius(r: Rect2) -> float:
	return GiltCardFace.radius_for(minf(r.size.x, r.size.y))


## The round count well of radius `r` centred on `c` with `num` at `fs` px, scaled by `k` (the change
## pulse), at opacity `a` (O14: it fades in on hover). `quiet` (an empty pile) uses the softer fill and line
## of fieldlib's empty pile.
static func medallion(ci: CanvasItem, c: Vector2, r: float, num: int, fs: int, k: float = 1.0, quiet: bool = false, a: float = 1.0) -> void:
	ci.draw_set_transform(c, 0.0, Vector2.ONE * k)
	var fill := Color(0.051, 0.043, 0.039, (0.6 if quiet else 0.9) * a)
	var line := Color(0.788, 0.631, 0.369, 0.4 * a) if quiet else Color(Gilt.GOLD_HI, Gilt.GOLD_HI.a * a)
	ci.draw_circle(Vector2.ZERO, r, fill, true, -1.0, true)
	ci.draw_arc(Vector2.ZERO, r - 0.75, 0.0, TAU, 48, line, 1.5, true)
	var font := Gilt.heading_font(2.0, 700)
	var txt := str(num)
	var f := fs
	while f > 9 and font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > r * 2.0 - 8.0:
		f -= 1
	var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f)
	var pos := Vector2(-tsz.x / 2.0 + 1.0, (font.get_ascent(f) - font.get_descent(f)) / 2.0)
	var ink: Color = Gilt.GOLD_L if num > 0 else Gilt.MUTED
	ci.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f, Color(ink, ink.a * a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The name plate at the zone's foot: a dark plate with a gold line and the name in Cormorant italic capitals.
func _draw_plate() -> void:
	var pr := plate_rect()
	GiltDraw.box(self, pr, Color(0.051, 0.043, 0.039, 0.95), Color(0.788, 0.631, 0.369, 0.5), 2.0)
	var k := back_scale(size.x)
	var fs := maxi(8, roundi(PLATE_FS * k))
	var f := Gilt.label_font(2.0)
	var txt := title.to_upper()
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := pr.position.y + (pr.size.y - (f.get_ascent(fs) + f.get_descent(fs))) / 2.0 + f.get_ascent(fs)
	draw_string(f, Vector2(pr.get_center().x - tw / 2.0 + 1.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gilt.PARCH)


## Dash segments [[a, b], ...] along the four edges of `r` (each edge starts on a dash).
static func dashed_rect(r: Rect2, dash: float, gap: float) -> Array:
	var out := []
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var ln := a.distance_to(b)
		var d := (b - a) / maxf(ln, 0.001)
		var x := 0.0
		while x < ln:
			out.append([a + d * x, a + d * minf(x + dash, ln)])
			x += dash + gap
	return out
