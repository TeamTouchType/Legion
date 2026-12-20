extends GdUnitTestSuite
## Versus the bot (owner, 10 Dec 2026, batch b, #19): "if they don't pick that option we should make sure the bot picks
## a matching deck". The bot (seat 1 of a "bot" series) waits for the player's deck and then brings the Structure deck
## of comparable strength (BotDrafter.matched_starter: within MATCH_TOLERANCE of the player's deck score, else the
## closest; never the very same list); a player who drafts meets a drafting bot. Other series (online, arena tests with
## two bots) keep the strongest Structure deck at once.


var _decks := BotDeckScore.new(BotWeights.new())

func _series(mode: String, deck_mode: String = "starter", pick: bool = false) -> Series:
	var s := Series.new()
	s.setup({"seed": 19, "best_of": 3, "deck_mode": deck_mode, "mode": mode, "names": ["Player", "Bot"], "bot_deck_pick": pick})
	return s


func _drafter() -> BotDrafter:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	return BotDrafter.new(1, r)


func test_the_bot_waits_for_the_players_deck_then_matches_its_strength() -> void:
	# Arrange
	var s := _series("bot")
	var bot := _drafter()
	# Act / Assert 1: nothing until the player has locked a deck in
	assert_dict(bot.series_command(s)).is_empty()
	# Act 2: the player brings Structure deck 3 as a custom deck
	var mine: Array = s.starters[3]["main"] + s.starters[3]["extra"]
	assert_str(s.submit(0, {"t": "custom_deck", "cards": mine, "name": "Mine"})).is_empty()
	var cmd := bot.series_command(s)
	# Assert 2: a Structure deck pick, close in score to the player's deck, not the same list
	assert_str(String(cmd.get("t", ""))).is_equal("pick_starter")
	var i := int(cmd["index"])
	assert_int(i).is_not_equal(3)
	var want := _decks.score(mine)
	var got := _decks.score(s.starters[i]["main"] + s.starters[i]["extra"])
	var best_gap := INF
	for k in s.starters.size():
		if k == 3:
			continue
		best_gap = minf(best_gap, absf(_decks.score(s.starters[k]["main"] + s.starters[k]["extra"]) - want))
	assert_float(absf(got - want)).is_less_equal(maxf(best_gap, absf(want) * _decks.w.match_tolerance) + 0.001)
	# And the series starts once the bot locks it in
	assert_str(s.submit(1, cmd)).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_GAME)


func test_a_weak_deck_meets_a_weaker_bot_deck_than_a_strong_one() -> void:
	# Arrange: the weakest and the strongest Structure decks by score
	var s := _series("bot")
	var scores: Array = []
	for k in s.starters.size():
		scores.append(_decks.score(s.starters[k]["main"] + s.starters[k]["extra"]))
	var lo := scores.find(scores.min())
	var hi := scores.find(scores.max())
	var bot := _drafter()
	# Act
	var vs_weak := bot.matched_starter(s.starters, s.starters[lo]["main"] + s.starters[lo]["extra"])
	var vs_strong := bot.matched_starter(s.starters, s.starters[hi]["main"] + s.starters[hi]["extra"])
	# Assert: the bot's deck follows the player's strength (and is never the same list)
	assert_int(vs_weak).is_not_equal(lo)
	assert_int(vs_strong).is_not_equal(hi)
	assert_float(float(scores[vs_weak])).is_less(float(scores[vs_strong]))


func test_a_drafting_player_meets_a_drafting_bot() -> void:
	var s := _series("bot", "draft")
	var cmd := _drafter().series_command(s)
	assert_str(String(cmd.get("t", ""))).starts_with("draft_")


func test_the_player_choosing_the_bots_deck_leaves_the_bot_waiting() -> void:
	var s := _series("bot", "starter", true)
	s.submit(0, {"t": "pick_starter", "index": 0})
	assert_dict(_drafter().series_command(s)).is_empty()


func test_other_series_keep_the_strongest_structure_deck_at_once() -> void:
	for mode in ["lan", "steam", ""]:
		var s := _series(mode)
		var bot := _drafter()
		var cmd := bot.series_command(s)
		assert_str(String(cmd.get("t", ""))).override_failure_message(mode).is_equal("pick_starter")
		assert_int(int(cmd["index"])).is_equal(bot.best_starter(s.starters))
	# Seat 0 of a bot series (a test driving both seats) never waits on the other.
	var b := _series("bot")
	var seat0 := BotDrafter.new(0)
	assert_str(String(seat0.series_command(b).get("t", ""))).is_equal("pick_starter")
