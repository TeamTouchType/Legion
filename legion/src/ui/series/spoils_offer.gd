class_name SpoilsOffer
extends Control
## The offered cards of "Choose your spoils" (draft-rewards.png), shared by the rewards' Draft a card offer,
## the pre-series draft and the draft bonus card: big Gilt cards side by side, as big as the rect allows with a
## tight GAP between them (owner, 6 Dec 2026, P11: bigger cards, less space), centred in the rect.
##
## Clicking a card claims it (P8): `card_claimed(index)` is emitted on a left click, or on ui_accept while the
## card has keyboard focus. There is no selection state and no selected glow; hovering (or focusing) a card
## lights the card's own thin hover halo, and the mouse flips it to its rules (CardWidget flip_on_hover).
## No category / race caption under the cards (P7: the card shows both). A new offer can flip in card by
## card (reveal); once a card is claimed the others can fold away (fold_others).
##
##     var offer := SpoilsOffer.new(views)
##     offer.card_claimed.connect(func(i: int): send({"t": "draft_pick", "index": i}))

## Card `index` was claimed (left click, or ui_accept on the focused card). A second claim within
## CLAIM_LOCK_MS of the last one is swallowed (a double click claims once).
signal card_claimed(index: int)
## Deprecated (6 Dec 2026, P8: an offer has no selection any more). Never emitted; declared so older callers
## still parse. Connect to card_claimed.
signal selection_changed(index: int)
## Deprecated (6 Dec 2026, P8). Never emitted; connect to card_claimed.
signal activated(index: int)

## The design's card size (draft-rewards.png): the reference the fit scales from. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (320.9 x 453.6 before).
const CARD := Vector2(320.9, 481.35)
## The space between two offered cards (design 64; owner P11: tight but comfortable).
const GAP := 30.0
## The largest card, as a multiple of CARD (a lone or wide offer does not grow without end).
const MAX_K := 1.4
## The smallest card, as a multiple of CARD.
const MIN_K := 0.3
## Room kept above and below the cards for their hover halo.
const HALO_PAD := 8.0
## Seconds between two cards' flips in reveal().
const FLIP := 0.12
## Level of each card's flip sound in reveal() (owner, 18 Dec 2026, #2: three in quick succession were too loud).
const FLIP_DB := -10.0
## A claim within this many ms of the previous one is ignored (double click, key repeat).
const CLAIM_LOCK_MS := 600

## The offered cards' views.
var views: Array = []
## The CardWidgets, in offer order.
var cards: Array = []
## The size every card is laid out at (see _fit_size).
var card_size := CARD
## Vertical placement of the cards in the rect: 0 top, 0.5 centred, 1 bottom.
var v_align := 0.5
## Deprecated (6 Dec 2026, P8): always -1, an offer has no selection. Kept for older callers.
var selected := -1
## The card claimed last (-1: none yet).
var claimed := -1
var _claimed_at := -100000


## `p_views`: the card views to offer. `_sel` is ignored (kept for older callers: there is no selection).
func _init(p_views: Array = [], _sel: int = -1) -> void:
	name = "Offer"
	views = p_views
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in views.size():
		var w := CardWidget.new().setup(views[i], "big")
		w.name = "OfferCard%d" % i
		w.flip_on_hover = true
		w.hover_sound = true
		w.focus_mode = Control.FOCUS_ALL
		var idx := i
		w.pressed.connect(func(_w): claim(idx))
		w.gui_input.connect(func(e: InputEvent): _key_input(w, idx, e))
		# Keyboard / gamepad: the focused card shows the same hover halo as a hovered one. Focus taken by a
		# mouse press (a click, a right-click to inspect) does not, so no card stays lit like a selection.
		w.focus_entered.connect(func(): w.hovered = not _mouse_pressed())
		w.focus_exited.connect(func(): w.hovered = false)
		add_child(w)
		cards.append(w)


func _notification(what: int) -> void:
	# Laid out on entering the tree too: a rect set before the offer was added emits no resize.
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY:
		_layout()


