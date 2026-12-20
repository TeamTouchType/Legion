extends GdUnitTestSuite
## Series gems (owner, 9 Dec 2026, batch 4; SeriesGems): each finished game of a paying series adds 200 for a win or 80
## (owner, 14 Dec 2026: "Double all gem rewards"; was 100 and 40)
## for a loss to the seat's running total, which is paid at the end of the series; a game the opponent forfeits counts
## as a win; a saved and resumed series keeps its games; GemBank pays each game once. Owner, 10 Dec 2026: the finished
## games are banked on every way out (no Claim, quitting mid-series, Save and quit), the game a leaver walked out of
## excepted, and never paid twice. Owner, 10 Dec 2026, batch b (#6, #19): the paying series is now the one versus the
## bot whose deck the bot picked (the player's seat only); a series against a friend (LAN, Steam), a bot series where
## the player chose the bot's deck, the tutorial and the campaign pay nothing.

const PATH := "user://test_series_gems.cfg"


func before_test() -> void:
	PlayerProfile.path_override = PATH
	_wipe()


func after_test() -> void:
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


## A best-of-`bo` series of `mode` with starter decks, game 1 under way (`pick`: the player chose the bot's deck).
func _series(mode: String = "bot", bo: int = 3, pick: bool = false) -> Series:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": bo, "deck_mode": "starter", "mode": mode, "names": ["Aster", "Briar"], "bot_deck_pick": pick})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	return s


## Ends the current game with `winner` winning and, unless the series is over, starts the next one.
func _game(s: Series, winner: int) -> void:
	assert_str(s.award_game(winner, "test")).is_equal("")
	if s.stage != Series.STAGE_OVER:
		_next(s)


## From the rewards after a game to the next game under way.
func _next(s: Series) -> void:
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	assert_str(s.stage).is_equal(Series.STAGE_FIRST)
	s.submit(s.last_loser, {"t": "first_player", "who": s.last_loser})
	s.submit(0, {"t": "start_duel"})
	s.submit(1, {"t": "start_duel"})
	assert_str(s.stage).is_equal(Series.STAGE_GAME)


func test_amounts_per_game_come_from_mode_config() -> void:
	assert_int(SeriesGems.for_game(true)).is_equal(200)
	assert_int(SeriesGems.for_game(false)).is_equal(80)


func test_each_game_adds_its_win_or_loss_to_both_seats() -> void:
	var s := _series()
	assert_int(SeriesGems.earned(s.history, 0)).is_equal(0)
	_game(s, 0)
	assert_int(SeriesGems.earned(s.history, 0)).is_equal(200)
	assert_int(SeriesGems.earned(s.history, 1)).is_equal(80)
	_game(s, 1)
	assert_int(SeriesGems.earned(s.history, 0)).is_equal(280)
	assert_int(SeriesGems.earned(s.history, 1)).is_equal(280)
	_game(s, 0)
	assert_int(SeriesGems.earned(s.history, 0)).is_equal(480)
	assert_int(SeriesGems.earned(s.history, 1)).is_equal(360)


func test_nothing_is_paid_before_the_series_ends() -> void:
	var s := _series()
	_game(s, 0)
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()
	assert_dict(SeriesGems.payout(s.view_for(1))).is_empty()


func test_the_end_of_the_series_pays_the_player_its_total_and_the_bot_nothing() -> void:
	var s := _series("bot")
	_game(s, 0)
	_game(s, 1)
	_game(s, 0)
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	var a := SeriesGems.payout(s.view_for(0))
	assert_bool(a["won"]).is_true()
	assert_int(a["gems"]).is_equal(480)
	assert_str(a["kicker"]).is_equal("GAME 3 · BEST OF 3")
	assert_str(a["left"]).is_equal("You")
	assert_str(a["score"]).is_equal("2 — 1")
	assert_str(a["right"]).is_equal("Briar")
	assert_str(a["key"]).is_equal(SeriesGems.key(s.save_id, 0))
	# The bot's seat is never paid.
	assert_dict(SeriesGems.payout(s.view_for(1))).is_empty()
	assert_int(SeriesGems.bank(s.view_for(1))).is_equal(0)


