extends GdUnitTestSuite
## Owner feedback of 11 Dec 2026 on the "Your deck" modal after a draft (DeckView.open_modal): the Extra deck's count
## is not blue (#20: the same light gold as the Main deck's), and the chart button keeps clear of the close button
## (#21).


func _open() -> GiltModal:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var m := DeckView.open_modal(host, DeckView.run_cards([1, 1, 13, 59]), "Your deck", "Deck · 4", Vector2(1200, 800))
	CardReveal.cancel(m)
	return m


func test_both_deck_counts_are_the_same_gold() -> void:
	# Arrange / Act
	var m := _open()
	# Assert
	var main_val := m.find_child("MainDeck", true, false).find_child("Value", true, false) as Label
	var extra_val := m.find_child("ExtraDeck", true, false).find_child("Value", true, false) as Label
	assert_str(extra_val.text).is_equal("1")
	assert_object(extra_val.get_theme_color("font_color")).is_equal(DeckView.COUNT_INK)
	assert_object(main_val.get_theme_color("font_color")).is_equal(DeckView.COUNT_INK)


func test_the_draft_panels_extra_count_is_gold_too() -> void:
	var g: DeckCardGrid = auto_free(DeckCardGrid.new())
	var val: Label = g.sections["extra"]["value"]
	assert_object(val.get_theme_color("font_color")).is_equal(DeckView.COUNT_INK)


func test_the_chart_button_keeps_clear_of_the_close_button() -> void:
	# Arrange
	var m := _open()
	# Act: lay the head out.
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	var chart := m.head.find_child("StatsButton", false, false) as Control
	assert_object(chart).is_not_null()
	assert_int(chart.get_index()).is_equal(m.close_button.get_index() - 1)
	var gap := m.close_button.position.x - chart.get_rect().end.x
	assert_float(gap).is_greater_equal(float(DeckView.HEAD_BUTTON_GAP))
