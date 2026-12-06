extends GdUnitTestSuite
## Owner feedback 2026-10-18: draft categories are drafted in any order; each shows its picks left and is
## disabled once its picks are all made. Gilt (5 Dec 2026): the categories are rows of the draft's left
## panel. Owner, 6 Dec 2026 (P3): the picks left as a short "N remaining" label, not diamonds.

const View := preload("res://src/ui/game/deck_select_view.gd")


func _tabs(left: Dictionary, current: String) -> DeckSelectView.CategoryList:
	var v: DeckSelectView = View.new(null)
	var dr := {"categories": ["unit", "spell", "trap"], "labels": {"unit": "Unit", "spell": "Spell", "trap": "Trap"},
		"left": left, "category": current}
	var ft: DeckSelectView.CategoryList = auto_free(v.category_tabs(dr))
	add_child(ft)
	return ft


func test_a_row_with_picks_left_is_enabled_and_shows_them() -> void:
	var ft := _tabs({"unit": 2, "spell": 3, "trap": 1}, "unit")
	var b := ft.tab("spell") as DeckSelectView.CategoryRow
	assert_bool(b.disabled).is_false()
	assert_str(b.remaining_label.text).is_equal("3 remaining")
	assert_bool(b.remaining_label.visible).is_true()
	assert_bool((b.find_child("Cost", true, false) as Control).visible).is_false()


func test_a_finished_category_row_is_disabled() -> void:
	var ft := _tabs({"unit": 0, "spell": 3, "trap": 1}, "spell")
	var b := ft.tab("unit") as RewardRow
	assert_bool(b.disabled).is_true()
	assert_object(b.find_child("DoneTick", true, false)).is_not_null()


func test_the_current_category_is_the_open_row() -> void:
	var ft := _tabs({"unit": 2, "spell": 3, "trap": 1}, "spell")
	assert_str(ft.selected).is_equal("spell")
	assert_bool((ft.tab("spell") as RewardRow).selected).is_true()
	assert_bool((ft.tab("unit") as RewardRow).selected).is_false()
