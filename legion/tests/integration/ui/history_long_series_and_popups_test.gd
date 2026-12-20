extends GdUnitTestSuite
## The game history page under load and under its popups: a long series scrolls sideways inside the page, the page's keys
## stay out of what is open over it, a game without events leaves nothing behind, and a filter change logs no error.


func _screen(list: Array) -> HistoryScreen:
	var hs: HistoryScreen = auto_free(HistoryScreen.new(list))
	hs.size = Vector2(1600, 1000)
	add_child(hs)
	return hs


func _long_series(games: int) -> Dictionary:
	return HistoryFixtures.series_record("victory", 1, "Mira", 11, range(games).map(func(i): return (i + 1) % 2))


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func test_a_series_of_any_length_stays_inside_the_page() -> void:
	for games: int in [3, 4, 5, 7, 11]:
		# Arrange / act
		var hs := _screen([_long_series(games)])
		for i in 3:
			await await_idle_frame()
		# Assert: the page keeps its width and its buttons are in the window
		var right := hs.detail_frame.get_global_rect().end.x
		assert_float(hs.detail.view_button.get_global_rect().end.x).override_failure_message("%d games" % games).is_less_equal(right)
		assert_float(hs.detail.body.get_combined_minimum_size().x).override_failure_message("%d games" % games) \
			.is_less_equal(hs.detail_frame.size.x - HistoryDetail.PAD.x - HistoryDetail.PAD.z)
		hs.free()


func test_the_buttons_stay_in_the_page_when_games_have_many_rewards() -> void:
	for games: int in [3, 7]:
		# Arrange: every game with the four rewards its gold can buy
		var record := _long_series(games)
		for g in record["games"]:
			g["events"] = ["draft", "remove", "basic", "upgrade"]
		# Act
		var hs := _screen([record])
		for i in 3:
			await await_idle_frame()
		# Assert
		var foot := hs.detail_frame.get_global_rect().end.y
		for b: Control in [hs.detail.save_button, hs.detail.view_button]:
			assert_float(b.get_global_rect().end.y).override_failure_message("%d games" % games).is_less_equal(foot)
		hs.free()


func test_the_wheel_brings_the_last_game_of_a_long_series_into_view() -> void:
	# Arrange
	var hs := _screen([_long_series(7)])
	for i in 3:
		await await_idle_frame()
	var games := hs.detail.find_child("Games", true, false) as Control
	var scroll := games.get_parent() as ScrollContainer
	var last := games.get_child(games.get_child_count() - 1) as Control
	assert_float(last.get_global_rect().end.x).is_greater(scroll.get_global_rect().end.x)
	# Act
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	e.position = scroll.get_global_rect().get_center()
	e.global_position = e.position
	for i in 40:
		scroll.get_viewport().push_input(e, true)
		await await_idle_frame()
	# Assert
	assert_float(last.get_global_rect().end.x).is_less_equal(scroll.get_global_rect().end.x + 1.0)


func test_keys_do_nothing_behind_the_open_settings() -> void:
	# Arrange: Settings over the page, the newest record selected
	var hs := _screen(HistoryFixtures.sample())
	hs.header.cog.open_section("settings")
	# Act
	hs._unhandled_input(_key(KEY_DOWN))
	hs._unhandled_input(_key(KEY_RIGHT))
	hs._unhandled_input(_key(KEY_ENTER))
	# Assert: the same record and filter, and no deck opened behind it
	assert_int(hs.selected).is_equal(0)
	assert_str(hs.filter).is_equal("all")
	assert_array(hs.find_children("*", "GiltModal", false, false)).is_empty()
	# Once it is closed the keys are the page's again
	hs.header.cog.section.close()
	hs._unhandled_input(_key(KEY_DOWN))
	assert_int(hs.selected).is_equal(1)


func test_a_game_without_events_leaves_nothing_behind() -> void:
	# Arrange
	var game: Dictionary = HistoryFixtures.series_record("victory", 1, "Mira", 1, [1])["games"][0]
	assert_array(game["events"]).is_empty()
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	# Act
	HistoryParts.GameCard.new(game, 1).free()
	# Assert
	assert_float(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)).is_equal(before)


func test_changing_the_filter_twice_in_a_frame_logs_no_error() -> void:
	# Arrange: the rows of the first filter are gone by the time its record would be scrolled into view
	var hs := _screen(HistoryFixtures.sample())
	var log := ErrorLog.new()
	OS.add_logger(log)
	# Act
	hs.set_filter("series")
	hs.set_filter("campaign")
	await await_idle_frame()
	OS.remove_logger(log)
	# Assert
	assert_array(log.errors).is_empty()


class ErrorLog extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			errors.append(code if rationale == "" else rationale)
