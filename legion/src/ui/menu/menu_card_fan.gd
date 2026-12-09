class_name MenuCardFan
extends Control
## The main menu's showcase (main-menu.png): three Gilt cards fanned on the right over a warm glow,
## the left one turned -10 degrees, the right one +10 (about their top-left corners), the centre one
## upright on top. The cards stay face up on hover (owner C4, 6 Dec 2026: no hover flip on the menu).
##
## Owner MM5 (7 Dec 2026): no hover highlight on the cards; the pointer over the fan splays it out the
## way the hand fans: the side cards swing wider about their bottom centres and the centre card rises
## (SPLAY, eased with the hand's overshoot), the card under the pointer lifts above the others like a
## hovered hand card (lifts by HOVER_LIFT, grows to HOVER_K, comes to the front; LIFT_DELAY after the
## splay starts, so it is the card under the pointer once the cards have moved) with the paper-slide
## cue, and the glow behind warms. Leaving the fan for CLOSE_DELAY folds it back. Reduce motion: the
## splayed pose is taken at once, without the lift. A dialog, dropdown or panel over the fan takes the
## pointer from it (pointer_for), and while `paused_when` says a modal is open (owner, 9 Dec 2026, batch 4) the
## fan folds back and holds still, however the modal was opened (a click, the keyboard or the pad).
##
## Which cards (owner, 7 Dec 2026): three random cards from the showcase pool (showcase_pool: 3-cost units,
## Arcane units costing 2+, 3-cost Spirit units), drawn again each time the menu is built.

## Card size at the design's scale (2:3). E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (320.9 x 453.6, 764:1080, before).
const CARD := Vector2(320.9, 481.35)
## [top-left position, rotation in degrees] of the left, right and centre cards, in draw order.
const PLACES := [[Vector2(768, 274), -10.0], [Vector2(1176, 219), 10.0], [Vector2(970, 213), 0.0]]
## Splayed pose of the left, right and centre cards (draw order): [offset of the bottom centre, extra
## rotation in degrees].
const SPLAY := [[Vector2(-34, 4), -5.0], [Vector2(18, 4), 4.0], [Vector2(0, -12), 0.0]]
## The hovered card: rise along its own axis (px) and size factor (the hand's lift, scaled to the fan).
const HOVER_LIFT := 26.0
const HOVER_K := 1.035
## Seconds: splay out (back-eased like the hand's lift), fold back, lift, drop.
const SPLAY_IN := 0.28
const SPLAY_OUT := 0.24
const LIFT_IN := 0.16
const LIFT_OUT := 0.12
## The pointer may be off the fan this long before it folds (the hand's CLOSE_DELAY).
const CLOSE_DELAY := 0.12
## The card under the pointer lifts this long (s) after the fan starts to splay (owner, 7 Dec 2026): the
## splay moves the cards first, so the lift goes to the card that is under the pointer once they have moved,
## not to one that flashes to the front and then slides away from under the pointer.
const LIFT_DELAY := 0.1
## The warm radial glow behind the cards, and its alpha while splayed.
const GLOW_RECT := Rect2(740, 120, 800, 700)
const GLOW := Color(0.878, 0.659, 0.353, 0.25)
const GLOW_SPLAYED := 0.34
## Seeds the showcase draw when >= 0 (screenshot drivers that need the same three cards); -1 = random.
static var showcase_seed: int = -1
## Fills the fan only if the showcase pool ever holds fewer than three cards.
const FIXED_TRIO := ["Chaos Witch", "The Legendary Swordsman", "Wukong, Monk of Agility"]
const UNIT_CATS := ["unit", "fusion", "arcane", "spirit", "basic_unit"]

