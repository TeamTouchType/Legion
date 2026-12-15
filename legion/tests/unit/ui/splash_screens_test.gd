extends GdUnitTestSuite
## The boot splashes (owner, 11 Dec 2026, group L; SplashScreens): who sees them, their order (Legion, then Team Touch
## Type), a click, Esc, Space or Enter moving on at once, and the three keycaps pressing one after another, each with
## its own key click.

var _was_reduced := false


func before_test() -> void:
	_was_reduced = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _was_reduced


func _splash() -> SplashScreens:
	var s: SplashScreens = auto_free(SplashScreens.new())
	add_child(s)
	s.set_process(false)
	return s


## Runs splash `s`'s clock on by `secs` in 1/60 s steps.
func _run(s: SplashScreens, secs: float) -> void:
	var left := secs
	while left > 0.0 and not s.done:
		s.advance(minf(1.0 / 60.0, left))
		left -= 1.0 / 60.0


func _click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


# ---------------------------------------------------------------- who sees them

func test_a_plain_launch_shows_the_splashes() -> void:
	assert_bool(SplashScreens.wanted(PackedStringArray(), false)).is_true()
	assert_bool(SplashScreens.wanted(PackedStringArray(["--no-steam", "--calm"]), false)).is_true()


func test_scripted_runs_and_tests_skip_them() -> void:
	assert_bool(SplashScreens.wanted(PackedStringArray(), true)).is_false()


func test_driver_and_auto_start_arguments_skip_them() -> void:
	for a in ["--bot", "--seed=4", "--shots=/tmp/x", "--deckbuilder-shots=/tmp/x", "--perf-shots", "--host=7777",
			"--join=1.2.3.4:7777", "--draft", "--telemetry-status"]:
		assert_bool(SplashScreens.wanted(PackedStringArray([a]), false)).override_failure_message(a).is_false()


# ---------------------------------------------------------------- order

func test_legion_then_team_touch_type_then_finished() -> void:
	# Arrange
	var s := _splash()
	var pages := []
	s.page_started.connect(func(i: int): pages.append(i))
	var ended := []
	s.finished.connect(func(skipped: bool): ended.append(skipped))
	# Assert: Legion first.
	assert_int(s.page).is_equal(0)
	assert_str(s.content.name).is_equal("Legion")
	# Act: Legion's whole length.
	_run(s, SplashScreens.legion_length(false) + 0.05)
	# Assert: Team Touch Type next.
	assert_int(s.page).is_equal(1)
	assert_str(s.content.name).is_equal("TeamTouchType")
	assert_array(pages).is_equal([1])
	assert_array(ended).is_empty()
	# Act: to the end of its fade to black.
	_run(s, SplashScreens.ttt_out_at(false) + ScreenFader.OUT_TIME + 0.1)
	# Assert
	assert_bool(s.done).is_true()
	assert_array(ended).is_equal([false])


func test_legion_holds_about_one_point_eight_seconds() -> void:
	assert_float(SplashScreens.HOLD_LEGION).is_equal_approx(1.8, 0.001)
	var s := _splash()
	_run(s, SplashScreens.LOGO_IN_AT + SplashScreens.LOGO_IN + 1.0)
	assert_int(s.page).is_equal(0)
	assert_float(s.content.modulate.a).is_equal_approx(1.0, 0.001)


# ---------------------------------------------------------------- skipping

func test_a_click_moves_on_at_once() -> void:
	# Arrange
	var s := _splash()
	_run(s, 0.5)
	# Act: a click on Legion.
	s._gui_input(_click())
	# Assert: Team Touch Type, from its start.
	assert_int(s.page).is_equal(1)
	assert_float(s.t).is_equal_approx(0.0, 0.001)
	# Act: a click on Team Touch Type.
	_run(s, 0.3)
	s._gui_input(_click())
	_run(s, ScreenFader.OUT_TIME + 0.05)
	# Assert: done, without waiting for its hold.
	assert_bool(s.done).is_true()
	assert_bool(s.skipped).is_true()


