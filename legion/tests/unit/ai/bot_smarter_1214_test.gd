extends GdUnitTestSuite
## Owner, 14 Dec 2026 (design/owner-feedback-2026-12-14.md #8): "Make bot smarter, sometimes does dumb decisions ...
## leaves stuff in attack position when it can't attack anything, sometimes applies debuffs to itself, sometimes
## sacrifices a better unit to bring back a worse one and stuff like that". One crafted board per rule; the bot plays
## seat 1 (TB.to_turn2: its Setup Phase of turn 2) unless a test says otherwise.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")

const BASIC := TB.WATER                # Basic Mage (Water) 8/6
const TAG_TEAM_J := 11                 # 16/12, 2 AP
const FLEDGLING_DRAKE := 33            # 6/6: "Once Per Turn: You can apply 4 Burn to a Unit in this Column."
const VOID_BASILISK := 67              # 8/8: "On Summon: You can apply 1 Debilitate to a Unit in this Column."
const AKAKAIJU := 79                   # 26/10: "On Summon: You can apply 1 Infiltrate to a Unit."
const FORCEFIELD := 46                 # Sorcerer's Forcefield, a 2 AP Trap
const LONE_WARRIOR := 38               # 24/16, 2 AP


func before_test() -> void:
	BotBudget.brisk()


func after_test() -> void:
	BotBudget.restore()


## Seat 1's Setup Phase of turn 2 with no AP and no Hand on either side.
func _board() -> MatchEngine:
	var m := TB.make()
	TB.to_turn2(m)
	for p in 2:
		m.players[p]["hand"].clear()
		m.players[p]["ap"] = 0
	return m


## Seat 1's Recovery Phase of turn 2 (after a Battle Phase with nothing to attack with), no AP and no Hand.
func _recovery_board() -> MatchEngine:
	var m := _board()
	assert_str(m.submit(1, {"t": "next_phase"})).is_equal("")
	assert_str(m.submit(1, {"t": "next_phase"})).is_equal("")
	assert_str(m.phase).is_equal(MatchEngine.PHASE_MAIN2)
	return m


## Lets brain `b` play seat 1's turn until it ends (or the game does); every command must be legal.
func _play_turn(m: MatchEngine, b: BotBrain) -> void:
	for i in 60:
		if m.winner != -1 or (m.active != 1 and (m.pending.is_empty() or int(m.pending["player"]) != 1)):
			return
		var cmd := b.decide(m)
		if cmd.is_empty():
			return
		assert_str(m.submit(1, cmd)).is_equal("")


## Lets brain `b` play seat 1's Setup Phase (until it moves on to the Battle Phase).
func _play_setup(m: MatchEngine, b: BotBrain) -> void:
	for i in 30:
		if m.winner != -1 or m.active != 1 or (m.phase != MatchEngine.PHASE_MAIN1 and m.pending.is_empty()):
			return
		var cmd := b.decide(m)
		if cmd.is_empty():
			return
		assert_str(m.submit(1, cmd)).is_equal("")


## The option index of the pending prompt whose value is `uid` (-1 when none).
func _index_of(m: MatchEngine, uid: int) -> int:
	var opts: Array = m.pending["options"]
	for i in opts.size():
		if int(opts[i]["v"]) == uid:
			return i
	return -1


## The uid the bot's answer `cmd` picks in the pending prompt (-1 for Skip / Cancel).
func _picked(m: MatchEngine, cmd: Dictionary) -> int:
	if String(cmd.get("t", "")) != "choose" or cmd["indices"].is_empty():
		return -1
	return int(m.pending["options"][int(cmd["indices"][0])]["v"])


## Pushes an effect of seat 1 (source `src`) with `ops` and runs it up to its first prompt.
func _effect(m: MatchEngine, src: int, ops: Array) -> void:
	m.push_frame(m.make_frame(src, 1, ops, "Test effect"))
	m.run()


# ---------------------------------------------------------------- 1. stance: a unit that will not attack

func test_idle_basic_unit_that_cannot_win_an_attack_ends_in_defense() -> void:
	# Arrange: its 8 ATK cannot beat the 12 DEF in front of it; next turn that 14 ATK unit destroys it either way, and
	# in Attack stance the bot would also take 6 damage.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk")
	TB.unit(m, 0, BASIC, 0, "def", 14, 12)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	assert_bool(m.unit_on_field(mine)).is_true()
	assert_str(String(m.cards[mine]["stance"])).is_equal("def")


