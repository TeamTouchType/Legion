extends GdUnitTestSuite
## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): Series.deck_upgrades is
## parallel to Series.decks and kept in lockstep by every deck mutation (starter, custom, draft, the
## rewards), normalised when a deck is set, saved and loaded (old saves: all empty), and passed to
## the game as MatchEngine config `upgrades`.

const DraftHelper := preload("res://tests/helpers/draft_helper.gd")

const SMALL := {"unit": 2, "spell": 1, "trap": 0, "power": 0, "extra": 1}


func _assert_lockstep(s: Series) -> void:
	for p in 2:
		assert_int(s.deck_upgrades[p].size()).is_equal(s.decks[p].size())
		for u in s.deck_upgrades[p]:
			assert_bool(u is Array).is_true()


func _rewards_series() -> Series:
	var s := Series.new()
	s.setup({"seed": 21, "best_of": 3})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(s.game.active, {"t": "concede"})
	return s


func test_starter_deck_sets_empty_upgrades_for_every_copy() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 21})
	# Act
	s.submit(0, {"t": "pick_starter", "index": 0})
	# Assert
	assert_int(s.deck_upgrades[0].size()).is_equal(s.decks[0].size())
	for u in s.deck_upgrades[0]:
		assert_array(u).is_empty()


func test_custom_deck_sets_empty_upgrades_for_every_copy() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 21})
	# Act
	assert_str(s.submit(0, {"t": "custom_deck", "name": "X", "cards": [1, 1, 13, 82]})).is_empty()
	# Assert
	assert_int(s.deck_upgrades[0].size()).is_equal(4)


func test_draft_build_sets_upgrades_in_lockstep() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 21, "deck_mode": "draft", "draft_quota": SMALL})
	for p in 2:
		while not s.draft_complete(p):
			assert_str(s.submit(p, {"t": "draft_pick", "index": 0})).is_empty()
	# Act
	DraftHelper.confirm(s, 0)
	DraftHelper.confirm(s, 1)
	# Assert
	_assert_lockstep(s)
	assert_str(s.stage).is_equal(Series.STAGE_GAME)


func test_every_reward_keeps_upgrades_in_lockstep() -> void:
	# Arrange: an upgraded copy at index 5 must stay with its card through every mutation.
	var s := _rewards_series()
	s.deck_upgrades[0][5] = ["economy"]
	var marked: int = s.decks[0][5]
	# Act: Draft a card (1), remove index 0 (1), change basics (1), add a basic (1).
	s.submit(0, {"t": "reward_type", "category": "unit"})
	s.submit(0, {"t": "reward_add", "index": 0})
	_assert_lockstep(s)
	s.submit(0, {"t": "reward_remove", "deck_index": 0})
	_assert_lockstep(s)
	s.submit(0, {"t": "reward_basic", "to_type": "Fire", "to_race": "Beast"})
	_assert_lockstep(s)
	s.submit(0, {"t": "reward_extra_basic"})
	_assert_lockstep(s)
	# Assert: the marked copy moved down one index with its upgrade.
	assert_int(int(s.decks[0][4])).is_equal(marked)
	assert_array(s.deck_upgrades[0][4]).is_equal(["economy"])
	# Seat 1: Add (3), Duplicate refused, Upgrade refused, remove by card id (1).
	s.submit(1, {"t": "reward_choose", "card_id": 13})
	_assert_lockstep(s)
	s.submit(1, {"t": "reward_remove", "card_id": int(s.decks[1][0])})
	_assert_lockstep(s)
	assert_str(s.stage).is_equal(Series.STAGE_FIRST)


func test_change_basics_keeps_the_index_and_the_upgrades_of_a_basic_copy() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][1] = ["innate"]
	# Act
	assert_str(s.submit(0, {"t": "reward_basic", "to_type": "Fire", "to_race": "Beast"})).is_empty()
	# Assert
	assert_int(int(s.decks[0][1])).is_equal(Series.basic_for("Fire", "Beast"))
	assert_array(s.deck_upgrades[0][1]).is_equal(["innate"])


func test_duplicate_and_upgrade_keep_lockstep() -> void:
	# Arrange
	var s := _rewards_series()
	# Act
	s.submit(0, {"t": "reward_duplicate", "deck_index": 6})
	_assert_lockstep(s)
	s.submit(0, {"t": "reward_duplicate", "deck_index": 6})
	# Assert
	_assert_lockstep(s)
	assert_int(s.decks[0].count(s.decks[0][6])).is_equal(3)


func test_deck_upgrades_survive_save_and_load() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][5] = ["economy", "empower"]
	s.deck_upgrades[1][2] = ["vitality"]
	# Act
	var d = JSON.parse_string(JSON.stringify(s.to_save()))
	var r := Series.from_save(d)
	# Assert
	_assert_lockstep(r)
	assert_array(r.deck_upgrades[0][5]).is_equal(["economy", "empower"])
	assert_array(r.deck_upgrades[1][2]).is_equal(["vitality"])
	assert_array(r.deck_upgrades[0][0]).is_empty()


func test_old_save_without_deck_upgrades_loads_all_empty() -> void:
	# Arrange
	var s := _rewards_series()
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	d.erase("deck_upgrades")
	# Act
	var r := Series.from_save(d)
	# Assert
	_assert_lockstep(r)
	for p in 2:
		for u in r.deck_upgrades[p]:
			assert_array(u).is_empty()


func test_normalise_drops_unknown_keys_duplicates_and_innate_on_extra_deck_cards() -> void:
	# Arrange
	var s := _rewards_series()
	var extra_i := 13      # deck 0's first Extra Deck card
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	d["deck_upgrades"] = [[["bogus", "economy", "economy"]], []]
	d["deck_upgrades"][0].resize(extra_i + 1)
	d["deck_upgrades"][0][extra_i] = ["innate", "vitality"]
	# Act
	var r := Series.from_save(d)
	# Assert
	_assert_lockstep(r)
	assert_array(r.deck_upgrades[0][0]).is_equal(["economy"])
	assert_array(r.deck_upgrades[0][extra_i]).is_equal(["vitality"])


func test_next_game_receives_the_upgrades_parallel_to_the_decks() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][5] = ["economy"]
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	s.submit(s.last_loser, {"t": "first_player", "who": 0})
	# Act
	s.submit(0, {"t": "start_duel"})
	s.submit(1, {"t": "start_duel"})
	# Assert
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	assert_array(s.game.config["upgrades"][0]).is_equal(s.deck_upgrades[0])
	var found := 0
	for uid in s.game.cards:
		var inst: Dictionary = s.game.cards[uid]
		if int(inst["owner"]) == 0 and inst["upgrades"] == ["economy"]:
			found += 1
			assert_int(int(inst["id"])).is_equal(int(s.decks[0][5]))
	assert_int(found).is_equal(1)
