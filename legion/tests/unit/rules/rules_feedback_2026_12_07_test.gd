extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026 (design/ui-feedback-2026-12-07.md), rules items:
## O4  an optional On Summon effect (Void Basilisk's Debilitate) is answered only after its controller chose to use
##     it; the negate window comes after that choice, before the effect applies; declined, no window opens.
## O7  Void Basilisk can be a Fusion material (its own Fusion Summon, other methods, Field / Spent / Hand).
## O11 Energy Dispel offers negate or destroy; the bot picks one.
## O15 "If this Unit is Tributed" effects fire from Spent: after the unit has moved, and for a material Tributed from
##     Spent (and Hand) too (Mumen's Bounty).
## O29 duplicating a deck card with an upgrade copies the upgrade.
## G2  a 0-cost card can be played at 0 AP.
## G5  Auric's Disciple with Infiltrate can attack.

const VOID_BASILISK := 67          # Dragon / Dark 8/8; On Summon: you can apply 1 Debilitate to a unit in this column (2026-12-08)
const ENERGY_DISPEL := 140
const REAPER_CRAB := 233           # On Summon: "Apply 1 Pierce to this unit?" (a Yes/No prompt)
const ARCANE_SANCT := 91           # start of turn: you can apply 1 Rune to a unit
const MUMENS_BOUNTY := 150         # Monster / Physical, cost 0; Sacrificed or Tributed: gain +1 AP
const SPARKY := 74                 # Sacrificed or Tributed: you can apply 1 Rune to a unit
const MIRRORFLESH := 94            # Fusion: a unit with a Type + a unit of the same Type
const ULTIMATE_DRAGON := 151       # Fusion: Dragon + Dragon + Dragon
const GOJIRUN := 142               # Fusion: Dragon Unit + Lightning Unit
const FUSION_LAB := 89
const UNSTABLE_FUSIONS := 137
const AURICS_DISCIPLE := 207
const GEOLOCK := 57                # ability 1: apply 1 Infiltrate and 1 Nimble to a unit
const STREET_VENOM := 182          # Spell, cost 0: 1 Blind and 1 Infiltrate, +10 ATK this turn
const SHAMEFUL_REGRET := 232       # Power, cost 0
const DEFENSIVE_RALLY := 51        # Trap, cost 0
const MAGE_WATER := 1
const DRAGON_WATER := 2
const PHYS_MAGE := 115             # Basic Mage (Physical)
const LIGHTNING_MAGE := 130


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Player 1 (turn 2) summons Void Basilisk into column 1 against player 0's set Energy Dispel and a unit there.
func _basilisk_vs_dispel() -> Dictionary:
	var m := CF.p1_main()
	var dispel := TB.set_card(m, 0, ENERGY_DISPEL, 0)
	var foe := TB.unit(m, 0, MAGE_WATER, 0)
	var vb := TB.summon(m, 1, VOID_BASILISK, 0)
	return {"m": m, "vb": vb, "foe": foe, "dispel": dispel}


# ------------------------------------------------------------ O4

# @cards 67,140
func test_o4_optional_on_summon_choice_comes_before_the_negate_window() -> void:
	# Arrange / Act
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	# Assert: the summoner decides first (it used to be the Trap prompt)
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_int(int(m.pending["player"])).is_equal(1)
	assert_str(TB.choose_uids(m, [r["foe"]])).is_equal("")
	# then the negate window, before the Debilitate applies
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_int(int(m.pending["player"])).is_equal(0)
	assert_int(m.status_count(r["foe"], "debilitate")).is_equal(0)
	assert_bool(CF.labels(m).has("Activate Energy Dispel")).is_true()


# @cards 67,140
func test_o4_negating_after_the_choice_stops_the_effect() -> void:
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	TB.choose_uids(m, [r["foe"]])
	assert_str(TB.choose(m, ["Activate Energy Dispel"])).is_equal("")
	assert_str(TB.choose(m, ["Negate the activation"])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(r["foe"], "debilitate")).is_equal(0)
	assert_bool(m.unit_on_field(r["vb"])).is_true()
	assert_str(TB.log_text(m)).contains("was negated")


