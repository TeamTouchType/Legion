extends GdUnitTestSuite
## H1 WP-6 board surfaces (design/design-review-2026-10-20.md #22-#48, #109; D10): the pure rules behind
## the pile medallions, the phase track, the log's arrival motion and
## adaptive height, and the wait notice.

var _rm := false


func before_test() -> void:
	_rm = UIStyle.reduce_motion


func after_test() -> void:
	UIStyle.reduce_motion = _rm


func test_phase_track_states_follow_the_current_phase() -> void:
	assert_str(PhasePips.state_of(0, "battle")).is_equal("done")
	assert_str(PhasePips.state_of(1, "battle")).is_equal("current")
	assert_str(PhasePips.state_of(2, "battle")).is_equal("next")
	assert_str(PhasePips.state_of(0, "")).is_equal("next")
	assert_int(PhasePips.index_of("main2")).is_equal(2)
	assert_int(PhasePips.index_of("nope")).is_equal(-1)


func test_phase_change_without_motion_sets_no_travelling_light() -> void:
	UIStyle.reduce_motion = true
	var p: PhasePips = auto_free(PhasePips.new())
	p.phase = "main1"
	p.phase = "battle"
	assert_str(p.phase).is_equal("battle")
	assert_float(p._travel).is_less(0.0)


func test_log_arrival_curve_rises_then_rests() -> void:
	var start := LogFreshFx.state(0.0)
	assert_float(start.x).is_equal_approx(LogFreshFx.RISE_PX, 0.01)
	assert_float(start.y).is_equal_approx(0.0, 0.001)
	assert_float(start.z).is_equal_approx(LogFreshFx.GLOW_K, 0.001)
	var before := LogFreshFx.state(-0.2)
	assert_float(before.y).is_equal_approx(0.0, 0.001)
	var rest := LogFreshFx.state(LogFreshFx.GLOW_S)
	assert_vector(rest).is_equal(Vector3(0.0, 1.0, 0.0))
	var mid := LogFreshFx.state(LogFreshFx.RISE_S)
	assert_float(mid.y).is_equal_approx(1.0, 0.001)
	assert_float(mid.z).is_greater(0.0)


func test_log_and_details_share_one_tabbed_panel() -> void:
	# F7 (owner, 7 Dec 2026): the log no longer takes a share of the sidebar; it and the card details are
	# the two tabs of one panel that takes the column's height (hud_feedback_2026_12_07_test covers the tabs).
	assert_bool(GameSidebar.new(null).has_method("log_height")).is_false()
	assert_str(SideTabs.LABELS[SideTabs.LOG]).is_equal("Game log")
	assert_str(SideTabs.LABELS[SideTabs.DETAILS]).is_equal("Card details")


func test_wait_notice_strips_its_static_dots() -> void:
	assert_str(WaitNotice.base_text("Ben is responding…")).is_equal("Ben is responding")
	assert_str(WaitNotice.base_text("Opponent is choosing...")).is_equal("Opponent is choosing")
	assert_str(WaitNotice.base_text("Waiting")).is_equal("Waiting")


func test_wait_notice_docks_under_the_opponent_plate() -> void:
	# #38 / L16: it settles under the plate (after appearing in the middle), right edges aligned.
	var plate: Control = auto_free(Control.new())
	plate.position = Vector2(1000, 50)
	plate.size = Vector2(228, 90)
	var dock := GameNotices.wait_dock(plate)
	var pos := WaitNotice.place_at(Vector2(600, 400), dock, Vector2(200, 40), 1.0, 1.0)
	assert_float(pos.x + 200.0).is_equal_approx(1228.0, 0.01)
	assert_float(pos.y).is_greater(140.0)


func test_pile_count_jumps_without_motion() -> void:
	UIStyle.reduce_motion = true
	var ps: PileStack = auto_free(PileStack.new())
	ps.set_pile(7, false)
	assert_int(ps.displayed_count()).is_equal(7)
	ps.set_pile(3, true)
	assert_int(ps.displayed_count()).is_equal(3)


func test_opponent_hand_chip_text_counts_cards() -> void:
	# #16: a count chip instead of the "OPPONENT HAND" caption.
	assert_str(GameBoardView.opp_hand_text(5, "Ben", false)).is_equal("5 cards")
	assert_str(GameBoardView.opp_hand_text(1, "Ben", false)).is_equal("1 card")
	assert_str(GameBoardView.opp_hand_text(4, "Ben", true)).is_equal("Ben's hand · 4")


func test_cta_cue_lights_only_when_nothing_is_left() -> void:
	# #41: stance changes and the phase button do not count as something left to do.
	assert_bool(GameSidebar.nothing_left([{"t": "next_phase", "ok": true}, {"t": "stance", "ok": true}])).is_true()
	assert_bool(GameSidebar.nothing_left([{"t": "summon", "ok": false}])).is_true()
	assert_bool(GameSidebar.nothing_left([{"t": "attack", "ok": true}])).is_false()
