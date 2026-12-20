extends GdUnitTestSuite
## Bot v2 (owner, 8 Dec 2026: "plan moves ahead ... knowledge of opponent's cards it's seen ... what their
## traps could be ... hard to beat"): the belief copy, the possible worlds and the whole-turn planner.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")

const BOT := 1
const HUMAN := 0
const SEEDS := [1, 2, 3]
const DAMAGE_CONVERSION := 47      # Trap, cost 1
const LONE_WARRIOR := 38           # Unit, cost 2, 24/16


func before_test() -> void:
	BotBudget.brisk()


func after_test() -> void:
	BotBudget.restore()


## Bot (seat 1) to move in its turn-2 Setup Phase.
func _board() -> MatchEngine:
	var m := TB.make()
	TB.to_turn2(m)
	return m


## Plays the bot's turn until it ends (or the game does); the other seat answers with first options.
func _bot_turn(m: MatchEngine, seed_value: int) -> Array:
	var bot := BotBrain.new(BOT, seed_value)
	var sent := []
	var turn := m.turn
	for i in 60:
		if m.winner != -1 or m.turn != turn:
			break
		if not m.pending.is_empty() and int(m.pending["player"]) != BOT:
			m.submit(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})
			continue
		var cmd := bot.decide(m)
		if cmd.is_empty():
			break
		sent.append(cmd)
		assert_str(m.submit(BOT, cmd)).override_failure_message("refused %s" % cmd).is_empty()
	return sent


func test_belief_hides_unseen_opponent_cards_and_keeps_the_ones_it_has_seen() -> void:
	var m := _board()
	var hidden := TB.card(m, HUMAN, LONE_WARRIOR, "hand")
	var bounced := TB.card(m, HUMAN, TB.FIRE, "hand")
	m.seen[BOT][bounced] = TB.FIRE          # it watched this one return to the Hand
	var b := BotBrain.new(BOT, 1).belief(m)
	assert_bool(b.cards[hidden].get("hidden", false)).is_true()
	assert_int(int(b.cards[hidden]["id"])).is_not_equal(LONE_WARRIOR)
	assert_bool(b.cards[bounced].get("hidden", false)).is_false()
	assert_int(int(b.cards[bounced]["id"])).is_equal(TB.FIRE)


func test_the_opponents_hidden_cards_never_change_the_bots_decision() -> void:
	for sd in SEEDS:
		# Arrange: the same position twice, but the opponent holds different (unseen) cards
		var a := _board()
		var b := _board()
		for m in [a, b]:
			TB.unit(m, BOT, TB.WATER, 0, "atk", 20, 10)
			TB.unit(m, HUMAN, TB.WATER, 0, "atk", 12, 12)
		TB.card(a, HUMAN, LONE_WARRIOR, "hand")
		TB.card(b, HUMAN, TB.FIRE, "hand")
		TB.set_card(a, HUMAN, DAMAGE_CONVERSION, 1)
		TB.set_card(b, HUMAN, TB.WATER, 1)
		# Act
		var ca := BotBrain.new(BOT, sd).decide(a)
		var cb := BotBrain.new(BOT, sd).decide(b)
		# Assert
		assert_dict(ca).override_failure_message("seed %d" % sd).is_equal(cb)