# @cards 67,140
func test_o4_skipping_the_window_lets_the_chosen_effect_apply() -> void:
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	TB.choose_uids(m, [r["foe"]])
	assert_str(TB.choose(m, ["Skip"])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(r["foe"], "debilitate")).is_equal(1)   # 2026-12-08 sheet: 1 Debilitate (was 2)
	assert_str(CF.zone(m, r["dispel"])).is_equal("backrow")


# @cards 67,140
func test_o4_a_declined_optional_effect_opens_no_window() -> void:
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	assert_str(CF.decline(m)).is_equal("")
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(CF.zone(m, r["dispel"])).is_equal("backrow")


# @cards 233,140
func test_o4_a_yes_no_on_summon_is_answered_after_yes_and_not_after_no() -> void:
	# Yes: the window follows, before the Pierce
	var m := CF.p1_main()
	TB.set_card(m, 0, ENERGY_DISPEL, 0)
	var crab := TB.summon(m, 1, REAPER_CRAB, 0)
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_str(TB.choose(m, ["Yes"])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_int(m.status_count(crab, "pierce")).is_equal(0)
	TB.choose(m, ["Skip"])
	assert_int(m.status_count(crab, "pierce")).is_equal(1)
	# No: nothing to answer
	var m2 := CF.p1_main()
	TB.set_card(m2, 0, ENERGY_DISPEL, 0)
	TB.summon(m2, 1, REAPER_CRAB, 0)
	assert_str(TB.choose(m2, ["No"])).is_equal("")
	assert_bool(m2.pending.is_empty()).is_true()


# @cards 91,140
func test_o4_an_optional_start_of_turn_effect_is_answered_after_its_choice() -> void:
	var m := TB.make()
	TB.power(m, 1, ARCANE_SANCT)
	var u := TB.unit(m, 1, MAGE_WATER, 0)
	TB.set_card(m, 0, ENERGY_DISPEL, 0)
	TB.to_turn2(m)
	assert_str(String(m.pending.get("prompt", ""))).is_equal("Apply 1 Rune to a unit?")
	assert_str(TB.choose_uids(m, [u])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_int(m.status_count(u, "rune")).is_equal(0)
	TB.choose(m, ["Skip"])
	assert_int(m.status_count(u, "rune")).is_equal(1)


# ------------------------------------------------------------ O11

# @cards 140,67
func test_o11_energy_dispel_lets_its_owner_destroy_the_summoned_unit() -> void:
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	TB.choose_uids(m, [r["foe"]])
	TB.choose(m, ["Activate Energy Dispel"])
	assert_str(TB.pend_kind(m)).is_equal("mode")
	assert_array(CF.labels(m)).contains_exactly(["Negate the activation", "Destroy that card"])
	assert_str(TB.choose(m, ["Destroy that card"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, r["vb"])).is_equal("spent")
	assert_str(CF.zone(m, r["dispel"])).is_equal("exhaust")


# @cards 140,67
func test_o11_the_bot_answers_energy_dispels_choice_itself() -> void:
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	TB.choose_uids(m, [r["foe"]])
	TB.choose(m, ["Activate Energy Dispel"])
	var bot := BotBrain.new(0, 3)
	var cmd := bot.decide(m)
	assert_str(String(cmd.get("t", ""))).is_equal("choose")
	assert_str(m.submit(0, cmd)).is_equal("")
	_answer_all(m)
	var negated := TB.log_text(m).contains("was negated")
	var destroyed := CF.zone(m, r["vb"]) == "spent"
	assert_bool(negated or destroyed).is_true()


# @cards 140,67
func test_o11_energy_dispel_is_not_offered_again_after_the_on_summon_effect() -> void:
	var r := _basilisk_vs_dispel()
	var m: MatchEngine = r["m"]
	TB.choose_uids(m, [r["foe"]])
	TB.choose(m, ["Skip"])
	assert_bool(m.pending.is_empty()).is_true()


# ------------------------------------------------------------ O15

# @cards 150,67,94
func test_o15_mumens_bounty_tributed_from_spent_gains_ap() -> void:
	# Arrange: Void Basilisk fuses with two Physical units from Spent (Mumen's Bounty is one)
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)
	var mumen := TB.card(m, 0, MUMENS_BOUNTY, "spent")
	var mage := TB.card(m, 0, PHYS_MAGE, "spent")
	var fu := TB.card(m, 0, MIRRORFLESH, "extra")
	m.players[0]["ap"] = 5
	# Act
	assert_str(TB.ability(m, vb)).is_equal("")
	assert_str(CF.finish_fusion(m, fu, [mumen, mage], "Front row, column 2")).is_equal("")
	_answer_all(m)
	# Assert
	assert_str(CF.zone(m, fu)).is_equal("unit")
	assert_str(CF.zone(m, mumen)).is_equal("exhaust")
	assert_int(CF.ap(m, 0)).is_equal(5 + 1)


# @cards 74,67,94
func test_o15_a_spent_materials_tributed_effect_asks_once_the_fusion_unit_landed() -> void:
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)
	var sparky := TB.card(m, 0, SPARKY, "spent")                 # Mage / Lightning
	var mage := TB.card(m, 0, LIGHTNING_MAGE, "spent")
	var fu := TB.card(m, 0, MIRRORFLESH, "extra")
	assert_str(TB.ability(m, vb)).is_equal("")
	# finish_fusion also answers Sparky's "you can apply 1 Rune" with the Fusion unit (offered: it has landed)
	assert_str(CF.finish_fusion(m, fu, [sparky, mage], "Front row, column 2")).is_equal("")
	assert_str(CF.zone(m, sparky)).is_equal("exhaust")
	assert_str(CF.zone(m, fu)).is_equal("unit")
	assert_int(m.status_count(fu, "rune")).is_equal(1)


# @cards 150,137,94
func test_o15_mumens_bounty_tributed_from_hand_gains_ap() -> void:
	var m := TB.make()
	TB.power(m, 0, UNSTABLE_FUSIONS, 1)
	TB.power(m, 0, FUSION_LAB, 0)
	var mumen := TB.card(m, 0, MUMENS_BOUNTY)
	var mage := TB.unit(m, 0, PHYS_MAGE, 0)
	var fu := TB.card(m, 0, MIRRORFLESH, "extra")
	m.players[0]["ap"] = 2
	assert_str(m.submit(0, {"t": "ability", "uid": m.players[0]["powers"][0], "idx": 0})).is_equal("")
	assert_str(CF.finish_fusion(m, fu, [mumen, mage], "Front row, column 1")).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, mumen)).is_equal("exhaust")
	assert_int(CF.ap(m, 0)).is_equal(2 + 1)


