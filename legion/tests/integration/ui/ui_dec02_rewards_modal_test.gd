extends GdUnitTestSuite
## Owner playtest of 2 Dec 2026, item 2: "the side panel should be interactable during the rewards
## screen and the reward modal moved over to be centred on the field". On the real series and match
## screen: the rewards modal is centred on the field (left of the sidebar) and fits it, its dim stops at
## the sidebar, and the sidebar takes the pointer; the next-game modal still dims the whole window.

const DIR := "user://test_saves_dec02_rewards"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A hot-seat series at the rewards stage after game 1 (seat 1 won).
func _series_at_rewards() -> Series:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	return s


func _host(s: Series) -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"resume": s})
	return host


func _screen(host: LocalHost, sz: Vector2) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 4:
		await await_idle_frame()
	return gs


func _field_right(gs: GameScreen) -> float:
	return gs.size.x - gs.sidebar_w


func _check_rewards_in_field(gs: GameScreen) -> void:
	var r := gs.overlays.overlay.get_rect()
	assert_float(r.position.x).is_greater_equal(0.0)
	assert_float(r.end.x).is_less_equal(_field_right(gs) + 0.5)
	assert_float(r.get_center().x).is_equal_approx(_field_right(gs) / 2.0, 1.0)
	assert_float(gs.overlays.overlay_dim.size.x).is_equal_approx(_field_right(gs), 0.5)
	var wrap := gs.overlays.overlay_box.get_parent() as Control
	var sc := wrap.get_parent() as Control
	assert_float(wrap.get_combined_minimum_size().y).is_less_equal(sc.size.y + 1.0)


func test_rewards_modal_centred_on_field_at_1777x1000() -> void:
	# Arrange: 1600x900 and 1280x720 windows both stretch to this logical size.
	var s := _series_at_rewards()
	# Act
	var gs := await _screen(_host(s), Vector2(1777, 1000))
	# Assert
	assert_str(String(gs.view.get("stage", ""))).is_equal(Series.STAGE_REWARDS)
	_check_rewards_in_field(gs)


func test_rewards_modal_shrinks_into_a_narrow_field() -> void:
	# Arrange: a 1280-wide screen leaves a 920 px field, narrower than the modal's 1260.
	var s := _series_at_rewards()
	var gs := await _screen(_host(s), Vector2(1280, 720))
	# Act
	gs.overlays.rewards.choose_mode("add")
	for i in 4:
		await await_idle_frame()
	# Assert
	_check_rewards_in_field(gs)
	assert_float(gs.overlays.overlay.size.x).is_less_equal(_field_right(gs) - 40.0 + 0.5)


func test_sidebar_takes_the_pointer_during_rewards() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s), Vector2(1777, 1000))
	var p := Vector2(_field_right(gs) + gs.sidebar_w / 2.0, gs.size.y / 2.0)
	# Act / Assert: the dim does not cover a point of the sidebar, the modal is not there either.
	assert_bool(gs.overlays.overlay_dim.get_global_rect().has_point(p)).is_false()
	assert_bool(gs.overlays.overlay.get_global_rect().has_point(p)).is_false()
	assert_bool(gs.overlays.sidebar_live()).is_true()


func test_next_game_modal_still_dims_the_whole_window() -> void:
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host, Vector2(1777, 1000))
	# Act
	host.handle(0, {"t": "reward_finish"})
	host.handle(1, {"t": "reward_finish"})
	for i in 4:
		await await_idle_frame()
	# Assert
	assert_str(String(gs.view.get("stage", ""))).is_equal("first_player")
	assert_bool(gs.overlays.sidebar_live()).is_false()
	assert_float(gs.overlays.overlay_dim.size.x).is_equal_approx(gs.size.x, 0.5)
	assert_float(gs.overlays.overlay.get_rect().end.x).is_less_equal(_field_right(gs) + 0.5)
