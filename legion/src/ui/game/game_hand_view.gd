class_name GameHandView
extends RefCounted
## My hand along the bottom of the field (Gilt field, owner 5 Dec 2026; field.png, fieldlib `hand`). Owner
## 7 Dec (O32): the cards rest small (FieldGeo.HAND_REST, the "mini" card, 110 x 165 since E2) so the board gets the
## room, and a hovered card grows to the old hand size (FieldGeo.HAND_CARD, GameHoverController). They fan
## about the board's centre line, FieldGeo.HAND_SPREAD apart (rest_step), each turned 2 degrees per step from the middle
## and set HAND_ARC px lower per step (an arc), with a soft drop shadow; one widget per card (kept across
## renders so hover state and tweens survive) and the deal-in animation for cards drawn since the last view.
## A large hand squeezes its spacing to stay between the plates and the sidebar.
## B16 (owner, 7 Dec 2026, second list): while a hand card is lifted (hovered, or selected with its action row
## open) the other cards slide sideways away from it, like a real hand spreading (spread_x): quickly and eased
## as it rises (SPREAD_IN), back together slower and gentler when it drops (SPREAD_OUT).

## Widest the hand may spread (px, card left edge to last card right edge) and the gap it keeps from the
## sidebar.
const SPAN_MAX := 960.0
const CARD_GAP := 12.0
## Room (px) kept for an end card's corner turned past its upright box.
const ROT_PAD := 12.0
## The end cards turn at most this far (degrees), however large the hand.
const ROT_MAX := 6.0
## Owner (10 Nov): seconds between drawn cards leaving the deck (each with its own card_draw); also
## the opponent's draw ghosts (FxResourceEffects.draw_opp). Was 0.07, which read as all at once.
const DRAW_STEP := 0.22
## #31: the hand's ground, a dark-wood rail along the bottom of the play area: its height, its darkest
## alpha at the screen edge and its gold top line.
const RAIL_H := 64.0
const RAIL_A := 0.45
const RAIL_LINE := Color(0.831, 0.651, 0.29, 0.15)
## B16: seconds of the spread opening (cubic ease-out, in step with the card's rise) and closing (sine in-out,
## slower and gentler, with the card settling back: GameHoverController.HAND_OUT); a plain re-layout (a card
## played or drawn) slides over MOVE.
const SPREAD_IN := 0.18
const SPREAD_OUT := 0.34
const MOVE := 0.15
## B16: how far (px) the cards beside a lifted card slide: half the growth of the lifted card plus SPREAD_OVERLAP
## of the resting overlap (capped at SPREAD_OVERLAP_MAX), so the neighbours clear most of the grown card. Each
## card further out slides SPREAD_FALLOFF less of it (never under SPREAD_FLOOR): the hand compresses towards its
## ends like held cards, instead of shifting as a block.
const SPREAD_OVERLAP := 0.5
const SPREAD_OVERLAP_MAX := 36.0
const SPREAD_FALLOFF := 0.12
const SPREAD_FLOOR := 0.6

## The host screen this component works on.
var gs: GameScreen
## Layer the cards of this view live on.
var layer: Control
## The rail behind the hand (#31).
var rail: HandRail
## uid -> {holder, widget, hash, placed}
var items: Dictionary = {}
## Hand uids in display order.
var order: Array = []
## Cards I drew in the events of the current view (they are dealt in).
var draws_me: int = 0
## B16: uid of the lifted card the hand is spread around (-1: closed), as last laid out.
var spread_uid: int = -1
## True while render() adds and removes widgets (`order` may still list removed cards): no re-layout then.
var _syncing := false
## uid -> {"c": global centre, "v": card view} of hand cards removed by the last render.
var _gone: Dictionary = {}


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the hand layer (an empty hand shows nothing, F03-12).
func build() -> void:
	rail = HandRail.new()
	gs.add_child(rail)
	layer = gs.passive_layer()


