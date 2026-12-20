extends GdUnitTestSuite
## Owner feedback 22 Oct, J30: once every card is drafted the draft screen shows Confirm
## selections (the deck locks in only then): the complete pane has its own Change button for the basic
## unit, and the picks are summed per category.
## Story: design/owner-feedback-2026-10-22.md J30.

const View := preload("res://src/ui/game/draft_view.gd")


func _dr(complete: bool) -> Dictionary:
	return {"categories": ["unit", "spell", "extra"], "labels": {"unit": "Unit", "spell": "Spell", "extra": "Extra Deck"},
		"left": {"unit": 0, "spell": 0, "extra": 0} if complete else {"unit": 1, "spell": 0, "extra": 0},
		"category": "" if complete else "unit", "complete": complete, "basic_copies": 3,
		"basic": Series.card_summary(Series.basic_for("Water", "Mage"))}


func test_p9_left_panel_has_no_basic_unit_row() -> void:
	# Owner, 6 Dec 2026 (P9): no basic unit row among the categories. O24 (7 Dec 2026) put the basic unit's Change at
	# the panel's foot once the draft was done; owner, 8 Dec 2026: it is in the centre (confirm_pane) instead.
	for complete in [false, true]:
		var v: DraftView = View.new(null)
		var ft: Control = auto_free(v.category_tabs(_dr(complete)))
		add_child(ft)
		assert_object(ft.find_child("BasicChip", true, false)).is_null()
		assert_array(ft.find_children("*", "GiltSection", true, false)).is_empty()
		assert_object(ft.find_child("ChangeBasicComplete", true, false)).is_null()


func test_j30_complete_draft_opens_no_category_and_confirms_from_the_pane() -> void:
	# Owner, 9 Dec 2026: the basic unit picker is inline in the pane (no Change step) until Confirm deck.
	var v: DraftView = View.new(null)
	var ft: DraftView.CategoryList = auto_free(v.category_tabs(_dr(true)))
	add_child(ft)
	assert_str(ft.selected).is_empty()
	var pane: Control = auto_free(v.confirm_pane(_dr(true)))
	add_child(pane)
	assert_object(pane.find_child("ConfirmSelections", true, false)).is_not_null()
	assert_object(pane.find_child("BasicUnitPicker", true, false)).is_not_null()
	assert_object(pane.find_child("ChangeBasicComplete", true, false)).is_null()