func test_idle_high_defense_unit_moves_to_defense_where_it_is_safe() -> void:
	# Arrange: the owner's Courageous Soldier case: 10/32 left in Attack stance beside a 16 ATK unit it cannot beat. In
	# Defense the 16 ATK unit cannot touch it.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk", 10, 32)
	TB.unit(m, 0, BASIC, 0, "atk", 16, 16)
	TB.unit(m, 0, BASIC, 1, "atk", 16, 16)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	assert_str(String(m.cards[mine]["stance"])).is_equal("def")


func test_idle_threatening_unit_with_weak_defense_stays_in_attack() -> void:
	# Arrange: 16/4 cannot get through the 20 DEF in front of it, but in Attack stance nothing the opponent has (or is
	# likely to summon) beats it, while in Defense the 12 ATK unit destroys it.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk", 16, 4)
	TB.unit(m, 0, BASIC, 0, "def", 12, 20)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	assert_str(String(m.cards[mine]["stance"])).is_equal("atk")


func test_stance_guard_flips_only_units_that_will_not_attack() -> void:
	# Arrange: two 8/6 units; the opponent's 6/6 in Attack stance can be beaten by one of them, a 14/12 threatens both.
	var m := _board()
	var a := TB.unit(m, 1, BASIC, 0, "atk")
	var c := TB.unit(m, 1, BASIC, 1, "atk")
	TB.unit(m, 0, BASIC, 0, "atk", 14, 12)
	var b := BotBrain.new(1, 5)
	# Act: `a` is planned to attack, `c` is not.
	var cmd := b.stance_guard(m, [a])
	# Assert
	assert_dict(cmd).is_equal({"t": "stance", "uid": c})


func test_stance_guard_leaves_unthreatened_units_alone() -> void:
	# Arrange: nothing on the opponent's side, and a 30/30 unit that no likely summon beats in Attack stance.
	var m := _board()
	TB.unit(m, 1, BASIC, 0, "atk", 30, 30)
	var b := BotBrain.new(1, 5)
	# Act
	var cmd := b.stance_guard(m, [])
	# Assert
	assert_dict(cmd).is_empty()


# ---------------------------------------------------------------- 2. debuffs on its own units, buffs on the opponent's

func test_fledgling_drake_alone_in_its_column_never_burns_itself() -> void:
	# Arrange: the Drake's ability can only pick a unit in its own column; the only one there is the Drake.
	var m := _board()
	var drake := TB.unit(m, 1, FLEDGLING_DRAKE, 0, "def")
	TB.unit(m, 0, BASIC, 1, "def", 20, 30)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	assert_int(m.status_count(drake, "burn")).is_equal(0)


func test_doomed_fledgling_drake_in_recovery_phase_never_burns_itself() -> void:
	# Arrange: the owner's game: in the Recovery Phase the Drake (in Attack stance, so it cannot change stance) faces a
	# 24/24 that will destroy it next turn; the old bot burned it ("your Fledgling Drake") and then sacrificed it.
	var m := _recovery_board()
	var drake := TB.unit(m, 1, FLEDGLING_DRAKE, 0, "atk", 16, 16)
	TB.unit(m, 0, BASIC, 1, "atk", 24, 24)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	if m.cards.has(drake):
		assert_int(int(m.cards[drake]["st"].get("burn", 0))).is_equal(0)


func test_optional_debuff_on_summon_picks_the_enemy_in_its_column() -> void:
	# Arrange: Void Basilisk lands in column 1 with an opposing unit in front of it in the same column.
	var m := _board()
	var foe := TB.unit(m, 0, BASIC, 0, "atk", 14, 12)
	var basilisk := TB.special(m, 1, VOID_BASILISK, 0)
	assert_str(TB.pend_kind(m)).is_equal("select")
	var b := BotBrain.new(1, 5)
	# Act
	var full := _picked(m, b.choose(m, 0))
	var quick := _picked(m, b.choose(m, 2))
	# Assert: both the full search and the quick rule (deep in a look-ahead) pick the enemy, never the Basilisk.
	assert_int(full).is_equal(foe)
	assert_int(quick).is_equal(foe)
	assert_int(quick).is_not_equal(basilisk)


func test_optional_buff_on_summon_quick_rule_picks_its_own_unit() -> void:
	# Arrange: Akakaijū's "You can apply 1 Infiltrate to a Unit" with units on both sides.
	var m := _board()
	TB.unit(m, 0, BASIC, 0, "atk", 20, 20)
	TB.unit(m, 0, BASIC, 1, "atk", 20, 20)
	var aka := TB.special(m, 1, AKAKAIJU, 0)
	var b := BotBrain.new(1, 5)
	# Act
	var full := _picked(m, b.choose(m, 0))
	var quick := _picked(m, b.choose(m, 2))
	# Assert
	assert_int(int(m.cards[full]["ctl"]) if full != -1 else -1).is_equal(1)
	assert_int(quick).is_equal(aka)


