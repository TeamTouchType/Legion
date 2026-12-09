extends GdUnitTestSuite
## The series result's head (design reviews 1 and 2, 9 Dec 2026; GameSeriesOverlay.result_head): the kicker is always
## "SERIES · BEST OF n"; the title says who won (Victory / Defeat against the bot or a remote player, "<Name> wins"
## in hot-seat and for a spectator) unless the post-game gem screen has just shown it (an online series, won or lost).


## A best-of-3 series of `mode` that seat `winner` wins 2-0.
func _over(mode: String, winner: int) -> Series:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 3, "deck_mode": "starter", "mode": mode, "names": ["Aster", "Briar"]})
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


func test_practice_against_the_bot_says_victory_or_defeat() -> void:
	var won := GameSeriesOverlay.result_head(_over("bot", 0).view_for(0), 0, false, false)
	assert_str(won["kicker"]).is_equal("SERIES · BEST OF 3")
	assert_str(won["title"]).is_equal("Victory")
	var lost := GameSeriesOverlay.result_head(_over("bot", 1).view_for(0), 0, false, false)
	assert_str(lost["kicker"]).is_equal("SERIES · BEST OF 3")
	assert_str(lost["title"]).is_equal("Defeat")


func test_hot_seat_names_the_winner() -> void:
	var h := GameSeriesOverlay.result_head(_over("local", 1).view_for(0), 0, false, true)
	assert_str(h["kicker"]).is_equal("SERIES · BEST OF 3")
	assert_str(h["title"]).is_equal("Briar wins")
	assert_bool(h["you"]).is_false()


func test_a_spectator_sees_the_winners_name() -> void:
	var h := GameSeriesOverlay.result_head(_over("steam", 0).spectator_view(0), 0, true, false)
	assert_str(h["title"]).is_equal("Aster wins")


func test_after_the_gem_screen_won_or_lost_the_title_is_dropped() -> void:
	for winner in [0, 1]:
		var s := _over("lan", winner)
		for seat in [0, 1]:
			var h := GameSeriesOverlay.result_head(s.view_for(seat), seat, false, false)
			assert_str(h["kicker"]).is_equal("SERIES · BEST OF 3")
			assert_str(h["title"]).is_equal("")
			# The gem screen did run for this seat (a loss pays 40 a game, so it shows too).
			assert_dict(SeriesGems.payout(s.view_for(seat))).is_not_empty()
