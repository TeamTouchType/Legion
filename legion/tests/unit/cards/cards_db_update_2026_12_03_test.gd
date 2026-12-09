extends GdUnitTestSuite
## Card database update of 3 Dec 2026 (rules/sources/Legion Master - Card Database (2026-12-03).csv): every card
## whose behaviour changed, and the three new cards (233 Bear Sized Murder Crab, 234 The Pit, 235 An Auspicious
## Premonition). Owner rulings of 3 Dec 2026: "until the end of this turn" lasts this turn only, no duration lasts
## while the card is on the Field, "permanently" lasts the rest of the Duel (it survives leaving the Field); a
## negated effect does nothing, but the card that would go to Spent still goes and a Unit or Power stays (no refund).

const MAGE := TB.FILLER            # Basic Mage (Water) 8/8, cost 1
const DARK_MAGE := 125
const TAG_X := 12
const SHEN := 21
const TAG_C := 26
const SILVER_COSMIC := 31
const BATTLE_KOMODO := 35          # 12/6, cost 1, no On Summon
const SOLOMON_CAPTAIN := 37        # 20/20, cost 3
const ARMORED_BEAST := 40
const REDIRECT := 45
const FORCEFIELD := 46
const CONVERSION := 47
const OVEREXTEND := 48
const EMERGENCY_EVADE := 50        # a Trap (set, never answering the events used here)
const RAZEON := 56
const INFERNOGATE := 58
const LAST_FOUNDATION := 63
const GATEKEEPER := 64
const VOID_BASILISK := 67
const SEPPUKU := 68
const MAGENTRIC := 69
const WINGS := 80                  # Spell, 0 AP: 1 Nimble to every unit
const SACRED_OFFERINGS := 83       # Spell, 1 AP: 1 Rune to a unit
const ASSASSINATE := 84
const CHAINS := 90                 # a Power
const ARCANE_SANCT := 91
const JAR := 92                    # a Power, 1 AP
const ROMA := 96
const EQUALISER := 136
const ENERGY_DISPEL := 140
const AKIRAMARI := 146
const HEAD := 158
const BODY := 159
const OCEAN_SOUL := 160
const TACTICAL := 168              # a Power, 1 AP
const TYDE := 172
const REINFORCEMENTS := 178
const SOLOMON_TYRANT := 181
const STREET_VENOM := 182
const COUNTER_TRANSMUTATION := 184
const TAIL := 196
const LEVIATHAN := 197
const MUSCLE := 198
const DESTRUCTION_SOUL := 205
const ZORATH := 22
const CREATION_SOUL := 206
const DISCIPLE := 207
const OLD_WAY := 210
const PACT := 213
const ARTHUR := 222                # an Arcane unit (1 Rune)
const NULLIFY := 226
const FISSURE := 227
const REGRET := 232
const CRAB := 233
const PIT := 234
const PREMONITION := 235
const FLEDGLING_DRAKE := 33        # cost 0; once per turn 4 Burn to a unit in this column
const CHIDORI := 27                # 2026-12-09: Hydra (On Summon 1 Infiltrate to this unit) stands in for Chidori
const TRAP_HOLE := 49              # a regular summon Trap: a Summon in this column
const LOOKING_GLASS := 212
const BASIC_MONSTER := 5


func _first(m: MatchEngine) -> void:
	m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Answers every pending choice with its first option (Skip for a Trap window or an optional choice).
func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		_first(m)


## Answers first options until a Trap response prompt is pending (or nothing is).
func _until_trap(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty() or TB.pend_kind(m) == "trap_response":
			return
		_first(m)


func _transform_idx(m: MatchEngine, uid: int) -> int:
	var abs: Array = m.script_of(uid).get("abilities", [])
	for i in abs.size():
		if abs[i].get("transform", false):
			return i
	return -1


## The Transform action through the real command (no AP top-up).
func _transform(m: MatchEngine, uid: int) -> String:
	return m.submit(int(m.cards[uid]["ctl"]), {"t": "ability", "uid": uid, "idx": _transform_idx(m, uid)})


## Unit `uid` leaves the Field to its owner's Hand and comes straight back to `slot` (a new card on the Field:
## its this-Field state is reset; only "permanent" changes survive).
func _leave_and_return(m: MatchEngine, uid: int, slot: int) -> void:
	var p := int(m.cards[uid]["owner"])
	m.move_to_pile(uid, "hand")
	m.place_unit(uid, p, slot, "atk")


## Plays Power `id` from player p's Hand into Power zone `zone` (1-based) through the real command.
func _play_power(m: MatchEngine, p: int, id: int, zone: int) -> String:
	var u := TB.card(m, p, id)
	m.players[p]["ap"] = 10
	var e := m.submit(p, {"t": "power", "uid": u})
	if e != "":
		return e
	return TB.choose(m, ["Power zone %d" % zone])


## Player 1's Battle Phase with player 0's `trap_id` set in column `col`, and player 1's attacker in `att_slot`
## plus `extra` more player-1 units in the back row (they never attack).
func _attack_board(trap_id: int, col: int, att_slot: int, extra: int) -> Dictionary:
	var m := CF.p1_battle()
	var trap := TB.set_card(m, 0, trap_id, col)
	var att := TB.unit(m, 1, MAGE, att_slot, "atk", 12)
	for i in extra:
		TB.unit(m, 1, MAGE, 5 - i)
	return {"m": m, "trap": trap, "att": att}


# ------------------------------------------------------------ owner ruling: "permanently" = the rest of the Duel

# Shen (21) no longer has a permanent loss from the 7 Dec 2026 sheet: cards_db_update_2026_12_07_test.gd.

# @cards 181
# 2026-12-07c: +4 ATK (was +6), no Eternal. 2026-12-08 sheet: no longer "permanently" (ATK 26, an Adjacent unit): the
# gain lasts while Solomon is on the Field and is gone when it leaves and returns.
func test_c181_solomon_gain_is_lost_when_it_leaves_and_returns() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON_TYRANT, 0)
	var ally := TB.unit(m, 0, MAGE, 3)                           # adjacent (behind it)
	assert_str(TB.ability(m, sol)).is_equal("")
	assert_str(TB.choose_uids(m, [ally])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, ally)).is_equal("exhaust")
	assert_int(m.atk_of(sol)).is_equal(26 + 4)
	assert_int(m.status_count(sol, "eternal")).is_equal(0)
	_leave_and_return(m, sol, 1)
	assert_int(m.atk_of(sol)).is_equal(26)                       # no stated duration: while on the Field


