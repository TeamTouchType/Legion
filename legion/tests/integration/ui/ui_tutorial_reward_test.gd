extends GdUnitTestSuite
## Owner, 14 Dec 2026 (#14): the tutorial's first completion pays 500 gems (TutorialReward), shown with the game's own
## gem feedback, not a caption: the completion card banks them as it opens and, when the player leaves it (Back to
## menu, the next lesson, a replay), the post-game gem screen plays them in ("banked": they fly into the count without
## being paid twice) before the way on runs. A later completion goes straight on.

const ME := TutorialLessons.PLAYER
const SETTINGS := "user://test_ui_tutorial_reward.cfg"

var h: TutorialHost
var gs: GameScreen
var overlay: TutorialOverlay


func before_test() -> void:
	PlayerProfile.path_override = SETTINGS
	_wipe()


func after_test() -> void:
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(SETTINGS)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	TutorialProgress.reset_cache()


## The last lesson on its game screen with the overlay; every earlier lesson already finished when `others_done`.
func _open_last_lesson(others_done: bool) -> void:
	var all := TutorialLessons.all()
	if others_done:
		for i in all.size() - 1:
			TutorialProgress.mark_done(String(all[i]["id"]))
	h = auto_free(TutorialHost.new())
	h.opp_delay = 0.0
	add_child(h)
	h.start({"lesson": all.size() - 1})
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(h.seats[ME])
	gs.skip_effects()
	overlay = TutorialOverlay.attach_to(gs, h)
	await await_idle_frame()


## Completes the lesson as its last step would (the card opens).
func _complete() -> void:
	h.step_index = h.step_count()
	overlay.refresh()
	await await_idle_frame()


func _post_game() -> PostGameScreen:
	for c in gs.find_children("*", "PostGameScreen", true, false):
		if not c.is_queued_for_deletion():
			return c
	return null


func test_the_first_completion_banks_500_and_shows_them_on_the_way_out() -> void:
	# Arrange
	await _open_last_lesson(true)
	var left := [0]
	gs.leave_to_menu.connect(func(): left[0] += 1)
	# Act 1: the last lesson completes
	await _complete()
	# Assert 1: banked at once (never lost), flagged, waiting to be shown
	assert_object(overlay.complete_card).is_not_null()
	assert_int(GemBank.total()).is_equal(500)
	assert_bool(TutorialReward.claimed()).is_true()
	assert_int(overlay.reward_gems).is_equal(500)
	# Act 2: Back to menu
	overlay._on_exit()
	await await_idle_frame()
	# Assert 2: the gem screen shows the 500 landing; the menu waits for it
	var pg := _post_game()
	assert_object(pg).is_not_null()
	assert_bool(pg.banked).is_true()
	assert_int(pg.gems).is_equal(500)
	assert_str(pg.kicker).is_equal(TutorialOverlay.REWARD_KICKER)
	assert_bool(overlay.complete_card.visible).is_false()
	assert_int(left[0]).is_equal(0)
	assert_int(pg.shown_total).is_equal(0)   # the count starts from before the reward
	# Act 3: Claim, then land the rest at once (as a second click does)
	pg.claim()
	assert_int(GemBank.total()).is_equal(500)   # claiming a banked screen pays nothing more
	pg.skip()
	assert_int(pg.shown_total).is_equal(500)
	await get_tree().create_timer(PostGameScreen.END_BEAT_S + 0.4).timeout
	# Assert 3: on to the menu once; the 500 counted in, never paid twice
	assert_int(left[0]).is_equal(1)
	assert_int(GemBank.total()).is_equal(500)
	assert_int(overlay.reward_gems).is_equal(0)


func test_a_completion_with_lessons_left_pays_nothing() -> void:
	await _open_last_lesson(false)
	var left := [0]
	gs.leave_to_menu.connect(func(): left[0] += 1)
	await _complete()
	assert_int(overlay.reward_gems).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)
	overlay._on_exit()
	assert_int(left[0]).is_equal(1)
	assert_object(_post_game()).is_null()


func test_a_completion_after_the_reward_goes_straight_on() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "tutorial_reward", true)
	cf.save(SETTINGS)
	await _open_last_lesson(true)
	var left := [0]
	gs.leave_to_menu.connect(func(): left[0] += 1)
	await _complete()
	assert_int(overlay.reward_gems).is_equal(0)
	overlay._on_exit()
	assert_int(left[0]).is_equal(1)
	assert_object(_post_game()).is_null()
	assert_int(GemBank.total()).is_equal(0)


## Every lesson is the same series and game number to the clock, but each start of one is a new match.
func test_a_restarted_lesson_starts_its_clock_at_zero() -> void:
	await _open_last_lesson(false)
	var played := gs.sidebar.clock_view.clock
	assert_object(played).is_not_null()
	played.started -= 90_000
	played.frozen_at = played.started + 90_000   # the lesson was won: its clock stands still
	h.restart()
	var again: GameScreen = auto_free(GameScreen.new())
	add_child(again)
	TutorialOverlay.attach_to(again, h)
	await again.attach(h.seats[ME])
	var fresh := again.sidebar.clock_view.clock
	assert_int(fresh.game_ms()).is_less(60_000)
	assert_bool(fresh.stopped()).is_false()
