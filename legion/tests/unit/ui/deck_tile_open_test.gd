extends GdUnitTestSuite
## The deck select tile (B33, owner 7 Dec 2026: the Decks page's tile plus View full list): a click selects it
## in place (nothing is rebuilt), View full list asks for the full card list (a modal), a double click confirms;
## a tile another locked-in deck excludes cannot be chosen.


func _tile(sel: bool = false) -> DeckTile:
	var t: DeckTile = auto_free(DeckTile.new({"name": "Deck", "cards": [112, 112, 36], "description": "A theme"}))
	t.selected = sel
	add_child(t)
	return t


func test_a_click_asks_for_the_selection_once() -> void:
	var t := _tile()
	var picked := [0]
	t.picked.connect(func(): picked[0] += 1)
	t.pressed.emit()
	assert_int(picked[0]).is_equal(1)
	t.selected = true
	t.pressed.emit()   # already the selection: nothing more
	assert_int(picked[0]).is_equal(1)


func test_double_click_confirms() -> void:
	var t := _tile()
	var chosen := [0]
	t.chosen.connect(func(): chosen[0] += 1)
	t.double_clicked.emit()
	assert_int(chosen[0]).is_equal(1)
	t.locked = true
	t.double_clicked.emit()
	assert_int(chosen[0]).is_equal(1)


func test_view_full_list_asks_for_the_list() -> void:
	var t := _tile()
	var asked := [0]
	t.list_requested.connect(func(): asked[0] += 1)
	t.list_button.pressed.emit()
	assert_int(asked[0]).is_equal(1)


func test_tile_is_the_deck_list_tile_with_a_footer() -> void:
	var t := _tile(true)
	await await_idle_frame()
	assert_object(t).is_instanceof(DeckListTile)
	assert_str(t.description_text()).is_equal("A theme")
	var meta := t.find_child("Meta", true, false) as DeckListTile.Meta
	var c := DeckFacts.counts([112, 112, 36])
	assert_int(meta.main).is_equal(int(c["main"]))
	assert_int(meta.extra).is_equal(int(c["extra"]))
	assert_float(t.size.x).is_equal(DeckListTile.TILE.x)
	assert_float(t.size.y).is_equal(DeckListTile.TILE.y + DeckTile.FOOT_H)
	# The footer sits under the counts line.
	assert_float(t.list_button.get_global_rect().position.y).is_greater_equal(meta.get_global_rect().end.y)


func test_locked_tile_cannot_be_chosen() -> void:
	var t := _tile()
	t.locked = true
	var picked := [0]
	t.picked.connect(func(): picked[0] += 1)
	t.pressed.emit()
	assert_int(picked[0]).is_equal(0)
	assert_bool(t.dimmed).is_true()
