extends GdUnitTestSuite
## The series result's head (design reviews 1 and 2, 9 Dec 2026; GameSeriesOverlay.result_head): the kicker is always
## "SERIES · BEST OF n"; the title says who won (Victory / Defeat against the bot or a remote player, "<Name> wins"
## in hot-seat and for a spectator) unless the post-game gem screen has just shown it (a paying series, won or lost:
## owner, 10 Dec 2026, batch b, #6 / #19, a series versus the bot whose deck it picked; never a series against a friend).


## A best-of-3 series of `mode` that seat `winner` wins 2-0 (`pick`: the player chose the bot's deck).
func _over(mode: String, winner: int, pick: bool = false) -> Series:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 3, "deck_mode": "starter", "mode": mode, "names": ["Aster", "Briar"], "bot_deck_pick": pick})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.award_game(winner, "test")
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	s.submit(s.last_loser, {"t": "first_player", "who": 0})
	s.submit(0, {"t": "start_duel"})
	s.submit(1, {"t": "start_duel"})
	s.award_game(winner, "test")
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	return s


func test_a_series_against_a_friend_or_a_chosen_bot_deck_says_victory_or_defeat() -> void:
	# No gem screen ran (#6, #19), so the title says the outcome.
	for c in [["lan", false], ["steam", false], ["bot", true]]:
		var won := GameSeriesOverlay.result_head(_over(String(c[0]), 0, bool(c[1])).view_for(0), 0, false, false)
		assert_str(won["kicker"]).is_equal("SERIES · BEST OF 3")
		assert_str(won["title"]).override_failure_message(str(c)).is_equal("Victory")
		var lost := GameSeriesOverlay.result_head(_over(String(c[0]), 1, bool(c[1])).view_for(1), 1, false, false)
		assert_str(lost["title"]).override_failure_message(str(c)).is_equal("Victory")
		var lost0 := GameSeriesOverlay.result_head(_over(String(c[0]), 1, bool(c[1])).view_for(0), 0, false, false)
		assert_str(lost0["kicker"]).is_equal("SERIES · BEST OF 3")
		assert_str(lost0["title"]).override_failure_message(str(c)).is_equal("Defeat")


func test_hot_seat_names_the_winner() -> void:
	var h := GameSeriesOverlay.result_head(_over("local", 1).view_for(0), 0, false, true)
	assert_str(h["kicker"]).is_equal("SERIES · BEST OF 3")
	assert_str(h["title"]).is_equal("Briar wins")
	assert_bool(h["you"]).is_false()


func test_a_spectator_sees_the_winners_name() -> void:
	var h := GameSeriesOverlay.result_head(_over("steam", 0).spectator_view(0), 0, true, false)
	assert_str(h["title"]).is_equal("Aster wins")


func test_after_the_gem_screen_won_or_lost_the_title_is_dropped() -> void:
	# A series versus the bot that picked its own deck pays the player (#19): the gem screen shows the outcome.
	for winner in [0, 1]:
		var s := _over("bot", winner)
		var h := GameSeriesOverlay.result_head(s.view_for(0), 0, false, false)
		assert_str(h["kicker"]).is_equal("SERIES · BEST OF 3")
		assert_str(h["title"]).is_equal("")
		# The gem screen did run for the player (a loss pays 40 a game, so it shows too).
		assert_dict(SeriesGems.payout(s.view_for(0))).is_not_empty()