func test_forced_debuff_any_side_picks_an_opposing_unit() -> void:
	# Arrange: a forced "apply 4 Burn to a unit" (any side) with the bot's unit listed before the opponent's.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk", 20, 20)
	var foe := TB.unit(m, 0, BASIC, 2, "atk", 8, 6)
	_effect(m, mine, [CardScripts.ch({"kind": "unit"}, "u", false, "Apply 4 Burn to a unit."), CardScripts.st("$u", "burn", 4)])
	var b := BotBrain.new(1, 5)
	# Act / Assert
	assert_int(_picked(m, b.choose(m, 0))).is_equal(foe)
	assert_int(_picked(m, b.choose(m, 2))).is_equal(foe)


func test_forced_debuff_on_own_side_picks_the_least_valuable_unit() -> void:
	# Arrange: a forced "apply 1 Paralyse to one of your units": a 20/20 and an 8/6.
	var m := _board()
	var big := TB.unit(m, 1, BASIC, 0, "atk", 20, 20)
	var small := TB.unit(m, 1, BASIC, 1, "atk")
	_effect(m, big, [CardScripts.ch({"kind": "unit", "side": "self"}, "u", false, "Apply 1 Paralyse to a unit."), CardScripts.st("$u", "paralyse")])
	var b := BotBrain.new(1, 5)
	# Act / Assert
	assert_int(_picked(m, b.choose(m, 0))).is_equal(small)
	assert_int(_picked(m, b.choose(m, 2))).is_equal(small)


func test_debuff_that_can_only_hit_its_own_units_is_cancelled_before_paying() -> void:
	# Arrange: a cancellable (lead) "apply 4 Burn to a unit in this column" where the only unit is its own: the Drake.
	var m := _board()
	var drake := TB.unit(m, 1, FLEDGLING_DRAKE, 0, "atk")
	var pick := CardScripts.ch({"kind": "unit", "side": "self"}, "u", false, "Apply 4 Burn to a unit.")
	pick["cancellable"] = true
	_effect(m, drake, [pick, CardScripts.st("$u", "burn", 4)])
	var b := BotBrain.new(1, 5)
	# Act / Assert
	assert_str(String(b.choose(m, 0)["t"])).is_equal("cancel")


func test_destroying_its_own_unit_as_a_price_is_left_to_the_trade_rule() -> void:
	# Arrange: a cancellable "destroy one of your units: ..." choice: a cost, not a Debuff, so it is not cancelled out
	# of hand (the value-trade rule weighs it with what it buys).
	var m := _board()
	var src := TB.unit(m, 1, BASIC, 0, "atk")
	TB.unit(m, 1, BASIC, 1, "atk")
	var pick := CardScripts.ch({"kind": "unit", "side": "self"}, "u", false, "Destroy one of your units.")
	pick["cancellable"] = true
	_effect(m, src, [pick, {"op": "destroy", "target": "$u"}])
	# Act
	var tg := BotTargets.check(m, 1, BotForecast.new(BotWeights.new()))
	# Assert
	assert_bool(tg["cancel"]).is_false()
	assert_int(int(tg["forced"])).is_equal(-1)
	assert_int(tg["allowed"].size()).is_equal(2)


func test_forced_buff_on_opponent_side_picks_the_least_valuable_unit() -> void:
	# Arrange: a forced "apply 1 Pierce to one of your opponent's units".
	var m := _board()
	var src := TB.unit(m, 1, BASIC, 0, "atk")
	var strong := TB.unit(m, 0, BASIC, 0, "atk", 20, 20)
	var weak := TB.unit(m, 0, BASIC, 1, "atk")
	_effect(m, src, [CardScripts.ch({"kind": "unit", "side": "opp"}, "u", false, "Apply 1 Pierce to a unit."), CardScripts.st("$u", "pierce")])
	var b := BotBrain.new(1, 5)
	# Act / Assert
	assert_int(_picked(m, b.choose(m, 2))).is_equal(weak)
	assert_int(_picked(m, b.choose(m, 2))).is_not_equal(strong)


# ---------------------------------------------------------------- 4. blunders found in self-play

