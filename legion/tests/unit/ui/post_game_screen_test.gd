extends GdUnitTestSuite
## The post-game gem screen (owner, 9 Dec 2026, batch 4; PostGameScreen): Claim adds the gems to GemBank exactly
## once (and an unclaimed screen pays when freed), a payout key pays once across screens, the gems fly one by one
## at a fixed rate (50 in about 3 s, more take longer, never more than LANDING_MAX_S: owner, 14 Dec 2026) and each landing adds one to the count, a click lands the
## rest, Reduce motion counts up without flying, and `finished` comes after the last gem, then the screen frees
## itself. Frames are driven by hand (fixed 1/60 s steps) so the timing checks are deterministic.

const PATH := "user://test_post_game_screen.cfg"
const STEP := 1.0 / 60.0

var _host: Control
var _calm := false


func before_test() -> void:
	PlayerProfile.path_override = PATH
	_wipe()
	_calm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	_host = Control.new()
	_host.size = Vector2(1600, 1000)
	get_tree().root.add_child(_host)


func after_test() -> void:
	if is_instance_valid(_host):
		_host.free()
	UIStyle.reduce_motion = _calm
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _open(gems: int, won: bool = true, key: String = "") -> PostGameScreen:
	var pg := PostGameScreen.open(_host, {"won": won, "gems": gems, "kicker": "GAME 2 · BEST OF 3", "left": "You",
		"score": "1 — 1", "right": "The Ashen Court", "key": key})
	pg.set_process(false)   # frames are stepped by hand
	return pg


## Steps `pg` until its gems have all landed (or `limit` s); returns the seconds it took.
func _fly_all(pg: PostGameScreen, limit: float = 30.0) -> float:
	var t := 0.0
	while pg.state == PostGameScreen.State.CLAIMING and t < limit:
		pg._process(STEP)
		t += STEP
	return t


func test_it_shows_the_outcome_the_amount_and_the_current_total() -> void:
	GemBank.set_total(316)
	var pg := _open(50)
	assert_str(pg.title.text).is_equal("VICTORY")
	assert_str(pg.amount.text).is_equal("+50")
	assert_str(pg.count_label.text).is_equal("316")
	assert_int(pg.state).is_equal(PostGameScreen.State.READY)
	var d := _open(120, false)
	assert_str(d.title.text).is_equal("DEFEAT")


func test_claim_adds_the_gems_once() -> void:
	GemBank.set_total(316)
	var pg := _open(50)
	pg.claim()
	assert_int(GemBank.total()).is_equal(366)
	pg.claim()
	pg.claim_button.pressed.emit()
	assert_int(GemBank.total()).is_equal(366)
	_fly_all(pg)
	pg.free()
	assert_int(GemBank.total()).is_equal(366)


func test_an_unclaimed_screen_pays_when_it_is_freed() -> void:
	var pg := _open(40, false)
	assert_int(GemBank.total()).is_equal(0)
	pg.free()
	assert_int(GemBank.total()).is_equal(40)


func test_a_payout_key_pays_once_across_screens() -> void:
	var a := _open(200, true, "series:abc:1")
	a.claim()
	var b := _open(200, true, "series:abc:1")
	b.claim()
	assert_int(GemBank.total()).is_equal(200)
	assert_int(b._fly_n).is_equal(0)   # nothing was paid, so nothing flies


func test_per_game_keys_pay_once_with_the_series_banked_on_the_way_out() -> void:
	# Owner, 10 Dec 2026: a series' games are paid game by game; Claim then the screen closing pays nothing twice.
	var keys := {"series:s1:0:g0": 100, "series:s1:0:g1": 40}
	var pg := PostGameScreen.open(_host, {"won": true, "gems": 140, "keys": keys})
	pg.set_process(false)
	pg.claim()
	assert_int(GemBank.total()).is_equal(140)
	assert_int(pg._fly_n).is_equal(140)
	assert_int(GemBank.add_once_many(keys)).is_equal(0)   # the game screen's bank as it closes
	pg.free()
	assert_int(GemBank.total()).is_equal(140)


func test_an_unclaimed_screen_after_a_game_was_banked_pays_only_the_rest() -> void:
	GemBank.add_once_many({"series:s2:1:g0": 100})
	var pg := PostGameScreen.open(_host, {"won": true, "gems": 140, "keys": {"series:s2:1:g0": 100, "series:s2:1:g1": 40}})
	pg.free()
	assert_int(GemBank.total()).is_equal(140)


func test_fifty_gems_land_one_by_one_in_about_two_and_a_half_seconds() -> void:
	var pg := _open(50)
	pg.claim()
	var seen := [pg.shown_total]
	var t := 0.0
	while pg.state == PostGameScreen.State.CLAIMING and t < 10.0:
		pg._process(STEP)
		t += STEP
		if pg.shown_total != seen[-1]:
			seen.append(pg.shown_total)
	# Batch 4: the gems speed up as they go (leave_time); 50 take about 2.4 s.
	var want := PostGameScreen.leave_time(49) + PostGameScreen.FLIGHT_S
	assert_float(t).is_between(want - 0.15, want + 0.15)
	# Every gem added one to the count (at most a couple land in one frame at 60 fps).
	for i in range(1, seen.size()):
		assert_int(int(seen[i]) - int(seen[i - 1])).is_between(1, 2)
	assert_int(pg.shown_total).is_equal(50)
	assert_str(pg.count_label.text).is_equal("50")
	# Never "+0": the "+N GEMS" group fades out as the last gem leaves (design review 1, M1).
	assert_str(pg.amount.text).is_not_equal("+0")
	assert_bool(pg._amount_gone).is_true()


