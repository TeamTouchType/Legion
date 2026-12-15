class_name GameHoverController
extends RefCounted
## Hover is inspection only (F02-01): the card under the pointer lifts (and shows its tooltip);
## it never shows action buttons and never sends anything. P batch B4 (owner, 18 Nov): with no card
## selected the hovered card shows in the details panel; a selected card keeps the panel (J4). Over
## the selected card's action row, the tray or the banner nothing else hovers.

## Owner 7 Dec (O32): hand cards rest small (FieldGeo.HAND_REST) and a hovered one grows, rising so its foot stays
## FieldGeo.HAND_HOVER_BOTTOM above the window's bottom edge (hand_lift: computed per card, the end cards sit lower
## on the arc). B16 (second list): it grows to FieldGeo.HAND_HOVER (30% over the old hover size), turns upright,
## stays inside the field room sideways, and the other hand cards slide away from it (GameHandView.spread_x).
## No border change on hover (B29): the grow is the cue. HAND_LIFT is the rise of the middle card on the 1000 px
## frame (the static default of lift_params).
## A click-selected hand card stays lifted while its action row is open (kept_uid). Owner, 11 Dec 2026: #18 / #26
## (only the hovered card large, the row hidden until hovered) were tried and taken back the same day ("selected cards in
## the hand should remain large with the buttons available to be clicked").
const HAND_SCALE := FieldGeo.HAND_HOVER.x / FieldGeo.HAND_REST.x
const HAND_LIFT := -((FieldGeo.HAND_TOP + FieldGeo.HAND_REST.y / 2.0) - (1000.0 - FieldGeo.HAND_HOVER_BOTTOM - FieldGeo.HAND_HOVER.y / 2.0))
## B16: a hand card grows over HAND_IN (s, a slight overshoot) and settles back over the slower, gentler HAND_OUT
## (sine in-out) when the hover ends; a field card keeps its quick FIELD_IN / FIELD_OUT.
const HAND_IN := 0.15
const HAND_OUT := 0.34
const FIELD_IN := 0.1
const FIELD_OUT := 0.09
## Gap (px) a hovered hand card keeps from the field room's side edges (the plates' column, the sidebar).
const HAND_EDGE_GAP := 8.0
## A hovered field card grows a little (its details show in the side panel).
const FIELD_SCALE := 1.05
## Seconds the pointer may leave a hovered card before it drops.
const CLOSE_DELAY := 0.12
## FB-13 (owner, 3 Dec 2026): Controls drawn over the board as a modal (the pile tray, the prompt plate)
## join this group. While the pointer is over one, nothing behind it hovers, aims or locks on (the
## Field and the Hand are found by geometry, so the modal must be checked by geometry too).
const MODAL_GROUP := &"match_modal"

## The host screen this component works on.
var gs: GameScreen
## Hovered item {key, w, holder, uid, kind, own}, or {}.
var hv: Dictionary = {}
## Set by the debug_* hovers: the pointer does not move the hover.
var forced: bool = false
var _close_at: float = -1.0
## The selected hand card kept lifted (-1: none); it drops once it is no longer selected (unless hovered).
var _kept: int = -1


func _init(screen: GameScreen) -> void:
	gs = screen


## The hover/selection item dictionary {key, w, holder, uid, kind, own} (one shape everywhere).
static func make_item(key: String, w: CardWidget, holder: Control, uid: int, kind: String, own: bool) -> Dictionary:
	return {"key": key, "w": w, "holder": holder, "uid": uid, "kind": kind, "own": own}


## F06: true while my pending choice is a zone to summon / place a card in. Field cards then do
## not hover (no enlargement, lift or peek) so the legal zones stay readable; the zone highlights
## and clicks are unaffected. Read from the current state every frame, so ordinary hover returns
## by itself when the choice is made, cancelled or replaced (a new prompt, the game ending).
func zone_choice() -> bool:
	var pd := gs.pending()
	return not pd.is_empty() and bool(pd.get("mine", false)) and String(pd.get("kind", "")) == "slot"


## D2: uid of the hand card being summoned / set while its zone is chosen (-1: none). That card stays at
## its normal size for the whole choice so its hover lift never covers the zones being picked.
func placing_hand_uid() -> int:
	if not zone_choice():
		return -1
	var pd := gs.pending()
	var uid := int(pd.get("placing_uid", gs.acting_uid))
	return uid if gs.hand.items.has(uid) else -1


