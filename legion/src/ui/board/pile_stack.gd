class_name PileStack
extends Control
## A card pile of the Gilt field (owner 5 Dec 2026; fieldlib `pileZ`), drawn in its 98 x 134 zone: the
## zone (the empty-zone fill and line), for the Draw and Extra piles a short stack of card backs (88 x 122,
## up to three, each 1.5 px up and right of the one under it), the count in a round 40 px well (gold line,
## brighter over a stack) at the zone's centre, and the pile's name on a small plate at its foot (Cormorant
## italic capitals). Spent and Exhaust show no backs (their cards lie face up). Clicking emits `pressed`
## when `clickable`. The number counts to a new value (`count` token) and the well pulses when it changes.

signal pressed(zone: String)

## Most backs drawn, and the step (px) between them.
const MAX_LAYERS := 3
const LAYER_STEP := 1.5
## Cards one drawn back stands for.
const CARDS_PER_LAYER := 1.0
## The back card (88 x 122 at 4, 6 in the zone). Its corner is every card's (GiltCardFace.radius_for, owner
## 6 Dec 2026: cards rounded everywhere); RADIUS is the one at the authored size, kept for older callers.
const BACK := Vector2(88, 122)
const BACK_AT := Vector2(4, 6)
const RADIUS := 5
## Base width of the zone the geometry is authored on (a side zone).
const BACK_BASE_W := 98.0
## The count well: diameter 40 at (29, 40) on the 98 x 134 zone.
const WELL_D := 40.0
const WELL_AT := Vector2(29, 40)
const COUNT_FS := 17
## The name plate: 80 x 20 at (9, 106).
const PLATE_H := 20.0
const PLATE_W := 80.0
const PLATE_AT := Vector2(9, 106)
const PLATE_INSET := 9.0
const PLATE_FS := 10.5
## Zones whose stack shows card backs.
const BACK_ZONES := ["draw", "extra"]

## Pile zone id ("draw", "extra", "spent", "exhaust").
var zone: String = "draw"
## Name on the plate.
var title: String = "Deck"
var count: int = 0
## Clicks open the pile (my own piles only).
var clickable: bool = false
## The pale blue "can act" glow (an Arcane / Spirit summon or a Fusion is available from it).
var ready_mark: bool = false
## Selected (the card's thin pale-gold halo and brackets, CardOverlays.selected_mark) while this pile's list is
## open in the side panel.
var selected: bool = false
## The number shown (counts towards `count`).
var shown_count: float = 0.0:
	set(v):
		shown_count = v
		queue_redraw()
var _hover: bool = false
## Change pulse 1 -> 0.
var _pop: float = 0.0: set = _set_pop
var _pop_tw: Tween
var _count_tw: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # painted card backs (L31)
	set_process(false)   # only while the ready glow animates
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())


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


## Scale of the zone geometry for a pile `w` px wide.
static func back_scale(w: float) -> float:
	return w / BACK_BASE_W


## Radius of the count well in a pile drawn in `card` (the zone rect).
static func medal_radius(card: Rect2) -> float:
	return WELL_D / 2.0 * back_scale(card.size.x)


## The zone rect.
func zone_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size)


## The top card's rect: the topmost back of a stack, or the zone itself (no backs).
func top_rect() -> Rect2:
	var n := _layers()
	var k := back_scale(size.x)
	if n <= 0:
		return zone_rect()
	var i := float(n - 1)
	return Rect2((BACK_AT + Vector2(i * LAYER_STEP, -i * LAYER_STEP)) * k, BACK * k)


## Local centre and radius of the count well: {"c": Vector2, "r": float}. Always the zone's own place
## (WELL_AT), full or empty.
func medal_geometry() -> Dictionary:
	var k := back_scale(size.x)
	var r := WELL_D / 2.0 * k
	return {"c": WELL_AT * k + Vector2(r, r), "r": r}


## Local rect of the name plate at the foot of the zone.
func plate_rect() -> Rect2:
	var k := back_scale(size.x)
	return Rect2(PLATE_AT * k, Vector2(PLATE_W, PLATE_H) * k)


## Number of backs drawn for the current count (0: none; Spent and Exhaust never show backs).
func _layers() -> int:
	if count <= 0 or not (zone in BACK_ZONES):
		return 0
	return clampi(count, 1, MAX_LAYERS)


func _draw() -> void:
	var zr := zone_rect()
	var k := back_scale(size.x)
	GiltDraw.box(self, zr, FieldGeo.ZONE_FILL, Color.TRANSPARENT, FieldGeo.ZONE_R)
	GiltDraw.box(self, zr, Color.TRANSPARENT, FieldGeo.ZONE_LINE.lerp(Color(Gilt.GOLD_HI, 0.8), 1.0 if (_hover and clickable) else 0.0), FieldGeo.ZONE_R)
	var n := _layers()
	var t := CardBack.texture()
	for i in range(n - 1, -1, -1):
		var j := float(n - 1 - i)
		var r := Rect2((BACK_AT + Vector2(j * LAYER_STEP, -j * LAYER_STEP)) * k, BACK * k)
		var rad := back_radius(r)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.6), 4.0, 2.0, rad)
		if t != null:
			GiltCardFace.draw_back_in(self, r, rad)
		else:
			GiltDraw.box(self, r, Color("0f0c0b"), Color(0.831, 0.686, 0.416, 0.6), rad)
	var top := top_rect()
	var trad := back_radius(top)
	# The card's own overlays (CardOverlays): the thin "can act" halo on the edge, a selection outside it.
	var out := 0.0
	if ready_mark:
		CardOverlays.ready_glow(self, top, trad, 1.0, CardOverlays.ready_pulse())
		out = CardOverlays.halo_line(top)
	if selected:
		CardOverlays.selected_mark(self, top, trad, k, out)
	var mg := medal_geometry()
	medallion(self, mg["c"], mg["r"], displayed_count(), roundi(COUNT_FS * k), 1.0 + 0.16 * _pop, n == 0)
	_draw_plate()


## The corner radius of a back drawn in `r`: every card's (GiltCardFace.radius_for its width).
static func back_radius(r: Rect2) -> float:
	return GiltCardFace.radius_for(minf(r.size.x, r.size.y))


## The round count well of radius `r` centred on `c` with `num` at `fs` px, scaled by `k` (the change
## pulse). `quiet` (no backs under it) uses the softer fill and line of fieldlib's empty pile.
static func medallion(ci: CanvasItem, c: Vector2, r: float, num: int, fs: int, k: float = 1.0, quiet: bool = false) -> void:
	ci.draw_set_transform(c, 0.0, Vector2.ONE * k)
	var fill := Color(0.051, 0.043, 0.039, 0.6 if quiet else 0.9)
	var line := Color(0.788, 0.631, 0.369, 0.4) if quiet else Gilt.GOLD_HI
	ci.draw_circle(Vector2.ZERO, r, fill, true, -1.0, true)
	ci.draw_arc(Vector2.ZERO, r - 0.75, 0.0, TAU, 48, line, 1.5, true)
	var font := Gilt.heading_font(2.0, 700)
	var txt := str(num)
	var f := fs
	while f > 9 and font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > r * 2.0 - 8.0:
		f -= 1
	var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f)
	var pos := Vector2(-tsz.x / 2.0 + 1.0, (font.get_ascent(f) - font.get_descent(f)) / 2.0)
	ci.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f, Gilt.GOLD_L if num > 0 else Gilt.MUTED)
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