# ------------------------------------------------------------ once per turn (12, 31, 40, 67, 68, 69, 91)

# @cards 12,31,40,67,68,69
func test_abilities_that_became_once_per_turn() -> void:
	# 2026-12-07c: Arcane Sanct (91) is a start-of-turn prompt again (test_c091_arcane_sanct_asks_at_the_start_of_turn).
	for id in [TAG_X, SILVER_COSMIC, ARMORED_BEAST, VOID_BASILISK, SEPPUKU, MAGENTRIC]:
		var m := TB.make()
		var u := TB.unit(m, 0, id, 0)
		var ab: Dictionary = CardScripts.get_entry(id)["abilities"][0]
		assert_bool(bool(ab.get("opt", false))).override_failure_message(str(id)).is_true()
		m.cards[u]["opt"][0] = m.turn                            # used this turn
		m.players[0]["ap"] = 10
		assert_str(m.validate(0, {"t": "ability", "uid": u, "idx": 0})).override_failure_message(str(id)).is_equal("Already used this turn.")


# 2026-12-07c sheet (K1): back to a start-of-turn prompt (it was a once-per-turn ability from 2026-12-03 to 12-07).
# @cards 91
func test_c091_arcane_sanct_asks_at_the_start_of_turn() -> void:
	var m := TB.make()
	var sanct := TB.power(m, 0, ARCANE_SANCT)
	var u := TB.unit(m, 0, MAGE, 0)
	assert_bool(CardScripts.get_entry(ARCANE_SANCT).has("abilities")).is_false()
	assert_str(TB.ability(m, sanct)).is_not_empty()               # no on-card ability any more
	CF.end_turn(m)
	assert_bool(m.pending.is_empty()).is_true()                  # not asked at the start of the opponent's turn
	CF.end_turn(m)
	assert_str(String(m.pending.get("prompt", ""))).is_equal("Apply 1 Rune to a unit?")
	assert_str(TB.choose_uids(m, [u])).is_equal("")
	assert_int(m.status_count(u, "rune")).is_equal(1)


# ------------------------------------------------------------ optional / mandatory

# @cards 26
func test_c026_tag_team_c_search_is_optional() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE, 3)                                       # another unit in this column
	var zero := TB.card(m, 0, WINGS, "draw")
	TB.special(m, 0, TAG_C, 0)
	assert_bool(CF.offered(m).has(zero)).is_true()
	assert_str(CF.decline(m)).is_equal("")
	assert_str(CF.zone(m, zero)).is_equal("draw")


# @cards 56
func test_c056_razeon_reveal_is_mandatory_again() -> void:
	var m := TB.make()
	var foe_set := TB.set_card(m, 1, SACRED_OFFERINGS, 0)
	var own_set := TB.set_card(m, 0, SACRED_OFFERINGS, 1)
	TB.special(m, 0, RAZEON, 0)
	assert_bool(m.pending.is_empty()).is_true()                  # no "Yes/No"
	assert_int(m.status_count(foe_set, "reveal")).is_equal(1)
	assert_int(m.status_count(own_set, "reveal")).is_equal(0)


# ------------------------------------------------------------ 45 / 46 / 47 / 48: the opponent has 3 or more Units

