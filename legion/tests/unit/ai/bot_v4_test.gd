extends GdUnitTestSuite
## Bot v4 (owner, 19 Dec 2026: "build all improvements"): plans raced in possible worlds (BotRace, BotPlayout), what it
## reads from face-down cards (BotReads), what it learned from its own games (BotLessons) and its difficulty levels.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")

const BOT := 1
const HUMAN := 0
const DAMAGE_CONVERSION := 47      # Trap, cost 1
const LONE_WARRIOR := 38           # Unit, cost 2, 24/16
const SORCERERS_FORCEFIELD := 46   # Trap, cost 2: an Attack with 3 or more Units on the Field destroys those in Attack


func after_test() -> void:
	BotBudget.restore()


## Bot (seat 1) to move in its turn-2 Setup Phase.
func _board() -> MatchEngine:
	var m := TB.make()
	TB.to_turn2(m)
	return m


func _race(weights: BotWeights, seed_value: int) -> BotRace:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return BotRace.new(weights, BOT, rng)


## Two openings from a board where the opponent stands open at low HP: attack for the win, or do nothing.
func _win_or_pass(m: MatchEngine) -> Array:
	var u := TB.unit(m, BOT, TB.WATER, 0, "atk", 20, 10)
	m.players[HUMAN]["hp"] = 15
	var step := func(cmd: Dictionary) -> Dictionary: return {"cmd": cmd, "sig": 0, "choices": []}
	return [{"steps": [step.call({"t": "next_phase"}), step.call({"t": "next_phase"}), step.call({"t": "next_phase"})]},
		{"steps": [step.call({"t": "next_phase"}), step.call({"t": "attack", "uid": u})]}]


func test_race_picks_the_opening_that_wins() -> void:
	# Arrange
	var m := _board()
	var openings := _win_or_pass(m)
	var w := BotWeights.new()
	w.time_cap_ms = 0
	var race := _race(w, 1)
	# Act
	var best := race.run(BotBrain.new(BOT, 1).belief(m), {}, openings, [0.5, 0.5], [2], [2])
	# Assert
	assert_int(best).is_equal(1)
	assert_float(race.values[1]).is_greater(race.values[0])


func test_race_gives_the_same_values_on_one_thread_and_on_four() -> void:
	# Arrange
	var m := _board()
	var openings := _win_or_pass(m)
	var bel := BotBrain.new(BOT, 1).belief(m)
	var results := []
	for threads in [1, 4]:
		var w := BotWeights.new()
		w.threads = threads
		w.playout_turns = 3
		var race := _race(w, 7)
		# Act
		race.run(bel, {}, openings, [0.5, 0.5], [2], [3])
		results.append(race.values)
	# Assert
	assert_array(results[0]).is_equal(results[1])


func test_race_drops_the_weaker_openings_round_by_round() -> void:
	# Arrange
	var m := _board()
	var pass_turn: Dictionary = _win_or_pass(m)[0]
	var w := BotWeights.new()
	w.playout_turns = 1
	var race := _race(w, 3)
	# Act
	race.run(BotBrain.new(BOT, 1).belief(m), {}, [pass_turn, pass_turn, pass_turn], [0.9, 0.5, 0.1], [3, 2], [1, 2])
	# Assert: two openings got both rounds, one only the first
	var counts := race.counts.duplicate()
	counts.sort()
	assert_array(counts).is_equal([1, 3, 3])
	assert_int(race.finalists.size()).is_equal(2)


func test_race_starts_no_playout_after_its_deadline() -> void:
	# Arrange
	var m := _board()
	var race := _race(BotWeights.new(), 1)
	race.deadline = 1
	# Act
	var best := race.run(BotBrain.new(BOT, 1).belief(m), {}, _win_or_pass(m), [0.2, 0.6], [2], [4])
	# Assert: the position score alone decides
	assert_array(race.counts).is_equal([0, 0])
	assert_int(best).is_equal(1)


func test_a_stance_change_before_a_step_drops_the_later_moves_it_makes_impossible() -> void:
	# Arrange: the plan moves on to the Battle Phase, then sacrifices a unit that is not the bot's
	var m := _board()
	var mine := TB.unit(m, BOT, TB.WATER, 0, "atk", 12, 12)
	var other := TB.unit(m, HUMAN, TB.WATER, 0, "atk", 12, 12)
	var bot := BotBrain.new(BOT, 1)
	var bel := bot.belief(m)
	var plan := BotPlanner.new(bot)
	plan.steps = [{"cmd": {"t": "next_phase"}, "sig": 0, "choices": []}, {"cmd": {"t": "sacrifice", "uid": other}, "sig": 0, "choices": []}]
	plan.next_step = 1
	# Act
	plan.defer_step(bel, {"t": "stance", "uid": mine})
	# Assert: the step put back is still played, the impossible one is gone
	assert_int(plan.next_step).is_equal(0)
	assert_array(plan.steps.map(func(st: Dictionary) -> String: return st["cmd"]["t"])).is_equal(["next_phase"])