func test_more_gems_take_longer_but_each_leaves_sooner_than_the_last() -> void:
	var pg := _open(120)
	pg.claim()
	var t := _fly_all(pg)
	var want := PostGameScreen.leave_time(119) + PostGameScreen.FLIGHT_S
	assert_float(t).is_between(want - 0.05, want + 0.05)
	# Batch 4 (owner): exponential speed-up, so a campaign's few hundred never drag.
	assert_float(PostGameScreen.leave_time(49) + PostGameScreen.FLIGHT_S).is_between(2.0, 3.0)
	assert_float(PostGameScreen.leave_time(299) + PostGameScreen.FLIGHT_S).is_less(4.5)
	assert_float(PostGameScreen.leave_time(2) - PostGameScreen.leave_time(1)).is_less(PostGameScreen.leave_time(1) - PostGameScreen.leave_time(0))


## Owner, 14 Dec 2026 (gem rewards doubled; a run's ~1,500 gems took about 7 s): any amount lands within LANDING_MAX_S
## (about 3 s); a big one flies max_flights() gems carrying it between them, the count climbing in bigger steps to the
## exact total, its ticks spaced wider; small amounts keep today's pace (one gem each).
func test_a_big_amount_lands_within_three_seconds_in_bigger_steps() -> void:
	var pg := _open(1500)
	pg.claim()
	var seen := [pg.shown_total]
	var t := 0.0
	while pg.state == PostGameScreen.State.CLAIMING and t < 10.0:
		pg._process(STEP)
		t += STEP
		if pg.shown_total != seen[-1]:
			seen.append(pg.shown_total)
	assert_float(t).is_less_equal(PostGameScreen.LANDING_MAX_S + STEP)
	assert_float(t).is_between(PostGameScreen.landing_time(1500) - 0.05, PostGameScreen.landing_time(1500) + 0.05)
	assert_int(pg.shown_total).is_equal(1500)
	assert_str(pg.count_label.text).is_equal(GemBank.text(1500))
	assert_int(seen.size()).is_greater(20)   # it climbs, it does not jump
	var biggest := 0
	for i in range(1, seen.size()):
		biggest = maxi(biggest, int(seen[i]) - int(seen[i - 1]))
	assert_int(biggest).is_greater(2)   # bigger steps than one gem a landing
	# The ticks never machine-gun: at least TICK_EVERY_BIG_S apart on the screen's clock.
	assert_int(pg.tick_times.size()).is_greater(5)
	for i in range(1, pg.tick_times.size()):
		assert_float(float(pg.tick_times[i]) - float(pg.tick_times[i - 1])).is_greater_equal(PostGameScreen.TICK_EVERY_BIG_S - 0.0001)


func test_landing_time_is_capped_and_small_amounts_keep_their_pace() -> void:
	for n in [1, 50, 120, 300, 1500, 9999]:
		assert_float(PostGameScreen.landing_time(n)).override_failure_message(str(n)).is_less_equal(PostGameScreen.LANDING_MAX_S)
	# Up to max_flights() gems each still fly alone, at the old pace.
	var m := PostGameScreen.max_flights()
	assert_int(m).is_greater_equal(120)
	assert_int(PostGameScreen.flight_count(50)).is_equal(50)
	assert_float(PostGameScreen.landing_time(50)).is_equal_approx(PostGameScreen.leave_time(49) + PostGameScreen.FLIGHT_S, 0.0001)
	assert_int(PostGameScreen.flight_count(1500)).is_equal(m)
	assert_float(PostGameScreen.landing_time(0)).is_equal(0.0)


func test_the_amount_counts_down_as_the_gems_leave() -> void:
	var pg := _open(50)
	pg.claim()
	for i in 60:   # one second: about 21 gems have left
		pg._process(STEP)
	var left := int(pg.amount.text.substr(1))
	assert_int(left).is_between(25, 32)
	assert_int(pg.flights.count()).is_greater(5)


func test_the_amount_group_stays_centred_as_it_counts_down() -> void:
	var pg := _open(50)
	pg.claim()
	for i in 75:
		pg._process(STEP)
	assert_str(pg.amount.text).is_not_equal("+50")
	# Its target is the centred pair for the amount shown now ...
	var aw := pg.amount.line_size().x + PostGameScreen.AMOUNT_TRACK
	var w := aw + PostGameScreen.AMOUNT_GAP + pg._unit_size.x + PostGameScreen.GEMS_TRACK
	assert_float(pg._amount_left() + w / 2.0).is_equal_approx(PostGameScreen.STAGE.x / 2.0, 0.01)
	# ... and the pair glides after it (a few px behind while the digits change), GEMS right after the number.
	assert_float(pg.amount.position.x).is_equal_approx(pg._amount_left(), 4.0)
	assert_float(pg._unit.position.x).is_equal_approx(pg.amount.position.x + aw + PostGameScreen.AMOUNT_GAP, 0.01)


