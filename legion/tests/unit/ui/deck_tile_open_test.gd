extends GdUnitTestSuite
## Gilt deck tile (UI redesign, owner 5 Dec 2026; deck-select.png): Choose deck selects the tile in place
## (its button becomes "SELECTED", nothing is rebuilt), View full list asks for the full card list (a
## modal), a double click confirms; a tile another locked-in deck excludes cannot be chosen.


func _tile(sel: bool = false) -> DeckTile:
	var main := [Series.card_summary(112), Series.card_summary(112), Series.card_summary(36)]
	var t: DeckTile = auto_free(DeckTile.new({"title": "Deck", "theme": "A theme", "main": main, "extra": [], "btn_text": "Choose deck", "selected": sel}))
	add_child(t)
	return t


func test_choose_deck_asks_for_the_selection_and_selected_replaces_the_button() -> void:
	var t := _tile()
	var picked := [0]
	t.picked.connect(func(): picked[0] += 1)
	t.pick_button.pressed.emit()
	assert_int(picked[0]).is_equal(1)
	t.selected = true
	assert_bool(t.pick_button.visible).is_false()
	assert_bool((t.find_child("Selected", true, false) as Control).visible).is_true()
	t.selected = false
	assert_bool(t.pick_button.visible).is_true()


func test_view_full_list_asks_for_the_list() -> void:
	var t := _tile()
	var asked := [0]
	t.toggled.connect(func(): asked[0] += 1)
	t.list_button.pressed.emit()
	assert_int(asked[0]).is_equal(1)


func test_tile_shows_its_description_counts_and_key_cards() -> void:
	var t := _tile(true)
	assert_object(t.find_child("Description", true, false)).is_not_null()
	assert_str((t.find_child("Count_main", true, false) as Label).text).is_equal("3")
	assert_object(t.find_child("Count_extra", true, false)).is_null()
	assert_int(t.cards.size()).is_greater(0)
	assert_bool((t.cards[0] as CardWidget).flip_on_hover).is_true()


func test_locked_tile_cannot_be_chosen() -> void:
	var t := _tile()
	t.locked = true
	assert_bool(t.pick_button.disabled).is_true()