## Frees every hand widget (a new seat attached).
func reset() -> void:
	for uid in items.keys():
		(items[uid]["holder"] as Node).queue_free()
	items.clear()
	order.clear()


## Cards that left my hand in the last render, [{c: global centre, v: card view}] (discard fx).
func gone_cards() -> Array:
	return _gone.values()


## Deals the whole hand in from the draw pile again (the opening hand, after the coin flip).
func deal_all() -> void:
	layout(order.duplicate(), false)


## B16: uid of the hand card that is lifted now (hovered, or selected with its action row open:
## GameHoverController.kept_uid), or -1. The hand spreads around it.
func lifted_uid() -> int:
	var hv := gs.hover.hv
	if not hv.is_empty() and hv.get("kind", "") == "hand" and items.has(int(hv.get("uid", -9))):
		return int(hv["uid"])
	return gs.hover.kept_uid()


## B16: re-lays the hand out when the lifted card changed (the hover controller calls it on every lift / drop):
## the cards spread round the new one (SPREAD_IN) or close up again (SPREAD_OUT; `quick`: at the plain MOVE pace,
## D2's drop of a card chosen to be summoned). Skipped while render() syncs the widgets: its own layout follows.
func respread(quick: bool = false) -> void:
	if _syncing:
		return
	var u := lifted_uid()
	if u == spread_uid:
		return
	var closing := u == -1
	spread_uid = u
	if closing and quick:
		layout([], false)
		return
	layout([], false, SPREAD_OUT if closing else SPREAD_IN, Tween.TRANS_SINE if closing else Tween.TRANS_CUBIC,
		Tween.EASE_IN_OUT if closing else Tween.EASE_OUT)


## The x range (window px) the hand's card boxes live in: right of the plates and duel controls, left of the
## sidebar (CARD_GAP from each). A lifted card stays inside it (GameHoverController.hand_lift).
func room_x() -> Vector2:
	var left := maxf(gs.board.hand_left_min(), FieldGeo.PLATE_X + FieldGeo.PLATE_W + CARD_GAP)
	var right := gs.play_area.end.x - CARD_GAP
	return Vector2(left, maxf(left, right))


## B16: how far (px) a hand card resting with its left edge at `x` shifts sideways when it is lifted, so the grown
## card stays whole inside room_x (GameHoverController.HAND_EDGE_GAP from its edges); 0 for most cards.
func lift_shift(x: float) -> float:
	var rx := room_x()
	var half := FieldGeo.HAND_REST.x * GameHoverController.HAND_SCALE / 2.0
	var lo := rx.x + GameHoverController.HAND_EDGE_GAP + half
	var hi := rx.y - GameHoverController.HAND_EDGE_GAP - half
	var c := x + FieldGeo.HAND_REST.x / 2.0
	return clampf(c, lo, maxf(lo, hi)) - c


