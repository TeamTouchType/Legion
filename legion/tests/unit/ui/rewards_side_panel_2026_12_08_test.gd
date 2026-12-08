extends GdUnitTestSuite
## Owner, 8 Dec 2026: the rewards screen's series panel shows no Games list, and the chosen rewards are cards two
## across that fill the panel's width.


func test_chosen_cards_two_across_fill_the_panel_width() -> void:
	# Arrange: an entry is its card plus the badge's overhang.
	var over := ChosenReward.BADGE / 2.0 - ChosenReward.BADGE_IN
	var entry_w := GameRewardPanels.CHOSEN_CARD.x + over
	# Act
	var row := 2.0 * entry_w + float(GameRewardPanels.CHOSEN_GAP.x)
	# Assert: two fit and nearly fill the width (a third does not fit).
	assert_float(row).is_less_equal(SeriesPanel.INNER_W)
	assert_float(row).is_greater(SeriesPanel.INNER_W - 4.0)
	assert_float(3.0 * entry_w + 2.0 * GameRewardPanels.CHOSEN_GAP.x).is_greater(SeriesPanel.INNER_W)
	assert_float(GameRewardPanels.CHOSEN_CARD.y / GameRewardPanels.CHOSEN_CARD.x).is_equal_approx(1.5, 0.01)


func test_chosen_reward_takes_the_card_size_it_is_given() -> void:
	var c: ChosenReward = auto_free(ChosenReward.new("Drafted No Such Card Anywhere", GameRewardPanels.CHOSEN_CARD))
	add_child(c)
	await await_idle_frame()
	await await_idle_frame()
	assert_vector(c.card.size).is_equal(GameRewardPanels.CHOSEN_CARD)


## Owner, 8 Dec 2026 (later): "The chosen rewards bottom right of the rewards screen are not fitting two in a row".
## A row narrower than the panel's inner width (the scroll bar's room once the list scrolls, a smaller window)
## still holds two cards: the cards take their size from the row.
func test_chosen_cards_stay_two_to_a_row_in_a_narrower_row() -> void:
	for row_w in [SeriesPanel.INNER_W, SeriesPanel.INNER_W - 12.0, 240.0]:
		# Arrange
		var gr := GameRewardPanels.new(null)
		var taken := ["Drafted Basic Mage", "Drafted Radablast", "Drafted Hydra", "Drafted Rune Stone", "Drafted Taunt"]
		var flow: HFlowContainer = auto_free(gr.chosen_cards(taken))
		# Act
		add_child(flow)
		flow.size = Vector2(row_w, 10)
		for i in 4:
			await await_idle_frame()
		# Assert: 0 and 1 share the first row, 2 starts the second, all inside the row's width
		var kids := flow.get_children()
		assert_float((kids[1] as Control).position.y).override_failure_message("row %.0f: card 2 wrapped" % row_w).is_equal_approx((kids[0] as Control).position.y, 0.5)
		assert_float((kids[2] as Control).position.y).is_greater((kids[0] as Control).position.y + 1.0)
		assert_float((kids[1] as Control).get_rect().end.x).is_less_equal(row_w + 0.5)
		var card := (kids[0] as ChosenReward).card_px
		assert_float(card.y / card.x).is_equal_approx(1.5, 0.01)
		assert_float((kids[0] as Control).size.x * 2.0 + GameRewardPanels.CHOSEN_GAP.x).is_greater(row_w - 6.0)


## Owner, 8 Dec 2026: "Picks left gems should use the empty gem image not darken them".
func test_spent_picks_show_the_empty_gem_not_a_darkened_gold_gem() -> void:
	# Arrange: 4 picks, 1 left
	var p: PickPips = auto_free(PickPips.new())
	p.total = 4
	p.left = 1
	# Act
	var spent := p.slot_look(3)
	var kept := p.slot_look(0)
	# Assert
	assert_object(spent["tex"]).is_same(ApGemRow.empty_texture())
	assert_object(spent["mod"]).is_equal(Color.WHITE)
	assert_object(kept["tex"]).is_same(Gilt.part("cost_gem"))
