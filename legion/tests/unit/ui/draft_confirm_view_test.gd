extends GdUnitTestSuite
## Owner feedback 22 Oct, J30: once every card is drafted the draft screen shows Confirm
## selections (the deck locks in only then): the complete pane has its own Change button for the basic
## unit, and the picks are summed per category.
## Story: design/owner-feedback-2026-10-22.md J30.

const View := preload("res://src/ui/game/deck_select_view.gd")


func _dr(complete: bool) -> Dictionary:
	return {"categories": ["unit", "spell", "extra"], "labels": {"unit": "Unit", "spell": "Spell", "extra": "Extra Deck"},
		"left": {"unit": 0, "spell": 0, "extra": 0} if complete else {"unit": 1, "spell": 0, "extra": 0},
		"category": "" if complete else "unit", "complete": complete, "basic_copies": 3,
		"basic": Series.card_summary(Series.basic_for("Water", "Mage"))}


func test_j30_left_panel_keeps_the_basic_unit_while_drafting() -> void:
	var v: DeckSelectView = View.new(null)
	var ft: Control = auto_free(v.category_tabs(_dr(false)))
	add_child(ft)
	assert_object(ft.find_child("BasicChip", true, false)).is_not_null()


func test_j30_complete_draft_opens_no_category_and_confirms_from_the_pane() -> void:
	# Gilt (5 Dec 2026): the basic unit stays changeable from the left panel until Confirm deck.
	var v: DeckSelectView = View.new(null)
	var ft: DeckSelectView.CategoryList = auto_free(v.category_tabs(_dr(true)))
	add_child(ft)
	assert_str(ft.selected).is_empty()
	var pane: Control = auto_free(v.confirm_pane(_dr(true)))
	add_child(pane)
	assert_object(pane.find_child("ConfirmSelections", true, false)).is_not_null()
	assert_object(pane.find_child("ChangeBasicComplete", true, false)).is_not_null()


func test_j30_drafted_counts_group_the_extra_deck_kinds() -> void:
	var picked := [{"category": "unit"}, {"category": "unit"}, {"category": "fusion"}, {"category": "arcane"},
		{"category": "spirit"}, {"category": "spell"}]
	assert_dict(View.drafted_counts(picked)).is_equal({"unit": 2, "extra": 3, "spell": 1})