# @cards 150
func test_o15_mumens_bounty_sacrificed_fires_from_spent() -> void:
	var m := TB.make()
	var mumen := TB.unit(m, 0, MUMENS_BOUNTY, 0)
	m.players[0]["ap"] = 0
	assert_str(m.submit(0, {"t": "sacrifice", "uid": mumen})).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, mumen)).is_equal("spent")
	assert_int(CF.ap(m, 0)).is_equal(2)                           # +1 for the sacrifice, +1 from its effect
	assert_bool(TB.log_index(m, "sacrifices Mumen's Bounty") < TB.log_index(m, "Trigger: Mumen's Bounty")).is_true()


# @cards 74,94
func test_o15_a_field_materials_tributed_effect_runs_with_it_in_spent() -> void:
	var m := TB.make()
	var sparky := TB.unit(m, 0, SPARKY, 0)
	var mage := TB.unit(m, 0, LIGHTNING_MAGE, 1)
	var fu := TB.card(m, 0, MIRRORFLESH, "extra")
	var lab := TB.power(m, 0, FUSION_LAB, 0)
	assert_str(TB.ability(m, lab)).is_equal("")
	assert_str(CF.finish_fusion(m, fu, [sparky, mage], "Front row, column 1")).is_equal("")
	assert_str(CF.zone(m, sparky)).is_equal("spent")
	assert_int(m.status_count(fu, "rune")).is_equal(1)
	assert_bool(TB.log_index(m, "tributes Sparky") < TB.log_index(m, "Trigger: Sparky")).is_true()