# @cards 45,47
func test_c045_c047_need_the_opponent_to_have_three_units_and_no_longer_cost_more() -> void:
	for id in [REDIRECT, CONVERSION]:
		var name := String(CardDB.get_def(id)["name"])
		var two: Dictionary = _attack_board(id, 0, 0, 1)
		TB.attack(two["m"], two["att"], -1)
		assert_bool(CF.labels(two["m"]).has("Activate " + name)).override_failure_message(str(id)).is_false()
		var three: Dictionary = _attack_board(id, 0, 0, 2)
		var m: MatchEngine = three["m"]
		TB.attack(m, three["att"], -1)
		assert_str(TB.choose(m, ["Activate " + name])).override_failure_message(str(id)).is_equal("")
		_answer_all(m)
		assert_int(m.current_cost(three["trap"])).override_failure_message(str(id)).is_equal(int(CardDB.get_def(id)["cost"]))
	var hp_m: Dictionary = _attack_board(REDIRECT, 1, 1, 2)
	TB.attack(hp_m["m"], hp_m["att"], -1)
	TB.choose(hp_m["m"], ["Activate Dimensional Redirect"])
	_answer_all(hp_m["m"])
	assert_int(CF.hp(hp_m["m"], 1)).is_equal(GameCore.START_HP - 12)


# @cards 46
func test_c046_forcefield_counts_units_not_field_cards() -> void:
	var a: Dictionary = _attack_board(FORCEFIELD, 0, 0, 1)
	var ma: MatchEngine = a["m"]
	TB.power(ma, 1, JAR, 0)
	TB.power(ma, 1, TACTICAL, 1)                                  # 4 field cards, only 2 Units
	TB.attack(ma, a["att"], -1)
	assert_bool(CF.labels(ma).has("Activate Sorcerer's Forcefield")).is_false()
	var b: Dictionary = _attack_board(FORCEFIELD, 0, 0, 2)
	var mb: MatchEngine = b["m"]
	TB.attack(mb, b["att"], -1)
	assert_str(TB.choose(mb, ["Activate Sorcerer's Forcefield"])).is_equal("")
	_answer_all(mb)
	assert_bool(mb.unit_on_field(b["att"])).is_false()


# @cards 48
func test_c048_overextend_one_chosen_unit_loses_four_atk_per_opposing_unit() -> void:
	var m := CF.p1_main()
	TB.set_card(m, 0, OVEREXTEND, 0)
	var a := TB.unit(m, 1, MAGE, 0, "atk", 20)
	var b := TB.unit(m, 1, MAGE, 1, "atk", 20)
	TB.summon(m, 1, MAGE, 2)
	_until_trap(m)
	assert_str(TB.choose(m, ["Activate Overextend"])).is_equal("")
	assert_str(TB.choose_uids(m, [a])).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(a)).is_equal(20 - 4 * 3)
	assert_int(m.atk_of(b)).is_equal(20)


# ------------------------------------------------------------ thresholds

# @cards 84,136
func test_c084_assassinate_14_def_and_c136_equaliser_20_atk() -> void:
	var m := TB.make()
	var at14 := TB.unit(m, 1, MAGE, 0, "atk", 8, 14)
	TB.unit(m, 1, MAGE, 1, "atk", 8, 16)
	TB.cast(m, 0, ASSASSINATE)
	assert_array(CF.offered(m)).contains_exactly([at14])
	var m2 := TB.make()
	var at20 := TB.unit(m2, 1, MAGE, 0, "atk", 20)
	var at19 := TB.unit(m2, 1, MAGE, 1, "atk", 19)
	TB.cast(m2, 0, EQUALISER)
	_answer_all(m2)
	assert_bool(m2.unit_on_field(at20)).is_false()
	assert_bool(m2.unit_on_field(at19)).is_true()


# ------------------------------------------------------------ 58 Infernogate

# @cards 58
func test_c058_infernogate_draws_first_then_discards() -> void:
	var m := TB.make()
	var ig := TB.unit(m, 0, INFERNOGATE, 0)
	var top: int = m.players[0]["draw"].back()
	assert_str(TB.ability(m, ig)).is_equal("")
	assert_str(CF.zone(m, top)).is_equal("hand")                  # drawn before the discard choice
	assert_bool(CF.offered(m).has(top)).is_true()
	assert_str(TB.choose_uids(m, [top])).is_equal("")
	assert_str(CF.zone(m, top)).is_equal("spent")


# ------------------------------------------------------------ 63 The Last Foundation

# @cards 63
func test_c063_last_foundation_gains_eternal_at_the_start_of_its_turn_not_the_end() -> void:
	var m := TB.make()
	var lf := TB.unit(m, 0, LAST_FOUNDATION, 0)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.status_count(lf, "eternal")).is_equal(0)         # not at the end of turn 1
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.active).is_equal(0)
	assert_int(m.status_count(lf, "eternal")).is_equal(1)         # the start of turn 3


# ------------------------------------------------------------ 64 Gatekeeper of the Next World

# @cards 64
func test_c064_gatekeeper_counts_both_players_exhaust() -> void:
	var m := TB.make()
	var gk := TB.unit(m, 0, GATEKEEPER, 0)
	TB.card(m, 1, MAGE, "exhaust")
	TB.card(m, 0, MAGE, "exhaust")
	assert_int(m.atk_of(gk)).is_equal(14 + 2 * 2)
	assert_int(m.def_of(gk)).is_equal(12 + 2 * 2)


# ------------------------------------------------------------ 96 Roma

