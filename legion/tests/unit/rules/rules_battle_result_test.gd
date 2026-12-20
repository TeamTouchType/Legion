extends GdUnitTestSuite
## BattleOps.battle_result and BattleOps.advantage: the one place a battle's numbers are worked out (the battle, its
## preview and the bot's forecast).


## Each row: attacker value, defender value, defender in Attack stance, Pierce, no damage -> the result.
func test_battle_result() -> void:
	var rows := [
		[12, 8, true, false, false, "win", false, true, 4, 0],
		[12, 8, true, false, true, "win", false, true, 0, 0],        # its attacks inflict no damage
		[8, 8, true, false, false, "trade", true, true, 0, 0],
		[8, 12, true, true, false, "loss", true, false, 0, 4],
		[12, 8, false, false, false, "win", false, true, 0, 0],
		[12, 8, false, true, false, "win", false, true, 4, 0],       # Pierce: the excess gets through
		[12, 8, false, true, true, "win", false, true, 0, 0],
		[8, 8, false, true, false, "stalemate", false, false, 0, 0],
		[8, 12, false, false, false, "loss", false, false, 0, 4],
		[8, 12, false, false, true, "loss", false, false, 0, 4],
	]
	for r in rows:
		var got := BattleOps.battle_result(r[0], r[1], r[2], r[3], r[4])
		assert_dict(got).override_failure_message("%s gave %s" % [r, got]) \
			.is_equal({"outcome": r[5], "a_dies": r[6], "t_dies": r[7], "dmg_opp": r[8], "dmg_you": r[9]})


func test_advantage_has_one_side_and_none_without_a_type() -> void:
	for strong in CardDB.TYPE_ADVANTAGE:
		var weak: String = CardDB.TYPE_ADVANTAGE[strong]
		assert_int(BattleOps.advantage(strong, weak)).is_equal(1)
		assert_int(BattleOps.advantage(weak, strong)).is_equal(-1)
		assert_int(BattleOps.advantage(strong, strong)).is_equal(0)
		assert_int(BattleOps.advantage(strong, "")).is_equal(0)
		assert_int(BattleOps.advantage("", strong)).is_equal(0)
	assert_int(BattleOps.advantage("", "")).is_equal(0)
