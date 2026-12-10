extends GdUnitTestSuite
## Per-player deck modes (owner, 10 Dec 2026: "each player should be able to select their own deck/draft option,
## i.e one player can draft one player can use a standard deck, not just the host decides for both"). A series
## set up with `deck_modes` gives each seat its own deck stage: the deck seat chooses a deck while the drafting
## seat drafts; the locked-in deck seat sees only the drafting seat's progress; the game starts once both are
## ready. Without `deck_modes` both seats follow `deck_mode` as before (hot-seat, bot, campaign).

const DECK_SEAT := 0
const DRAFT_SEAT := 1


func _mixed(modes: Array = ["starter", "draft"]) -> Series:
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 3, "deck_mode": "starter", "deck_modes": modes, "names": ["Ana", "Ben"]})
	return s


## Lets a BotDrafter draft seat `seat` until its deck is locked in.
func _draft_out(s: Series, seat: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var bot := BotDrafter.new(seat, r)
	for i in 120:
		var cmd := bot.series_command(s)
		if cmd.is_empty():
			break
		assert_str(s.submit(seat, cmd)).override_failure_message("refused %s" % cmd).is_empty()


func test_each_seat_gets_its_own_deck_stage() -> void:
	# Arrange / Act
	var s := _mixed()
	var dv := s.view_for(DECK_SEAT)
	var rv := s.view_for(DRAFT_SEAT)
	# Assert: the deck seat chooses a deck, the drafting seat drafts; both views carry both seats' modes
	assert_str(s.seat_deck_mode(DECK_SEAT)).is_equal("starter")
	assert_str(s.seat_deck_mode(DRAFT_SEAT)).is_equal("draft")
	assert_str(String(s.cfg["deck_mode"])).is_equal("draft")
	assert_bool(dv.has("starters")).is_true()
	assert_bool(dv.has("draft")).is_false()
	assert_str(String(dv["deck_mode"])).is_equal("starter")
	assert_bool(rv.has("draft")).is_true()
	assert_bool(rv.has("starters")).is_false()
	assert_str(String(rv["deck_mode"])).is_equal("draft")
	assert_array(dv["deck_modes"]).is_equal(["starter", "draft"])
	assert_array(rv["deck_modes"]).is_equal(["starter", "draft"])
	assert_str(Series.view_deck_mode(rv, DECK_SEAT)).is_equal("starter")
	# The drafting seat's opponent drafts nothing: no progress for it
	assert_dict(rv["draft"]["opponent"]).is_empty()
	assert_dict(s.draft[DECK_SEAT]).is_empty()


func test_each_seat_may_only_use_its_own_mode() -> void:
	var s := _mixed()
	assert_str(s.submit(DECK_SEAT, {"t": "draft_category", "category": "unit"})).is_equal("This series uses custom decks, not a draft.")
	assert_str(s.submit(DRAFT_SEAT, {"t": "pick_starter", "index": 0})).is_equal("This series uses drafting.")
	assert_str(s.submit(DRAFT_SEAT, {"t": "custom_deck", "cards": [38, 39], "name": "X"})).is_equal("This series uses drafting.")


func test_the_deck_seat_waits_on_the_draft_and_the_game_starts_once_both_are_ready() -> void:
	# Arrange
	var s := _mixed()
	# Act 1: the deck seat locks a Structure deck in
	assert_str(s.submit(DECK_SEAT, {"t": "pick_starter", "index": 0})).is_empty()
	# Assert 1: still the deck stage; the deck seat now sees the drafting seat's progress (only that)
	assert_str(s.stage).is_equal(Series.STAGE_DECKS)
	var dv := s.view_for(DECK_SEAT)
	assert_bool(dv.has("opponent_draft")).is_true()
	assert_int(int(dv["opponent_draft"]["step"])).is_equal(0)
	assert_int(int(dv["opponent_draft"]["total"])).is_greater(0)
	assert_bool(dv["opponent_draft"].has("offer")).is_false()
	assert_bool(dv["opponent_draft"].has("picked")).is_false()
	# The drafting seat sees the deck seat ready
	assert_bool(bool(s.view_for(DRAFT_SEAT)["deck_ready"][DECK_SEAT])).is_true()
	# Act 2: the drafting seat drafts its deck and confirms it
	_draft_out(s, DRAFT_SEAT)
	# Assert 2: the game is under way with both decks
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	assert_bool(s.decks[DECK_SEAT].is_empty()).is_false()
	assert_bool(s.decks[DRAFT_SEAT].is_empty()).is_false()


func test_the_deck_seat_gets_no_draft_progress_while_still_choosing() -> void:
	# Each opponent pick would rebuild the deck page under the chooser.
	var s := _mixed()
	assert_str(s.submit(DRAFT_SEAT, {"t": "draft_category", "category": "unit"})).is_empty()
	assert_bool(s.view_for(DECK_SEAT).has("opponent_draft")).is_false()


func test_the_draft_seat_may_be_seat_zero() -> void:
	var s := _mixed(["draft", "starter"])
	assert_bool(s.view_for(0).has("draft")).is_true()
	assert_bool(s.view_for(1).has("starters")).is_true()
	assert_str(s.submit(1, {"t": "pick_starter", "index": 1})).is_empty()
	_draft_out(s, 0)
	assert_str(s.stage).is_equal(Series.STAGE_GAME)


func test_spectators_see_both_modes_and_only_the_drafting_seats_progress() -> void:
	var s := _mixed()
	var v := s.spectator_view(0)
	assert_array(v["deck_modes"]).is_equal(["starter", "draft"])
	assert_int(int(v["draft_progress"][DECK_SEAT]["total"])).is_equal(0)
	assert_int(int(v["draft_progress"][DRAFT_SEAT]["total"])).is_greater(0)


func test_bad_or_missing_deck_modes_fall_back_to_the_series_mode() -> void:
	for bad in [["starter"], ["draft", "sealed"], "draft", [1, 2]]:
		var s := Series.new()
		s.setup({"seed": 2, "deck_mode": "starter", "deck_modes": bad, "names": ["A", "B"]})
		assert_bool(s.cfg.has("deck_modes")).override_failure_message(str(bad)).is_false()
		assert_str(s.seat_deck_mode(0)).is_equal("starter")
		assert_str(s.seat_deck_mode(1)).is_equal("starter")
	var plain := Series.new()
	plain.setup({"seed": 2, "deck_mode": "draft", "names": ["A", "B"]})
	assert_str(plain.seat_deck_mode(0)).is_equal("draft")
	assert_str(plain.seat_deck_mode(1)).is_equal("draft")
	assert_array(plain.view_for(0)["deck_modes"]).is_equal(["draft", "draft"])


func test_both_drafting_through_deck_modes_matches_a_draft_series() -> void:
	var s := _mixed(["draft", "draft"])
	assert_str(String(s.cfg["deck_mode"])).is_equal("draft")
	assert_int(int(s.view_for(0)["draft"]["opponent"]["total"])).is_greater(0)


func test_mixed_modes_survive_a_save() -> void:
	var s := _mixed()
	var back := Series.from_save(JSON.parse_string(JSON.stringify(s.to_save())))
	assert_str(back.seat_deck_mode(DECK_SEAT)).is_equal("starter")
	assert_str(back.seat_deck_mode(DRAFT_SEAT)).is_equal("draft")
