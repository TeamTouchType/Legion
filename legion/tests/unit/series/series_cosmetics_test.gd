extends GdUnitTestSuite
## Owner, 10 Dec 2026 b (#33): each seat's table and card back travel in the series view ("cosmetics"), so the
## board draws the opponent's table on its top half and their back on their cards. Bots play their deck's
## combination (DeckCosmetics, data/deck_cosmetics.json), the tutorial opponent a fixed one, an online player
## their own (cfg "cosmetics", NetSession).

const FIRE_DECK := [111, 111, 111, 33, 214, 214, 111, 6]   # Ember Hatchlings: Fire Dragon whelps


func before_test() -> void:
	DeckCosmetics.reset_cache()


func _bot_series(bot_deck: int) -> Series:
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bot"], "mode": "bot"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": bot_deck})
	return s


func test_a_deck_plays_its_most_common_types_combination() -> void:
	# Act
	var c := DeckCosmetics.for_deck("Some Fire deck", FIRE_DECK)
	# Assert
	assert_str(DeckCosmetics.dominant_type(FIRE_DECK)).is_equal("Fire")
	assert_dict(c).is_equal({"table": "volcano", "back": "wyrm"})


func test_a_named_entry_wins_over_the_type() -> void:
	# "Gates of the Underworld" is a Fire boss deck with its own entry (the obsidian back, not the wyrm).
	var c := DeckCosmetics.for_deck("Gates of the Underworld", FIRE_DECK)
	assert_dict(c).is_equal({"table": "volcano", "back": "runes"})


func test_a_deck_without_types_plays_the_fallback() -> void:
	assert_dict(DeckCosmetics.for_deck("", [])).is_equal(DeckCosmetics.fallback())


func test_sanitize_keeps_only_short_string_pairs() -> void:
	assert_dict(DeckCosmetics.sanitize({"table": "storm", "back": "sun", "x": 1})).is_equal({"table": "storm", "back": "sun"})
	assert_dict(DeckCosmetics.sanitize({"table": "storm"})).is_empty()
	assert_dict(DeckCosmetics.sanitize({"table": 3, "back": "sun"})).is_empty()
	assert_dict(DeckCosmetics.sanitize({"table": "x".repeat(200), "back": "sun"})).is_empty()
	assert_dict(DeckCosmetics.sanitize("storm")).is_empty()


func test_every_bot_deck_has_a_known_table_and_back() -> void:
	# Arrange: every campaign enemy deck and every Structure deck (the bot practice decks).
	var decks: Array = CampaignDecks.load_all() + Series.load_starters()
	assert_int(decks.size()).is_greater(20)
	var combos := {}
	for d in decks:
		# Act
		var c := DeckCosmetics.for_deck(String(d["name"]), d["main"] + d["extra"])
		# Assert
		assert_bool(Customisation.has_table(String(c["table"]))).override_failure_message("%s: table %s" % [d["name"], c["table"]]).is_true()
		assert_bool(Customisation.has_card_back(String(c["back"]))).override_failure_message("%s: back %s" % [d["name"], c["back"]]).is_true()
		combos["%s/%s" % [c["table"], c["back"]]] = true
	# The decks are dressed in several combinations, not all one.
	assert_int(combos.size()).is_greater_equal(6)


func test_the_tutorial_opponent_has_a_known_fixed_combination() -> void:
	var t := DeckCosmetics.tutorial()
	assert_bool(Customisation.has_table(String(t["table"]))).is_true()
	assert_bool(Customisation.has_card_back(String(t["back"]))).is_true()


func test_bot_seat_view_carries_a_random_pair_from_the_pool() -> void:
	# Owner, 11 Dec 2026: a bot practice series picks the bot's table and back at random (was its deck's pair).
	var s := _bot_series(1)
	var pool: Dictionary = DeckCosmetics.config()["random"]
	# Act
	var v := s.view_for(0)
	# Assert: the bot's seat has a pair from the pool; mine is empty (the viewer's own choice).
	assert_array(v["cosmetics"]).has_size(2)
	assert_bool(String(v["cosmetics"][1]["table"]) in pool["tables"]).is_true()
	assert_bool(String(v["cosmetics"][1]["back"]) in pool["backs"]).is_true()
	assert_dict(v["cosmetics"][0]).is_empty()


