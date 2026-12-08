class_name DraftSlots
extends Control
## The draft's progress as card slots (design review #59): one engraved card outline per pick,
## four to a row. J29 (owner, 22 Oct): a slot already picked holds the drafted card itself (a small
## card face, the same CardWidget as the duel's pile rows) with the duel's formatted card tooltip on
## hover; the next slot breathes, the rest stay engraved in the leather. A pick given only by its
## kind ("unit", "spell", ...) is drawn as a small card in its kind colour instead.
##
##     var s := DraftSlots.new()
##     s.setup(12, [card_view_a, card_view_b])     # 12 picks, two made (MatchView.def_view)

## Slot size (the Gilt card's 2:3, 56 x 84), gaps and columns (px). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (56 x 79.25, 764:1080, before).
const SLOT := Vector2(56, 84)


## Corner radius of a slot: every card's at this size (owner, 6 Dec 2026: cards rounded everywhere).
static func slot_radius() -> float:
	return GiltCardFace.radius_for(SLOT.x)
const GAP := Vector2(10, 10)
const COLS := 4
## J29: seconds of the newest card's arrival (a lift into its slot); none under reduce motion.
const ARRIVE := 0.28

## Picks in the whole draft.
var total: int = 20
## The kind ("unit", "spell", ...) of each pick made so far, in order.
var kinds: Array = []
## J29: the card view of each pick made so far ({} for a pick given only by its kind).
var views: Array = []
## Seconds clock (tests and frozen shots inject one).
var clock: Callable = func() -> float: return float(Time.get_ticks_msec()) / 1000.0
## J29: the card widgets in the filled slots, in pick order (null where a pick has no view).
var cards: Array = []
## J31 (performance): the next slot's breathing gold ring is drawn on this internal layer (over the
## grid, under the card widgets), so each frame repaints one ring, not every slot. The ring touches
## only its own slot's rim, which the grid draws first either way: the pixels are the same.
var _ring_layer: Control
var _ring_sb: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_place_cards)
	_ring_layer = Control.new()
	_ring_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring_layer.draw.connect(_draw_ring)
	add_child(_ring_layer, false, Node.INTERNAL_MODE_FRONT)


## Sets the draft shown: `n` picks in all, `picked` those made, each a card view (Dictionary) or
## a kind (String). With `arrive_last` the newest card lifts into its slot.
func setup(n: int, picked: Array, arrive_last: bool = false) -> DraftSlots:
	total = maxi(n, picked.size())
	kinds = []
	views = []
	for c in picked:
		if c is Dictionary:
			kinds.append(String(c.get("category", "unit")))
			views.append(c)
		else:
			kinds.append(String(c))
			views.append({})
	var rows := ceili(float(total) / COLS)
	custom_minimum_size = Vector2(COLS * SLOT.x + (COLS - 1) * GAP.x, rows * SLOT.y + maxi(rows - 1, 0) * GAP.y + 8.0)
	_build_cards(arrive_last)
	queue_redraw()
	_ring_layer.queue_redraw()
	return self


## Top-left of slot `i` (the grid is centred in the control's width).
func slot_pos(i: int) -> Vector2:
	var w := COLS * SLOT.x + (COLS - 1) * GAP.x
	var x0 := floorf((size.x - w) / 2.0)
	return Vector2(x0 + (i % COLS) * (SLOT.x + GAP.x), 4.0 + floorf(float(i) / COLS) * (SLOT.y + GAP.y))