## D2: drops the lift of hand card `uid` at once (it was just chosen to be summoned or set): the quick drop, not
## the hover's gentle return (B16), so it is off the zones being picked.
func release_hand(uid: int) -> void:
	if not hv.is_empty() and int(hv.get("uid", -9)) == uid:
		clear(true)
	elif gs.hand.items.has(uid):
		var it: Dictionary = gs.hand.items[uid]
		unlift(make_item("h:%d" % uid, it["widget"], it["holder"], uid, "hand", true), true)


## FB-13: true when global point `m` is over a visible modal surface of this screen (MODAL_GROUP).
func over_modal(m: Vector2) -> bool:
	if not gs.is_inside_tree():
		return false
	for n in gs.get_tree().get_nodes_in_group(MODAL_GROUP):
		var c := n as Control
		if c != null and c.is_visible_in_tree() and gs.is_ancestor_of(c) and c.get_global_rect().has_point(m):
			return true
	return false


## Visible card under global point m (hand cards topmost first), skipping `exclude_key`.
## `field`: false leaves the board's cards out (F06 zone choice). FB-13: none behind a modal.
func items_under(m: Vector2, exclude_key: String, field: bool = true) -> Dictionary:
	if over_modal(m):
		return {}
	var hand := gs.hand
	var placing := placing_hand_uid()
	# Hand cards: topmost (last) first.
	for i in range(hand.order.size() - 1, -1, -1):
		var uid: int = hand.order[i]
		if uid == placing:
			continue
		var it: Dictionary = hand.items[uid]
		var h: Control = it["holder"]
		if "h:%d" % uid != exclude_key and h.get_global_rect().has_point(m):
			return make_item("h:%d" % uid, it["widget"], h, uid, "hand", true)
	if not field:
		return {}
	var slots := gs.board.slots
	for k in slots.keys():
		var sl: Dictionary = slots[k]
		var w: CardWidget = sl["widget"]
		if k == exclude_key or not w.visible or w.view.is_empty() or w.view.get("hidden", false):
			continue
		# The card box is the displayed card (2:3, or 3:2 when turned), not the whole zone.
		var h2: Control = sl["holder"]
		if h2.get_global_rect().has_point(m):
			return make_item(k, w, h2, int(w.view.get("uid", -1)), Zones.KIND[sl["zone"]], (k as String).begins_with("1:"))
	return {}