func test_a_two_nil_defeat_pays_two_losses() -> void:
	var s := _series("bot")
	_game(s, 1)
	_game(s, 1)
	assert_int(SeriesGems.payout(s.view_for(0))["gems"]).is_equal(160)
	assert_bool(SeriesGems.payout(s.view_for(0))["won"]).is_false()
	assert_str(SeriesGems.payout(s.view_for(0))["kicker"]).is_equal("GAME 2 · BEST OF 3")


func test_a_single_game_has_no_kicker_and_reads_you_vs_the_opponent() -> void:
	var s := _series("bot", 1)
	_game(s, 1)
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	var a := SeriesGems.payout(s.view_for(0))
	assert_str(a["kicker"]).is_equal("")
	assert_str(a["score"]).is_equal("vs")
	assert_str(a["right"]).is_equal("Briar")
	assert_int(a["gems"]).is_equal(80)


func test_friends_the_tutorial_and_the_campaign_pay_nothing() -> void:
	# Owner, 10 Dec 2026, batch b (#6): "games you play against a friend from the join/host lobby screens should not
	# award you gems".
	for mode in ["lan", "steam", "tutorial", "campaign", ""]:
		var s := _series(mode)
		_game(s, 0)
		_game(s, 0)
		assert_str(s.stage).is_equal(Series.STAGE_OVER)
		for seat in [0, 1]:
			assert_dict(SeriesGems.payout(s.view_for(seat))).override_failure_message(mode).is_empty()
			assert_bool(SeriesGems.ends_with_gems(s.view_for(seat))).override_failure_message(mode).is_false()
			assert_int(SeriesGems.bank(s.view_for(seat))).override_failure_message(mode).is_equal(0)
	for mode in ["bot", "lan", "steam"]:
		assert_bool(SeriesGems.pays_view({"mode": mode, "you": 0})).override_failure_message(mode).is_equal(mode == "bot")
	assert_int(GemBank.total()).is_equal(0)


func test_a_bot_series_where_the_player_chose_the_bots_deck_pays_nothing() -> void:
	# Owner, 10 Dec 2026, batch b (#19): "if you select 'pick the bots deck' ... You will not earn gems from this duel".
	var s := _series("bot", 3, true)
	assert_bool(s.bot_deck_pick()).is_true()
	_game(s, 0)
	_game(s, 0)
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()
	assert_bool(SeriesGems.ends_with_gems(s.view_for(0))).is_false()
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)


func test_pays_view_follows_the_mode_the_pick_and_the_seat() -> void:
	assert_bool(SeriesGems.pays_view({"mode": "bot", "you": 0, "bot_deck_pick": false})).is_true()
	assert_bool(SeriesGems.pays_view({"mode": "bot", "you": 0, "bot_deck_pick": true})).is_false()
	assert_bool(SeriesGems.pays_view({"mode": "bot", "you": 1, "bot_deck_pick": false})).is_false()
	assert_bool(SeriesGems.pays_view({"mode": "bot", "you": 0, "spectator": true})).is_false()
	assert_bool(SeriesGems.pays_view({"mode": "bot", "you": 0, "campaign": {}})).is_false()
	assert_bool(SeriesGems.pays_view({"mode": "steam", "you": 0})).is_false()
	assert_bool(SeriesGems.pays_view({"mode": "lan", "you": 1})).is_false()
	# A drafted bot series never has the player choosing the bot's deck (Series.bot_deck_pick is false for a draft).
	var d := Series.new()
	d.setup({"seed": 7, "best_of": 1, "deck_mode": "draft", "mode": "bot", "bot_deck_pick": true})
	assert_bool(SeriesGems.pays_view(d.view_for(0))).is_true()


func test_spectators_are_paid_nothing() -> void:
	var s := _series()
	_game(s, 0)
	_game(s, 0)
	assert_dict(SeriesGems.payout(s.spectator_view(0))).is_empty()