func test_worlds_fill_the_opponents_hand_with_cards_it_is_known_to_own_first() -> void:
	# Arrange: it knows the opponent owns two Lone Warriors and has seen neither placed
	var m := _board()
	TB.card(m, HUMAN, TB.FIRE, "hand")
	TB.card(m, HUMAN, TB.FIRE, "hand")
	var b := BotBrain.new(BOT, 3).belief(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var in_hand := 0
	for i in 20:
		# Act
		var w := BotWorlds.sample(b, BOT, {LONE_WARRIOR: 2}, rng, BotWeights.new())
		var hand := 0
		var all := 0
		for u in w.cards:
			var inst: Dictionary = w.cards[u]
			if int(inst["owner"]) != HUMAN:
				continue
			assert_bool(inst.get("hidden", false) and inst["zone"] != "extra").is_false()
			if int(inst["id"]) == LONE_WARRIOR:
				all += 1
				hand += int(inst["zone"] == "hand")
		# Assert: both known copies are somewhere in every world, in the Hand in some worlds only
		assert_int(all).is_greater_equal(2)
		in_hand += int(hand > 0)
	assert_int(in_hand).is_greater(0)
	assert_int(in_hand).is_less(20)


func test_worlds_make_face_down_cards_spells_or_traps_and_prefer_traps_it_has_seen() -> void:
	var m := _board()
	var s := TB.set_card(m, HUMAN, TB.WATER, 1)
	var b := BotBrain.new(BOT, 3).belief(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var seen_trap := 0
	for i in 20:
		var w := BotWorlds.sample(b, BOT, {DAMAGE_CONVERSION: 1}, rng, BotWeights.new())
		var cat := String(CardDB.get_def(int(w.cards[s]["id"]))["category"])
		assert_bool(cat in ["spell", "trap"]).override_failure_message(cat).is_true()
		if int(w.cards[s]["id"]) == DAMAGE_CONVERSION:
			seen_trap += 1
	assert_int(seen_trap).is_greater_equal(10)


func test_worlds_never_read_the_real_hidden_cards() -> void:
	# A world is built from the belief copy, where an unseen card is already a stand-in.
	var m := _board()
	var h := TB.card(m, HUMAN, LONE_WARRIOR, "hand")
	var b := BotBrain.new(BOT, 3).belief(m)
	assert_int(int(b.cards[h]["id"])).is_equal(BotBrain.PLACEHOLDER_ID)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var w := BotWorlds.sample(b, BOT, {}, rng, BotWeights.new())
	assert_bool(w.cards[h].get("hidden", false)).is_false()


func test_bot_v2_takes_lethal_through_a_guard() -> void:
	for sd in SEEDS:
		var m := _board()
		m.players[HUMAN]["hp"] = 10
		TB.unit(m, BOT, TB.WATER, 0, "atk", 20, 10)
		TB.unit(m, BOT, TB.WATER, 1, "atk", 15, 10)
		TB.unit(m, HUMAN, TB.WATER, 0, "def", 12, 12)
		_bot_turn(m, sd)
		assert_int(m.winner).override_failure_message("seed %d" % sd).is_equal(BOT)


func test_bot_v2_plays_a_whole_turn_with_no_refused_move_and_ends_it() -> void:
	for sd in SEEDS:
		var m := _board()
		TB.card(m, BOT, LONE_WARRIOR, "hand")
		TB.card(m, BOT, DAMAGE_CONVERSION, "hand")
		m.players[BOT]["ap"] = 6
		TB.unit(m, HUMAN, TB.WATER, 0, "atk", 12, 12)
		var sent := _bot_turn(m, sd)
		assert_int(m.active).override_failure_message("seed %d: %s" % [sd, sent]).is_equal(HUMAN)
		assert_bool(sent.any(func(c): return c["t"] == "summon")).override_failure_message("seed %d: %s" % [sd, sent]).is_true()


func test_planner_signature_ignores_hidden_cards_and_the_draw_order() -> void:
	var a := _board()
	var b := _board()
	TB.card(a, HUMAN, LONE_WARRIOR, "hand")
	TB.card(b, HUMAN, TB.FIRE, "hand")
	var ba := BotBrain.new(BOT, 1).belief(a)
	var bb := BotBrain.new(BOT, 2).belief(b)
	assert_int(BotPlanner.signature(ba, BOT)).is_equal(BotPlanner.signature(bb, BOT))
	bb.players[HUMAN]["hp"] -= 1
	assert_int(BotPlanner.signature(ba, BOT)).is_not_equal(BotPlanner.signature(bb, BOT))


## Regression (8 Dec 2026): a lost `else:` in BotBrain.resolve made every look-ahead answer the bot's own
## prompts with their first option (and left the opponent's unanswered), which crippled the search.
func test_look_ahead_answers_the_bots_own_prompt_by_judging_it_not_by_taking_the_first_option() -> void:
	# Arrange: attacking, the first target offered kills the attacker; the other is a free kill
	var m := _board()
	TB.to_battle(m)
	var a := TB.unit(m, BOT, TB.WATER, 0, "atk", 20, 10)
	var strong := TB.unit(m, HUMAN, TB.WATER, 0, "atk", 30, 30)
	var weak := TB.unit(m, HUMAN, TB.WATER, 1, "atk", 5, 5)
	var brain := BotBrain.new(BOT, 1)
	var sim := m.clone_for_sim()
	assert_str(sim.submit(BOT, {"t": "attack", "uid": a})).is_empty()
	assert_str(String(sim.pending.get("kind", ""))).is_equal("attack_target")
	assert_int(int(sim.pending["options"][0]["v"])).is_equal(strong)
	# Act
	brain.resolve(sim, 1)
	# Assert
	assert_str(String(sim.cards[weak]["zone"])).is_not_equal("unit")
	assert_str(String(sim.cards[a]["zone"])).is_equal("unit")


## A stand-in must give nothing away: after make_fresh only the card's place is left of what it was. A field added to
## GameCore._create_instance has to join one of the two.
func test_a_stand_in_keeps_only_its_place() -> void:
	# Arrange
	const PLACE := ["uid", "owner", "ctl", "zone", "slot", "face_up", "stance", "summoned_turn", "summoned_phase", "attacked_turn",
		"moved_turn", "opt", "orig_slot", "control_until", "set_turn"]
	var m := TB.make()
	var fresh: Dictionary = m.cards[m._create_instance(LONE_WARRIOR, 0)].duplicate(true)
	var inst: Dictionary = fresh.duplicate(true)
	for key: String in inst:
		if not key in PLACE:
			inst[key] = "what it was"
	# Act
	BotWorlds.make_fresh(inst, LONE_WARRIOR)
	# Assert
	assert_dict(inst).is_equal(fresh)