## The card widgets [left, centre, right].
var cards: Array[CardWidget] = []
## The card holders in draw order [left, right, centre].
var holders: Array[FanCard] = []
## The fan is splayed (the pointer is over it), and the holder under the pointer (or null).
var splayed := false
var hovered: FanCard
var glow: TextureRect
var _off_since := -1.0
## When the fan last started to splay (s, the update_pointer clock); no card lifts before LIFT_DELAY after it.
var _splay_at := -1.0
var _tw: Tween
## The pointer's last place (viewport coordinates), from the motion events; far away when outside.
var _pointer := Vector2(-1e6, -1e6)
## When valid and true, a modal is over the fan: it folds back and takes no pointer (the main menu's modal_open).
var paused_when: Callable = Callable()


## `ids` = [left, centre, right] card ids (see showcase_ids()).
func _init(ids: Array = []) -> void:
	name = "CardFan"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow = TextureRect.new()
	glow.name = "Glow"
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	glow.texture = gt
	glow.modulate = GLOW
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.position = GLOW_RECT.position
	glow.size = GLOW_RECT.size
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	if ids.size() < 3:
		ids = MenuCardFan.showcase_ids("")
	# Draw order: left, right, centre (the centre card sits on top).
	var order := [ids[0], ids[2], ids[1]]
	var widgets := {}
	for i in 3:
		var holder := FanCard.new(int(order[i]), PLACES[i][0], PLACES[i][1], SPLAY[i][0], SPLAY[i][1])
		holder.name = ["CardLeft", "CardRight", "CardCentre"][i]
		add_child(holder)
		holders.append(holder)
		widgets[i] = holder.card
	cards = [widgets[0], widgets[2], widgets[1]]


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		if splayed:
			set_splayed(false, true)
		return
	if is_paused():
		# A modal opened over the fan: it folds back at once (no CLOSE_DELAY) and holds still.
		_off_since = -1.0
		if hovered != null:
			_set_hovered(null)
		if splayed:
			set_splayed(false)
		return
	update_pointer(pointer_for(_pointer, get_viewport().gui_get_hovered_control()), Time.get_ticks_msec() / 1000.0)


## True while a modal is over the fan (`paused_when`).
func is_paused() -> bool:
	return paused_when.is_valid() and bool(paused_when.call())


## The pointer the fan follows: `p`, unless `hovered` (the GUI control under the pointer) is drawn over the
## fan (a dialog's scrim, the cog's dropdown, a panel over the menu): then far away, so the menu behind a
## modal gets no hover (owner, 9 Dec 2026: the profile dialog's icons lifted the cards above it). The fan
## reads the pointer in _input, before the GUI, so it must ask the GUI who has it.
func pointer_for(p: Vector2, hovered: Control) -> Vector2:
	return Vector2(-1e6, -1e6) if MenuCardFan.covers(self, hovered) else p


## True when GUI control `h` is over `fan`: later than it in the tree (drawn above it) and neither one of
## its ancestors nor a sibling of the showcase (the Current Series panel lets the fan splay, as before).
static func covers(fan: Control, h: Control) -> bool:
	if h == null or h == fan or h.is_ancestor_of(fan) or fan.is_ancestor_of(h):
		return false
	var par := fan.get_parent()
	if par != null and par.is_ancestor_of(h):
		return false
	return h.is_greater_than(fan)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_pointer = (e as InputEventMouseMotion).position


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_pointer = Vector2(-1e6, -1e6)


## Follows the pointer at global `p` (time `now`, s): splays the fan while it is over a card (or, once
## splayed, over where a card rests: no flicker as the cards move out from under it), lifts the card
## under it LIFT_DELAY after the splay started (at once with reduce motion), folds back CLOSE_DELAY after
## it left.
func update_pointer(p: Vector2, now: float) -> void:
	var top := card_at(p)
	var over := top != null
	if splayed and not over:
		for h in holders:
			if h.contains(p, true):
				over = true
	if over:
		_off_since = -1.0
		if not splayed:
			set_splayed(true)
			_splay_at = now
		if lift_ready(now):
			_set_hovered(top)
	elif splayed:
		if _off_since < 0.0:
			_off_since = now
		_set_hovered(null)
		if now - _off_since >= CLOSE_DELAY:
			_off_since = -1.0
			set_splayed(false)