# @cards 96
func test_c096_roma_is_0_0_and_gains_eight_per_rune_used_while_on_the_field() -> void:
	var m := TB.make()
	var roma := m._create_instance(ROMA, 0)
	m.cards[roma]["zone"] = "limbo"
	m.place_unit(roma, 0, 0, "atk")
	m.cards[roma]["runes_used"] = 3
	m.emit("summoned", {"self": roma, "ctl": 0, "player": 0})
	m.run()
	assert_int(m.base_atk(roma)).is_equal(0)
	assert_int(m.atk_of(roma)).is_equal(24)
	assert_int(m.def_of(roma)).is_equal(24)
	_leave_and_return(m, roma, 1)                                # not summoned with Runes this time
	assert_int(m.atk_of(roma)).is_equal(0)


# ------------------------------------------------------------ 140 Energy Dispel / 226 Spell Nullification: negate

# @cards 140
func test_c140_energy_dispel_negates_a_spell_which_still_goes_to_spent() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, MAGE, 0)
	var ed := TB.set_card(m, 1, ENERGY_DISPEL, 0)
	var spell := TB.cast(m, 0, SACRED_OFFERINGS)
	TB.choose_uids(m, [u])
	assert_str(TB.choose(m, ["Activate Energy Dispel"])).is_equal("")
	assert_bool(CF.labels(m).has("Destroy that card")).is_true()
	assert_str(TB.choose(m, ["Negate the activation"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, spell)).is_equal("spent")
	assert_int(m.status_count(u, "rune")).is_equal(0)             # the effect does nothing
	assert_int(CF.ap(m, 0)).is_equal(20 - 1)                       # no refund
	assert_str(CF.zone(m, ed)).is_equal("exhaust")                # On Leave: Exhausted
	assert_int(m.current_cost(ed)).is_equal(1)                    # no permanent +1 any more


# @cards 140
func test_c140_energy_dispel_negates_a_unit_ability_and_the_unit_stays() -> void:
	var m := TB.make()
	var drake := TB.unit(m, 0, FLEDGLING_DRAKE, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	TB.set_card(m, 1, ENERGY_DISPEL, 0)
	assert_str(TB.ability(m, drake)).is_equal("")
	TB.choose_uids(m, [foe])
	assert_str(TB.choose(m, ["Activate Energy Dispel"])).is_equal("")
	assert_str(TB.choose(m, ["Negate the activation"])).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(drake)).is_true()
	assert_int(m.status_count(foe, "burn")).is_equal(0)
	assert_str(TB.ability(m, drake)).is_equal("Already used this turn.")


# @cards 226
func test_c226_spell_nullification_only_negates() -> void:
	var m := CF.p1_main()
	var sn := TB.set_card(m, 0, NULLIFY, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	var sp := TB.cast(m, 1, WINGS)
	_until_trap(m)
	assert_str(TB.choose(m, ["Activate Spell Nullification"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, sp)).is_equal("spent")                  # not Exhausted
	assert_int(m.status_count(foe, "nimble")).is_equal(0)
	assert_int(CF.ap(m, 1)).is_equal(20)                          # the opponent gains no AP
	assert_str(CF.zone(m, sn)).is_equal("spent")


# ------------------------------------------------------------ 146 Akiramari

# @cards 146
func test_c146_akiramari_on_summon_no_longer_searches() -> void:
	var m := TB.make()
	TB.card(m, 0, WINGS, "draw")
	var aki := m._create_instance(AKIRAMARI, 0)
	m.cards[aki]["zone"] = "limbo"
	m.place_unit(aki, 0, 0, "atk")
	m.cards[aki]["fusion_mats"] = [{"atk": 8, "def": 8, "type": "Fire", "race": "Mage"}]
	m.emit("summoned", {"self": aki, "ctl": 0, "player": 0})
	m.run()
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(m.unit_type(aki)).is_equal("Fire")


# ------------------------------------------------------------ Transform costs (160, 205, 206)

# @cards 160,158,159,196
func test_c160_ocean_soul_exhausts_head_body_and_tail_as_a_cancellable_cost() -> void:
	var m := TB.make()
	var head := TB.unit(m, 0, HEAD, 0)
	var body := TB.unit(m, 0, BODY, 1)
	var tail := TB.unit(m, 0, TAIL, 2)
	var soul := TB.unit(m, 0, OCEAN_SOUL, 3)
	assert_str(_transform(m, soul)).is_equal("")
	assert_bool(bool(m.pending.get("cancellable", false))).is_true()
	assert_str(m.submit(0, {"t": "cancel", "id": m.pending["id"]})).is_equal("")
	assert_int(int(m.cards[soul]["id"])).is_equal(OCEAN_SOUL)
	for u in [head, body, tail]:
		assert_bool(m.unit_on_field(u)).is_true()
	assert_str(_transform(m, soul)).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(LEVIATHAN)
	for u in [head, body, tail]:
		assert_str(CF.zone(m, u)).is_equal("exhaust")


# @cards 205,22
func test_c205_destruction_soul_transforms_when_the_opponent_has_30_hp_more() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, DESTRUCTION_SOUL, 0)
	m.players[1]["hp"] = int(m.players[0]["hp"]) + 29
	assert_str(_transform(m, soul)).is_not_empty()
	m.players[0]["hp"] = int(m.players[1]["hp"]) - 30
	assert_str(_transform(m, soul)).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(ZORATH)
	assert_int(m.status_count(soul, "paralyse")).is_equal(0)


# @cards 206,207
func test_c206_creation_soul_exhausts_the_disciple_before_it_transforms() -> void:
	var m := TB.make()
	var disciple := TB.unit(m, 0, DISCIPLE, 1)
	var soul := TB.unit(m, 0, CREATION_SOUL, 0)
	assert_str(_transform(m, soul)).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, disciple)).is_equal("exhaust")
	var exhausted := TB.log_index(m, "Auric's Disciple moves from Unit to Exhaust")
	var transformed := TB.log_index(m, "transforms Soul of Pure Creation")
	assert_int(exhausted).is_greater_equal(0)
	assert_int(exhausted).is_less(transformed)                     # a cost, paid before the Transform