func test_playout_never_changes_the_match_the_bot_is_in() -> void:
	# Arrange
	BotBudget.small()
	var m := _board()
	TB.unit(m, BOT, TB.WATER, 0, "atk", 20, 10)
	TB.unit(m, HUMAN, TB.WATER, 0, "atk", 12, 12)
	var before := [var_to_str(m.cards), var_to_str(m.players), m.rng.state]
	# Act
	BotBrain.new(BOT, 1).decide(m)
	# Assert
	assert_array([var_to_str(m.cards), var_to_str(m.players), m.rng.state]).is_equal(before)


## The bot's attack on a Unit, aimed (its target prompt open), past a face-down card in the attacked column:
## {"m", "reads", "set_uid", "cmd": the answer that declares it}.
func _aimed_attack() -> Dictionary:
	var m := _board()
	var u := TB.unit(m, BOT, TB.WATER, 0, "atk", 20, 10)
	TB.unit(m, HUMAN, TB.WATER, 0, "atk", 8, 8)
	var set_uid := TB.set_card(m, HUMAN, DAMAGE_CONVERSION, 0)
	m.phase = MatchEngine.PHASE_BATTLE
	assert_str(m.submit(BOT, {"t": "attack", "uid": u})).is_empty()
	return {"m": m, "reads": BotReads.new(BotWeights.new(), BOT), "set_uid": set_uid,
		"cmd": {"t": "choose", "id": m.pending["id"], "indices": [0]}}


func test_a_trap_that_could_have_answered_and_did_not_is_doubted() -> void:
	# Arrange
	var a := _aimed_attack()
	var reads: BotReads = a["reads"]
	var bel := BotBrain.new(BOT, 1).belief(a["m"])
	var could := CardDB.all().filter(func(d): return String(d["category"]) == "trap" and reads._offered(bel, a["cmd"], a["set_uid"], int(d["id"])))
	assert_array(could).override_failure_message("no Trap answers an attack").is_not_empty()
	# Act: the card is still face down after the attack was declared
	reads.ask(bel, a["cmd"])
	reads.observe(a["m"])
	# Assert: those Traps, and only those
	var doubt: Dictionary = reads.doubts(a["m"])[a["set_uid"]]
	assert_int(doubt.size()).is_equal(could.size())
	for d in could:
		assert_float(float(doubt[int(d["id"])])).is_equal_approx(BotWeights.new().missed_trap, 0.0001)


func test_doubts_go_with_the_face_down_card() -> void:
	# Arrange
	var a := _aimed_attack()
	var reads: BotReads = a["reads"]
	reads.ask(BotBrain.new(BOT, 1).belief(a["m"]), a["cmd"])
	reads.observe(a["m"])
	assert_dict(reads.doubts(a["m"])).is_not_empty()
	# Act
	a["m"].players[HUMAN]["backrow"][0] = -1
	reads.observe(a["m"])
	# Assert
	assert_dict(reads.doubts(a["m"])).is_empty()


func test_worlds_fill_a_face_down_card_with_a_doubted_trap_less_often() -> void:
	# Arrange
	var m := _board()
	var set_uid := TB.set_card(m, HUMAN, DAMAGE_CONVERSION, 1)
	var bel := BotBrain.new(BOT, 1).belief(m)
	var w := BotWeights.new()
	var known := {DAMAGE_CONVERSION: 1}
	var counts := []
	for doubts in [{}, {set_uid: {DAMAGE_CONVERSION: 0.02}}]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var n := 0
		# Act
		for i in 60:
			n += int(int(BotWorlds.sample(bel, BOT, known, rng, w, {}, doubts).cards[set_uid]["id"]) == DAMAGE_CONVERSION)
		counts.append(n)
	# Assert
	assert_int(counts[0]).is_greater(30)
	assert_int(counts[1]).is_less(10)


