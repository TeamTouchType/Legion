extends GdUnitTestSuite
## Owner feedback of 6 Dec 2026 (design/ui-feedback-2026-12-06.md, draft list, applied to the draft and the
## Rewards screens): the offered cards (SpoilsOffer) are claimed by a click (P8: card_claimed, no selection, no
## selected glow), carry no category / race caption (P7) and grow to fill their rect with a tight gap (P11);
## Change basic units (BasicUnitPicker) has no "current" tag (P12), no glow around the after card (P13) and no
## now / after caption (P14).


func before_test() -> void:
	CardDB.ensure_loaded()


func _views(n: int) -> Array:
	var out: Array = []
	for c in CardDB.all():
		if String(c["category"]) == "unit" and out.size() < n:
			out.append(MatchView.def_view(int(c["id"])))
	return out


func _offer(n: int, sz: Vector2 = Vector2(1200, 640)) -> SpoilsOffer:
	var o: SpoilsOffer = auto_free(SpoilsOffer.new(_views(n)))
	o.size = sz
	return o


func _picker() -> BasicUnitPicker:
	return auto_free(BasicUnitPicker.new(CardDB.ELEMENTS, Series.basic_races(), Series.basic_options(), "Water", "Mage"))


## Every Label text under `n`, lower case.
func _texts(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text.to_lower())


# ---------------------------------------------------------------- P8 click claims

func test_click_on_an_offered_card_emits_card_claimed_with_its_index() -> void:
	# Arrange
	var o := _offer(3)
	var got: Array = []
	o.card_claimed.connect(func(i: int): got.append(i))
	# Act
	(o.cards[1] as CardWidget).pressed.emit(o.cards[1])
	# Assert
	assert_array(got).is_equal([1])
	assert_int(o.claimed).is_equal(1)


func test_double_click_on_an_offered_card_claims_once() -> void:
	var o := _offer(3)
	var got: Array = []
	o.card_claimed.connect(func(i: int): got.append(i))
	(o.cards[0] as CardWidget).pressed.emit(o.cards[0])
	(o.cards[0] as CardWidget).pressed.emit(o.cards[0])
	(o.cards[2] as CardWidget).pressed.emit(o.cards[2])
	assert_array(got).is_equal([0])


func test_a_claim_after_the_lock_goes_through_again() -> void:
	# Arrange: a claim made longer than CLAIM_LOCK_MS ago (a refused take can be retried).
	var o := _offer(3)
	var got: Array = []
	o.card_claimed.connect(func(i: int): got.append(i))
	o.claim(0)
	o._claimed_at -= SpoilsOffer.CLAIM_LOCK_MS + 1
	# Act
	var ok := o.claim(2)
	# Assert
	assert_bool(ok).is_true()
	assert_array(got).is_equal([0, 2])


func test_out_of_range_claim_emits_nothing() -> void:
	var o := _offer(2)
	var got: Array = []
	o.card_claimed.connect(func(i: int): got.append(i))
	assert_bool(o.claim(-1)).is_false()
	assert_bool(o.claim(2)).is_false()
	assert_array(got).is_empty()


func test_ui_accept_on_the_focused_card_claims_it() -> void:
	# Arrange
	var o := _offer(3)
	add_child(o)
	var got: Array = []
	o.card_claimed.connect(func(i: int): got.append(i))
	var w: CardWidget = o.cards[2]
	w.grab_focus()
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	# Act
	w.gui_input.emit(ev)
	# Assert: claimed, and the focused card shows the hover halo (keyboard / gamepad).
	assert_array(got).is_equal([2])
	assert_bool(w.hovered).is_true()
	assert_int(w.focus_mode).is_equal(Control.FOCUS_ALL)


func test_a_click_marks_no_card_selected() -> void:
	var o := _offer(3)
	(o.cards[1] as CardWidget).pressed.emit(o.cards[1])
	for w in o.cards:
		var cw := w as CardWidget
		assert_bool(cw.selected).is_false()
		assert_int(cw.z_index).is_equal(0)
		assert_float(cw.modulate.a).is_equal_approx(1.0, 0.001)