func test_escape_moves_on_at_once() -> void:
	var s := _splash()
	s._unhandled_input(_key(KEY_ESCAPE))
	assert_int(s.page).is_equal(1)
	s._unhandled_input(_key(KEY_ESCAPE))
	_run(s, ScreenFader.OUT_TIME + 0.05)
	assert_bool(s.done).is_true()


func test_space_and_enter_move_on_too() -> void:
	var s := _splash()
	s._unhandled_input(_key(KEY_SPACE))
	assert_int(s.page).is_equal(1)
	s._unhandled_input(_key(KEY_ENTER))
	_run(s, ScreenFader.OUT_TIME + 0.05)
	assert_bool(s.done).is_true()


func test_a_held_key_repeat_does_not_skip_twice() -> void:
	var s := _splash()
	s._unhandled_input(_key(KEY_ESCAPE))
	var echo := _key(KEY_ESCAPE)
	echo.echo = true
	s._unhandled_input(echo)
	_run(s, 0.1)
	assert_int(s.page).is_equal(1)
	assert_bool(s._out_t < 0.0).is_true()


func test_the_skipped_logo_fades_out_quickly() -> void:
	var s := _splash()
	_run(s, 1.5)
	var legion := s.content
	s.skip()
	assert_bool(is_instance_valid(legion)).is_true()
	_run(s, SplashScreens.SKIP_FADE + 0.05)
	assert_bool(s._leaving == null).is_true()


# ---------------------------------------------------------------- the keycaps

func test_the_three_keys_press_one_after_another_in_quick_succession() -> void:
	for i in 2:
		var gap := SplashScreens.press_at(i + 1) - SplashScreens.press_at(i)
		assert_float(gap).is_between(0.12, 0.18)
	# Each key is down only during its own press, and the next starts after the previous one began.
	assert_float(SplashScreens.key_press(0, SplashScreens.press_at(0) + SplashScreens.KEY_DOWN)).is_equal_approx(1.0, 0.001)
	assert_float(SplashScreens.key_press(1, SplashScreens.press_at(0) + SplashScreens.KEY_DOWN)).is_equal(0.0)
	assert_float(SplashScreens.key_press(0, SplashScreens.press_at(0) + SplashScreens.KEY_DOWN + SplashScreens.KEY_UP)).is_equal(0.0)


func test_each_key_clicks_once_in_order() -> void:
	# Arrange
	var s := _splash()
	s.skip()
	# Act: past the third press.
	_run(s, SplashScreens.press_at(2) + 0.4)
	# Assert: three presses, keys 0, 1, 2, each within a frame of its time.
	assert_int(s.presses.size()).is_equal(3)
	for i in 3:
		assert_int(int(s.presses[i][0])).is_equal(i)
		assert_float(float(s.presses[i][1])).is_between(SplashScreens.press_at(i), SplashScreens.press_at(i) + 1.0 / 60.0 + 0.001)


func test_a_pressed_key_moves_down_and_comes_back() -> void:
	var s := _splash()
	s.skip()
	var rest: Vector2 = s.caps[1].position
	_run(s, SplashScreens.press_at(1) + SplashScreens.KEY_DOWN)
	assert_float(s.caps[1].position.y).is_greater(rest.y + 2.0)
	assert_float(s.rims[1].position.y).is_equal_approx(s.caps[1].position.y, 0.001)
	assert_float(s.caps[0].position.y).is_equal_approx((SplashScreens.KEY_BOXES[0].position.y - SplashScreens.LOGO_BOX.position.y) * SplashScreens.K, 0.001)
	_run(s, SplashScreens.KEY_UP + 0.05)
	assert_float(s.caps[1].position.y).is_equal_approx(rest.y, 0.001)


func test_reduced_motion_keeps_the_keys_still_but_still_clicks() -> void:
	UIStyle.reduce_motion = true
	var s := _splash()
	s.skip()
	var rest: Vector2 = s.caps[1].position
	_run(s, SplashScreens.press_at(1) + SplashScreens.KEY_DOWN)
	assert_vector(s.caps[1].position).is_equal(rest)
	assert_vector(s.caps[1].scale).is_equal(Vector2.ONE)
	assert_float(s.caps[1].modulate.r).is_less(0.95)
	assert_int(s.presses.size()).is_equal(2)