# ------------------------------------------------------------ O7

# @cards 67,151,89
func test_o7_void_basilisk_is_a_material_for_another_fusion_method() -> void:
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)
	var d1 := TB.unit(m, 0, DRAGON_WATER, 1)
	var d2 := TB.unit(m, 0, DRAGON_WATER, 2)
	var fu := TB.card(m, 0, ULTIMATE_DRAGON, "extra")
	var lab := TB.power(m, 0, FUSION_LAB, 0)
	assert_str(TB.ability(m, lab)).is_equal("")
	assert_str(CF.finish_fusion(m, fu, [vb, d1, d2], "Front row, column 1")).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, fu)).is_equal("unit")
	assert_str(CF.zone(m, vb)).is_equal("spent")


# @cards 67,142
func test_o7_void_basilisk_fuses_with_itself_and_a_spent_material() -> void:
	var m := TB.make()
	var vb := TB.unit(m, 0, VOID_BASILISK, 0)                    # the Dragon
	var light := TB.card(m, 0, LIGHTNING_MAGE, "spent")          # the Lightning unit
	var fu := TB.card(m, 0, GOJIRUN, "extra")
	assert_str(TB.ability(m, vb)).is_equal("")
	assert_str(CF.finish_fusion(m, fu, [vb, light], "Front row, column 1")).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, fu)).is_equal("unit")
	assert_str(CF.zone(m, vb)).is_equal("exhaust")
	assert_str(CF.zone(m, light)).is_equal("exhaust")


# @cards 67,142,137
func test_o7_void_basilisk_is_a_material_from_spent_and_from_hand() -> void:
	var m := TB.make()
	TB.power(m, 0, UNSTABLE_FUSIONS, 1)
	var vb_hand := TB.card(m, 0, VOID_BASILISK)
	var vb_spent := TB.card(m, 0, VOID_BASILISK, "spent")
	var caster := TB.unit(m, 0, VOID_BASILISK, 0)
	TB.unit(m, 0, LIGHTNING_MAGE, 1)
	TB.card(m, 0, GOJIRUN, "extra")
	assert_str(TB.ability(m, caster)).is_equal("")
	TB.choose(m, ["Gojirun"])
	var offered := CF.offered(m)
	assert_bool(vb_hand in offered and vb_spent in offered and caster in offered).is_true()


# ------------------------------------------------------------ O29

func _rewards_series() -> Series:
	var s := Series.new()
	s.setup({"seed": 21, "best_of": 3})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(s.game.active, {"t": "concede"})
	return s


func test_o29_duplicating_an_upgraded_card_copies_its_upgrades() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][6] = ["economy", "empower"]
	var n: int = s.decks[0].size()
	# Act
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 6})).is_equal("")
	# Assert
	assert_int(s.decks[0].size()).is_equal(n + 1)
	assert_int(int(s.decks[0][n])).is_equal(int(s.decks[0][6]))
	assert_array(s.deck_upgrades[0][n]).is_equal(["economy", "empower"])
	assert_array(s.deck_upgrades[0][6]).is_equal(["economy", "empower"])   # the original keeps them
	s.deck_upgrades[0][n].append("vitality")
	assert_bool("vitality" in s.deck_upgrades[0][6]).is_false()            # its own copy of the list


func test_o29_duplicating_a_plain_card_adds_a_plain_copy() -> void:
	var s := _rewards_series()
	var n: int = s.decks[0].size()
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 5})).is_equal("")
	assert_array(s.deck_upgrades[0][n]).is_empty()


# ------------------------------------------------------------ G2