func test_declared_attack_with_only_a_losing_target_is_called_off() -> void:
	# Arrange: self-play (seed 15, game 1, turn 2): Edwin (8/4) attacked Alasdair (14/10) and lost, taking 12 damage.
	# Here an 8/6 has declared an attack and its only target is a 14/10 in Attack stance.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk")
	TB.unit(m, 0, BASIC, 0, "atk", 14, 10)
	assert_str(m.submit(1, {"t": "next_phase"})).is_equal("")
	assert_str(m.submit(1, {"t": "attack", "uid": mine})).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("attack_target")
	var b := BotBrain.new(1, 5)
	# Act
	var cmd := b.choose(m, 0)
	# Assert
	assert_str(String(cmd["t"])).is_equal("cancel")


func test_declared_attack_with_a_winning_target_goes_ahead() -> void:
	# Arrange: the same, against a 6/6 it beats.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk")
	var foe := TB.unit(m, 0, BASIC, 0, "atk", 6, 6)
	assert_str(m.submit(1, {"t": "next_phase"})).is_equal("")
	assert_str(m.submit(1, {"t": "attack", "uid": mine})).is_equal("")
	var b := BotBrain.new(1, 5)
	# Act
	var cmd := b.choose(m, 0)
	# Assert
	assert_int(_picked(m, cmd)).is_equal(foe)


func test_spare_ap_in_the_recovery_phase_summons_a_unit_rather_than_discard_it() -> void:
	# Arrange: self-play: turns ended with AP and a Basic Unit in Hand (discarded at the end of the turn). A 10/40 wall
	# already holds; the opposing 14/12 would destroy a new 8/6, so the forecast's one line counted it as worth nothing.
	var m := _recovery_board()
	m.players[1]["ap"] = 1
	TB.unit(m, 1, BASIC, 1, "def", 10, 40)
	var h := TB.card(m, 1, BASIC)
	TB.unit(m, 0, BASIC, 0, "atk", 14, 12)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	assert_bool(m.unit_on_field(h)).is_true()


func test_a_unit_the_forecast_expects_to_lose_still_counts_for_something() -> void:
	# Arrange: the same Recovery Phase position with and without the doomed 8/6 on the Field.
	var without := _recovery_board()
	TB.unit(without, 1, BASIC, 1, "def", 10, 40)
	TB.unit(without, 0, BASIC, 0, "atk", 14, 12)
	var with_unit := without.clone_for_sim()
	TB.unit(with_unit, 1, BASIC, 0, "def")
	var b := BotBrain.new(1, 5)
	# Act / Assert
	assert_float(b.evaluate(with_unit)).is_greater(b.evaluate(without))


# ---------------------------------------------------------------- 3. value trades

func test_bot_never_sacrifices_a_strong_unit_to_summon_a_weaker_one() -> void:
	# Arrange: no AP, a Basic Mage in Hand and Tag Team - J (16/12) the only unit it could sacrifice; a 24/24 opposing
	# unit makes the forecast count the Tag Team as lost anyway.
	var m := _board()
	var tt := TB.unit(m, 1, TAG_TEAM_J, 0, "def")
	TB.card(m, 1, BASIC)
	TB.unit(m, 0, BASIC, 0, "atk", 24, 24)
	# Act
	_play_setup(m, BotBrain.new(1, 5))
	# Assert
	assert_bool(m.unit_on_field(tt)).is_true()


func test_bot_never_sacrifices_a_strong_unit_to_set_a_trap() -> void:
	# Arrange: 1 AP, a 2 AP Trap in Hand and Tag Team - J the only unit it could sacrifice (the owner's game: "sacrifice
	# Tag Team - J; set Sorcerer's Forcefield").
	var m := _board()
	m.players[1]["ap"] = 1
	var tt := TB.unit(m, 1, TAG_TEAM_J, 0, "def")
	TB.card(m, 1, FORCEFIELD)
	TB.unit(m, 0, BASIC, 0, "atk", 24, 24)
	# Act
	_play_setup(m, BotBrain.new(1, 5))
	# Assert
	assert_bool(m.unit_on_field(tt)).is_true()


