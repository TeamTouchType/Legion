extends GdUnitTestSuite
## Owner feedback of 6 Dec 2026 (design/ui-feedback-2026-12-06.md C2), carried to the screens that drew their
## own card glows: a chosen / picked card is marked with the CardWidget's own thin selected halo (no wide glow
## of the screen's own), and every card-shaped thing rounds with the card's corner (GiltCardFace.radius_for).


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return 1


func _views(names: Array) -> Array:
	return names.map(func(n): return MatchView.def_view(_find(n)))


## The spoils offer has no selection (owner, 6 Dec 2026, P8): no card is ever marked selected, not at first and
## not after a click (the click claims it); hovering lights the card's own hover halo. The old radial glow
## texture is gone.
func test_spoils_offer_marks_no_card_selected_and_keeps_the_hover_halo() -> void:
	var o: SpoilsOffer = auto_free(SpoilsOffer.new(_views(["Fog of War", "Chaos Witch", "Mithral Dome"]), 1))
	var sel := o.cards.map(func(w): return (w as CardWidget).selected)
	assert_array(sel).is_equal([false, false, false])
	(o.cards[2] as CardWidget).pressed.emit(o.cards[2])
	sel = o.cards.map(func(w): return (w as CardWidget).selected)
	assert_array(sel).is_equal([false, false, false])
	assert_bool("_glow_tex" in o).is_false()
	# Hovering an offered card lights the card's own hover halo.
	assert_bool((o.cards[0] as CardWidget).auto_hover).is_true()
	# Every card rests fully lit (no faded "not chosen" cards).
	for w in o.cards:
		assert_float((w as CardWidget).modulate.a).is_equal_approx(1.0, 0.001)


## The rewards' deck grid: the picked copy glows with the card list's selection glow; its CardWidget is not
## marked selected (no corner brackets; owner D5, 7 Dec 2026).
func test_reward_deck_cell_marks_its_card_selected() -> void:
	var cell: GameRewardPanels.DeckCell = auto_free(GameRewardPanels.DeckCell.new())
	var cw := CardWidget.new()
	cw.setup(MatchView.def_view(_find("Chaos Witch")), "hand")
	cell.add_child(cw)
	cell.card = cw
	cell.selected = true
	assert_bool(cw.selected).is_false()
	assert_bool(cell.glow.selected and cell.glow.visible).is_true()
	cell.selected = false
	assert_bool(cell.glow.visible).is_false()


## The preview card holder seats its shadow and halo on the card's own face (sized as its callers size it:
## GameUi.resize_card to the holder).
func test_glow_holder_follows_the_card_face() -> void:
	# Arrange
	var host: Control = auto_free(Control.new())
	add_child(host)
	var h := BasicUnitPicker.GlowHolder.new()
	h.custom_minimum_size = BasicUnitPicker.CARD
	h.size = BasicUnitPicker.CARD
	host.add_child(h)
	var w := CardWidget.new()
	w.setup(MatchView.def_view(_find("Basic Mage")), "big")
	GameUi.resize_card(w, BasicUnitPicker.CARD)
	h.add_child(w)
	await get_tree().process_frame
	# Act
	var r: Rect2 = h.card_rect()
	# Assert
	assert_float(r.size.x / r.size.y).is_equal_approx(GiltCardFace.ASPECT, 0.01)
	assert_float(r.size.x).is_equal_approx(BasicUnitPicker.CARD.x, 0.5)
	assert_vector(r.position).is_equal_approx(Vector2.ZERO, Vector2(0.5, 0.5))


## Card-shaped things share the card's corner.
func test_card_shapes_use_the_card_corner() -> void:
	assert_float(DraftSlots.slot_radius()).is_equal(GiltCardFace.radius_for(DraftSlots.SLOT.x))
	var p: PileStack = auto_free(PileStack.new())
	p.size = Vector2(98, 134)
	var top := p.top_rect()
	assert_float(PileStack.back_radius(top)).is_equal(GiltCardFace.radius_for(top.size.x))
	assert_float(PileStack.back_radius(top)).is_greater(4.0)   # rounder than the old fixed 4 px
	# A field card's drop shadow rounds as its card unless told otherwise.
	var s: CardShadow = auto_free(CardShadow.new())
	assert_float(s.radius).is_less(0.0)
	# The opponent's tiny hand backs keep a proportionate corner (not the 4 px floor of a big card).
	assert_float(GiltCardFace.radius_for(OppHandFan.BACK.x)).is_less(GiltCardFace.CORNER_MIN_PX)


## The pile's selected / ready marks are the card's own: a selected pile no longer draws only the old brackets.
func test_pile_marks_draw_without_errors() -> void:
	var host: Control = auto_free(Control.new())
	add_child(host)
	var p := PileStack.new()
	p.size = Vector2(98, 134)
	p.zone = "extra"
	p.count = 3
	p.selected = true
	p.ready_mark = true
	host.add_child(p)
	p.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(p.is_inside_tree()).is_true()
