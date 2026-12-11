extends GdUnitTestSuite
## Custom decks and the card collection (owner, 10 Dec 2026, design/card-collection.md): per-copy variant choices are
## saved with a deck (old decks: all Common), deck_problems lists cards not owned or owned too few times (Basic Units
## are free), play_block_reason refuses such a deck, and GemBank.spend keeps a spent counter.

const DECKS := "user://test_deck_ownership_decks.json"
const COLL := "user://test_deck_ownership_collection.json"
const GEMS := "user://test_deck_ownership_gems.cfg"
const BASIC := 1
const UNIT := 7
const SPELL := 80
const FUSION := 59

var _decks_path := ""


func before_test() -> void:
	_decks_path = DeckStore.PATH
	DeckStore.PATH = DECKS
	CardCollection.PATH = COLL
	PlayerProfile.path_override = GEMS
	_wipe()


func after_test() -> void:
	_wipe()
	DeckStore.PATH = _decks_path
	CardCollection.PATH = CardCollection.TEST_PATH
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	for p in [DECKS, COLL, GEMS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	CardCollection.reset_cache()
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func test_old_decks_load_with_no_variants() -> void:
	var f := FileAccess.open(DECKS, FileAccess.WRITE)
	f.store_string(JSON.stringify([{"name": "Old", "cards": [UNIT, UNIT, BASIC], "description": "", "created": 5}]))
	f.close()
	var d: Dictionary = DeckStore.list()[0]
	assert_dict(d["variants"]).is_empty()
	CardCollection.grant(UNIT, "holo")
	CardCollection.grant(UNIT)
	# No choice saved: the deck shows the owned variants, then Common.
	assert_array(DeckStore.variants_for(d, UNIT)).is_equal(["common", "holo"])


func test_variants_save_keep_and_trim() -> void:
	DeckStore.save_deck("V", [UNIT, UNIT, SPELL], "", 0, {str(UNIT): ["holo", "foil", "gilded"], str(SPELL): ["bogus"],
		"404": ["holo"], "junk": 1})
	var d: Dictionary = DeckStore.list()[0]
	assert_dict(d["variants"]).is_equal({str(UNIT): ["holo", "foil"]})
	# A save without variants keeps them; a rename carries them; a description edit keeps them.
	DeckStore.save_deck("V", [UNIT, SPELL])
	assert_dict(DeckStore.list()[0]["variants"]).is_equal({str(UNIT): ["holo"]})
	assert_bool(DeckStore.rename_deck("V", "W")).is_true()
	assert_dict(DeckStore.list()[0]["variants"]).is_equal({str(UNIT): ["holo"]})
	DeckStore.set_description("W", "text")
	assert_dict(DeckStore.list()[0]["variants"]).is_equal({str(UNIT): ["holo"]})
	# An explicit empty map clears them.
	DeckStore.save_deck("W", [UNIT, SPELL], null, 0, {})
	assert_dict(DeckStore.list()[0]["variants"]).is_empty()


func test_deck_problems_list_unowned_and_too_many() -> void:
	CardCollection.grant(UNIT)
	CardCollection.grant(BASIC)
	CardCollection.grant(BASIC)
	CardCollection.grant(BASIC)
	var deck := {"cards": [UNIT, UNIT, UNIT, SPELL, BASIC, BASIC, BASIC]}
	var probs := DeckStore.deck_problems(deck)
	assert_int(probs.size()).is_equal(2)
	var by_id := {}
	for p in probs:
		by_id[int(p["id"])] = p
	assert_str(by_id[UNIT]["kind"]).is_equal("too_many")
	assert_int(by_id[UNIT]["have"]).is_equal(1)
	assert_int(by_id[UNIT]["need"]).is_equal(3)
	assert_str(by_id[SPELL]["kind"]).is_equal("unowned")
	assert_int(DeckStore.missing_copies(deck)).is_equal(3)
	assert_str(DeckStore.play_block_reason(deck)).contains("3 cards")
	# Basic Units owned three times: nothing missing.
	assert_array(DeckStore.deck_problems([BASIC, BASIC, BASIC])).is_empty()
	assert_str(DeckStore.play_block_reason([BASIC])).is_empty()


## Owner, 11 Dec 2026: "Do not unlock the basics by default": a deck of unowned Basic Units is incomplete.
func test_basic_units_need_owned_copies_too() -> void:
	var probs := DeckStore.deck_problems([BASIC, BASIC])
	assert_int(probs.size()).is_equal(1)
	assert_str(probs[0]["kind"]).is_equal("unowned")
	assert_int(int(probs[0]["need"])).is_equal(2)
	assert_str(DeckStore.play_block_reason([BASIC])).contains("Incomplete")
	CardCollection.grant(BASIC)
	assert_str(DeckStore.play_block_reason([BASIC])).is_empty()
	assert_str(DeckStore.play_block_reason([BASIC, BASIC])).contains("Incomplete")


func test_owning_enough_copies_clears_the_block() -> void:
	var deck := [UNIT, UNIT, FUSION, BASIC]
	assert_str(DeckStore.play_block_reason(deck)).is_not_empty()
	CardCollection.grant(BASIC)
	CardCollection.grant(UNIT)
	CardCollection.grant(UNIT, "foil")
	CardCollection.grant(FUSION, "holo", "alt", "ultra")
	assert_array(DeckStore.deck_problems(deck)).is_empty()
	assert_str(DeckStore.play_block_reason(deck)).is_empty()


func test_size_caps_still_come_first() -> void:
	var big := []
	for i in DeckStore.MAX_CARDS + 1:
		big.append(BASIC)
	assert_str(DeckStore.play_block_reason(big)).is_equal(DeckStore.validate(big))


func test_spend_keeps_a_spent_counter_and_refuses_overdrafts() -> void:
	GemBank.add(500)
	assert_bool(GemBank.spend(150)).is_true()
	assert_bool(GemBank.spend(400)).is_false()
	assert_bool(GemBank.spend(0)).is_false()
	assert_bool(GemBank.spend(-5)).is_false()
	assert_int(GemBank.total()).is_equal(350)
	assert_int(GemBank.spent()).is_equal(150)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(350)
	assert_int(GemBank.spent()).is_equal(150)