func test_recovery_phase_bot_takes_a_losing_trade_when_the_look_ahead_shows_it_survives() -> void:
	# Arrange (owner: "it should only take a losing trade if there's some gain in it"): Tag Team - J (16/12) in Attack
	# stance (it cannot change stance now) faces a 30/30 that will destroy it and deal 14 damage. Sacrificing it pays for
	# a 2/32 wall (worth less on paper) that the 30/30 cannot get through: it is lost either way, the wall saves the HP
	# and stays. (The old fixed penalty for a losing trade, 40 + twice the shortfall, outweighed this gain.)
	var m := _recovery_board()
	m.players[1]["hp"] = 40
	var tt := TB.unit(m, 1, TAG_TEAM_J, 0, "atk")
	var wall := TB.card(m, 1, BASIC)
	m.cards[wall]["base_atk"] = 2
	m.cards[wall]["base_def"] = 32
	TB.unit(m, 0, BASIC, 0, "atk", 30, 30)
	var b := BotBrain.new(1, 5)
	# Act
	_play_turn(m, b)
	# Assert: the trade was made, and it is a losing one by material alone.
	assert_bool(m.unit_on_field(tt)).is_false()
	assert_bool(m.unit_on_field(wall)).is_true()
	assert_str(String(m.cards[wall]["stance"])).is_equal("def")


func test_recovery_phase_bot_never_sacrifices_a_unit_for_nothing() -> void:
	# Arrange: a Basic Mage in Attack stance facing a 24/24, no AP, no Hand: the sacrifice's AP buys nothing.
	var m := _recovery_board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk")
	TB.unit(m, 0, BASIC, 0, "atk", 24, 24)
	# Act
	_play_turn(m, BotBrain.new(1, 5))
	# Assert
	assert_bool(m.unit_on_field(mine)).is_true()


func test_short_of_ap_the_bot_sacrifices_its_least_valuable_unit() -> void:
	# Arrange: 2 AP, Akakaijū (3 AP) in Hand, a Basic Mage and Tag Team - J it could sacrifice, nothing threatening
	# either. Which unit to give up is the look-ahead's call now (no hard rule): it must keep the better one.
	var m := _board()
	m.players[1]["ap"] = 2
	TB.unit(m, 1, BASIC, 0, "def")
	var big := TB.unit(m, 1, TAG_TEAM_J, 1, "def")
	TB.card(m, 1, AKAKAIJU)
	# Act
	_play_setup(m, BotBrain.new(1, 5))
	# Assert
	assert_bool(m.unit_on_field(big)).is_true()


func test_likely_summons_come_from_what_the_bot_knows_and_the_opponents_ap() -> void:
	# Arrange: it has seen the opponent's Lone Warrior (24/16, 2 AP); their next turn has 2 AP.
	var m := _board()
	var b := BotBrain.new(1, 5)
	# Act
	var th := b.likely_summons(m, {LONE_WARRIOR: 2})
	# Assert: a real chance of a summon, Lone Warrior's ATK among the likely ones, weights summing to 1.
	assert_float(float(th["p"])).is_greater(0.5)
	assert_bool(th["units"].any(func(g): return int(g["atk"]) == 24)).is_true()
	var sum := 0.0
	for g in th["units"]:
		sum += float(g["w"])
	assert_float(sum).is_equal_approx(1.0, 0.001)


func test_likely_summons_are_none_without_a_free_zone() -> void:
	# Arrange: the opponent's six unit zones are full.
	var m := _board()
	for slot in 6:
		TB.unit(m, 0, BASIC, slot, "def")
	var b := BotBrain.new(1, 5)
	# Act / Assert
	assert_float(float(b.likely_summons(m, {LONE_WARRIOR: 2})["p"])).is_equal(0.0)


func test_stance_guard_weighs_a_known_strong_card_the_opponent_may_summon() -> void:
	# Arrange: an idle 12/20 and an empty opposing Field. The opponent is known to own Lone Warriors (24/16): one
	# summoned next turn beats 12 ATK (and deals damage) but not 20 DEF.
	var m := _board()
	var mine := TB.unit(m, 1, BASIC, 0, "atk", 12, 20)
	var b := BotBrain.new(1, 5)
	# Act
	var cmd := b.stance_guard(m, [], {LONE_WARRIOR: 3})
	# Assert
	assert_dict(cmd).is_equal({"t": "stance", "uid": mine})


func test_trade_cost_counts_units_given_up_against_units_gained() -> void:
	# Arrange: before / after positions of a move that gives up a 16/12 and gains an 8/6.
	var before := _board()
	var tt := TB.unit(before, 1, TAG_TEAM_J, 0, "def")
	var after := before.clone_for_sim()
	after.move_to_pile(tt, "spent")
	TB.unit(after, 1, BASIC, 1, "def")
	var b := BotBrain.new(1, 5)
	# Act
	var t := b.trade(before, after)
	# Assert: the cost is the Tag Team's worth, the gain the Basic Mage's, so the trade loses value.
	assert_float(float(t["cost"])).is_equal_approx(b.forecast.worth(before, tt), 0.01)
	assert_float(float(t["cost"])).is_greater(float(t["gain"]))
