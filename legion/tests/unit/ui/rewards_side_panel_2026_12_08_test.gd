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
