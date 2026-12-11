extends GdUnitTestSuite
## Owner (10 Dec 2026): a ticking clock while the player keeps the game waiting on their move (IdleClock, hooked into
## GameScreen._input / _process). Owner, 11 Dec 2026 (#13): the first tick after 30 s without a click, or after 15 s
## without moving the mouse (whichever comes first), then every 15 s while the inactivity continues.


class FakeScreen:
	var view := {"stage": "game", "you": 0}
	var mv := {"winner": -1, "active": 0, "pending": {}}
	var spectating := false
	var ending := false
	var network := true   # owner, 11 Dec 2026: the tick is online only

	func is_network() -> bool:
		return network

	func is_spectator() -> bool:
		return spectating

	func game_ending() -> bool:
		return ending

	func me() -> int:
		return int(view.get("you", 0))


func _clock(played: Array) -> IdleClock:
	var c := IdleClock.new()
	c.play = func(name: String) -> void: played.append(name)
	return c


func _click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


func _move(px: float = 4.0) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(px, 0)
	return e


## Advances `c` by `total` seconds in `step` second frames, moving the mouse before every frame (a player who keeps
## the pointer busy but never clicks).
func _advance_moving(c: IdleClock, total: float, step: float = 0.5) -> void:
	var t := 0.0
	while t < total - 0.0001:
		c.poke(_move())
		c.advance(true, step)
		t += step


func test_a_still_mouse_ticks_after_fifteen_seconds_then_every_fifteen() -> void:
	# Arrange
	var played := []
	var c := _clock(played)
	# Act / Assert: no click and no mouse move: the mouse count runs out first, at 15 s; then every 15 s.
	c.advance(true, 14.9)
	assert_array(played).is_empty()
	c.advance(true, 0.2)
	assert_array(played).contains_exactly(["clock_tick"])
	c.advance(true, 14.0)
	assert_int(played.size()).is_equal(1)
	c.advance(true, 1.0)
	assert_int(played.size()).is_equal(2)
	c.advance(true, 15.0)
	assert_int(played.size()).is_equal(3)


func test_a_moving_mouse_without_a_click_ticks_after_thirty_seconds_then_every_fifteen() -> void:
	# Arrange
	var played := []
	var c := _clock(played)
	# Act: the pointer moves all the time, nothing is clicked.
	_advance_moving(c, 29.5)
	# Assert: not before 30 s without a click
	assert_array(played).is_empty()
	_advance_moving(c, 0.5)
	assert_int(played.size()).is_equal(1)
	# The inactivity (no click) goes on: every 15 s, however much the mouse moves.
	_advance_moving(c, 14.5)
	assert_int(played.size()).is_equal(1)
	_advance_moving(c, 0.5)
	assert_int(played.size()).is_equal(2)
	_advance_moving(c, 15.0)
	assert_int(played.size()).is_equal(3)


func test_moving_the_mouse_restarts_the_fifteen_second_count() -> void:
	# Arrange
	var played := []
	var c := _clock(played)
	c.advance(true, 14.0)
	# Act: a move at 14 s, then 14 s more without one (28 s without a click).
	c.poke(_move())
	c.advance(true, 14.0)
	# Assert
	assert_array(played).is_empty()
	# Act: 1 s more: 15 s since the move.
	c.advance(true, 1.0)
	assert_int(played.size()).is_equal(1)


func test_a_mouse_move_ends_a_stretch_started_by_a_still_mouse() -> void:
	# Arrange: 15 s still: the first tick.
	var played := []
	var c := _clock(played)
	c.advance(true, 15.0)
	assert_int(played.size()).is_equal(1)
	# Act: the mouse moves at 20 s, then stays still 14 s (34 s without a click).
	c.advance(true, 5.0)
	c.poke(_move())
	c.advance(true, 9.0)
	# Assert: by then 29 s without a click and 9 s still: not idle, no tick at 30 s from the first.
	assert_int(played.size()).is_equal(1)
	# The 30 s without a click run out at 30 s: a new stretch, its first tick at once.
	c.advance(true, 1.0)
	assert_int(played.size()).is_equal(2)


