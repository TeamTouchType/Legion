extends GdUnitTestSuite
## B32 (owner, 7 Dec 2026, bug): a custom deck of 8 Basic Mages and nothing else showed no preview on the deck
## select screen before a game. Cause: the old tile's preview strip took its cards from
## GameSeriesOverlay._key_cards, which skips every Basic unit, so a deck of Basic units only had none. Now the
## deck select tile is the Decks page's (B33) and its cover comes from DeckFacts.showcase, which falls back to a
## Basic unit. (Watched failing first on the old tile: 0 preview cards.)


func _mages() -> Array:
	var out: Array = []
	for i in 8:
		out.append(1)   # Basic Mage
	return out


func test_a_deck_of_only_basic_units_has_a_preview() -> void:
	CardDB.ensure_loaded()
	var deck := {"name": "Mages", "cards": _mages(), "description": "", "structure": false, "index": 0}
	var t: DeckTile = auto_free(DeckSelectView.make_tile(deck))
	add_child(t)
	assert_int(t.cover_id()).is_equal(1)
	assert_object(t.cover_art()).is_not_null()


func test_showcase_falls_back_to_basic_units_after_the_rest() -> void:
	CardDB.ensure_loaded()
	assert_array(DeckFacts.showcase(_mages(), 3)).is_equal([1])
	# A real card leads a Basic unit with more copies.
	assert_int(int(DeckFacts.showcase(_mages() + [36], 1)[0])).is_equal(36)
