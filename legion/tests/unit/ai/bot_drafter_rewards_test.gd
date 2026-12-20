extends GdUnitTestSuite
## Bot deck building (owner, 8 Dec 2026): rewards, upgrades, starter deck and series memory. Every
## reward is scored as the deck it makes and the whole budget is planned; upgrades are chosen per card;
## the starter deck is the best-scoring one; what the bot has seen of the opponent (and only that)
## shapes its choices.

const BOT := 1
const LONE_WARRIOR := 38           # Unit, cost 2, 24/16
const CONTRACTED_SWEEPER := 230    # Spell: Destroy a Spell or Trap
const KAMIKAZE_KREW := 152         # Spell: Destroy a Power
const ASSASSINATE := 84            # Spell: Destroy a Unit with 14 DEF or less
const TRAP_HOLE_OF_SPIKES := 195   # Trap
const EMERGENCY_EVADE := 50        # Trap
const SORCERERS_FORCEFIELD := 46   # Trap
const MAGICAL_COUNCIL := 139       # Power
const FUSION_LABORATORY := 89      # Power
const SABOTEURS_GUILD := 166       # Power


var _decks := BotDeckScore.new(BotWeights.new())

func _rewards_series(seed_value: int) -> Series:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": 3, "names": ["A", "B"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(s.game.active, {"t": "concede"})
	return s


func _drafter(seed_value: int = 1) -> BotDrafter:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return BotDrafter.new(BOT, r)


## A pending Draft a card offer for the bot.
func _pending_offer(s: Series, offer: Array) -> void:
	var r: Dictionary = s.rewards[BOT]
	r["offer"] = offer
	r["pending_kind"] = "draft"
	r["pending"] = true
	r["offer_type"] = "spell"


func _option(t: String, cost: int, gain: float, target: int = -1) -> Dictionary:
	var cmd := {"t": t}
	if t == "reward_type":
		cmd["category"] = "unit"
	return {"cmd": cmd, "cost": cost, "gain": gain, "target": target}


func test_reward_plan_takes_two_rewards_when_they_beat_one_big_one() -> void:
	# Arrange: 4 points; Add a card (4) +10 against Upgrade (2) +7 and Duplicate (2) +6.
	var options := [_option("reward_upgrade", 2, 7.0, 3), _option("reward_choose", 4, 10.0), _option("reward_duplicate", 2, 6.0, 5)]
	# Act
	var plan := _drafter().best_plan(options, 4)
	# Assert
	var kinds: Array = plan.map(func(o): return String(o["cmd"]["t"]))
	assert_array(kinds).is_equal(["reward_upgrade", "reward_duplicate"])


func test_reward_plan_takes_the_big_reward_when_it_is_worth_more() -> void:
	# Arrange
	var options := [_option("reward_upgrade", 2, 3.0, 3), _option("reward_choose", 4, 12.0), _option("reward_duplicate", 2, 4.0, 5)]
	# Act
	var plan := _drafter().best_plan(options, 4)
	# Assert
	assert_int(plan.size()).is_equal(1)
	assert_str(String(plan[0]["cmd"]["t"])).is_equal("reward_choose")


func test_reward_plan_never_uses_one_copy_twice_and_fits_the_points() -> void:
	# Arrange: an upgrade and a removal of the same copy, and a repeatable Draft a card.
	var options := [_option("reward_upgrade", 2, 9.0, 3), _option("reward_remove", 1, 8.0, 3), _option("reward_type", 1, 2.0)]
	# Act
	var plan := _drafter().best_plan(options, 4)
	# Assert
	var cost := 0
	var targets := {}
	for o in plan:
		cost += int(o["cost"])
		if int(o["target"]) != -1:
			assert_bool(targets.has(int(o["target"]))).is_false()
			targets[int(o["target"])] = true
	assert_int(cost).is_less_equal(4)
	# Remove (8) + three Drafts (2 + 1.7 + 1.445) beats Upgrade (9) + two Drafts; the Drafts go first.
	var kinds: Array = plan.map(func(o): return String(o["cmd"]["t"]))
	assert_array(kinds).is_equal(["reward_type", "reward_type", "reward_type", "reward_remove"])


func test_bot_spends_its_rewards_with_legal_commands_and_finishes() -> void:
	for seed_value in [1, 2, 3, 4, 5]:
		# Arrange
		var s := _rewards_series(seed_value)
		var drafter := _drafter(seed_value)
		# Act
		for i in 20:
			var cmd := drafter.series_command(s)
			if cmd.is_empty():
				break
			assert_str(s.submit(BOT, cmd)).override_failure_message("refused %s" % cmd).is_empty()
		# Assert
		assert_bool(bool(s.rewards[BOT]["done"])).is_true()
		assert_int(s.deck_upgrades[BOT].size()).is_equal(s.decks[BOT].size())