func test_the_pills_keep_to_the_window_corner_on_a_wide_window() -> void:
	var pg := _open(50)
	pg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pg.size = Vector2(2389, 1000)   # 3440 x 1440 under the project's canvas_items / expand stretch
	pg._fit()
	var r := pg._count_row.get_global_rect()
	assert_float(r.end.x).is_equal_approx(2389.0 - 48.0, 1.0)
	assert_float(r.position.y).is_equal_approx(40.0, 1.0)
	# The stage itself stays centred at 1600 x 1000.
	assert_float(pg.stage.position.x).is_equal_approx((2389.0 - 1600.0) / 2.0, 1.0)


func test_a_click_lands_the_rest_at_once() -> void:
	GemBank.set_total(10)
	var pg := _open(300)
	pg.claim()
	for i in 30:
		pg._process(STEP)
	pg.skip()
	assert_int(pg.shown_total).is_equal(310)
	assert_int(pg.flights.count()).is_equal(0)
	assert_int(pg.state).is_equal(PostGameScreen.State.LANDED)
	assert_int(GemBank.total()).is_equal(310)


func test_reduce_motion_counts_up_without_flying() -> void:
	UIStyle.reduce_motion = true
	var pg := _open(80)
	pg.claim()
	pg._process(STEP)
	assert_int(pg.flights.count()).is_equal(0)
	await get_tree().create_timer(PostGameScreen.REDUCED_COUNT_S + 0.2).timeout
	assert_int(pg.state).is_equal(PostGameScreen.State.LANDED)
	assert_int(pg.shown_total).is_equal(80)


func test_finished_follows_the_last_gem_and_the_screen_frees_itself() -> void:
	var pg := _open(5)
	var fin := [false]
	pg.finished.connect(func(): fin[0] = true)
	pg.claim()
	_fly_all(pg)
	assert_bool(fin[0]).is_false()           # the short beat first
	await get_tree().create_timer(PostGameScreen.END_BEAT_S + 0.1).timeout
	assert_bool(fin[0]).is_true()
	var wr: WeakRef = weakref(pg)
	pg.set_process(true)
	await get_tree().create_timer(PostGameScreen.FADE_OUT_S + 0.3).timeout
	assert_object(wr.get_ref()).is_null()


func test_no_gems_claims_straight_through() -> void:
	var pg := _open(0)
	pg.claim()
	assert_int(pg.state).is_equal(PostGameScreen.State.LANDED)
	assert_int(GemBank.total()).is_equal(0)


func test_enter_claims_and_escape_is_held() -> void:
	var pg := _open(20)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	pg._input(esc)
	assert_int(pg.state).is_equal(PostGameScreen.State.READY)
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	pg._input(enter)
	assert_int(pg.state).is_equal(PostGameScreen.State.CLAIMING)
	assert_int(GemBank.total()).is_equal(20)


# ---------------------------------------------------------------- skipping what still moves

## Claim and a click while the screen still rises in: the "+N" row, already fading out, does not fade back in.
func test_the_amount_does_not_come_back_when_claimed_and_skipped_during_the_intro() -> void:
	var pg := _open(50)
	await get_tree().create_timer(0.05).timeout
	pg.claim()
	await get_tree().create_timer(0.05).timeout
	pg.skip()
	await get_tree().create_timer(0.35).timeout
	assert_float(pg._amount_row.modulate.a).is_equal_approx(0.0, 0.01)
	await get_tree().create_timer(0.3).timeout
	assert_float(pg._amount_row.modulate.a).is_equal_approx(0.0, 0.01)


## Reduced motion: a click during the count shows the final total and it stays there.
func test_the_count_stays_at_its_end_when_skipped_under_reduced_motion() -> void:
	UIStyle.reduce_motion = true
	var pg := _open(40)
	pg.claim()
	await get_tree().create_timer(0.1).timeout
	pg.skip()
	assert_int(pg.shown_total).is_equal(pg._to_total)
	await get_tree().create_timer(0.2).timeout
	assert_int(pg.shown_total).is_equal(pg._to_total)


## The second click of a double click on Claim does not end the gems' flight; a click a moment later does.
func test_a_double_click_on_claim_leaves_the_gems_flying() -> void:
	var pg := _open(50)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	pg.claim()
	for i in 12:   # 0.2 s: a double click's gap
		pg._process(STEP)
	pg._gui_input(click)
	assert_int(pg.state).is_equal(PostGameScreen.State.CLAIMING)
	for i in 18:   # 0.5 s after Claim
		pg._process(STEP)
	pg._gui_input(click)
	assert_int(pg.state).is_equal(PostGameScreen.State.LANDED)