## True once a card may lift at time `now`: LIFT_DELAY after the splay started; at once when the splay
## is instant (reduce motion).
func lift_ready(now: float) -> bool:
	if UIStyle.reduce_motion or _splay_at < 0.0:
		return true
	return now - _splay_at >= UIStyle.dur(LIFT_DELAY)


## The front-most card holder whose card covers global point `p` (null when none).
func card_at(p: Vector2) -> FanCard:
	var order := holders.duplicate()
	order.sort_custom(func(a, b): return a.z_index > b.z_index or (a.z_index == b.z_index and a.get_index() > b.get_index()))
	for h in order:
		if (h as FanCard).contains(p, false):
			return h
	return null


## Splays the fan out (or folds it back): the holders ease to their pose, the glow warms.
func set_splayed(on: bool, instant: bool = false) -> void:
	splayed = on
	if not on:
		_splay_at = -1.0
		_set_hovered(null)
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var to := 1.0 if on else 0.0
	var ga := GLOW_SPLAYED if on else GLOW.a
	if instant or UIStyle.reduce_motion or not is_inside_tree():
		for h in holders:
			h.splay_k = to
		glow.modulate.a = ga
		return
	_tw = create_tween().set_parallel(true)
	for h in holders:
		var t := _tw.tween_property(h, "splay_k", to, UIStyle.dur(SPLAY_IN if on else SPLAY_OUT))
		if on:
			t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			t.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tw.tween_property(glow, "modulate:a", ga, UIStyle.dur(SPLAY_IN))


func _set_hovered(h: FanCard) -> void:
	if h == hovered:
		return
	if hovered != null and is_instance_valid(hovered):
		hovered.set_lifted(false)
	hovered = h
	if h != null:
		h.set_lifted(true)
		Sfx.hover_card()


## [left, centre, right] showcase card ids (owner, 7 Dec 2026): three different cards drawn at random, each time the
## menu is built, from the showcase pool (showcase_pool: the 3-cost units, the Arcane units costing 2 or more and the
## 3-cost Spirit units). `rng` decides the draw (tests and drivers pass a seeded one; showcase_seed >= 0 seeds it
## too). `_save_id` is kept for the caller (the fan no longer follows the saved series' deck).
static func showcase_ids(_save_id: String = "", rng: RandomNumberGenerator = null) -> Array:
	CardDB.ensure_loaded()
	if rng == null:
		rng = RandomNumberGenerator.new()
		if showcase_seed >= 0:
			rng.seed = showcase_seed
		else:
			rng.randomize()
	var pool := showcase_pool()
	var picked: Array = []
	while picked.size() < 3 and not pool.is_empty():
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	for n in FIXED_TRIO:   # only if the pool ever holds fewer than three cards
		var id := MenuCardFan.find_card(n)
		if picked.size() < 3 and id > 0 and not picked.has(id):
			picked.append(id)
	return picked


## The showcase pool (owner, 7 Dec 2026): collectible, enabled 3-cost regular units, Arcane units costing 2 or more
## and 3-cost Spirit units, by id.
static func showcase_pool() -> Array:
	CardDB.ensure_loaded()
	var out: Array = []
	for c in CardDB.collectible():
		var id := int(c["id"])
		if CardDB.is_disabled(id):
			continue
		var cat := String(c.get("category", ""))
		var cost: int = int(c["cost"]) if c.get("cost") != null else -1
		if (cat == "unit" and cost == 3) or (cat == "arcane" and cost >= 2) or (cat == "spirit" and cost == 3):
			out.append(id)
	out.sort()
	return out


## Up to `n` distinct unit ids from `ids`, strongest (ATK + DEF) first; ties by id.
static func strongest(ids: Array, n: int) -> Array:
	var seen := {}
	var units: Array = []
	for v in ids:
		var id := int(v)
		if seen.has(id) or not CardDB.has(id) or not CardDB.is_collectible(id):
			continue
		seen[id] = true
		var d := CardDB.get_def(id)
		if String(d.get("category", "")) in UNIT_CATS:
			units.append([int(d.get("atk", 0) if d.get("atk") != null else 0) + int(d.get("def", 0) if d.get("def") != null else 0), id])
	units.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array = []
	for u in units.slice(0, n):
		out.append(u[1])
	return out