## B16: the resting x (card left edges) of the `xs` hand cards spread round the lifted card at index `h` (-1:
## none, `xs` unchanged); `cw` is the resting card width and `lo` / `hi` bound every card box (left edge >= lo,
## right edge <= hi). The cards beside it slide `push` px away, each one further out a little less
## (SPREAD_FALLOFF, SPREAD_FLOOR); `shift` is the lifted card's own sideways shift (an end card kept on screen,
## lift_shift): the side it moves towards slides that much further. When a side runs out of room its cards are
## pressed together towards its end (the neighbour keeps its full slide), never stacked on one spot.
static func spread_x(xs: Array, h: int, cw: float, lo: float, hi: float, shift: float = 0.0) -> Array:
	var out := xs.duplicate()
	var n := xs.size()
	if h < 0 or h >= n or n < 2:
		return out
	var step := (float(xs[n - 1]) - float(xs[0])) / float(n - 1)
	var push := (FieldGeo.HAND_HOVER.x / FieldGeo.HAND_REST.x - 1.0) * cw / 2.0 \
		+ clampf((cw - step) * SPREAD_OVERLAP, 0.0, SPREAD_OVERLAP_MAX)
	for i in n:
		if i == h:
			continue
		var d := absi(i - h)
		var f := maxf(SPREAD_FLOOR, 1.0 - SPREAD_FALLOFF * float(d - 1))
		var side := 1.0 if i > h else -1.0
		# The side the lifted card shifted towards gives way by that much more.
		var extra := maxf(0.0, shift * side)
		out[i] = float(xs[i]) + (push * f + extra) * side
	# Left side: indices 0..h-1 pressed into [lo, out[h-1]] if the first one passed lo.
	if h >= 2 and float(out[0]) < lo:
		var a0 := float(out[0])
		var a1 := float(out[h - 1])
		var span := a1 - a0
		for i in h:
			out[i] = lo + (float(out[i]) - a0) * maxf(0.0, a1 - lo) / maxf(span, 0.001)
	elif h == 1:
		out[0] = maxf(float(out[0]), lo)
	# Right side: indices h+1..n-1 pressed into [out[h+1], hi - cw].
	var r_hi := hi - cw
	if n - 1 - h >= 2 and float(out[n - 1]) > r_hi:
		var b0 := float(out[h + 1])
		var b1 := float(out[n - 1])
		var span2 := b1 - b0
		for i in range(h + 1, n):
			out[i] = b0 + (float(out[i]) - b0) * maxf(0.0, r_hi - b0) / maxf(span2, 0.001)
	elif n - 1 - h == 1:
		out[n - 1] = minf(float(out[n - 1]), r_hi)
	return out


## Spacing (px between resting card left edges) of an `n` card hand in a room `room` px wide with cards `cw` wide.
## Owner, 9 Dec 2026: a normal hand spreads FieldGeo.HAND_SPREAD apart, overlapping only slightly so each card's
## DEF shield shows; a hand too big for the room (or SPAN_MAX) is squeezed to fit, never under HAND_SPREAD_MIN.
static func rest_step(n: int, room: float, cw: float = FieldGeo.HAND_REST.x) -> float:
	if n < 2:
		return FieldGeo.HAND_SPREAD
	var free := minf(SPAN_MAX, room) - cw
	return clampf(free / float(n - 1), FieldGeo.HAND_SPREAD_MIN, FieldGeo.HAND_SPREAD)


