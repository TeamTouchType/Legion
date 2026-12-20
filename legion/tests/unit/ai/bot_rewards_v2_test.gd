extends GdUnitTestSuite
## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): the bot uses the new
## rewards (Upgrade, Add a card, Duplicate), answers the upgrade pick, never asks for a reward it
## cannot afford, finishes its rewards, and takes a draft bonus card before confirming its draft.

const SMALL := {"unit": 2, "spell": 1, "trap": 0, "power": 0, "extra": 1}


func _rewards_series(seed_value: int) -> Series:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": 3})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(s.game.active, {"t": "concede"})
	return s


## Lets the bot of seat 1 choose rewards until it is done; returns the commands it sent.
func _run_bot_rewards(s: Series, brain: BotBrain) -> Array:
	var sent := []
	for i in 20:
		var cmd := brain.series_command(s)
		if cmd.is_empty():
			break
		sent.append(cmd)
		assert_str(s.submit(1, cmd)).is_empty()
	return sent


func test_bot_takes_a_multi_point_reward_and_finishes() -> void:
	# Arrange
	var s := _rewards_series(3)
	var brain := BotBrain.new(1, 7)
	# Act
	var sent := _run_bot_rewards(s, brain)
	# Assert
	assert_bool(bool(s.rewards[1]["done"])).is_true()
	var kinds: Array = sent.map(func(c): return String(c["t"]))
	assert_bool("reward_upgrade" in kinds or "reward_choose" in kinds or "reward_duplicate" in kinds).is_true()
	assert_int(s.deck_upgrades[1].size()).is_equal(s.decks[1].size())


func test_bot_answers_its_upgrade_offer_with_a_pick() -> void:
	# Arrange: an upgrade offer is pending for the bot.
	var s := _rewards_series(3)
	var brain := BotBrain.new(1, 7)
	assert_str(s.submit(1, {"t": "reward_upgrade", "deck_index": 4})).is_empty()
	# Act
	var cmd := brain.series_command(s)
	# Assert
	assert_str(String(cmd["t"])).is_equal("reward_upgrade_pick")
	assert_str(s.submit(1, cmd)).is_empty()
	assert_int(s.deck_upgrades[1][4].size()).is_equal(1)


func test_bot_upgrade_target_is_a_card_that_can_still_gain_one() -> void:
	# Arrange: every copy but one is fully upgraded.
	var s := _rewards_series(3)
	for i in s.decks[1].size():
		s.deck_upgrades[1][i] = CardUpgrades.available(int(s.decks[1][i]), [])
	s.deck_upgrades[1][4] = []
	# Act
	var i: int = BotDrafter.upgrade_target(s.decks[1], s.deck_upgrades[1])
	# Assert
	assert_int(i).is_equal(4)


func test_bot_never_sends_a_reward_it_cannot_afford() -> void:
	# Arrange / Act / Assert: over several seeds every bot command is accepted.
	for seed_value in [1, 2, 3, 4, 5, 6, 7, 8]:
		var s := _rewards_series(seed_value)
		var brain := BotBrain.new(1, seed_value)
		_run_bot_rewards(s, brain)
		assert_bool(bool(s.rewards[1]["done"])).is_true()


func test_bot_is_deterministic_for_a_seed() -> void:
	# Arrange
	var a := _rewards_series(4)
	var b := _rewards_series(4)
	# Act
	var sa := _run_bot_rewards(a, BotBrain.new(1, 9))
	var sb := _run_bot_rewards(b, BotBrain.new(1, 9))
	# Assert
	assert_array(sa).is_equal(sb)


func test_bot_takes_a_draft_bonus_card_before_confirming() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 13, "deck_mode": "draft", "draft_quota": SMALL})
	var brain := BotBrain.new(1, 3)
	var sent := []
	# Act
	for i in 30:
		var cmd := brain.series_command(s)
		if cmd.is_empty():
			break
		sent.append(String(cmd["t"]))
		assert_str(s.submit(1, cmd)).is_empty()
	# Assert
	assert_bool(s.deck_ready[1]).is_true()
	var bi := sent.find("draft_bonus")
	assert_int(bi).is_greater(-1)
	assert_int(bi).is_less(sent.find("draft_confirm"))
	assert_bool(s.decks[1].has(82) or s.decks[1].has(83)).is_true()
