extends GdUnitTestSuite
## Card collection (owner, 10 Dec 2026): the deck select page's "custom_deck" command carries the deck's copy looks
## (finishes / alt art from the deck's variant choices, resolved against the copies owned, and the chosen borders).

const PATH := "user://test_card_looks_deck_select.json"
const BASIC := 1
const UNIT := 7


func before_test() -> void:
	CardCollection.PATH = PATH
	_wipe()


func after_test() -> void:
	_wipe()
	CardCollection.PATH = CardCollection.TEST_PATH


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	CardCollection.reset_cache()


func test_deck_select_command_carries_the_local_looks() -> void:
	CardCollection.grant(UNIT, "foil")
	CardCollection.grant(UNIT, "holo")
	var d := {"name": "Mine", "cards": [UNIT, UNIT, BASIC], "variants": {str(UNIT): ["holo"]}}
	var cmd := DeckSelectView.custom_command(d)
	assert_str(cmd["t"]).is_equal("custom_deck")
	assert_dict(cmd["looks"]).is_equal({str(UNIT): {"v": ["holo", "foil"], "b": "standard"}})
	# Default-only decks send no looks.
	assert_bool(DeckSelectView.custom_command({"name": "Plain", "cards": [BASIC]}).has("looks")).is_false()