func test_bot_takes_backrow_removal_after_seeing_a_trap_heavy_opponent() -> void:
	# Arrange: the same offer, after seeing many Traps or after seeing only Units.
	var traps := _rewards_series(3)
	traps.seen_cards[BOT] = {TRAP_HOLE_OF_SPIKES: 2, EMERGENCY_EVADE: 2, SORCERERS_FORCEFIELD: 2, LONE_WARRIOR: 1}
	_pending_offer(traps, [ASSASSINATE, CONTRACTED_SWEEPER, KAMIKAZE_KREW])
	var units := _rewards_series(3)
	units.seen_cards[BOT] = {LONE_WARRIOR: 3, TB.FIRE: 3}
	_pending_offer(units, [ASSASSINATE, CONTRACTED_SWEEPER, KAMIKAZE_KREW])
	# Act
	var a := _drafter().series_command(traps)
	var b := _drafter().series_command(units)
	# Assert
	assert_int(int(a["index"])).is_equal(1)
	assert_int(int(b["index"])).is_not_equal(1)


func test_bot_takes_power_removal_after_seeing_a_power_heavy_opponent() -> void:
	# Arrange
	var s := _rewards_series(4)
	s.seen_cards[BOT] = {MAGICAL_COUNCIL: 2, FUSION_LABORATORY: 2, SABOTEURS_GUILD: 2}
	_pending_offer(s, [CONTRACTED_SWEEPER, KAMIKAZE_KREW])
	# Act
	var cmd := _drafter().series_command(s)
	# Assert
	assert_int(int(cmd["index"])).is_equal(1)


func test_bot_reward_choice_never_depends_on_the_opponents_real_deck() -> void:
	# Arrange: two series alike but for the opponent's deck, which the bot has never seen.
	var a := _rewards_series(6)
	var b := _rewards_series(6)
	b.decks[0] = [TRAP_HOLE_OF_SPIKES, TRAP_HOLE_OF_SPIKES, MAGICAL_COUNCIL]
	b.deck_upgrades[0] = [[], [], []]
	# Act
	var ca := _drafter(2).series_command(a)
	var cb := _drafter(2).series_command(b)
	# Assert
	assert_dict(ca).is_equal(cb)


func test_upgrade_pick_is_chosen_for_the_card() -> void:
	# Arrange: the same Innate / Vitality offer on a strong unit and on a basic unit.
	var s := _rewards_series(3)
	var deck: Array = s.decks[BOT]
	deck.append(LONE_WARRIOR)
	s.deck_upgrades[BOT].append([])
	var strong := deck.size() - 1
	var basic := deck.find(Series.deck_basic(deck))
	var r: Dictionary = s.rewards[BOT]
	r["pending_kind"] = "upgrade"
	r["pending"] = true
	r["upgrade_offer"] = ["innate", "vitality"]
	# Act
	r["upgrade_index"] = strong
	var on_strong := _drafter().series_command(s)
	r["upgrade_index"] = basic
	var on_basic := _drafter().series_command(s)
	# Assert
	assert_str(String(on_strong["t"])).is_equal("reward_upgrade_pick")
	assert_int(int(on_strong["index"])).is_equal(0)
	assert_int(int(on_basic["index"])).is_equal(1)


func test_bot_picks_the_best_scoring_starter_deck() -> void:
	# Arrange
	var s := Series.new()
	s.setup({"seed": 2, "deck_mode": "starter"})
	var best := 0
	for i in s.starters.size():
		if _decks.score(s.starters[i]["main"] + s.starters[i]["extra"]) > _decks.score(s.starters[best]["main"] + s.starters[best]["extra"]):
			best = i
	# Act
	var cmd := _drafter().series_command(s)
	# Assert
	assert_str(String(cmd["t"])).is_equal("pick_starter")
	assert_int(int(cmd["index"])).is_equal(best)


func test_bot_waits_when_the_player_chooses_its_deck() -> void:
	# Arrange: J24, the player chooses the bot's Structure deck.
	var s := Series.new()
	s.setup({"seed": 2, "deck_mode": "starter", "mode": "bot", "bot_deck_pick": true})
	# Act / Assert
	assert_dict(_drafter().series_command(s)).is_empty()


func test_expected_best_of_an_offer_matches_the_exact_value() -> void:
	# Arrange: 4 options, offers of 3: the best (10) is in 3 of the 4 offers, else 6 is the best.
	var gains := [1.0, 6.0, 10.0, 3.0]
	# Act
	var e := BotDeckScore.expected_best(gains, 3)
	var eg := BotDeckScore.expected_best_groups([[0.0, 4.0], [2.0]])
	# Assert
	assert_float(e).is_equal_approx(0.75 * 10.0 + 0.25 * 6.0, 0.0001)
	assert_float(eg).is_equal_approx(0.5 * 2.0 + 0.5 * 4.0, 0.0001)