## Follows the pointer at global point m (called every frame unless forced).
func update(m: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_drop_stale_kept()
	settle_hand()
	if gs.hover_blocked():
		if not hv.is_empty():
			clear()
		return
	var placing := placing_hand_uid()
	if placing != -1 and not hv.is_empty() and int(hv.get("uid", -9)) == placing:
		clear()          # D2: the card being summoned shrinks back at once, even under a forced hover
		return
	var on_row := gs.action_row.stack_rect().grow(3.0).has_point(m) or over_modal(m)
	var field := not zone_choice()
	if not hv.is_empty():
		if not is_instance_valid(hv["w"]) or not (hv["w"] as Node).is_inside_tree():
			clear()
			return
		if not field and hv["kind"] != "hand":
			clear()          # F06: a field card hovered when the zone choice opened drops at once
			return
		var tr := target_rect(hv)
		if tr.has_point(m) or (on_row and hv["uid"] == gs.selected_uid):
			_close_at = -1.0
		else:
			var cand := {} if on_row else items_under(m, hv["key"], field)
			if not cand.is_empty():
				set_hover(cand)
			else:
				var region := tr.grow(10.0).merge((hv["holder"] as Control).get_global_rect())
				if region.has_point(m) and not on_row:
					_close_at = -1.0
				elif _close_at < 0.0:
					_close_at = now + CLOSE_DELAY
				elif now >= _close_at:
					clear()
	elif not on_row:
		var cand2 := items_under(m, "", field)
		if not cand2.is_empty():
			set_hover(cand2)


## [scale, lift offset] of a hovered card of this kind (smaller with reduced motion). A hand card's offset is
## the middle card's; `lift_of` gives each card its own (hand_lift).
static func lift_params(kind: String) -> Array:
	var hand := kind == "hand"
	var sc := HAND_SCALE if hand else FIELD_SCALE
	var lift := Vector2(0, HAND_LIFT) if hand else Vector2.ZERO
	# Reduced motion keeps the hand card's readable size (it changes at once, without the bounce).
	if UIStyle.reduce_motion and not hand:
		sc = minf(sc, 1.05)
	return [sc, lift]


## O32: the offset (screen px, negative y = up) of hand card holder `holder` when it grows to the hovered size:
## it rises so the grown card's foot sits FieldGeo.HAND_HOVER_BOTTOM above the bottom edge, wherever the card
## rests on the arc (never a drop), and (B16) an end card shifts sideways just enough to stay whole inside the
## hand's room (GameHandView.lift_shift: room_x, HAND_EDGE_GAP from its edges).
func hand_lift(holder: Control) -> Vector2:
	var rest: Vector2 = holder.get_meta("rest_pos", holder.position)
	var centre_y := rest.y + holder.size.y / 2.0
	var want := gs.size.y - FieldGeo.HAND_HOVER_BOTTOM - holder.size.y * HAND_SCALE / 2.0
	var dx := gs.hand.lift_shift(rest.x) if gs.hand != null else 0.0
	return Vector2(dx, minf(0.0, want - centre_y))


## [scale, lift offset] of item `it`: lift_params, with a hand card's own rise (hand_lift).
func lift_of(it: Dictionary) -> Array:
	var lp := lift_params(it["kind"])
	if it["kind"] == "hand" and is_instance_valid(it["holder"]) and gs != null:
		lp[1] = hand_lift(it["holder"])
	return lp


## Global rect a lifted item occupies (its holder scaled and offset by lift_of).
func target_rect(it: Dictionary) -> Rect2:
	# A hand card's resting box where the current layout puts it (its holder may still be sliding there).
	var hr: Rect2 = rest_rect(it) if it.get("kind", "") == "hand" else (it["holder"] as Control).get_global_rect()
	var lp := lift_of(it)
	var c := hr.get_center() + (lp[1] as Vector2)
	return Rect2(c - hr.size * float(lp[0]) / 2.0, hr.size * float(lp[0]))


## The uid of the selected hand card that stays lifted without the pointer on it (its action row open), else -1.
func kept_uid() -> int:
	if not gs.row_open or gs.selected_uid == -1:
		return -1
	return gs.selected_uid if gs.hand != null and gs.hand.items.has(gs.selected_uid) else -1


## A selected hand card stays lifted while its action row is open.
func _keeps_lift(it: Dictionary) -> bool:
	return it.get("kind", "") == "hand" and int(it.get("uid", -9)) == kept_uid()


## True while item `it` is drawn lifted (hovered, or the selected hand card kept lifted).
func is_lifted(it: Dictionary) -> bool:
	if it.is_empty():
		return false
	return (not hv.is_empty() and hv.get("uid", -9) == it.get("uid", -8) and hv.get("kind", "") == it.get("kind", "")) or _keeps_lift(it)


## Global rect item `it` shows at now or is heading to: lifted (target_rect) or resting (a hand card's resting
## box, from its holder's rest_pos; a field card's holder).
func shown_rect(it: Dictionary) -> Rect2:
	return target_rect(it) if is_lifted(it) else rest_rect(it)


## Global rect of item `it` at rest (not lifted).
func rest_rect(it: Dictionary) -> Rect2:
	var holder := it["holder"] as Control
	if it.get("kind", "") == "hand" and holder.has_meta("rest_pos") and holder.get_parent() is CanvasItem:
		var at: Vector2 = (holder.get_parent() as CanvasItem).get_global_transform() * (holder.get_meta("rest_pos") as Vector2)
		return Rect2(at, holder.size)
	return holder.get_global_rect()


## Lifts the selected hand card (GameSelection.select, GameKeyboard.cycle) unless the hover already has.
func sync_kept() -> void:
	_drop_stale_kept()
	var u := kept_uid()
	if u == -1 or u == _kept:
		return
	_kept = u
	var it := gs.selection.item_for_uid(u)
	if not it.is_empty() and not is_lifted_by_hover(u):
		lift(it)


## True while the pointer's hover is on hand card `uid`.
func is_lifted_by_hover(uid: int) -> bool:
	return not hv.is_empty() and int(hv.get("uid", -9)) == uid and hv.get("kind", "") == "hand"


## Drops the kept card once it is no longer selected, unless the pointer is on it.
func _drop_stale_kept() -> void:
	if _kept == -1 or _kept == kept_uid():
		return
	var u := _kept
	_kept = -1
	if is_lifted_by_hover(u):
		return
	var it := gs.selection.item_for_uid(u)
	# Only a card still raised: one already dropping (D2's quick drop on Summon / Set) keeps its own drop.
	if not it.is_empty() and it.get("kind", "") == "hand" and bool((it["w"] as CardWidget).get_meta(&"hv_up", false)):
		unlift(it)


## #27 (owner, 11 Dec 2026: "the hand cards don't return to their resting state" after a quick move from a hand card
## onto a field card): every hand card left grown (marked raised by lift, not dropped since) that is neither hovered nor
## the selected card settles back, and the spread follows the card lifted now (none: closed), however the pointer
## left. Called every update.
func settle_hand() -> void:
	var hand := gs.hand
	if hand == null or hand._syncing:
		return
	var up := hand.lifted_uid()
	for uid in hand.items.keys():
		if int(uid) == up:
			continue
		var hi: Dictionary = hand.items[uid]
		var w := hi["widget"] as CardWidget
		if is_instance_valid(w) and bool(w.get_meta(&"hv_up", false)):
			unlift(make_item("h:%d" % int(uid), w, hi["holder"], int(uid), "hand", true))
	if hand.spread_uid != up:
		hand.respread()


## Raises and scales an item above its neighbours.
func lift(it: Dictionary) -> void:
	var w: CardWidget = it["w"]
	var holder: Control = it["holder"]
	# #28 (owner, 14 Dec 2026): remember the layer an animation raised the card to (a killing blow's attacker at
	# FX_CARD_FRONT), so dropping it puts it back there, not under the cards around it.
	if holder.z_index != UiLayers.LIFTED_CARD:
		holder.set_meta(&"hv_z0", holder.z_index)
	holder.z_index = UiLayers.LIFTED_CARD
	if it["kind"] == "hand":
		gs.hand.layer.move_child(holder, -1)
	var lp := lift_of(it)
	var hand: bool = it["kind"] == "hand"
	_kill_tween(w)
	w.set_meta(&"hv_up", true)
	var tw := w.create_tween()
	w.set_meta("hv_tw", tw)
	tw.set_parallel(true)
	var d := UIStyle.dur(HAND_IN if hand else FIELD_IN)
	if UIStyle.reduce_motion:
		d = 0.05
	# Real size change, not `scale` (F04-05); the face keeps its resting layout, drawn scaled with crisp text (F05-03).
	tw.tween_property(w, "lift_offset", lp[1], d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "lift_k", float(lp[0]), d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hand:
		# B16: the grown card stands upright (out of the fan) and its neighbours make room.
		tw.tween_property(holder, "rotation", 0.0, d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		gs.hand.respread()


## Makes `it` the hovered item: lifts it and, with nothing selected, shows it in the details panel
## (B4; a clicked card keeps the panel, J4).
func set_hover(it: Dictionary) -> void:
	if not hv.is_empty():
		unlift(hv)
	hv = it
	_close_at = -1.0
	(it["w"] as CardWidget).hovered = true
	lift(it)
	# #27 (owner, 11 Dec 2026): a hover that jumps straight from a hand card to a field card must still close the hand
	# (the hand card's own drop re-laid it out while it was still the hover, so nothing had changed then).
	if gs.hand != null:
		gs.hand.respread()
	_refresh_details()
	# #32: a hand card lifting makes the soft paper-slide cue (rate-limited with every hover cue).
	if it["kind"] == "hand" and it.get("own", true):
		Sfx.hover_card()
	var stack := gs.action_row.stack
	if stack != null:
		gs.hover_layer.move_child(stack, -1)


## #28 (owner, 14 Dec 2026: "When a unit card slow motion winds up in the animation to make the killing blow, it shows
## as below a set trap"): a dropped card leaves the hover layer for the layer it had before it was lifted, and only
## when its layer is still the hover's: an animation that raised it meanwhile (the killing blow raises the attacker
## to FX_CARD_FRONT; the game ending blocks the hover, which drops the hovered attacker as its wind-up starts) keeps
## the card where it put it; an animation that has finished and reset it (FxPlayer.reset_widget) keeps 0.
static func drop_z(holder: Control) -> void:
	if holder.z_index == UiLayers.LIFTED_CARD:
		holder.z_index = int(holder.get_meta(&"hv_z0", 0))
	holder.remove_meta(&"hv_z0")


static func _kill_tween(w: CardWidget) -> void:
	if w.has_meta("hv_tw"):
		var t: Tween = w.get_meta("hv_tw")
		if t != null and t.is_valid():
			t.kill()


## Drops a lifted item back to rest (unless it is the selected hand card with its row open). `quick`: the fast drop
## (FIELD_OUT) even for a hand card (D2: chosen to be summoned or set).
func unlift(it: Dictionary, quick: bool = false) -> void:
	var w: CardWidget = it["w"]
	if not is_instance_valid(w):
		return
	w.hovered = false
	if _keeps_lift(it):
		return
	var holder: Control = it["holder"]
	var hand: bool = it["kind"] == "hand"
	_kill_tween(w)
	w.set_meta(&"hv_up", false)
	var tw := w.create_tween()
	w.set_meta("hv_tw", tw)
	tw.set_parallel(true)
	# B16: a hand card settles back slower and more gently than it rose (sine in-out); a field card drops quickly.
	var gentle := hand and not quick
	var d := UIStyle.dur(HAND_OUT if gentle else FIELD_OUT)
	if UIStyle.reduce_motion:
		d = 0.05
	var tr := Tween.TRANS_SINE if gentle else Tween.TRANS_LINEAR
	tw.tween_property(w, "lift_offset", Vector2.ZERO, d).set_trans(tr).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(w, "lift_k", 1.0, d).set_trans(tr).set_ease(Tween.EASE_IN_OUT)
	if hand and holder.has_meta("rest_rot"):
		tw.tween_property(holder, "rotation", float(holder.get_meta("rest_rot")), d).set_trans(tr).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(func():
		if is_instance_valid(holder):
			drop_z(holder))
	if hand:
		# The hand order can still list cards removed in this same render; skip them.
		var hview := gs.hand
		var idx := 0
		for huid in hview.order:
			if hview.items.has(huid):
				hview.layer.move_child(hview.items[huid]["holder"], idx)
				idx += 1
		hview.respread(quick)


## Ends any hover (`quick`: the fast drop, see unlift).
func clear(quick: bool = false) -> void:
	var had := not hv.is_empty()
	if had:
		unlift(hv, quick)
	hv = {}
	forced = false
	_close_at = -1.0
	if had:
		gs.hand.respread(quick)   # B16: the hand closes up again once nothing is lifted
		_refresh_details()


## B4: the details panel follows the hover while nothing is selected, and while I pick an effect's target (owner,
## 9 Dec 2026, batch 4).
func _refresh_details() -> void:
	if gs.details != null and (gs.selected_uid == -1 or gs.selection.board_targeting()):
		gs.details.render()


## Dev/test API: force the hover state on a hand card (index).
func debug_hover_hand(index: int) -> void:
	var hand := gs.hand
	if index < 0 or index >= hand.order.size():
		return
	var uid: int = hand.order[index]
	var it: Dictionary = hand.items[uid]
	forced = false
	set_hover(make_item("h:%d" % uid, it["widget"], it["holder"], uid, "hand", true))
	forced = true


## Dev/test API: force the hover state on player p's field slot.
func debug_hover_slot(p: int, zone: String, slot: int) -> void:
	var board := gs.board
	var it: Dictionary = board.slot_item(p, zone, slot)
	if it.is_empty():
		return
	var w: CardWidget = it["widget"]
	forced = false
	set_hover(make_item(GameBoardView.key(board.side_of(p), zone, slot), w, it["holder"], int(w.view.get("uid", -1)), Zones.KIND[zone], p == gs.me()))
	forced = true


## Dev/test API: release a forced hover.
func debug_clear() -> void:
	forced = false
	clear()