## The id of the card named `n` (0 when none).
static func find_card(n: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == n:
			return int(c["id"])
	return 0


## One fanned card: a holder with the card's soft drop shadow (0 18px 40px #000000cc) under the
## CardWidget, turned about its bottom centre. `splay_k` (0 rest .. 1 splayed) moves it between its rest
## place (PLACES: top-left and rotation about the top-left corner) and its splayed pose; `set_lifted`
## raises the card along its own axis like a hovered hand card. The card takes no pointer: the fan reads
## the pointer itself (no hover glow, MM5).
class FanCard extends Control:
	var card: CardWidget
	## 0 at rest .. 1 splayed (tweened by the fan).
	var splay_k := 0.0:
		set(v):
			splay_k = v
			_pose()
	var rest_deg := 0.0
	var splay_deg := 0.0
	var splay_off := Vector2.ZERO
	var lifted := false
	## Top-left of the holder at rest when turned about its bottom centre.
	var _rest_pos := Vector2.ZERO
	var _lift_tw: Tween

	func _init(id: int, pos: Vector2, deg: float, off: Vector2 = Vector2.ZERO, extra_deg: float = 0.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = CARD
		rest_deg = deg
		splay_deg = extra_deg
		splay_off = off
		pivot_offset = Vector2(CARD.x / 2.0, CARD.y)
		# Same rest placement as a turn about the top-left corner: pos' = pos - p + R p.
		_rest_pos = pos - pivot_offset + pivot_offset.rotated(deg_to_rad(deg))
		card = CardWidget.new()
		card.flip_on_hover = false   # owner C4 (6 Dec 2026)
		card.auto_hover = false      # owner MM5 (7 Dec 2026): no hover highlight
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		card.setup(MatchView.def_view(id), "big")
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = CARD
		card.size = CARD
		card.pivot_offset = CARD / 2.0
		_pose()

	func _pose() -> void:
		rotation_degrees = rest_deg + splay_deg * splay_k
		position = _rest_pos + splay_off * splay_k

	## True when global point `p` is on this card: as it is now, or (`at_rest`) where it rests.
	func contains(p: Vector2, at_rest: bool) -> bool:
		var xf := get_global_transform()
		if at_rest:
			var par := get_parent() as CanvasItem
			var base := par.get_global_transform() if par != null else Transform2D.IDENTITY
			var r := deg_to_rad(rest_deg)
			xf = base * Transform2D(r, _rest_pos + pivot_offset) * Transform2D(0.0, -pivot_offset)
		var local := xf.affine_inverse() * p
		return Rect2(Vector2.ZERO, CARD).has_point(local)

	## Lifts the card above the others (rises HOVER_LIFT along its axis, grows to HOVER_K) or drops it.
	func set_lifted(on: bool) -> void:
		lifted = on
		z_index = 1 if on else 0
		if _lift_tw != null and _lift_tw.is_valid():
			_lift_tw.kill()
		var k := MenuCardFan.HOVER_K if on else 1.0
		var off := Vector2(0, -MenuCardFan.HOVER_LIFT) if on else Vector2.ZERO
		if UIStyle.reduce_motion or not is_inside_tree():
			card.lift_k = 1.0
			card.lift_offset = Vector2.ZERO
			return
		_lift_tw = card.create_tween().set_parallel(true)
		var d := UIStyle.dur(MenuCardFan.LIFT_IN if on else MenuCardFan.LIFT_OUT)
		var a := _lift_tw.tween_property(card, "lift_k", k, d)
		var b := _lift_tw.tween_property(card, "lift_offset", off, d)
		if on:
			a.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			b.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		GiltDraw.shadow(self, Rect2(Vector2(6, 4), CARD - Vector2(12, 8)), Color(0, 0, 0, 0.8), 40.0, 18.0, 10.0)