# ------------------------------------------------------------ 172 Tyde

# @cards 172
func test_c172_tyde_discount_lasts_only_this_turn() -> void:
	var m := TB.make()
	var h := TB.card(m, 0, SOLOMON_CAPTAIN)
	TB.special(m, 0, TYDE, 0)
	assert_str(TB.choose_uids(m, [h])).is_equal("")
	assert_int(m.current_cost(h)).is_equal(2)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.current_cost(h)).is_equal(3)                     # was permanent


# ------------------------------------------------------------ 178 Reinforcements

# @cards 178
func test_c178_reinforcements_discount_needs_you_to_have_no_units() -> void:
	var m := TB.make()
	TB.power(m, 0, REINFORCEMENTS)
	var h := TB.card(m, 0, SOLOMON_CAPTAIN)
	assert_int(m.current_cost(h)).is_equal(2)                     # neither player has a unit
	TB.unit(m, 1, MAGE, 0)
	assert_int(m.current_cost(h)).is_equal(2)
	TB.unit(m, 0, MAGE, 0)
	assert_int(m.current_cost(h)).is_equal(3)


# ------------------------------------------------------------ 182 Street Venom

# @cards 182
func test_c182_street_venom_costs_one_more_whenever_it_leaves_the_field() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, MAGE, 0)
	var sv := TB.cast(m, 0, STREET_VENOM)
	assert_str(TB.choose_uids(m, [u])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, sv)).is_equal("spent")
	assert_int(m.atk_of(u)).is_equal(18)
	assert_int(m.current_cost(sv)).is_equal(1)                    # once, on leaving (not also on activation)
	var set_sv := TB.set_card(m, 0, STREET_VENOM, 1)
	TB.kill(m, set_sv, 1)
	assert_int(m.current_cost(set_sv)).is_equal(1)                # destroyed while set: it left the Field


# ------------------------------------------------------------ 184 Counter Transmutation

# @cards 184
func test_c184_counter_transmutation_ignores_the_opponents_destroyed_spell_or_trap() -> void:
	var m := TB.make()
	TB.set_card(m, 1, COUNTER_TRANSMUTATION, 0)
	TB.card(m, 1, JAR, "spent")
	var theirs := TB.set_card(m, 0, EMERGENCY_EVADE, 1)
	TB.kill(m, theirs, 1)                                          # the Trap's owner's opponent loses a Trap
	assert_bool(m.pending.is_empty()).is_true()
	var mine := TB.set_card(m, 1, EMERGENCY_EVADE, 2)
	TB.kill(m, mine, 0)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_bool(CF.labels(m).has("Activate Counter Transmutation")).is_true()


# ------------------------------------------------------------ 197 Great Leviathan

# @cards 197
func test_c197_leviathan_applies_eternal_and_cleanse_before_destroying() -> void:
	var m := TB.make()
	TB.set_card(m, 1, SACRED_OFFERINGS, 0)
	var pw := TB.power(m, 1, CHAINS)
	var lev := TB.special(m, 0, LEVIATHAN, 0)
	_answer_all(m)
	assert_bool(m.on_field(pw)).is_false()
	assert_int(m.status_count(lev, "eternal")).is_equal(1)
	# Superseded by 9 Dec sheet: Eternal is shown as Shield (internal key still "eternal").
	var eternal := TB.log_index(m, "Deity of the End gains 1 Shield")
	var destroyed := TB.log_index(m, "Chains of Binding is destroyed")
	assert_int(eternal).is_greater_equal(0)
	assert_int(eternal).is_less(destroyed)


# ------------------------------------------------------------ 198 Muscle of the Marked Claw

# @cards 198
# 2026-12-08 sheet: the once-per-turn ATK/DEF switch is gone (new Ongoing: cards_db_update_2026_12_08_test.gd).
func test_c198_muscle_no_longer_switches_atk_def() -> void:
	var m := TB.make()
	var mu := TB.unit(m, 0, MUSCLE, 0)
	var foe := TB.unit(m, 1, MAGE, 0, "atk", 14, 6)
	assert_str(TB.ability(m, mu)).is_equal("No such ability.")
	assert_int(m.atk_of(foe)).is_equal(14)
	assert_int(m.def_of(foe)).is_equal(6)