# @cards 150,182,51,232
func test_g2_zero_cost_cards_are_legal_and_offered_at_zero_ap() -> void:
	# Arrange
	var m := TB.make()
	TB.unit(m, 1, MAGE_WATER, 0)                                  # a target for Street Venom
	var unit := TB.card(m, 0, MUMENS_BOUNTY)
	var spell := TB.card(m, 0, STREET_VENOM)
	var trap := TB.card(m, 0, DEFENSIVE_RALLY)
	var power := TB.card(m, 0, SHAMEFUL_REGRET)
	m.players[0]["ap"] = 0
	var cmds := [{"t": "summon", "uid": unit, "stance": "atk"}, {"t": "cast", "uid": spell}, {"t": "set", "uid": spell},
		{"t": "set", "uid": trap}, {"t": "power", "uid": power}]
	# Act / Assert
	for c in cmds:
		assert_str(m.validate(0, c)).override_failure_message(str(c)).is_equal("")
	var ok := {}
	for a in MatchView.actions_for(m, 0):
		if a.has("uid"):
			ok["%s:%d:%s" % [a["t"], int(a["uid"]), a.get("stance", "")]] = a["ok"]
	for c in cmds:
		assert_bool(ok.get("%s:%d:%s" % [c["t"], int(c["uid"]), c.get("stance", "")], false)).override_failure_message(str(c)).is_true()
	# and it is really played
	assert_str(m.submit(0, {"t": "summon", "uid": unit})).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, unit)).is_equal("unit")
	assert_int(CF.ap(m, 0)).is_equal(0)


# ------------------------------------------------------------ G5

# @cards 207,57
func test_g5_aurics_disciple_with_infiltrate_can_attack_protected_and_unprotected_units() -> void:
	# Arrange: Geolock gives the Disciple 1 Infiltrate; the opponent has a front unit protecting a back unit.
	var m := CF.p1_main()
	var disciple := TB.unit(m, 1, AURICS_DISCIPLE, 0)
	var geo := TB.unit(m, 1, GEOLOCK, 1)
	var front := TB.unit(m, 0, MAGE_WATER, 0)
	var back := TB.unit(m, 0, MAGE_WATER, 3)
	assert_str(TB.ability(m, geo, 0)).is_equal("")               # 2026-12-08 sheet: its only once-per-turn ability
	assert_str(TB.choose_uids(m, [disciple])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(disciple, "infiltrate")).is_equal(1)
	TB.to_battle(m)
	# Act / Assert
	assert_array(m.attack_targets(disciple)).contains_exactly([front, back])
	assert_str(m.validate(1, {"t": "attack", "uid": disciple})).is_equal("")
	assert_str(TB.attack(m, disciple, back)).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, back)).is_equal("spent")
	assert_int(m.status_count(disciple, "infiltrate")).is_equal(0)


# @cards 207,182
func test_g5_aurics_disciple_with_street_venom_attacks_a_random_legal_target() -> void:
	var m := CF.p1_main()
	var disciple := TB.unit(m, 1, AURICS_DISCIPLE, 0)
	TB.unit(m, 0, MAGE_WATER, 0)
	TB.unit(m, 0, MAGE_WATER, 3)
	TB.cast(m, 1, STREET_VENOM)
	TB.choose_uids(m, [disciple])
	_answer_all(m)
	TB.to_battle(m)
	assert_str(m.validate(1, {"t": "attack", "uid": disciple})).is_equal("")
	assert_str(m.submit(1, {"t": "attack", "uid": disciple})).is_equal("")
	_answer_all(m)
	assert_str(TB.log_text(m)).contains("Auric's Disciple attacks")


# ------------------------------------------------------------ F8 Summon Attack / Summon Defense

const CREEPING_NULL := 65          # Arcane unit, 3 Runes
const CLIFF := 174                 # Spirit unit, 2 Spirit (Spent units whose costs total exactly 2)
const BASIC_BEAST := 4


# @cards 150
func test_f8_a_unit_that_cannot_be_in_defense_gets_a_refused_summon_defense() -> void:
	var m := TB.make()
	var mumen := TB.card(m, 0, MUMENS_BOUNTY)
	var acts := MatchView.actions_for(m, 0).filter(func(a): return a["t"] == "summon" and int(a["uid"]) == mumen)
	assert_array(acts.map(func(a): return [String(a["stance"]), a["ok"]])).is_equal([["atk", true], ["def", false]])
	assert_str(String(acts[1]["reason"])).is_equal(MatchEngine.SUMMON_NO_DEFENSE)
	assert_str(m.submit(0, {"t": "summon", "uid": mumen, "stance": "def"})).is_equal(MatchEngine.SUMMON_NO_DEFENSE)
	assert_str(CF.zone(m, mumen)).is_equal("hand")