func test_a_game_the_opponent_forfeits_counts_as_a_win_and_the_leaver_gets_nothing() -> void:
	var s := _series()
	_game(s, 1)                         # game 1: seat 1 wins
	s.submit(1, {"t": "forfeit_series"})  # seat 1 leaves during game 2
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	var a := SeriesGems.payout(s.view_for(0))
	assert_bool(a["won"]).is_true()
	assert_int(a["gems"]).is_equal(280)  # 80 for game 1, 200 for the forfeited game 2
	assert_str(a["kicker"]).is_equal("GAME 2 · BEST OF 3")
	assert_dict(SeriesGems.payout(s.view_for(1))).is_empty()


func test_leaving_between_games_banks_the_games_played() -> void:
	var s := _series()
	s.award_game(0, "test")
	for p in 2:
		s.submit(p, {"t": "reward_finish"})
	assert_str(s.stage).is_equal(Series.STAGE_FIRST)
	# The player leaves at the first-player choice: the screen banks game 1 as it closes, then the forfeit lands.
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(200)
	s.submit(0, {"t": "forfeit_series"})
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_int(GemBank.total()).is_equal(200)


func test_a_series_abandoned_before_any_game_ends_pays_nothing() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 3, "deck_mode": "starter", "mode": "bot"})
	s.submit(1, {"t": "forfeit_series"})
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()


func test_a_saved_and_resumed_series_keeps_its_games() -> void:
	var s := _series("bot")
	s.award_game(0, "test")
	assert_bool(s.at_checkpoint()).is_true()
	var r := Series.from_save(JSON.parse_string(JSON.stringify(s.to_save())))
	assert_int(SeriesGems.earned(r.history, 0)).is_equal(200)
	assert_int(SeriesGems.earned(r.history, 1)).is_equal(80)
	# Played on from the checkpoint: the resumed series ends and pays every game.
	_next(r)
	_game(r, 0)
	var a := SeriesGems.payout(r.view_for(0))
	assert_int(a["gems"]).is_equal(400)
	assert_str(a["key"]).is_equal(SeriesGems.key(s.save_id, 0))


func test_add_once_pays_a_key_once() -> void:
	assert_bool(GemBank.was_paid("series:x:0")).is_false()
	assert_bool(GemBank.add_once("series:x:0", 240)).is_true()
	assert_bool(GemBank.add_once("series:x:0", 240)).is_false()
	assert_bool(GemBank.add_once("series:x:1", 180)).is_true()
	assert_int(GemBank.total()).is_equal(420)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(420)
	assert_bool(GemBank.was_paid("series:x:0")).is_true()
	assert_bool(GemBank.has_saved()).is_true()


func test_add_once_keeps_only_the_latest_keys() -> void:
	for i in GemBank.PAID_KEEP + 5:
		GemBank.add_once("k%d" % i, 1)
	assert_bool(GemBank.was_paid("k0")).is_false()
	assert_bool(GemBank.was_paid("k%d" % (GemBank.PAID_KEEP + 4))).is_true()
	assert_int(GemBank.total()).is_equal(GemBank.PAID_KEEP + 5)


# ---------------------------------------------------------------- banked on every way out (owner, 10 Dec 2026)

func test_leaving_without_claim_banks_the_finished_games() -> void:
	# "Make sure gems are awarded even if they don't click claim": the series ended, the screen never claimed
	var s := _series("bot")
	_game(s, 0)
	_game(s, 0)
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	# Act: the game screen closes (GameScreen banks its last view)
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(400)
	assert_int(SeriesGems.bank(s.view_for(1))).is_equal(0)   # the bot's seat
	# Assert: paid once; nothing more is owed or shown
	assert_int(GemBank.total()).is_equal(400)
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()
	assert_int(GemBank.total()).is_equal(400)


func test_quitting_mid_series_banks_the_games_played_but_not_the_one_walked_out_of() -> void:
	# Arrange: game 1 won by seat 0, game 2 under way
	var s := _series("bot")
	_game(s, 0)
	# Act 1: seat 0 quits mid-game: its screen banks the view it had (game 1 finished)
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(200)
	# Act 2: the host records the forfeit; the leaver's later view owes nothing more (game 2 was walked out of)
	s.submit(0, {"t": "forfeit_series"})
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()
	assert_int(GemBank.total()).is_equal(200)


