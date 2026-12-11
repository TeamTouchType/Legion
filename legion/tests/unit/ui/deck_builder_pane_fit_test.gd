extends GdUnitTestSuite
## H25 successor (Gilt redesign, owner 5 Dec 2026, deck-builder.png / card-details.png): the deck builder
## has no details pane any more; a card's details live on its flipped back and in the Card Details modal
## (with Add To Deck). The modal shows every card's whole text at the 1600 x 1000 layout (a 1280 x 800
## window lays out at that size): the big card keeps its size and the information column scrolls when a
## card is long, so nothing is ever cut off. Also checks the rules are split by timing (one block per
## effect) as in the match details panel.

const LAYOUT := Vector2(1600, 1000)


func before_test() -> void:
	# Card collection: decks hold only owned copies (Basic Units too since the owner's 11 Dec 2026).
	CollectionFx.begin()
	CollectionFx.own_every(3)


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()


func _builder() -> DeckBuilder:
	var host := Control.new()
	host.size = LAYOUT
	add_child(host)
	auto_free(host)
	var db := DeckBuilder.new()
	host.add_child(db)
	return db


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


## The information column fits its scroll view, or the view scrolls through all of it.
func _reachable(ins: CardInspector) -> bool:
	var sc: ScrollContainer = ins._scroll
	var need := (sc.get_child(0) as Control).get_combined_minimum_size().y
	if need <= sc.size.y + 0.5:
		return true
	var bar := sc.get_v_scroll_bar()
	return bar.max_value >= need - 1.0


func test_details_show_every_card_whole_at_1280x800() -> void:
	var db := _builder()
	await _settle()
	var ins := db.inspect_card(int(CardDB.all()[0]["id"]))
	var misfits := []
	for d in CardDB.all():
		ins.show_card(MatchView.def_view(int(d["id"])))
		await get_tree().process_frame
		assert_vector(ins.card_widget().size).is_equal(CardInspector.CARD_SIZE)
		if not _reachable(ins):
			misfits.append("%d %s" % [int(d["id"]), d["name"]])
	assert_array(misfits).is_empty()


## The longest cards and a Fusion with materials: the column scrolls instead of growing the modal.
func test_long_cards_scroll_inside_the_modal() -> void:
	var db := _builder()
	await _settle()
	var longest := -1
	var longest_len := -1
	for d in CardDB.all():
		var n := MatchView._rules_text(d).length()
		if n > longest_len:
			longest_len = n
			longest = int(d["id"])
	for id in [longest, 146, 147]:
		var ins := db.inspect_card(id)
		await _settle()
		assert_vector(ins.modal().panel.size).is_equal(CardInspector.MODAL_SIZE)
		assert_bool(_reachable(ins)).override_failure_message("card %d" % id).is_true()
		CardInspector.close_all()
		await _settle()


## Add To Deck in the builder's details adds a copy and the pips line counts it; a transformation-only
## form cannot be added.
func test_add_to_deck_from_the_details() -> void:
	var db := _builder()
	await _settle()
	var id := -1
	for d in CardDB.collectible():
		if not CardDB.is_disabled(int(d["id"])) and not CardDB.is_extra_category(d["category"]):
			id = int(d["id"])
			break
	var ins := db.inspect_card(id)
	assert_object(ins.add_button()).is_not_null()
	assert_bool(ins.add_button().disabled).is_false()
	ins.add_button().pressed.emit()
	ins.add_button().pressed.emit()
	assert_int(int(db.counts.get(id, 0))).is_equal(2)
	assert_str(ins.pips().label()).contains("2 in deck")
	assert_str(ins.pips().label()).contains("3 owned")
	CardInspector.close_all()
	var form := db.inspect_card(156)   # Symbiote Larva: transformation-only
	assert_bool(form.add_button().disabled).is_true()


## Outside the builder (the Collection, a match) there is no Add To Deck.
func test_no_add_to_deck_outside_the_builder() -> void:
	var host: Control = auto_free(Control.new())
	host.size = LAYOUT
	add_child(host)
	var ins := CardInspector.open(host, MatchView.def_view(1))
	assert_object(ins.add_button()).is_null()
	# C5 (owner, 6 Dec 2026): no View Art button any more; clicking the image opens the art (collection tests).


## The details draw one rule block per timing part, with its heading, like the match panel.
func test_rules_are_split_into_timing_sections() -> void:
	var db := _builder()
	await _settle()
	var id := -1
	for d in CardDB.all():
		if d["category"] == "fusion" and String(d["material"]) != "" and String(d["on_summon"]) != "":
			id = int(d["id"])
			break
	var ins := db.inspect_card(id)
	var text := ins.details().all_text()
	assert_bool(text.contains("MATERIALS")).is_true()
	assert_bool(text.contains("ON SUMMON")).is_true()
	var parts := MatchView.rules_parts(CardDB.get_def(id))
	assert_int(CollectionUi.rule_sections(MatchView.def_view(id)).size()).is_greater_equal(parts.size())
	# The body no longer repeats "Materials:" inline (it is the block's heading).
	assert_bool(text.contains("Materials:")).is_false()