## Places the hand cards; `new_ids` are dealt in from the draw pile unless `instant`. Cards that move slide over
## `dur` s with `trans_type` / `ease_type` (B16: the spread's own timings, see respread).
func layout(new_ids: Array, instant: bool, dur: float = MOVE, trans_type: Tween.TransitionType = Tween.TRANS_QUART,
		ease_type: Tween.EaseType = Tween.EASE_OUT) -> void:
	var n := order.size()
	var area := gs.play_area
	var sy := gs.size.y
	if rail != null:
		rail.position = Vector2(0, sy - RAIL_H)
		rail.size = Vector2(area.size.x, RAIL_H)
	if n == 0:
		spread_uid = -1
		return
	var hv := gs.hover.hv
	var cw: float = FieldGeo.HAND_REST.x
	var ch: float = FieldGeo.HAND_REST.y
	var mid := gs.board.mid_x()
	# The room between the duel controls / plates on the left and the sidebar on the right.
	# ROT_PAD: a turned end card reaches a few px past its upright box.
	var rx := room_x()
	var left := rx.x + ROT_PAD
	var right := area.end.x - CARD_GAP - ROT_PAD
	var step := rest_step(n, right - left, cw)
	var span := step * float(n - 1) + cw
	# Centred on the field's line, kept inside the room.
	var x0 := clampf(mid - span / 2.0, left, maxf(left, right - span))
	var top := FieldGeo.hand_top(sy)
	var fan := not UIStyle.reduce_motion
	var deck := gs.pile_anchor(gs.me(), "draw") if not gs.mv.is_empty() else Vector2(100, sy)
	var new_i := 0
	var m := float(n - 1) / 2.0
	# B16: spread round the lifted card (its own place does not move).
	spread_uid = lifted_uid()
	var xs := []
	for i in n:
		xs.append(x0 + float(i) * step)
	var h := order.find(spread_uid)
	xs = spread_x(xs, h, cw, left, right, lift_shift(float(xs[h])) if h >= 0 else 0.0)
	for i in n:
		var uid: int = order[i]
		var it: Dictionary = items[uid]
		var holder: Control = it["holder"]
		var d := float(i) - m
		var pos := Vector2(float(xs[i]), top + (absf(d) * FieldGeo.HAND_ARC if fan else 0.0))
		var rot_step := minf(FieldGeo.HAND_ROT, ROT_MAX / maxf(m, 1.0))
		var rot := deg_to_rad(d * rot_step) if fan else 0.0
		holder.size = Vector2(cw, ch)
		holder.pivot_offset = holder.size / 2.0
		holder.set_meta("rest_rot", rot)
		holder.set_meta("rest_pos", pos)
		var is_hv: bool = (not hv.is_empty() and hv.get("uid", -9) == uid and hv.get("kind", "") == "hand") or uid == gs.hover.kept_uid()
		if uid in new_ids and not instant and not UIStyle.reduce_motion:
			_stop_move(holder)
			holder.position = pos
			holder.rotation = rot
			var w: CardWidget = it["widget"]
			w.position = deck - (pos + holder.size / 2.0)
			w.scale = Vector2(0.5, 0.5)
			w.modulate.a = 0.0
			var tw := gs.create_tween()
			# Owner (10 Nov): each drawn card leaves the deck on its own beat with its own card_draw.
			tw.tween_interval(UIStyle.dur(DRAW_STEP) * new_i)
			tw.tween_callback(Sfx.play.bind("card_draw", 0.0, 0.04))
			tw.tween_property(w, "modulate:a", 1.0, UIStyle.dur(0.06))
			tw.parallel().tween_property(w, "position", Vector2.ZERO, UIStyle.dur(0.28)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(w, "scale", Vector2.ONE, UIStyle.dur(0.28)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			new_i += 1
			continue
		if instant or UIStyle.reduce_motion or not it.get("placed", false):
			_stop_move(holder)
			holder.position = pos
			if not is_hv:
				holder.rotation = rot
		else:
			if holder.position.distance_to(pos) > 0.5 or (not is_hv and absf(holder.rotation - rot) > 0.001):
				# One slide per card at a time: a new layout (the spread moving on) takes over from the old.
				var tw2 := UIStyle.restart_tween(holder, &"hand_move_tw")
				tw2.tween_property(holder, "position", pos, UIStyle.dur(dur)).set_trans(trans_type).set_ease(ease_type)
				if not is_hv:
					tw2.parallel().tween_property(holder, "rotation", rot, UIStyle.dur(dur)).set_trans(trans_type).set_ease(ease_type)
		it["placed"] = true
		if not is_hv:
			layer.move_child(holder, i)
	# The selected card's action row keeps to its card as the hand spreads or closes.
	if gs.action_row != null and items.has(gs.selected_uid):
		gs.action_row.follow(0.0 if instant or UIStyle.reduce_motion else UIStyle.dur(dur), trans_type, ease_type)


## Ends a card's running slide (it is being placed at once).
static func _stop_move(holder: Control) -> void:
	if holder.has_meta(&"hand_move_tw"):
		var t = holder.get_meta(&"hand_move_tw")
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()


## Syncs the hand widgets with my hand in the view and marks options / playable cards.
func render(targeting: bool) -> void:
	var mv := gs.mv
	var sel := gs.selection
	var cards: Array = []
	if not mv.is_empty():
		cards = gs.pv(gs.me()).get("hand", [])
	var seen := {}
	var new_ids := []
	var new_order := []
	var my_turn: bool = not mv.is_empty() and mv["active"] == gs.me() and mv["winner"] == -1 and mv.get("pending", {}).is_empty()
	var ready := gs.board.ready_uids
	var blocked_uids := {}
	if not mv.is_empty():
		for b in gs.pv(gs.me()).get("hand_blocked", []):
			blocked_uids[int(b)] = true      # ints whatever the transport made of them
	_gone.clear()
	_syncing = true
	for c in cards:
		var uid: int = c["uid"]
		seen[uid] = true
		new_order.append(uid)
		var it: Dictionary = items.get(uid, {})
		if it.is_empty():
			var holder := Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.size = FieldGeo.HAND_REST
			holder.pivot_offset = holder.size / 2.0
			var w := CardWidget.new()
			w.auto_hover = false
			w.show_tooltip = false      # 2026-10-18: hovering enlarges the card instead
			w.pressed.connect(sel.on_widget_pressed)
			w.double_pressed.connect(sel.on_widget_double)   # b #25
			w.right_pressed.connect(sel.on_widget_right)
			holder.add_child(w)
			CardShadow.attach(w, 14.0, 6.0, Color(0, 0, 0, 0.8))
			layer.add_child(holder)
			it = {"holder": holder, "widget": w, "hash": -1, "placed": false}
			items[uid] = it
			new_ids.append(uid)
		var wd: CardWidget = it["widget"]
		var hsh := hash(c)
		if it["hash"] != hsh:
			wd.setup(c, "mini")
			it["hash"] = hsh
		var opt := sel.option_for_uid(uid)
		var playable: bool = my_turn and ready.has(uid)
		# Owner, 10 Dec 2026: a card an effect forbids playing (MatchView "hand_blocked") has a steady red border and is
		# greyed like an unaffordable one, on either player's turn; its cost gem stays gold (red wins over unaffordable).
		var blocked: bool = not mv.is_empty() and mv["winner"] == -1 and blocked_uids.has(uid)
		var strong := targeting and opt == -1 and uid != gs.board.src_uid
		var soft := not strong and not playable and opt == -1 and (my_turn or blocked)
		wd.set_marks(opt != -1, uid == gs.selected_uid, strong, soft)
		wd.set_picked(opt != -1 and opt in gs.multi)   # owner, 11 Dec 2026: a multi-pick shows the blue glow
		wd.set_ready(playable)
		wd.set_blocked(blocked and not playable)
		# G3 (owner 7 Dec): the cost gem of a card I cannot pay for is greyed out.
		wd.set_unaffordable(my_turn and not blocked and CardWidget.cannot_pay(c, int(gs.pv(gs.me()).get("ap", 0))))
		wd.order_no = sel.order_no(opt)
	for uid in items.keys():
		if not seen.has(uid):
			var h: Control = items[uid]["holder"]
			_gone[uid] = {"c": h.get_global_rect().get_center(), "v": (items[uid]["widget"] as CardWidget).view}
			if not gs.hover.hv.is_empty() and gs.hover.hv.get("uid", -9) == uid:
				gs.hover.clear()
			h.queue_free()
			items.erase(uid)
	order = new_order
	_syncing = false
	var anim := new_ids if draws_me > 0 else []
	if anim.size() > draws_me:
		anim = anim.slice(anim.size() - draws_me)
	layout(anim, false)
	rail.visible = false   # Gilt field: the hand floats over the table (no rail)


## The hand's ground (#31): a dark-wood gradient rising from the bottom edge (#000 at RAIL_A to clear)
## with a faint gold line along its top. Click-through, behind the cards.
class HandRail extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		var clear := Color(0, 0, 0, 0)
		var dark := Color(0.03, 0.02, 0.01, RAIL_A)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			PackedColorArray([clear, clear, dark, dark]))
		# The gold line fades out towards both ends so the rail has no hard corners.
		var line := PackedVector2Array([Vector2(0, 0.5), Vector2(size.x * 0.2, 0.5), Vector2(size.x * 0.8, 0.5), Vector2(size.x, 0.5)])
		draw_polyline_colors(line, PackedColorArray([Color(RAIL_LINE, 0.0), RAIL_LINE, RAIL_LINE, Color(RAIL_LINE, 0.0)]), 1.0, true)