func test_a_leaver_who_banks_only_after_the_forfeit_is_still_paid_the_games_before() -> void:
	var s := _series("bot")
	_game(s, 0)
	s.submit(0, {"t": "forfeit_series"})
	# The player won game 1 and walked out of game 2: 200, not 280
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(200)
	assert_int(SeriesGems.earned(s.history, 0)).is_equal(200)
	assert_dict(SeriesGems.payout(s.view_for(0))).is_empty()


func test_claim_then_exit_does_not_pay_twice() -> void:
	var s := _series("bot")
	_game(s, 0)
	_game(s, 0)
	var pay := SeriesGems.payout(s.view_for(0))
	# Claim: the screen pays the owed games
	assert_int(GemBank.add_once_many(pay["keys"])).is_equal(400)
	# Exit: the game screen closes and banks again
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_int(GemBank.total()).is_equal(400)


func test_save_and_quit_banks_the_games_so_far_and_the_end_pays_only_the_rest() -> void:
	# Arrange: game 1 played, the series saved and left (Save and quit)
	var s := _series("bot")
	s.award_game(0, "test")
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(200)
	# Act: resumed and finished
	var r := Series.from_save(JSON.parse_string(JSON.stringify(s.to_save())))
	_next(r)
	_game(r, 0)
	# Assert: the end screen offers only the game played after the resume
	var a := SeriesGems.payout(r.view_for(0))
	assert_int(a["gems"]).is_equal(200)
	assert_int((a["keys"] as Dictionary).size()).is_equal(1)
	assert_int(SeriesGems.bank(r.view_for(0))).is_equal(200)
	assert_int(GemBank.total()).is_equal(400)


func test_a_series_paid_whole_by_the_older_key_owes_nothing() -> void:
	var s := _series("bot")
	_game(s, 0)
	_game(s, 0)
	GemBank.add_once(SeriesGems.key(s.save_id, 0), 200)
	assert_dict(SeriesGems.owed(s.view_for(0))).is_empty()
	assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	assert_int(GemBank.total()).is_equal(200)


func test_banking_pays_nothing_where_the_series_pays_nothing() -> void:
	for mode in ["lan", "steam", "tutorial", ""]:
		var s := _series(mode)
		_game(s, 0)
		assert_int(SeriesGems.bank(s.view_for(0))).is_equal(0)
	var p := _series("bot", 3, true)
	_game(p, 0)
	assert_int(SeriesGems.bank(p.view_for(0))).is_equal(0)
	var t := _series("bot")
	_game(t, 0)
	assert_int(SeriesGems.bank(t.spectator_view(0))).is_equal(0)
	assert_int(SeriesGems.bank({})).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)


func test_ends_with_gems_holds_after_the_claim() -> void:
	# The series result's head must not change once the screen has paid.
	var s := _series("bot")
	_game(s, 0)
	_game(s, 0)
	assert_bool(SeriesGems.ends_with_gems(s.view_for(0))).is_true()
	SeriesGems.bank(s.view_for(0))
	assert_bool(SeriesGems.ends_with_gems(s.view_for(0))).is_true()
	s.forfeit_by = 0
	assert_bool(SeriesGems.ends_with_gems(s.view_for(0))).is_false()


func test_add_once_many_skips_paid_keys_and_pays_in_one_write() -> void:
	var rev := GemBank.revision
	assert_int(GemBank.add_once_many({"a": 100, "b": 40})).is_equal(140)
	assert_int(GemBank.revision).is_equal(rev + 1)
	assert_int(GemBank.add_once_many({"a": 100, "c": 40, "": 999})).is_equal(40)
	assert_int(GemBank.add_once_many({"a": 100})).is_equal(0)
	assert_int(GemBank.revision).is_equal(rev + 2)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(180)