# ------------------------------------------------------------ 210 The Old Way

# @cards 210
func test_c210_old_way_needs_an_empty_extra_deck_and_discounts_2_and_3_cost_units() -> void:
	var m := TB.make()
	TB.card(m, 0, INFERNOGATE, "extra")
	assert_str(_play_power(m, 0, OLD_WAY, 1)).contains("Extra Deck is empty")
	var m2 := TB.make()
	var one := TB.card(m2, 0, BATTLE_KOMODO)
	var three := TB.card(m2, 0, SOLOMON_CAPTAIN)
	assert_str(_play_power(m2, 0, OLD_WAY, 1)).is_equal("")
	_answer_all(m2)
	assert_int(m2.current_cost(three)).is_equal(2)
	assert_int(m2.current_cost(one)).is_equal(1)


# ------------------------------------------------------------ 213 Faustian Pact with Roma

# @cards 213
func test_c213_your_extra_deck_summon_also_draws_a_card() -> void:
	var m := TB.make()
	TB.power(m, 0, PACT)
	var mat := TB.unit(m, 0, MAGE, 0)
	var x := TB.card(m, 0, ARTHUR, "extra")
	m.cards[mat]["runes"] = 1
	m.players[0]["ap"] = 3
	var hand_n: int = m.players[0]["hand"].size()
	assert_str(m.submit(0, {"t": "arcane", "uid": x})).is_equal("")
	if TB.pend_kind(m) == "select":
		TB.choose_uids(m, [mat])
	_answer_all(m)
	assert_bool(m.unit_on_field(x)).is_true()
	assert_int(CF.ap(m, 0)).is_equal(4)
	assert_int(m.players[0]["hand"].size()).is_equal(hand_n + 1)


# ------------------------------------------------------------ 227 Localised Fissure

# @cards 227
func test_c227_fissure_answers_only_an_attacker_in_its_column_and_targets_that_column() -> void:
	var off: Dictionary = _attack_board(FISSURE, 0, 1, 0)
	TB.attack(off["m"], off["att"], -1)
	assert_bool(CF.labels(off["m"]).has("Activate Localised Fissure")).is_false()
	var on: Dictionary = _attack_board(FISSURE, 1, 1, 0)
	var m: MatchEngine = on["m"]
	var own_col := TB.unit(m, 0, MAGE, 4)                          # back row, column 2
	var other := TB.unit(m, 0, MAGE, 3)                            # column 1
	TB.attack(m, on["att"], own_col)
	assert_str(TB.choose(m, ["Activate Localised Fissure"])).is_equal("")
	assert_array(CF.offered(m)).contains_exactly_in_any_order([on["att"], own_col])
	assert_bool(CF.offered(m).has(other)).is_false()


# ------------------------------------------------------------ 232 Shameful Regret

# @cards 232
func test_c232_shameful_regret_cannot_be_destroyed() -> void:
	var m := TB.make()
	var r := TB.power(m, 0, REGRET)
	TB.kill(m, r)
	assert_bool(m.on_field(r)).is_true()
	assert_str(TB.log_text(m)).contains("cannot be destroyed")


# ------------------------------------------------------------ new: 233 Bear Sized Murder Crab

# @cards 233
func test_c233_crab_can_apply_pierce_on_summon() -> void:
	var m := TB.make()
	var c := TB.special(m, 0, CRAB, 0)
	assert_str(TB.choose(m, ["Yes"])).is_equal("")
	assert_int(m.status_count(c, "pierce")).is_equal(1)
	var m2 := TB.make()
	var c2 := TB.special(m2, 0, CRAB, 0)
	assert_str(CF.decline(m2)).is_equal("")
	assert_int(m2.status_count(c2, "pierce")).is_equal(0)


# @cards 233
func test_c233_crab_gains_medic_equal_to_the_battle_damage_its_kill_dealt() -> void:
	var m := CF.p1_battle()
	var c := TB.unit(m, 1, CRAB, 0)
	var foe := TB.unit(m, 0, MAGE, 0)                              # 8 ATK in Attack Stance
	assert_str(TB.attack(m, c, foe)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(foe)).is_false()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 8)
	assert_int(m.status_count(c, "medic")).is_equal(8)


# @cards 233
func test_c233_crab_kill_without_damage_gives_no_medic() -> void:
	var m := CF.p1_battle()
	var c := TB.unit(m, 1, CRAB, 0)
	var foe := TB.unit(m, 0, MAGE, 0, "def")                       # Defense Stance, no Pierce: no Damage
	assert_str(TB.attack(m, c, foe)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(foe)).is_false()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP)
	assert_int(m.status_count(c, "medic")).is_equal(0)


# @cards 233
func test_c233_crab_with_pierce_heals_by_the_pierced_damage() -> void:
	var m := CF.p1_battle()
	var c := TB.unit(m, 1, CRAB, 0)
	m.apply_status(c, "pierce", 1)
	var foe := TB.unit(m, 0, MAGE, 0, "def", 8, 6)
	assert_str(TB.attack(m, c, foe)).is_equal("")
	_answer_all(m)
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 10)
	assert_int(m.status_count(c, "medic")).is_equal(10)


