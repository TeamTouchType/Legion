class_name OppHandFan
extends Control
## The opponent's hand on the Gilt field (owner 7 Dec 2026, F3): like my own hand at the bottom, their
## face-down cards fan about the board's centre line along the TOP edge of the field, upside down (held from
## across the table), and only their tips show: each card peeks FieldGeo.OPP_TIP px into the window, the end
## cards a little less (the fan's arc) and turned outwards. The cards are the count (show, don't tell); only a
## hand larger than GameBoardView.OPP_HAND_MAX adds its number beside the fan. The control spans the field
## room's width and the tips' height (its centre is where cards fly to and from); the cards reach above it,
## past the window's top edge. Static: redrawn when the count, the size or the centre line changes; a changed
## count slides the cards to their new places (GROW_TIME, none under reduce motion).

## Legacy: the tiny back of the old fan in the opponent's plate (kept for callers until the plate drops it).
## E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (26 x 36 before).
const BACK := Vector2(26, 39)
## A card of the fan: the resting size of my own hand cards.
const CARD := FieldGeo.HAND_REST
## Seconds a changed count takes to slide the cards to their new places.
const GROW_TIME := 0.22
## Room kept at each end of the control (px).
const END_PAD := 24.0

## Cards in the hand (-1 before the first view).
var count: int = -1
## Owner, 10 Dec 2026 b (#33): the opponent's card back ("" = the player's chosen back).
var back_id: String = "":
	set(v):
		if v != back_id:
			back_id = v
			queue_redraw()
## x (control-local) of the board's centre line the fan centres on.
var mid: float = 0.0
## The number shown right of a hand larger than the fan.
var count_label: Label
## The fan's spacing as drawn (eases towards the target spacing after a count change).
var _step_shown: float = -1.0:
	set(v):
		_step_shown = v
		queue_redraw()
var _tw: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	count_label = Gilt.eyebrow("", 13, Gilt.PARCH, 1.0)
	count_label.name = "Count"
	count_label.visible = false
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(count_label)


## Shows `n` cards (`have` false: no match, nothing shown).
func set_count(n: int, have: bool = true) -> void:
	visible = have
	if n == count:
		return
	var first := count < 0
	count = n
	count_label.visible = n > GameBoardView.OPP_HAND_MAX
	count_label.text = str(n)
	_ease_step(first)
	_place_label()
	queue_redraw()


## Centres the fan on control-local x `x` (the board's centre line).
func set_mid(x: float) -> void:
	if is_equal_approx(x, mid):
		return
	mid = x
	_place_label()
	queue_redraw()


## Cards drawn for a hand of `n` (at most OPP_HAND_MAX).
static func shown_cards(n: int) -> int:
	return clampi(n, 0, GameBoardView.OPP_HAND_MAX)


## Spacing (px between card centres) of a fan of `n` cards in a control `w` wide: FieldGeo.OPP_SPREAD,
## squeezed to keep the fan inside.
static func fan_step(n: int, w: float) -> float:
	var shown := shown_cards(n)
	if shown <= 1:
		return FieldGeo.OPP_SPREAD
	var room := maxf(0.0, w - 2.0 * END_PAD - CARD.x)
	return minf(FieldGeo.OPP_SPREAD, room / float(shown - 1))


## Width (px) of the fan for `n` cards at spacing `step`.
static func fan_width(n: int, step: float = FieldGeo.OPP_SPREAD) -> float:
	var shown := shown_cards(n)
	return 0.0 if shown <= 0 else CARD.x + step * float(shown - 1)


## Card `i` of a fan of `shown` cards at spacing `step` about centre line `cx`: {"c": the centre of its
## visible edge (control-local), "rot": its turn in radians}. The card hangs from that point upwards
## (upside down), so its tip is the strip between the window's top and `c.y`.
static func card_place(i: int, shown: int, step: float, cx: float) -> Dictionary:
	var m := float(shown - 1) / 2.0
	var d := float(i) - m
	var flat := UIStyle.reduce_motion
	var rot_step := minf(FieldGeo.OPP_ROT, 6.0 / maxf(m, 1.0))
	var y := FieldGeo.OPP_TIP - (0.0 if flat else absf(d) * FieldGeo.OPP_ARC)
	return {"c": Vector2(cx + d * step, y), "rot": 0.0 if flat else deg_to_rad(-d * rot_step)}


func _ease_step(instant: bool) -> void:
	var target := fan_step(count, size.x)
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if instant or _step_shown < 0.0 or UIStyle.reduce_motion or not is_inside_tree():
		_step_shown = target
		return
	_tw = create_tween()
	_tw.tween_property(self, "_step_shown", target, UIStyle.dur(GROW_TIME)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _place_label() -> void:
	var w := fan_width(count, fan_step(count, size.x))
	count_label.size = Vector2(40, size.y)
	count_label.position = Vector2(mid + w / 2.0 + 10.0, 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_ease_step(true)
		_place_label()


func _draw() -> void:
	var shown := shown_cards(maxi(count, 0))
	if shown <= 0:
		return
	var step := _step_shown if _step_shown >= 0.0 else fan_step(count, size.x)
	var rad := GiltCardFace.radius_for(CARD.x)
	var has_tex := CardBack.texture(back_id) != null
	for i in shown:
		var p := card_place(i, shown, step, mid)
		# Upside down: the card turned half a turn about its visible edge's centre, hanging upwards.
		draw_set_transform(p["c"], float(p["rot"]) + PI, Vector2.ONE)
		var r := Rect2(Vector2(-CARD.x / 2.0, 0.0), CARD)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.7), 8.0, -4.0, rad)   # turned: -4 falls downwards on screen
		if has_tex:
			GiltCardFace.draw_back_in(self, r, rad, 0.6, back_id)
		else:
			GiltDraw.box(self, r, Color("0f0c0b"), Color(0.831, 0.686, 0.416, 0.6), rad)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
