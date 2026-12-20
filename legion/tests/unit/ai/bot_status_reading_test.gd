extends GdUnitTestSuite
## The bot reads Paralyse and Sneaky Snunday as the rules play them.

## Seat 1's Setup Phase of turn 2 with no AP and no Hand on either side.
func _board() -> MatchEngine:
	var m := TB.make()
	TB.to_turn2(m)
	for p in 2:
		m.players[p]["hand"].clear()
		m.players[p]["ap"] = 0
	return m


# ---------------------------------------------------------------- Paralyse

## An opposing 30 ATK unit with `stacks` Paralyse facing the bot's unit: [match, the bot's unit, the opposing one].
func _paralysed_board(stacks: int) -> Array:
	var m := _board()
	var mine := TB.unit(m, 1, TB.WATER, 0, "atk", 20, 10)
	var foe := TB.unit(m, 0, TB.WATER, 0, "def", 30, 30)
	if stacks > 0:
		m.cards[foe]["st"]["paralyse"] = stacks
	return [m, mine, foe]


func test_one_paralyse_costs_an_opposing_unit_its_whole_next_turn_in_the_engine() -> void:
	# Arrange
	var b := _paralysed_board(1)
	var m: MatchEngine = b[0]
	# Act: to seat 0's next Battle Phase.
	for i in 4:
		if m.active == 0 and m.phase == MatchEngine.PHASE_BATTLE:
			break
		if m.active == 0 and m.phase == MatchEngine.PHASE_MAIN1:
			assert_str(m.submit(0, {"t": "stance", "uid": b[2]})).is_not_equal("")
		assert_str(m.submit(m.active, {"t": "next_phase"})).is_equal("")
	# Assert
	assert_int(m.status_count(b[2], "paralyse")).is_equal(1)


func test_a_unit_with_one_paralyse_is_no_threat_next_turn() -> void:
	# Arrange
	var brain := BotBrain.new(1, 5)
	var loss := []
	for stacks in 3:
		var b := _paralysed_board(stacks)
		# Act
		loss.append(brain.stance_loss(b[0], b[1], "atk"))
	# Assert
	assert_float(loss[0]).is_greater(0.0)
	assert_float(loss[1]).is_equal(0.0)
	assert_float(loss[2]).is_equal(0.0)


func test_position_score_credits_one_paralyse_with_the_missed_attack() -> void:
	# Arrange
	var brain := BotBrain.new(1, 5)
	var score := []
	for stacks in 3:
		# Act
		score.append(brain.evaluate(_paralysed_board(stacks)[0]))
	# Assert: the first stack is worth the lost attack, the second only a little more.
	assert_float(score[1] - score[0]).is_greater(10.0)
	assert_float(absf(score[2] - score[1])).is_less(score[1] - score[0])


# ---------------------------------------------------------------- Sneaky Snunday

## Seat 1 must choose any one unit to gain +8 ATK while gains are reversed: [match, its own unit, the opposing one].
func _reversed_choice(until: String) -> Array:
	var m := _board()
	var mine := TB.unit(m, 1, TB.WATER, 0, "atk", 20, 20)
	var foe := TB.unit(m, 0, TB.WATER, 0, "atk", 20, 20)
	m.reversal_turn = m.turn
	m.reversal_count = 1
	m.push_frame(m.make_frame(mine, 1, [CardScripts.ch({"kind": "unit"}, "g", false, "Choose a unit to gain +8 ATK."),
		{"op": "stat", "target": "$g", "atk": 8, "until": until}], "Test effect"))
	m.run()
	return [m, mine, foe]


func _allowed(m: MatchEngine) -> Array:
	var tg := BotTargets.check(m, 1, BotForecast.new(BotWeights.new()))
	return tg["allowed"].map(func(i: int) -> int: return int(m.pending["options"][i]["v"]))


func test_a_gain_this_turn_goes_to_the_opposing_unit_while_gains_are_reversed() -> void:
	# Arrange
	var b := _reversed_choice("turn")
	# Act / Assert
	assert_array(_allowed(b[0])).is_equal([b[2]])


func test_a_lasting_gain_is_left_to_the_search_while_gains_are_reversed() -> void:
	# Arrange: 8 less this turn, 8 more from the next one.
	var b := _reversed_choice("field")
	# Act / Assert
	assert_array(_allowed(b[0])).contains_exactly_in_any_order([b[1], b[2]])


func test_a_gain_goes_to_its_own_unit_when_nothing_is_reversed() -> void:
	# Arrange
	var b := _reversed_choice("turn")
	b[0].reversal_count = 2
	# Act / Assert
	assert_array(_allowed(b[0])).is_equal([b[1]])