# ------------------------------------------------------------ new: 234 The Pit

# @cards 234
func test_c234_pit_cleanses_itself_and_grows_when_your_unit_is_sacrificed() -> void:
	var m := TB.make()
	var pit := TB.special(m, 0, PIT, 0)
	assert_int(m.status_count(pit, "cleanse")).is_equal(1)
	var ally := TB.unit(m, 0, MAGE, 1)
	assert_str(m.submit(0, {"t": "sacrifice", "uid": ally})).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(pit, "medic")).is_equal(2)
	assert_int(m.atk_of(pit)).is_equal(18)
	assert_int(m.def_of(pit)).is_equal(18)


# @cards 234
func test_c234_pit_ignores_the_opponents_sacrifice() -> void:
	var m := CF.p1_main()
	var pit := TB.unit(m, 0, PIT, 0)
	var u := TB.unit(m, 1, MAGE, 0)
	assert_str(m.submit(1, {"t": "sacrifice", "uid": u})).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(pit, "medic")).is_equal(0)
	assert_int(m.atk_of(pit)).is_equal(14)


# ------------------------------------------------------------ new: 235 An Auspicious Premonition

# @cards 235
func test_c235_premonition_offers_the_names_in_your_own_deck() -> void:
	var m := TB.make()
	TB.card(m, 0, SOLOMON_CAPTAIN, "draw")
	TB.card(m, 1, BATTLE_KOMODO, "draw")                           # the opponent's card: not offered
	TB.card(m, 0, INFERNOGATE, "extra")                            # never drawn: not offered
	TB.cast(m, 0, PREMONITION)
	assert_bool(bool(m.pending.get("declare_name", false))).is_true()
	assert_array(CF.labels(m)).contains_exactly(["An Auspicious Premonition", "Basic Mage", "Solomon, the Captain"])


# @cards 235
func test_c235_premonition_right_name_costs_two_less_this_turn() -> void:
	var m := TB.make()
	var sol := TB.card(m, 0, SOLOMON_CAPTAIN, "draw")              # top of Draw
	TB.cast(m, 0, PREMONITION)
	assert_str(TB.choose(m, ["Solomon, the Captain"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, sol)).is_equal("hand")
	assert_int(m.current_cost(sol)).is_equal(1)
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.current_cost(sol)).is_equal(3)


# @cards 235
func test_c235_premonition_wrong_name_discards_and_deals_ten() -> void:
	var m := TB.make()
	var sol := TB.card(m, 0, SOLOMON_CAPTAIN, "draw")
	TB.cast(m, 0, PREMONITION)
	assert_str(TB.choose(m, ["Basic Mage"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, sol)).is_equal("spent")
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 10)
	assert_str(TB.log_text(m)).contains("declares Basic Mage")


# @cards 235
func test_c235_bot_declares_the_name_it_most_likely_draws() -> void:
	var m := CF.p1_main()
	TB.card(m, 1, SOLOMON_CAPTAIN, "draw")
	TB.cast(m, 1, PREMONITION)
	assert_int(int(m.pending.get("player", -1))).is_equal(1)
	var cmd := BotBrain.new(1, 3).decide(m)
	assert_str(String(cmd.get("t", ""))).is_equal("choose")
	var picked := int(cmd["indices"][0])
	assert_str(String(m.pending["options"][picked]["label"])).is_equal("Basic Mage")   # 20 copies against 1
	assert_str(m.submit(1, cmd)).is_equal("")
	_answer_all(m)
	assert_str(TB.log_text(m)).contains("declares Basic Mage")


# ------------------------------------------------------------ owner 2026-12-03: negate before an On Summon effect

## Player 1 summons Chidori, Monk of Speed into column 1 on turn 2, with player 0's set cards `ids` in columns 1..n.
func _summon_chidori(ids: Array) -> Dictionary:
	var m := CF.p1_main()
	var traps := []
	for i in ids.size():
		traps.append(TB.set_card(m, 0, ids[i], i))
	var u := TB.card(m, 1, CHIDORI)
	m.players[1]["ap"] = 5
	assert_str(m.submit(1, {"t": "summon", "uid": u, "stance": "atk"})).is_empty()
	TB.choose(m, ["Front row, column 1"])
	return {"m": m, "u": u, "traps": traps}