func test_f8_summon_defense_in_the_recovery_phase_enters_in_defense() -> void:
	var m := TB.make()
	m.submit(0, {"t": "next_phase"})                               # turn 1: straight to Recovery
	var u := TB.card(m, 0, MAGE_WATER)
	assert_str(m.submit(0, {"t": "summon", "uid": u, "stance": "def"})).is_equal("")
	assert_str(TB.choose(m, ["Front row, column 2"])).is_equal("")
	assert_str(String(m.cards[u]["stance"])).is_equal("def")


func test_f8_summon_attack_still_enters_in_attack() -> void:
	var m := TB.make()
	var u := TB.card(m, 0, MAGE_WATER)
	assert_str(m.submit(0, {"t": "summon", "uid": u, "stance": "atk"})).is_equal("")
	assert_str(TB.choose(m, ["Front row, column 2"])).is_equal("")
	assert_str(String(m.cards[u]["stance"])).is_equal("atk")


func test_f8_arcane_summon_defense_from_the_extra_deck() -> void:
	var m := TB.make()
	TB.to_turn2(m)
	var mat := TB.unit(m, 1, BASIC_BEAST, 0)
	m.apply_status(mat, "rune", 3)
	var r := TB.card(m, 1, CREEPING_NULL, "extra")
	var acts := MatchView.actions_for(m, 1).filter(func(a): return a["t"] == "arcane" and int(a["uid"]) == r)
	assert_array(acts.map(func(a): return String(a["label"]))).is_equal(["Summon Attack", "Summon Defense"])
	assert_str(m.submit(1, {"t": "arcane", "uid": r, "stance": "def"})).is_equal("")
	assert_str(TB.choose_uids(m, [mat])).is_equal("")
	assert_str(TB.choose(m, [TB.slot_label(0)])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, r)).is_equal("unit")
	assert_str(String(m.cards[r]["stance"])).is_equal("def")


# @cards 174
func test_f8_spirit_summon_defense_from_the_extra_deck() -> void:
	var m := TB.make()
	var cliff := TB.card(m, 0, CLIFF, "extra")
	var a := TB.card(m, 0, DRAGON_WATER, "spent")                  # cost 1
	var b := TB.card(m, 0, DRAGON_WATER, "spent")                  # cost 1
	assert_str(m.submit(0, {"t": "spirit", "uid": cliff, "stance": "def"})).is_equal("")
	assert_str(TB.choose_uids(m, [a, b])).is_equal("")
	if TB.pend_kind(m) == "slot":
		assert_str(TB.choose(m, ["Front row, column 1"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, cliff)).is_equal("unit")
	assert_str(String(m.cards[cliff]["stance"])).is_equal("def")


func test_f8_the_bot_considers_both_summon_stances() -> void:
	var m := TB.make()
	var u := TB.card(m, 0, MAGE_WATER)
	var bot := BotBrain.new(0, 3)
	var stances := bot.candidates(m).filter(func(c): return c["t"] == "summon" and int(c["uid"]) == u).map(func(c): return c["stance"])
	assert_array(stances).contains_exactly(["atk", "def"])


func test_f8_the_tutorial_row_keeps_summon_attack_only() -> void:
	var def := {"t": "summon", "uid": 3, "stance": "def", "label": "Summon Defense", "ok": true}
	var atk := {"t": "summon", "uid": 3, "stance": "atk", "label": "Summon Attack", "ok": true}
	assert_array(GameActionRow.stance_variants(def, true)).is_empty()
	assert_array(GameActionRow.stance_variants(atk, true)).is_equal([atk])
	assert_array(GameActionRow.stance_variants(def)).is_equal([def])
