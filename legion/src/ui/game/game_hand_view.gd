class_name GameHandView
extends RefCounted
## My hand along the bottom of the field (Gilt field, owner 5 Dec 2026; field.png, fieldlib `hand`): full
## Gilt cards 152.8 x 216 fanned about the field's centre line, 128 px apart, each turned 2 degrees per
## step from the middle and set 8 px lower per step (an arc), with a soft drop shadow; one widget per card
## (kept across renders so hover state and tweens survive) and the deal-in animation for cards drawn since
## the last view. A large hand squeezes its spacing to stay between the plates and the sidebar.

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


## Places the hand cards; `new_ids` are dealt in from the draw pile unless `instant`.
func layout(new_ids: Array, instant: bool) -> void:
	var n := order.size()
	var area := gs.play_area
	var sy := gs.size.y
	if rail != null:
		rail.position = Vector2(0, sy - RAIL_H)
		rail.size = Vector2(area.size.x, RAIL_H)
	if n == 0:
		return
	var hv := gs.hover.hv
	var cw: float = FieldGeo.HAND_CARD.x
	var ch: float = FieldGeo.HAND_CARD.y
	var mid := gs.board.mid_x()
	# The room between the duel controls / plates on the left and the sidebar on the right.
	# ROT_PAD: a turned end card reaches a few px past its upright box.
	var left := maxf(gs.board.hand_left_min(), FieldGeo.PLATE_X + FieldGeo.PLATE_W + CARD_GAP) + ROT_PAD
	var right := area.end.x - CARD_GAP - ROT_PAD
	var step := FieldGeo.HAND_SPREAD
	if n > 1:
		var room := minf(SPAN_MAX, right - left) - cw
		step = clampf(room / float(n - 1), FieldGeo.HAND_SPREAD_MIN, FieldGeo.HAND_SPREAD)
	var span := step * float(n - 1) + cw
	# Centred on the field's line, kept inside the room.
	var x0 := clampf(mid - span / 2.0, left, maxf(left, right - span))
	var top := sy - (1000.0 - FieldGeo.HAND_TOP)
	var fan := not UIStyle.reduce_motion
	var deck := gs.pile_anchor(gs.me(), "draw") if not gs.mv.is_empty() else Vector2(100, sy)
	var new_i := 0
	var m := float(n - 1) / 2.0
	for i in n:
		var uid: int = order[i]
		var it: Dictionary = items[uid]
		var holder: Control = it["holder"]
		var d := float(i) - m
		var pos := Vector2(x0 + float(i) * step, top + (absf(d) * FieldGeo.HAND_ARC if fan else 0.0))
		var rot_step := minf(FieldGeo.HAND_ROT, ROT_MAX / maxf(m, 1.0))
		var rot := deg_to_rad(d * rot_step) if fan else 0.0
		holder.size = Vector2(cw, ch)
		holder.pivot_offset = holder.size / 2.0
		holder.set_meta("rest_rot", rot)
		holder.set_meta("rest_pos", pos)
		var is_hv: bool = (not hv.is_empty() and hv.get("uid", -9) == uid and hv.get("kind", "") == "hand") or (gs.row_open and uid == gs.selected_uid)
		if uid in new_ids and not instant and not UIStyle.reduce_motion:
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
			holder.position = pos
			if not is_hv:
				holder.rotation = rot
		else:
			if holder.position.distance_to(pos) > 0.5 or (not is_hv and absf(holder.rotation - rot) > 0.001):
				var tw2 := gs.create_tween()
				tw2.tween_property(holder, "position", pos, UIStyle.dur(0.15)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
				if not is_hv:
					tw2.parallel().tween_property(holder, "rotation", rot, UIStyle.dur(0.15))
		it["placed"] = true
		if not is_hv:
			layer.move_child(holder, i)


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
	_gone.clear()
	for c in cards:
		var uid: int = c["uid"]
		seen[uid] = true
		new_order.append(uid)
		var it: Dictionary = items.get(uid, {})
		if it.is_empty():
			var holder := Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.size = FieldGeo.HAND_CARD
			holder.pivot_offset = holder.size / 2.0
			var w := CardWidget.new()
			w.auto_hover = false
			w.show_tooltip = false      # 2026-10-18: hovering enlarges the card instead
			w.pressed.connect(sel.on_widget_pressed)
			w.right_pressed.connect(sel.on_widget_right)
			holder.add_child(w)
			CardShadow.attach(w, 18.0, 8.0, Color(0, 0, 0, 0.8))
			layer.add_child(holder)
			it = {"holder": holder, "widget": w, "hash": -1, "placed": false}
			items[uid] = it
			new_ids.append(uid)
		var wd: CardWidget = it["widget"]
		var hsh := hash(c)
		if it["hash"] != hsh:
			wd.setup(c, "hand")
			it["hash"] = hsh
		var opt := sel.option_for_uid(uid)
		var playable: bool = my_turn and ready.has(uid)
		var strong := targeting and opt == -1 and uid != gs.board.src_uid
		var soft := not strong and not playable and opt == -1 and my_turn
		wd.set_marks(opt != -1, uid == gs.selected_uid or (opt != -1 and opt in gs.multi), strong, soft)
		wd.set_ready(playable)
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
