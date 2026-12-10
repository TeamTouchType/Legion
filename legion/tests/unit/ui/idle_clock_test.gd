extends GdUnitTestSuite
## Owner (10 Dec 2026): a ticking clock when the player has not clicked for 15 s on their move, and every 15 s
## after that while still idle (IdleClock, hooked into GameScreen._input / _process).


class FakeScreen:
	var view := {"stage": "game", "you": 0}
	var mv := {"winner": -1, "active": 0, "pending": {}}
	var spectating := false
	var ending := false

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


func test_first_tick_comes_after_fifteen_idle_seconds_then_every_fifteen() -> void:
	# Arrange
	var played := []
	var c := _clock(played)
	# Act / Assert: nothing before 15 s, one tick at 15 s, the next at 30 s
	c.advance(true, 14.9)
	assert_array(played).is_empty()
	c.advance(true, 0.2)
	assert_array(played).contains_exactly(["clock_tick"])
	c.advance(true, 14.0)
	assert_int(played.size()).is_equal(1)
	c.advance(true, 1.0)
	assert_int(played.size()).is_equal(2)


func test_a_click_starts_the_count_again() -> void:
	# Arrange
	var played := []
	var c := _clock(played)
	c.advance(true, 14.0)
	# Act
	c.poke(_click())
	c.advance(true, 14.0)
	# Assert: 28 s in all, but never 15 s without a click
	assert_array(played).is_empty()


func test_a_key_press_starts_the_count_again_but_a_key_release_does_not() -> void:
	var played := []
	var c := _clock(played)
	c.advance(true, 10.0)
	var up := InputEventKey.new()
	up.keycode = KEY_A
	up.pressed = false
	c.poke(up)
	c.advance(true, 5.0)
	assert_int(played.size()).is_equal(1)     # the release did not reset: 15 s reached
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