func test_every_level_has_its_own_weights_and_an_unknown_one_plays_as_the_default() -> void:
	assert_bool(BotWeights.for_level("easy").deep).is_false()
	assert_bool(BotWeights.for_level("normal").deep).is_false()
	assert_float(BotWeights.for_level("normal").jitter).is_less(BotWeights.for_level("easy").jitter)
	assert_bool(BotWeights.for_level("hard").deep).is_true()
	assert_int(BotWeights.for_level("hard").playout_turns).is_less(BotWeights.for_level("expert").playout_turns)
	assert_array(BotWeights.for_level("nonsense").race_plays).is_equal(BotWeights.for_level(BotWeights.DEFAULT_LEVEL).race_plays)


func test_only_the_expert_sees_the_opponents_cards() -> void:
	# Arrange
	var m := _board()
	var hand := TB.card(m, HUMAN, LONE_WARRIOR, "hand")
	var face_down := TB.set_card(m, HUMAN, DAMAGE_CONVERSION, 1)
	for level in BotWeights.LEVELS:
		# Act
		var b := BotBrain.new(BOT, 1, BotWeights.for_level(level)).belief(m)
		# Assert
		var sees: bool = level == "expert"
		assert_bool(int(b.cards[hand]["id"]) == LONE_WARRIOR).override_failure_message("%s: Hand" % level).is_equal(sees)
		assert_bool(int(b.cards[face_down]["id"]) == DAMAGE_CONVERSION).override_failure_message("%s: face-down card" % level).is_equal(sees)


func test_only_the_expert_knows_the_order_of_both_draws() -> void:
	# Arrange
	var m := _board()
	for i in 12:
		TB.card(m, HUMAN, TB.FIRE, "draw")
		TB.card(m, BOT, TB.FIRE, "draw")
	var theirs: Array = m.players[HUMAN]["draw"].duplicate()
	var own: Array = m.players[BOT]["draw"].duplicate()
	# Act
	var expert := BotBrain.new(BOT, 1, BotWeights.for_level("expert")).belief(m)
	var hard := BotBrain.new(BOT, 1, BotWeights.for_level("hard")).belief(m)
	# Assert
	assert_array(expert.players[HUMAN]["draw"]).is_equal(theirs)
	assert_array(expert.players[BOT]["draw"]).is_equal(own)
	assert_array(hard.players[BOT]["draw"]).is_not_equal(own)
	assert_array(hard.players[BOT]["draw"]).contains_same_exactly_in_any_order(own)


func test_only_the_expert_foresees_the_trap_it_attacks_into() -> void:
	for level in ["hard", "expert"]:
		# Arrange: three attackers in front of a face-down Sorcerer's Forcefield
		var m := _board()
		var units := []
		for slot in 3:
			units.append(TB.unit(m, BOT, TB.WATER, slot, "atk", 20, 10))
		TB.set_card(m, HUMAN, SORCERERS_FORCEFIELD, 0)
		m.phase = MatchEngine.PHASE_BATTLE
		var bot := BotBrain.new(BOT, 1, BotWeights.for_level(level))
		var bel := bot.belief(m)
		# Act
		assert_str(bel.submit(BOT, {"t": "attack", "uid": units[0]})).is_empty()
		bot.resolve(bel, 1)
		# Assert
		var left: int = units.filter(func(u): return String(bel.cards[u]["zone"]) == "unit").size()
		assert_int(left).override_failure_message(level).is_equal(0 if level == "expert" else 3)


func test_the_expert_forecasts_the_unit_the_opponent_is_about_to_draw() -> void:
	# Arrange: an affordable 24/16 on top of the opponent's Draw
	var m := _board()
	TB.card(m, HUMAN, LONE_WARRIOR, "draw")
	for level in ["hard", "expert"]:
		var bot := BotBrain.new(BOT, 1, BotWeights.for_level(level))
		# Act
		var threats := bot.likely_summons(bot.belief(m))
		# Assert
		var sure: bool = threats["units"].size() == 1 and int(threats["units"][0]["atk"]) == 24
		assert_bool(sure).override_failure_message(level).is_equal(level == "expert")

func test_the_learned_chance_to_win_rises_with_the_position_score() -> void:
	for learned in [false, true]:
		var last := 0.0
		for score in [-400.0, -100.0, 0.0, 100.0, 400.0]:
			var c := BotLessons.chance(score, true, learned)
			assert_float(c).is_between(0.0, 1.0)
			assert_float(c).is_greater(last)
			last = c


func test_the_lessons_name_only_cards_that_exist() -> void:
	BotLessons.ensure_loaded()
	for table: Dictionary in [BotLessons._cards, BotLessons._deck]:
		for id in table:
			assert_bool(CardDB.has(id)).override_failure_message("card %d" % id).is_true()