func test_the_bots_random_pair_is_kept_for_the_whole_series() -> void:
	var s := _bot_series(1)
	var first := s.seat_cosmetics(1)
	# Act: ask again, as every game and view of the series does.
	for i in 5:
		assert_dict(s.seat_cosmetics(1)).is_equal(first)
	# Assert: it is stored in the series' config, so a saved series keeps it.
	assert_dict(s.cfg["cosmetics"][1]).is_equal(first)


func test_different_series_can_pick_different_pairs() -> void:
	var seen := {}
	for seed in 12:
		var s := Series.new()
		s.setup({"seed": 100 + seed, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bot"], "mode": "bot"})
		s.submit(0, {"t": "pick_starter", "index": 0})
		s.submit(1, {"t": "pick_starter", "index": 1})
		seen[JSON.stringify(s.seat_cosmetics(1))] = true
	assert_int(seen.size()).is_greater(1)


func test_campaign_enemy_seat_plays_the_enemy_decks_combination() -> void:
	# Arrange: a campaign fight against Ember Hatchlings.
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 1, "names": ["Ana", "Ember Hatchlings"], "mode": "campaign", "deck_mode": "starter",
		"campaign_room": {"kind": "combat", "hp": 60, "max_hp": 60, "decks": [FIRE_DECK.duplicate(), FIRE_DECK.duplicate()],
			"upgrades": [[], []], "deck_name": "Mine", "enemy_name": "Ember Hatchlings"}})
	# Act
	var cos: Array = s.view_for(0)["cosmetics"]
	# Assert
	assert_dict(cos[1]).is_equal({"table": "volcano", "back": "wyrm"})


func test_seat_choices_from_the_config_are_kept_and_saved() -> void:
	# Arrange: an online series: both players' own choices.
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 1, "deck_mode": "starter", "names": ["Host", "Guest"], "mode": "lan",
		"cosmetics": [{"table": "lagoon", "back": "sun"}, {"table": "storm", "back": "tide"}]})
	# Act
	var v := s.view_for(1)
	var sv := s.spectator_view(0)
	# Assert
	assert_dict(v["cosmetics"][0]).is_equal({"table": "lagoon", "back": "sun"})
	assert_dict(v["cosmetics"][1]).is_equal({"table": "storm", "back": "tide"})
	assert_array(sv["cosmetics"]).is_equal(v["cosmetics"])
	assert_array(s.cfg["cosmetics"]).has_size(2)   # the cfg is what a save keeps


func test_set_seat_cosmetics_replaces_one_seat_and_drops_junk() -> void:
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 1, "deck_mode": "starter", "names": ["Host", "Guest"], "mode": "lan"})
	s.set_seat_cosmetics(1, {"table": "storm", "back": "tide"})
	assert_dict(s.seat_cosmetics(1)).is_equal({"table": "storm", "back": "tide"})
	assert_dict(s.seat_cosmetics(0)).is_empty()
	s.set_seat_cosmetics(1, {"table": ["x"]})
	assert_dict(s.seat_cosmetics(1)).is_empty()
	s.set_seat_cosmetics(7, {"table": "storm", "back": "tide"})   # no such seat: nothing changes
	assert_array(s.cfg["cosmetics"]).has_size(2)


func test_a_series_without_cosmetics_leaves_both_seats_to_the_viewer() -> void:
	# No cosmetics in the config: both seats are the viewer's own choice (the board falls back to Customisation).
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	assert_array(s.view_for(0)["cosmetics"]).is_equal([{}, {}])


func test_tutorial_series_dresses_the_opponent() -> void:
	# Arrange / Act
	var th: TutorialHost = auto_free(TutorialHost.new())
	add_child(th)
	th.start({"lesson": 0})
	# Assert
	var cos: Array = th.series.view_for(1 - TutorialLessons.OPPONENT)["cosmetics"]
	assert_dict(cos[TutorialLessons.OPPONENT]).is_equal(DeckCosmetics.tutorial())
