extends GdUnitTestSuite
## L23 (design/owner-feedback-2026-11-05.md): Symbiote Larva (156) and Symbiote Siphonophore (157) are
## transformation-only. They are hidden from every collection surface (draft pools, reward offers, the deck
## builder, the card library, starter decks) through the one predicate CardDB.is_collectible, and a
## saved deck or series holding them gets their base card (Symbiote Spawn, 155).

const SPAWN := 155
const LARVA := 156
const SIPHONOPHORE := 157
const MAGE := 1
## 2026-11-10: three more transformation-only forms: Avatar of the Flame Spirit (from Edwin, 16), Solomon, the
## Tyrannical (from Solomon, the Captain, 37) and The Great Leviathan (from Divine Serpent - Soul, 160).
const TRANSFORMED_2026_11_10 := [14, 181, 197]
const BASES_2026_11_10 := [16, 37, 160]
## 2026-11-17 (owner): The Lone Warrior (from The Sweeper, 29), Angered Komodo and Bloodlust Komodo (from
## Battle Komodo, 35) and Zadus The Disavowed (from Soul of Burning Revenge, 202) are transformation-only.
const TRANSFORMED_2026_11_17 := [38, 199, 200, 203]
const BASES_2026_11_17 := [29, 35, 202]
## 2026-11-18 (owner): the five Gods are transformation-only Units, reached from their Souls.
const TRANSFORMED_2026_11_18 := [21, 201, 22, 23, 161]
const BASES_2026_11_18 := [209, 204, 205, 206, 208]
## 2026-11-24 (owner): Shameful Regret (232) is the transformation-only form of Obsessive Gratification (229).
const TRANSFORMED_2026_11_24 := [232]
const TRANSFORMED_2026_12_07 := [15]   # Alasdair the Invoker (from Alasdair the Inventor, 40)
## 2026-12-09 (b): the Domain Tesseract versions (from Domain Tesseract - Type 236 / Race 244). 10 Dec 2026 (b): deleted
## from the card database (CardDB.RETIRED), so none is a card at all now.
const TRANSFORMED_2026_12_09 := [237, 238, 239, 240, 241, 242, 243, 245, 246, 247, 248, 249, 250]


func test_only_the_transformed_forms_are_not_collectible() -> void:
	assert_bool(CardDB.is_collectible(SPAWN)).is_true()
	assert_bool(CardDB.is_collectible(LARVA)).is_false()
	assert_bool(CardDB.is_collectible(SIPHONOPHORE)).is_false()
	assert_bool(CardDB.is_collectible(-5)).is_false()
	var ids := CardDB.collectible().map(func(d): return int(d["id"]))
	assert_int(ids.size()).is_equal(CardDB.all().size() - 2 - TRANSFORMED_2026_11_10.size() - TRANSFORMED_2026_11_17.size()
		- TRANSFORMED_2026_11_18.size() - TRANSFORMED_2026_11_24.size() - TRANSFORMED_2026_12_07.size())
	assert_array(ids).not_contains(TRANSFORMED_2026_12_09)
	for id in TRANSFORMED_2026_12_09:
		assert_bool(CardDB.has(id)).is_false()
	assert_array(ids).contains([236, 244])
	assert_array(ids).not_contains([LARVA, SIPHONOPHORE])
	assert_array(ids).not_contains(TRANSFORMED_2026_11_10)
	assert_array(ids).not_contains(TRANSFORMED_2026_11_17)
	assert_array(ids).not_contains(TRANSFORMED_2026_11_18)
	assert_array(ids).not_contains(TRANSFORMED_2026_11_24)
	assert_array(ids).not_contains(TRANSFORMED_2026_12_07)
	assert_array(ids).contains([229])
	assert_array(ids).contains(BASES_2026_11_18)
	assert_array(ids).contains([SPAWN])
	assert_array(ids).contains(BASES_2026_11_10)
	assert_array(ids).contains(BASES_2026_11_17)