## J29: one small face-up card per pick with a view, with the duel's coloured tooltip.
func _build_cards(arrive_last: bool) -> void:
	for c in cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	cards = []
	for i in views.size():
		var v: Dictionary = views[i]
		if v.is_empty():
			cards.append(null)
			continue
		var w := CardWidget.new()
		w.name = "Pick%d" % i
		w.setup(GamePromptBanner.pane_view(v), "mini")
		GameUi.resize_card(w, SLOT)
		w.hover_sound = true
		w.flip_on_hover = true   # owner (5 Dec 2026): off the field a hovered card turns to its rules
		w.mouse_default_cursor_shape = Control.CURSOR_HELP
		w.set_meta("pick_index", i)
		add_child(w)
		cards.append(w)
	_place_cards()
	_place_cards.call_deferred()
	if arrive_last and not cards.is_empty() and cards[-1] != null and not UIStyle.reduce_motion:
		var w: CardWidget = cards[-1]
		w.modulate.a = 0.0
		w.scale = Vector2(1.25, 1.25)
		var tw := w.create_tween().set_parallel(true)
		tw.tween_property(w, "modulate:a", 1.0, UIStyle.dur(ARRIVE * 0.6))
		tw.tween_property(w, "scale", Vector2.ONE, UIStyle.dur(ARRIVE)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _place_cards() -> void:
	for i in cards.size():
		var w = cards[i]
		if w != null and is_instance_valid(w):
			# A CardWidget takes its kind's size on entering the tree; the slot size is set here.
			(w as Control).size = SLOT
			(w as Control).pivot_offset = SLOT / 2.0
			(w as Control).position = slot_pos(i)


func _process(_d: float) -> void:
	if kinds.size() < total and is_visible_in_tree() and not UIStyle.reduce_motion:
		_ring_layer.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _ring_layer != null:
		_ring_layer.queue_redraw()


# The next slot's breathing gold ring (see _ring_layer).
func _draw_ring() -> void:
	var i := kinds.size()
	if i >= total:
		return
	var t := float(clock.call())
	var k := 0.8 if UIStyle.reduce_motion else 0.55 + 0.45 * (0.5 + 0.5 * sin(t / 2.4 * TAU))
	if _ring_sb == null:
		_ring_sb = StyleBoxFlat.new()
		_ring_sb.bg_color = Color(0, 0, 0, 0)
		_ring_sb.set_corner_radius_all(roundi(slot_radius() + 1.0))
		_ring_sb.anti_aliasing = true
		_ring_sb.set_border_width_all(2)
	_ring_sb.border_color = Color(Gilt.GOLD_HI, 0.55 * k)
	_ring_layer.draw_style_box(_ring_sb, Rect2(slot_pos(i), SLOT).grow(1.0))


func _draw() -> void:
	for i in total:
		var r := Rect2(slot_pos(i), SLOT)
		if i < kinds.size():
			if i < views.size() and not (views[i] as Dictionary).is_empty():
				# The card widget fills the slot; a soft drop shadow seats it.
				GiltDraw.shadow(self, r, Color(0, 0, 0, 0.55), 6.0, 2.0, slot_radius())
			else:
				_filled(r, String(kinds[i]))
		else:
			_engraved(r, i == kinds.size())


## An empty slot (Gilt): an ink well with the thin gold line and a small gold diamond; the next slot's
## line breathes gold (_draw_ring).
func _engraved(r: Rect2, next: bool) -> void:
	GiltDraw.box(self, r, Gilt.INK_SOFT, Gilt.LINE_SOFT if not next else Gilt.LINE, slot_radius())
	var dark := Color("2a221a")
	GiltDraw.diamond(self, r.get_center(), 8.0, 8.0, 1.0 if next else 0.6, [dark, dark, dark], Gilt.GOLD_D)


## A picked slot known only by its kind (Gilt): a dark tile in the kind's colour with a thin line in it
## and its glyph.
func _filled(r: Rect2, kind: String) -> void:
	var col: Color = Gilt.category_color(kind)
	GiltDraw.shadow(self, r, Color(0, 0, 0, 0.5), 6.0, 2.0, slot_radius())
	GiltDraw.box(self, r, Color(col.darkened(0.78), 0.95), Color(col, 0.8), slot_radius())
	CardArt.draw_glyph(self, CardArt._glyph_kind({"category": kind}), r.get_center(), r.size.x * 0.22, Color(col.lightened(0.3), 0.8))