## Claims card `i` (as a click does): emits card_claimed unless the index is out of range or a claim was
## made less than CLAIM_LOCK_MS ago. Returns true when the claim was emitted.
func claim(i: int) -> bool:
	if i < 0 or i >= cards.size():
		return false
	var now := Time.get_ticks_msec()
	if claimed >= 0 and now - _claimed_at < CLAIM_LOCK_MS:
		return false
	claimed = i
	_claimed_at = now
	card_claimed.emit(i)
	return true


func _key_input(w: CardWidget, i: int, e: InputEvent) -> void:
	if w.has_focus() and e.is_action_pressed("ui_accept") and not e.is_echo():
		w.accept_event()
		claim(i)


static func _mouse_pressed() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


## Moves keyboard focus to the first card (gamepad / keyboard entry into the offer).
func focus_first() -> void:
	if not cards.is_empty() and (cards[0] as Control).is_inside_tree():
		(cards[0] as Control).grab_focus()


## Size of each card for this rect: as big as the width allows with GAP between the cards, capped by the
## height (less the halo room) and by MAX_K. Fewer offers in the same rect give bigger cards.
func _fit_size() -> Vector2:
	var n := maxi(1, cards.size())
	var room_w := (size.x - GAP * (n - 1)) / n
	var room_h := size.y - HALO_PAD * 2.0
	var k := minf(MAX_K, minf(room_w / CARD.x, room_h / CARD.y))
	return (CARD * maxf(k, MIN_K)).round()


func _layout() -> void:
	if cards.is_empty():
		return
	card_size = _fit_size()
	var n := cards.size()
	var total := card_size.x * n + GAP * (n - 1)
	var x0 := (size.x - total) / 2.0
	var y0 := maxf(HALO_PAD, (size.y - card_size.y) * v_align)
	for k in n:
		var w: CardWidget = cards[k]
		GameUi.resize_card(w, card_size)
		w.position = Vector2(x0 + k * (card_size.x + GAP), y0).round()
		w.pivot_offset = card_size / 2.0


## A new offer's reveal: each card flips open (its width grows from a sliver) FLIP s after the one before,
## with a card_flip each, after `wait` s; under reduce motion they fade in together.
func reveal(wait: float = 0.0) -> void:
	if cards.is_empty() or not is_inside_tree():
		return
	for i in cards.size():
		var cw: CardWidget = cards[i]
		cw.modulate.a = 0.0
		var tw := cw.create_tween()
		if wait > 0.0:
			tw.tween_interval(wait)
		if UIStyle.reduce_motion:
			if i == 0:
				tw.tween_callback(func(): Sfx.play("card_flip", FLIP_DB))
			tw.tween_property(cw, "modulate:a", 1.0, UIStyle.motion("reduced"))
			continue
		tw.tween_interval(UIStyle.dur(FLIP * i))
		tw.tween_callback(func():
			if not is_instance_valid(cw):
				return
			cw.pivot_offset = cw.size / 2.0
			cw.scale = Vector2(0.04, 1.0)
			cw.modulate.a = 1.0
			Sfx.play("card_flip", FLIP_DB))
		tw.tween_property(cw, "scale", Vector2.ONE, UIStyle.dur(FLIP * 2.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The other cards fade away once one is claimed (`idx`) and stop taking clicks; the claimed one stays.
func fold_others(idx: int, sec: float) -> void:
	for k in cards.size():
		if k == idx:
			continue
		var cw: CardWidget = cards[k]
		cw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cw.focus_mode = Control.FOCUS_NONE
		if UIStyle.reduce_motion or not is_inside_tree():
			cw.modulate.a = 0.0
			continue
		var tw := create_tween().set_parallel(true)
		tw.tween_property(cw, "modulate:a", 0.0, sec).set_trans(Tween.TRANS_SINE)
		tw.tween_property(cw, "scale", Vector2(0.92, 0.92), sec).set_trans(Tween.TRANS_SINE)