func test_transformation_chain_helpers() -> void:
	assert_int(CardDB.transforms_into(SPAWN)).is_equal(LARVA)
	assert_int(CardDB.transforms_into(LARVA)).is_equal(SIPHONOPHORE)
	assert_int(CardDB.transforms_into(SIPHONOPHORE)).is_equal(-1)
	assert_int(CardDB.transforms_into(MAGE)).is_equal(-1)
	assert_int(CardDB.transformation_base(SIPHONOPHORE)).is_equal(SPAWN)
	assert_int(CardDB.transformation_base(LARVA)).is_equal(SPAWN)
	assert_int(CardDB.transformation_base(MAGE)).is_equal(MAGE)
	assert_array(CardDB.sanitize_deck([LARVA, MAGE, SIPHONOPHORE, 99999])).is_equal([SPAWN, MAGE, SPAWN, 99999])


func test_draft_pools_and_reward_offers_never_hold_a_transformed_form() -> void:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 1})
	for cat in ["unit", "spell", "trap", "power", "extra"]:
		var pool: Array = s._draft_pool(cat)
		assert_array(pool).not_contains([LARVA, SIPHONOPHORE])
		var rewards: Array = Series.reward_pool(cat)
		assert_array(rewards).not_contains([LARVA, SIPHONOPHORE])
	assert_array(s._draft_pool("unit")).contains([SPAWN])
	assert_array(Series.reward_pool("unit")).contains([SPAWN])


func test_starter_decks_hold_only_collectible_cards() -> void:
	for dk in Series.load_starters():
		for id in dk["main"] + dk["extra"]:
			assert_bool(CardDB.is_collectible(int(id))).override_failure_message("%s holds %d" % [dk["name"], int(id)]).is_true()


func test_deck_builder_and_card_list_list_the_transformed_forms() -> void:
	var db := DeckBuilder.new()
	add_child(db)
	auto_free(db)
	# 2026-12-03 (owner): the deck builder holds the forms; batch 2 (FB-5) lists them while Transformed is
	# ticked (the default; card_browser_filters_test), view only. Owner D3 (6 Dec 2026): they look like
	# every other card (no dark tint or mark); no "N in deck" line under them.
	for id in [LARVA, SIPHONOPHORE]:
		assert_bool(db.browser.is_shown(id)).is_true()
		assert_object(db.browser.cell_widget(id).get_node_or_null("TransformOnlyMark")).is_null()
		assert_str(db.browser.pips(id).mode).is_equal("form")
	assert_bool(db.browser.is_shown(SPAWN)).is_true()
	# Playtest 2 Dec 2026 (owner): the card list shows them too.
	var cl := CardListScreen.new()
	add_child(cl)
	auto_free(cl)
	for id in [LARVA, SIPHONOPHORE]:
		assert_object(cl.browser.cell(id)).is_not_null()
		assert_that(cl.browser.cell_widget(id).modulate).is_equal(Color.WHITE)
		assert_str(cl.browser.pips(id).mode).is_equal("form")
	assert_object(cl.browser.cell(SPAWN)).is_not_null()
	assert_str(cl.browser.pips(SPAWN).mode).is_equal("owned")


func test_custom_deck_with_a_transformed_form_locks_in_its_base_card() -> void:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 1})
	assert_str(s.submit(0, {"t": "custom_deck", "name": "Old", "cards": [LARVA, MAGE, SIPHONOPHORE]})).is_empty()
	assert_array(s.decks[0]).is_equal([SPAWN, MAGE, SPAWN])


func test_saved_series_with_a_transformed_form_resumes_with_its_base_card() -> void:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 1})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	var d := s.to_save()
	d["decks"][0] = [LARVA, MAGE, MAGE]
	var back := Series.from_save(JSON.parse_string(JSON.stringify(d)))
	assert_object(back).is_not_null()
	assert_array(back.decks[0]).is_equal([SPAWN, MAGE, MAGE])


func test_saved_custom_deck_lists_its_base_card() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	DeckStore.save_deck("L23 transform test", [SIPHONOPHORE, MAGE])
	var found := DeckStore.list().filter(func(e): return e["name"] == "L23 transform test")
	DeckStore.delete_deck("L23 transform test")
	assert_int(found.size()).is_equal(1)
	assert_array(found[0]["cards"]).is_equal([SPAWN, MAGE])