func test_a_click_starts_both_counts_again() -> void:
	# Arrange
	var played := []
	var c := _clock(played)
	c.advance(true, 14.0)
	# Act
	c.poke(_click())
	c.advance(true, 14.0)
	# Assert: 28 s in all, but never 15 s still nor 30 s without a click
	assert_array(played).is_empty()
	# Act: a click while ticking stops the ticks.
	c.advance(true, 1.0)
	assert_int(played.size()).is_equal(1)
	c.poke(_click())
	c.advance(true, 14.9)
	assert_int(played.size()).is_equal(1)


func test_a_tiny_pointer_jitter_is_not_a_move() -> void:
	var played := []
	var c := _clock(played)
	c.advance(true, 10.0)
	c.poke(_move(0.2))
	c.advance(true, 5.0)
	assert_int(played.size()).is_equal(1)


func test_a_long_frame_counts_the_overshoot() -> void:
	# A 40 s jump with a still mouse: idle since 15 s, so the ticks of 15 s and 30 s have both come.
	var played := []
	var c := _clock(played)
	c.advance(true, 40.0)
	assert_int(played.size()).is_equal(2)


func test_a_key_press_starts_the_count_again_but_a_key_release_does_not() -> void:
	var played := []
	var c := _clock(played)
	c.advance(true, 10.0)
	var up := InputEventKey.new()
	up.keycode = KEY_A
	up.pressed = false
	c.poke(up)
	c.advance(true, 5.0)
	assert_int(played.size()).is_equal(1)     # the release did not reset: 15 s still reached
	var down := InputEventKey.new()
	down.keycode = KEY_A
	down.pressed = true
	c.poke(down)
	c.advance(true, 14.0)
	assert_int(played.size()).is_equal(1)


func test_the_count_restarts_when_it_is_not_the_players_move() -> void:
	var played := []
	var c := _clock(played)
	c.advance(true, 10.0)
	c.advance(false, 30.0)                    # the opponent's turn: no tick, and the count is cleared
	c.advance(true, 10.0)
	assert_array(played).is_empty()


func test_awaiting_is_my_turn_or_my_pending_choice() -> void:
	var gs := FakeScreen.new()
	assert_bool(IdleClock.awaiting(gs)).is_true()                     # my turn, nothing pending
	gs.mv["active"] = 1
	assert_bool(IdleClock.awaiting(gs)).is_false()                    # the opponent's turn
	gs.mv["pending"] = {"mine": true}
	assert_bool(IdleClock.awaiting(gs)).is_true()                     # but a choice of mine is waiting
	gs.mv["pending"] = {"mine": false}
	gs.mv["active"] = 0
	assert_bool(IdleClock.awaiting(gs)).is_false()                    # my turn, the opponent is choosing


func test_never_awaiting_in_the_tutorial_spectating_paused_ending_or_won() -> void:
	var gs := FakeScreen.new()
	gs.view["tutorial"] = {"lesson": 0, "step": 0}
	assert_bool(IdleClock.awaiting(gs)).is_false()
	gs.view.erase("tutorial")
	gs.spectating = true
	assert_bool(IdleClock.awaiting(gs)).is_false()
	gs.spectating = false
	gs.view["net"] = {"paused": true}
	assert_bool(IdleClock.awaiting(gs)).is_false()
	gs.view.erase("net")
	gs.ending = true
	assert_bool(IdleClock.awaiting(gs)).is_false()
	gs.ending = false
	gs.mv["winner"] = 0
	assert_bool(IdleClock.awaiting(gs)).is_false()


func test_the_clock_tick_sound_is_registered_and_shipped() -> void:
	assert_bool("clock_tick" in Sfx.NAMES).is_true()
	assert_bool(ResourceLoader.exists("res://assets/audio/sfx/clock_tick.wav")).is_true()


func test_the_game_screen_owns_an_idle_clock() -> void:
	var gs: GameScreen = auto_free(GameScreen.new())
	assert_object(gs.idle_clock).is_not_null()


func test_never_awaiting_in_solo_campaign_or_bot_games() -> void:
	# Owner, 11 Dec 2026: "remove the timer ticking sound effect in solo games, campaign and vs bot".
	var gs := FakeScreen.new()
	assert_bool(IdleClock.awaiting(gs)).is_true()      # online, my turn
	gs.network = false
	assert_bool(IdleClock.awaiting(gs)).is_false()     # the same turn offline: no tick
