extends GdUnitTestSuite
## Q1 (owner, 6 Dec 2026): the host may offer Best of 9 and Best of 11. A series of either length runs,
## rewards, saves and reports like a short one: first to 5 (of 9) or 6 (of 11) wins.


func _series(best_of: int) -> Series:
	var s := Series.new()
	s.setup({"seed": 17, "best_of": best_of, "deck_mode": "starter", "names": ["Ann", "Bea"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	return s


## Seat `w` wins the game in play; unless the series is over, both finish rewards and the next duel starts.
func _win(s: Series, w: int) -> void:
	assert_str(s.submit(1 - w, {"t": "concede"})).is_empty()
	if s.stage == Series.STAGE_OVER:
		return
	assert_str(s.stage).is_equal(Series.STAGE_REWARDS)
	for p in 2:
		assert_int(int(s.rewards[p]["left"])).override_failure_message("rewards after game %d" % s.game_no).is_greater(0)
		assert_str(s.submit(p, {"t": "reward_finish"})).is_empty()
	assert_str(s.submit(s.last_loser, {"t": "first_player", "who": 0})).is_empty()
	for q in 2:
		assert_str(s.submit(q, {"t": "start_duel"})).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_GAME)


func test_best_of_eleven_needs_six_wins() -> void:
	assert_int(_series(11).wins_needed()).is_equal(6)
	assert_int(_series(9).wins_needed()).is_equal(5)


func test_best_of_eleven_goes_the_distance_and_ends_on_the_sixth_win() -> void:
	# Arrange
	var s := _series(11)
	# Act: 5-5 after ten games, every one followed by rewards and a new duel
	for g in 10:
		_win(s, g % 2)
		assert_str(s.stage).override_failure_message("ended early after game %d" % (g + 1)).is_equal(Series.STAGE_GAME)
	assert_array(s.scores).is_equal([5, 5])
	assert_int(s.game_no).is_equal(11)
	_win(s, 1)
	# Assert
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	assert_array(s.scores).is_equal([5, 6])
	assert_int(s.history.size()).is_equal(11)
	var md := SeriesResults.model(s.view_for(0), 0)
	assert_int(md["best_of"]).is_equal(11)
	assert_int(md["need"]).is_equal(6)
	assert_int(md["winner"]).is_equal(1)
	assert_int(md["current"]).is_equal(-1)


func test_best_of_eleven_sweep_ends_after_six_games() -> void:
	var s := _series(11)
	for g in 6:
		_win(s, 0)
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	assert_array(s.scores).is_equal([6, 0])
	assert_int(s.game_no).is_equal(6)


func test_best_of_nine_ends_on_the_fifth_win() -> void:
	var s := _series(9)
	for g in 8:
		_win(s, g % 2)
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	_win(s, 0)
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	assert_array(s.scores).is_equal([5, 4])


func test_best_of_eleven_saves_and_resumes_late_in_the_series() -> void:
	# Arrange: 4-3 after seven games, saved at the rewards checkpoint
	var s := _series(11)
	for w in [0, 1, 0, 1, 0, 1]:
		_win(s, w)
	assert_str(s.submit(1, {"t": "concede"})).is_empty()
	# Act
	var saved: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	var r := Series.from_save(saved)
	# Assert
	assert_bool(Series.is_valid_save(saved)).is_true()
	assert_int(r.wins_needed()).is_equal(6)
	assert_array(r.scores).is_equal([4, 3])
	assert_int(r.game_no).is_equal(7)
	for p in 2:
		r.submit(p, {"t": "reward_finish"})
	assert_str(r.submit(r.last_loser, {"t": "first_player", "who": 0})).is_empty()
	for q in 2:
		assert_str(r.submit(q, {"t": "start_duel"})).is_empty()
	assert_int(r.game_no).is_equal(8)
	assert_int(int(r.view_for(1)["best_of"])).is_equal(11)


func test_presence_game_number_counts_the_game_in_play_or_the_next() -> void:
	assert_int(NetSession.series_game_number(0, Series.STAGE_DECKS)).is_equal(1)
	assert_int(NetSession.series_game_number(3, Series.STAGE_GAME)).is_equal(3)
	assert_int(NetSession.series_game_number(3, Series.STAGE_REWARDS)).is_equal(4)
	assert_int(NetSession.series_game_number(10, Series.STAGE_FIRST)).is_equal(11)