func test_folded_cards_take_no_more_clicks() -> void:
	var o := _offer(3)
	o.fold_others(1, 0.1)
	assert_int((o.cards[0] as CardWidget).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int((o.cards[2] as CardWidget).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int((o.cards[1] as CardWidget).mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)


# ---------------------------------------------------------------- P7 no captions

func test_offered_cards_have_no_kind_caption() -> void:
	var o := _offer(3)
	assert_array(o.find_children("*", "Label", true, false)).is_empty()
	assert_bool("captions" in o).is_false()
	assert_bool(o.has_method("kind_line")).is_false()


# ---------------------------------------------------------------- P11 bigger cards, tight gap

func test_card_size_grows_with_fewer_offers() -> void:
	# Arrange: the same rect, three offers then two.
	var three := _offer(3, Vector2(1100, 700))
	var two := _offer(2, Vector2(1100, 700))
	# Act / Assert
	assert_float(two._fit_size().x).is_greater(three._fit_size().x)


func test_width_limited_cards_fill_the_rect_with_the_tight_gap() -> void:
	var o := _offer(3, Vector2(790, 900))
	o._layout()
	var a: CardWidget = o.cards[0]
	var c: CardWidget = o.cards[2]
	# The cards span the rect (the gap is all the room left, and less than the old 64 px).
	assert_float(c.position.x + o.card_size.x - a.position.x).is_equal_approx(790.0, 3.0)
	assert_float(SpoilsOffer.GAP).is_less(64.0)
	assert_float((o.cards[1] as CardWidget).position.x - (a.position.x + o.card_size.x)).is_equal_approx(SpoilsOffer.GAP, 1.0)
	# Centred: the same room left and right.
	assert_float(a.position.x).is_equal_approx(790.0 - (c.position.x + o.card_size.x), 2.0)


func test_cards_grow_past_the_design_size_when_there_is_room() -> void:
	var o := _offer(3, Vector2(1440, 706))
	var sz := o._fit_size()
	assert_float(sz.x).is_greater(SpoilsOffer.CARD.x)
	assert_float(sz.x).is_less_equal(SpoilsOffer.CARD.x * SpoilsOffer.MAX_K + 0.5)
	assert_float(sz.y).is_less_equal(706.0 - SpoilsOffer.HALO_PAD * 2.0 + 0.5)


func test_height_limited_cards_are_centred_vertically() -> void:
	var o := _offer(2, Vector2(1200, 500))
	o._layout()
	var w: CardWidget = o.cards[0]
	assert_float(w.position.y).is_equal_approx((500.0 - o.card_size.y) / 2.0, 1.0)


# ---------------------------------------------------------------- P12 - P14 Change basic units

func test_basic_picker_has_no_current_now_or_after_text() -> void:
	# Arrange
	var p := _picker()
	p.copies = 6
	# Act: choose another Type (the after card changes).
	p.choose("Fire", "Mage")
	# Assert: no caption names the current / now / after unit.
	for t in _texts(p):
		assert_bool("current" in t or "now" in t or "after" in t).override_failure_message("caption: %s" % t).is_false()
	assert_bool("_now_cap" in p).is_false()
	assert_bool("_after_cap" in p).is_false()


func test_basic_picker_tiles_carry_no_current_tag() -> void:
	var p := _picker()
	var tiles := p.find_children("Type_*", "", true, false) + p.find_children("Race_*", "", true, false)
	assert_bool(tiles.is_empty()).is_false()
	for t in tiles:
		assert_bool("is_current" in t).is_false()


func test_basic_picker_after_card_has_no_glow() -> void:
	var p := _picker()
	p.choose("Fire", "Mage")
	var holders := p.find_children("*", "Container", true, false).filter(func(h): return h is BasicUnitPicker.GlowHolder)
	assert_int(holders.size()).is_equal(2)
	for h in holders:
		assert_float((h as BasicUnitPicker.GlowHolder).glow.a).is_equal(0.0)


func test_basic_picker_keeps_the_choice_and_the_now_card() -> void:
	# Behaviour kept: choose emits changed, the chosen and current units resolve, the copies count shows.
	var p := _picker()
	var got: Array = []
	p.changed.connect(func(t, r): got.append([t, r]))
	p.copies = 6
	p.choose("Fire", "Dragon")
	assert_array(got).is_equal([["Fire", "Dragon"]])
	assert_str(String(p.chosen().get("type", ""))).is_equal("Fire")
	assert_str(String(p.current().get("type", ""))).is_equal("Water")
	assert_str((p.find_child("Copies", true, false) as Label).text).contains("6")


## A card claimed while the offer still flips open: the others fold away and none flips back in.
func test_a_folded_card_stays_folded_while_the_offer_is_still_opening() -> void:
	var motion := UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	var o := _offer(5)
	add_child(o)
	o.reveal()
	await get_tree().create_timer(0.05).timeout
	o.claim(0)
	o.fold_others(0, 0.3)
	await get_tree().create_timer(0.9).timeout
	UIStyle.reduce_motion = motion
	assert_array(o.cards.map(func(w): return snappedf(w.modulate.a, 0.01))).is_equal([1.0, 0.0, 0.0, 0.0, 0.0])
