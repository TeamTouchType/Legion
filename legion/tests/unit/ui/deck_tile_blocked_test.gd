extends GdUnitTestSuite
## Review finding: a deck that breaks the deck caps (an old oversized save) cannot be chosen on the deck select
## screen. B33 (owner, 7 Dec 2026): the tile is the Decks page's, so the reason shows in its counts line, and the
## tile is veiled.


func _big() -> Array:
	var big := []
	big.resize(DeckStore.MAX_CARDS + 2)
	big.fill(1)
	return big


func test_blocked_tile_cannot_be_chosen() -> void:
	var cards := _big()
	var t: DeckTile = auto_free(DeckTile.new({"name": "Big", "cards": cards}, {}, DeckStore.validate(cards)))
	add_child(t)
	var picked := [0]
	t.picked.connect(func(): picked[0] += 1)
	t.pressed.emit()
	assert_int(picked[0]).is_equal(0)
	assert_bool(t.can_choose()).is_false()
	assert_bool(t.dimmed).is_true()
	assert_str((t.find_child("Meta", true, false) as DeckListTile.Meta).warn).is_equal("2 over")


func test_usable_tile_is_enabled() -> void:
	var t: DeckTile = auto_free(DeckTile.new({"name": "Ok", "cards": [1, 2]}))
	add_child(t)
	assert_bool(t.can_choose()).is_true()
	assert_bool(t.dimmed).is_false()