# @cards 140,24,49
func test_c140_negate_window_opens_before_the_on_summon_effect_and_negates_it() -> void:
	var r := _summon_chidori([TRAP_HOLE, ENERGY_DISPEL])                    # Trap Hole in the summoned column
	var m: MatchEngine = r["m"]
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_int(m.status_count(r["u"], "infiltrate")).is_equal(0)          # the effect has not happened yet
	assert_bool(CF.labels(m).has("Activate Energy Dispel")).is_true()
	assert_bool(CF.labels(m).has("Activate Trap Hole of Ensnarement")).is_false()   # negate Traps only
	assert_str(TB.choose(m, ["Activate Energy Dispel"])).is_equal("")
	# O11 (2026-12-07): both choices are offered in this window (it used to offer "Negate" only, taken unasked).
	assert_array(CF.labels(m)).contains_exactly(["Negate the activation", "Destroy that card"])
	assert_str(TB.choose(m, ["Negate the activation"])).is_equal("")
	assert_int(m.status_count(r["u"], "infiltrate")).is_equal(0)          # negated: it never happens
	assert_bool(m.unit_on_field(r["u"])).is_true()                         # the unit stays
	assert_str(CF.zone(m, r["traps"][1])).is_equal("exhaust")
	assert_str(TB.pend_kind(m)).is_equal("trap_response")                  # the regular window still follows
	assert_bool(CF.labels(m).has("Activate Trap Hole of Ensnarement")).is_true()


# @cards 140,24
func test_c140_a_unit_whose_on_summon_is_negated_keeps_its_printed_stats() -> void:
	var r := _summon_chidori([ENERGY_DISPEL])
	var m: MatchEngine = r["m"]
	TB.choose(m, ["Activate Energy Dispel"])
	_answer_all(m)
	# Superseded by 9 Dec sheet: Hydra (20/0) stands in for Chidori (12/2), which lost its On Summon.
	assert_int(m.atk_of(r["u"])).is_equal(20)
	assert_int(m.def_of(r["u"])).is_equal(0)
	assert_bool(m.cards[r["u"]]["st"].is_empty()).is_true()
	assert_str(TB.log_text(m)).contains("was negated")


# O11 (2026-12-07): Energy Dispel answers an On Summon effect once, in the negate window, with both choices; skipped
# there, it is not offered again after the effect (it used to come back with "Destroy that card" alone, auto-picked).
# @cards 140,24
func test_c140_skipping_the_negate_window_lets_the_on_summon_resolve_and_ends_its_chance() -> void:
	var r := _summon_chidori([ENERGY_DISPEL])
	var m: MatchEngine = r["m"]
	assert_str(TB.choose(m, ["Skip"])).is_equal("")
	assert_int(m.status_count(r["u"], "infiltrate")).is_equal(1)
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(CF.zone(m, r["u"])).is_equal("unit")


# O11: destroying in the negate window removes the unit; its effect still resolves (12-03 ruling).
# @cards 140,24
func test_c140_destroy_in_the_negate_window_destroys_the_unit_and_the_effect_still_resolves() -> void:
	var r := _summon_chidori([ENERGY_DISPEL])
	var m: MatchEngine = r["m"]
	assert_str(TB.choose(m, ["Activate Energy Dispel"])).is_equal("")
	assert_str(TB.choose(m, ["Destroy that card"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, r["u"])).is_equal("spent")
	assert_str(TB.log_text(m)).not_contains("was negated")


# @cards 140,24,49
func test_c140_no_negate_window_opens_without_a_negate_trap() -> void:
	var r := _summon_chidori([TRAP_HOLE])
	var m: MatchEngine = r["m"]
	assert_int(m.status_count(r["u"], "infiltrate")).is_equal(1)          # resolved before any window
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_bool(CF.labels(m).has("Activate Trap Hole of Ensnarement")).is_true()
	var none := _summon_chidori([])
	assert_bool(none["m"].pending.is_empty()).is_true()
	assert_int(none["m"].status_count(none["u"], "infiltrate")).is_equal(1)


# ------------------------------------------------------------ owner 2026-12-03: Through the Looking Glass World

func _declare(m: MatchEngine, pw: int, race: String) -> void:
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_str(TB.choose(m, [race])).is_equal("")
	_answer_all(m)


# @cards 212
func test_c212_a_unit_summoned_later_takes_the_declared_race() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, LOOKING_GLASS)
	_declare(m, pw, "Dragon")
	var later := TB.summon(m, 0, BASIC_MONSTER, 1)
	_answer_all(m)
	assert_str(m.unit_race(later)).is_equal("Dragon")
	var theirs := TB.unit(m, 1, CHIDORI, 0)
	assert_str(m.unit_race(theirs)).is_equal("Dragon")


# @cards 212
func test_c212_races_revert_when_the_power_leaves_the_field() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, LOOKING_GLASS)
	var u := TB.unit(m, 1, CHIDORI, 0)
	_declare(m, pw, "Monster")
	assert_str(m.unit_race(u)).is_equal("Monster")
	TB.kill(m, pw)
	_answer_all(m)
	assert_str(m.unit_race(u)).is_equal("Dragon")                # Hydra's own Race


# @cards 212
func test_c212_a_new_declaration_next_turn_replaces_the_old_race() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, LOOKING_GLASS)
	var u := TB.unit(m, 0, CHIDORI, 0)
	_declare(m, pw, "Dragon")
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.active).is_equal(0)
	assert_str(m.unit_race(u)).is_equal("Dragon")
	_declare(m, pw, "Monster")
	assert_str(m.unit_race(u)).is_equal("Monster")
	var later := TB.unit(m, 1, CHIDORI, 0)                                 # the new Race holds for later units too
	assert_str(m.unit_race(later)).is_equal("Monster")