func test_the_wordmark_fades_in_after_the_keys() -> void:
	var s := _splash()
	s.skip()
	_run(s, SplashScreens.press_at(2) + 0.1)
	assert_float(s.wordmark.modulate.a).is_equal(0.0)
	_run(s, SplashScreens.WORD_IN_AT + SplashScreens.WORD_IN - s.t + 0.02)
	assert_float(s.wordmark.modulate.a).is_equal_approx(1.0, 0.001)


func test_key_click_is_a_registered_sound_with_a_file() -> void:
	assert_bool(Sfx.NAMES.has(SplashScreens.CLICK_SFX)).is_true()
	assert_bool(Sfx.has_asset(SplashScreens.CLICK_SFX)).is_true()
	# A little pitch variation between the keys.
	assert_bool(SplashScreens.KEY_PITCH[0] != SplashScreens.KEY_PITCH[1] and SplashScreens.KEY_PITCH[1] != SplashScreens.KEY_PITCH[2]).is_true()


func test_reveal_fades_the_screen_away_and_frees_it() -> void:
	var s := _splash()
	s.skip()
	s.skip()
	_run(s, ScreenFader.OUT_TIME + 0.05)
	assert_bool(s.done).is_true()
	s.reveal()
	_run_reveal(s)
	await await_idle_frame()
	assert_bool(is_instance_valid(s)).is_false()


func _run_reveal(s: SplashScreens) -> void:
	for i in 60:
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			return
		s.advance(1.0 / 60.0)


## Owner, 11 Dec 2026: "the key press sound only plays twice? it should play three times". At launch the first key
## click was the game's first sound, and the sound pool drops the sound that creates it: the splash now creates the
## pool when it starts, so all three clicks sound even from a cold start.
func test_all_three_clicks_sound_from_a_cold_start() -> void:
	# Arrange: no sound pool yet, as when the game has just launched.
	if is_instance_valid(Sfx._instance):
		Sfx._instance.free()
	Sfx._instance = null
	var s := _splash()
	await get_tree().process_frame
	await get_tree().process_frame
	var before := Sfx.debug_played.filter(func(n): return n == SplashScreens.CLICK_SFX).size()
	s.skip()
	# Act
	_run(s, SplashScreens.press_at(2) + 0.4)
	# Assert
	var clicks := Sfx.debug_played.filter(func(n): return n == SplashScreens.CLICK_SFX).size() - before
	assert_int(clicks).is_equal(3)


## Owner, 14 Dec 2026: the click came after the key press. The click starts past its soft lead-in so its strike (the
## loudest moment) lands no later than the key's bottom, KEY_DOWN after the press starts.
func test_the_click_strike_lands_by_the_bottom_of_the_press() -> void:
	assert_float(SplashScreens.CLICK_STRIKE - SplashScreens.CLICK_FROM).is_between(0.0, SplashScreens.KEY_DOWN)


## CLICK_STRIKE matches the source file (PCM read from disk; the imported stream is compressed).
func test_the_measured_strike_matches_the_click_file() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path("res://assets/audio/sfx/key_click.wav"), FileAccess.READ)
	assert_object(f).is_not_null()
	var bytes := f.get_buffer(f.get_length())
	var pos := 12
	var rate := 0
	var channels := 1
	var bits := 16
	var data := PackedByteArray()
	while pos + 8 <= bytes.size():
		var id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var n := bytes.decode_u32(pos + 4)
		if id == "fmt ":
			channels = bytes.decode_u16(pos + 10)
			rate = bytes.decode_u32(pos + 12)
			bits = bytes.decode_u16(pos + 22)
		elif id == "data":
			data = bytes.slice(pos + 8, pos + 8 + n)
		pos += 8 + n + (n % 2)
	assert_int(bits).is_equal(16)
	var step := 2 * channels
	var peak := 0
	var peak_at := 0
	for k in data.size() / step:
		var v := absi(data.decode_s16(k * step))
		if v > peak:
			peak = v
			peak_at = k
	assert_float(float(peak_at) / float(rate)).is_equal_approx(SplashScreens.CLICK_STRIKE, 0.01)
