extends GdUnitTestSuite
## 9 Dec 2026 batch 4 sheet (owner change list "Legion - Master - Changes (6)"): the Domain Tesseract family (236-250),
## the changed Stone Guardian (144), Emergency Evade (50) and Alasdair the Invoker (15), and the owner's rule for every
## Transform: a met condition is not kept when the card leaves the Field. Texts: data/cards.json; behaviour:
## CardScripts._build_2026_12_09_domain, GameCore (domain_*), EffectEngine.run (enforce_domains).

const TYPE_BASE := 236
const WATER_V := 237
const FIRE_V := 238
const EARTH_V := 239
const LIGHTNING_V := 240
const PHYSICAL_V := 241
const LIGHT_V := 242
const DARK_V := 243
const RACE_BASE := 244
const MAGE_V := 245
const DRAGON_V := 246
const WARRIOR_V := 247
const BEAST_V := 248
const MONSTER_V := 249
const GOD_V := 250

const MAGE_WATER := 1              # Basic Mage (Water)
const DRAGON_WATER := 2            # Basic Dragon (Water)
const WARRIOR_WATER := 3           # Basic Warrior (Water)
const BEAST_WATER := 4             # Basic Beast (Water)
const MONSTER_WATER := 5           # Basic Monster (Water)
const MAGE_LIGHT := 105
const DRAGON_LIGHT := 106
const MAGE_FIRE := 110
const DRAGON_FIRE := 111
const WARRIOR_FIRE := 112
const BEAST_FIRE := 113
const MONSTER_FIRE := 114
const MAGE_PHYSICAL := 115
const DRAGON_PHYSICAL := 116
const MAGE_EARTH := 120
const DRAGON_EARTH := 121
const WARRIOR_EARTH := 122
const MAGE_DARK := 125
const DRAGON_DARK := 126
const WARRIOR_DARK := 127
const MAGE_LIGHTNING := 130
const DRAGON_LIGHTNING := 131
const ZORATH := 22                 # a God Unit (Dark), no On Summon
const ZADUS := 203                 # a God Unit (Fire)

const WINGS := 80                  # Spell: apply 1 Nimble to all Units
const POWER_OF_NORMAL := 53        # a Power with only an aura
const TRAP_HOLE := 49              # a Trap
const EMERGENCY_EVADE := 50
const FLEDGLING_DRAKE := 33        # Unit with a once-per-turn ability
const REAPER_CRAB := 233           # Unit with an optional On Summon ("Apply 1 Pierce to this Unit?")
const OWLBEAR := 189               # Fusion: Beast Unit + Physical Unit
const CREEPING_NULL := 65          # Arcane: 3 Runes
const STONE_GUARDIAN := 144
const INVOKER := 15
const INVENTOR := 40
const BATTLE_KOMODO := 35

var _saved_fire_domain: Dictionary = {}


func after_test() -> void:
	# test_base_with_several_met_versions_lets_the_player_pick loosens Fire's condition; put it back.
	if not _saved_fire_domain.is_empty():
		CardScripts.get_entry(FIRE_V)["domain"] = _saved_fire_domain
		_saved_fire_domain = {}


# ---------------------------------------------------------------- helpers

## Player p's units `ids` in slots 0, 1, 2... (summoned on an earlier turn); returns their uids.
func _units(m: MatchEngine, p: int, ids: Array) -> Array:
	var out := []
	for i in ids.size():
		out.append(TB.unit(m, p, int(ids[i]), i))
	return out


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Ends turn 1 (player 0) and turn 2 (player 1): player 0's turn 3 has started.
func _to_turn3(m: MatchEngine) -> void:
	TB.to_turn2(m)
	CF.end_turn(m)


func _transform_idx(m: MatchEngine, uid: int) -> int:
	var abs: Array = m.script_of(uid).get("abilities", [])
	for i in abs.size():
		if abs[i].get("transform", false):
			return i
	return -1


# ---------------------------------------------------------------- bases: transforming into a version

# @cards 236,237
func test_type_base_transforms_into_the_version_whose_condition_holds() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 0, TYPE_BASE)
	m.players[0]["ap"] = 3
	assert_str(m.submit(0, {"t": "ability", "uid": pw, "idx": 0})).is_equal("")
	assert_int(int(m.cards[pw]["id"])).is_equal(WATER_V)
	assert_int(int(m.players[0]["ap"])).is_equal(3)                    # free
	assert_bool(m.pending.is_empty()).is_true()                         # only one version holds: no question


# @cards 244,245
func test_race_base_transforms_into_the_race_version() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, MAGE_FIRE])
	var pw := TB.power(m, 0, RACE_BASE)
	assert_str(TB.ability(m, pw, 0)).is_equal("")
	assert_int(int(m.cards[pw]["id"])).is_equal(MAGE_V)


# @cards 236
func test_base_cannot_transform_while_no_version_condition_holds() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE_WATER, 0)                                        # only 1 Water Unit
	var pw := TB.power(m, 0, TYPE_BASE)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()
	TB.unit(m, 0, MAGE_FIRE, 1)                                         # 2 Units, not only Water ones
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()
	TB.unit(m, 0, DRAGON_WATER, 2)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()


# @cards 236
func test_base_transform_is_refused_in_the_battle_phase() -> void:
	var m := TB.make()
	TB.to_turn2(m)
	_units(m, 1, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 1, TYPE_BASE)
	TB.to_battle(m)
	assert_str(m.validate(1, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()


# @cards 236,237
func test_a_player_may_have_several_tesseracts_and_each_transforms() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var a := TB.power(m, 0, TYPE_BASE, 0)
	var b := TB.power(m, 0, TYPE_BASE, 1)
	m.players[0]["ap"] = 2
	var hand := TB.card(m, 0, TYPE_BASE)
	assert_str(m.validate(0, {"t": "power", "uid": hand})).is_equal("")   # the old "only one" restriction is gone
	assert_str(TB.ability(m, a, 0)).is_equal("")
	assert_str(TB.ability(m, b, 0)).is_equal("")
	assert_int(int(m.cards[a]["id"])).is_equal(WATER_V)
	assert_int(int(m.cards[b]["id"])).is_equal(WATER_V)


# @cards 236,237,238
func test_base_with_several_met_versions_lets_the_player_pick() -> void:
	# Only one Type can hold at a time with the printed conditions; loosen Fire's (any 2 Units) to reach the choice.
	_saved_fire_domain = CardScripts.get_entry(FIRE_V)["domain"].duplicate(true)
	CardScripts.get_entry(FIRE_V)["domain"] = {"min": 2}
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 0, TYPE_BASE)
	assert_array(m.transform_choices(pw)).contains_exactly([WATER_V, FIRE_V])
	assert_str(TB.ability(m, pw, 0)).is_equal("")
	assert_bool(m.pending.get("transform_versions", false)).is_true()
	assert_bool(m.pending["cancellable"]).is_true()
	assert_array(CF.labels(m)).contains_exactly(["Domain Tesseract - Water", "Domain Tesseract - Fire"])
	assert_int(BotBrain.domain_version_index(m, m.pending["options"])).is_equal(1)   # the bot prefers Fire's damage
	assert_str(TB.choose(m, ["Domain Tesseract - Fire"])).is_equal("")
	assert_int(int(m.cards[pw]["id"])).is_equal(FIRE_V)


# @cards 236
func test_bot_transforms_its_base_when_a_version_holds() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TYPE_BASE)
	var bot := BotBrain.new(0, 3)
	TB.unit(m, 0, MAGE_WATER, 0)
	assert_dict(bot.domain_transform_command(m)).is_empty()
	TB.unit(m, 0, DRAGON_WATER, 1)
	assert_dict(bot.domain_transform_command(m)).is_equal({"t": "ability", "uid": pw, "idx": 0})
	assert_dict(bot.decide(m)).is_equal({"t": "ability", "uid": pw, "idx": 0})


# ---------------------------------------------------------------- versions: the mandatory revert

# @cards 237,236
func test_version_reverts_when_its_condition_breaks_by_destruction() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 0, TYPE_BASE)
	TB.ability(m, pw, 0)
	TB.kill(m, u[1])
	assert_int(int(m.cards[pw]["id"])).is_equal(TYPE_BASE)
	assert_str(TB.log_text(m)).contains("Domain Tesseract - Water: its condition is no longer met.")


# @cards 237,236
func test_version_reverts_when_a_unit_of_another_type_arrives() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 0, TYPE_BASE)
	TB.ability(m, pw, 0)
	TB.summon(m, 0, MAGE_FIRE, 2)
	_answer_all(m)
	assert_int(int(m.cards[pw]["id"])).is_equal(TYPE_BASE)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()   # mixed Types: no way back


# @cards 245,244
func test_race_version_reverts_when_its_condition_breaks() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_WATER, MAGE_FIRE])
	var pw := TB.power(m, 0, MAGE_V)
	m.cards[u[1]]["race_o"] = "Dragon"
	m.run()
	assert_int(int(m.cards[pw]["id"])).is_equal(RACE_BASE)


# @cards 237,236
func test_version_leaving_the_field_becomes_its_base_wherever_it_goes() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 0, WATER_V)
	TB.kill(m, pw)
	assert_str(CF.zone(m, pw)).is_equal("spent")
	assert_int(int(m.cards[pw]["id"])).is_equal(TYPE_BASE)
	var pw2 := TB.power(m, 0, GOD_V, 1)
	m.move_to_pile(pw2, "hand")
	assert_int(int(m.cards[pw2]["id"])).is_equal(RACE_BASE)
	assert_str(m.name_of(pw2)).is_equal("Domain Tesseract - Race")


# ---------------------------------------------------------------- versions: each effect

# @cards 237
func test_water_stops_an_opponent_with_three_units_summoning() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	TB.power(m, 0, WATER_V)
	var foes := _units(m, 1, [MAGE_FIRE, DRAGON_FIRE, WARRIOR_FIRE])
	TB.to_turn2(m)
	var hand := TB.card(m, 1, MAGE_FIRE)
	m.players[1]["ap"] = 5
	assert_str(m.validate(1, {"t": "summon", "uid": hand})).contains("your opponent cannot Summon Units")
	assert_bool(m.domain_summon_locked(0)).is_false()                   # its controller is not stopped
	TB.kill(m, foes[2])                                                 # 2 Units: they may Summon again
	assert_str(m.validate(1, {"t": "summon", "uid": hand})).is_equal("")


# @cards 238
# Owner, 9 Dec 2026: Fire's effect is once per turn (not at the start of the turn).
func test_fire_deals_six_then_heals_six_once_per_turn() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_FIRE, DRAGON_FIRE])
	var pw := TB.power(m, 0, FIRE_V)
	m.players[0]["hp"] = 40
	assert_str(m.submit(0, {"t": "ability", "uid": pw, "idx": 0})).is_equal("")
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(54)
	assert_int(CF.hp(m, 0)).is_equal(46)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()   # once per turn
	# Nothing happens on its own at the start of the next turn.
	TB.to_turn2(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(54)


# @cards 239
func test_earth_gains_one_ap_per_earth_unit_tributed() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_EARTH, WARRIOR_EARTH, DRAGON_EARTH])
	var pw := TB.power(m, 0, EARTH_V)
	m.players[0]["ap"] = 1
	m.push_frame(m.make_frame(-1, 0, [{"op": "tribute", "target": [u[0], u[1]]}], "test tribute"))
	m.run()
	assert_int(CF.ap(m, 0)).is_equal(3)                                 # both Tributed together: +1 each
	assert_int(int(m.cards[pw]["id"])).is_equal(TYPE_BASE)             # one Earth Unit left: it reverts


# @cards 239
func test_earth_gives_nothing_for_a_sacrifice() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_EARTH, WARRIOR_EARTH, DRAGON_EARTH])
	TB.power(m, 0, EARTH_V)
	m.players[0]["ap"] = 0
	assert_str(m.submit(0, {"t": "sacrifice", "uid": u[2]})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(1)                                 # the Sacrifice's own +1 only


# @cards 240
func test_lightning_damages_the_opponent_who_activates_a_spell_or_plays_a_power() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHTNING, DRAGON_LIGHTNING])
	TB.power(m, 0, LIGHTNING_V)
	TB.cast(m, 0, WINGS)                                               # its controller's own Spell: nothing
	_answer_all(m)
	assert_int(CF.hp(m, 0)).is_equal(60)
	TB.to_turn2(m)
	TB.cast(m, 1, WINGS)
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(54)
	var pw := TB.card(m, 1, POWER_OF_NORMAL)
	m.players[1]["ap"] = 5
	assert_str(m.submit(1, {"t": "power", "uid": pw})).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, pw)).is_equal("power")
	assert_int(CF.hp(m, 1)).is_equal(48)


# @cards 241
# Owner, 9 Dec 2026: Physical's effect is once per turn (not at the start of the turn).
func test_physical_moves_a_spent_card_to_the_top_of_draw_once_per_turn() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_PHYSICAL, DRAGON_PHYSICAL])
	var pw := TB.power(m, 0, PHYSICAL_V)
	var c := TB.card(m, 0, WINGS, "spent")
	assert_str(m.submit(0, {"t": "ability", "uid": pw, "idx": 0})).is_equal("")
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, c)).is_equal("draw")
	assert_int(int(m.players[0]["draw"].back())).is_equal(c)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": 0})).is_not_empty()   # once per turn


# @cards 242
func test_light_reveals_every_spell_and_trap_once_per_turn() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHT, DRAGON_LIGHT])
	var pw := TB.power(m, 0, LIGHT_V)
	var theirs := TB.set_card(m, 1, TRAP_HOLE, 0)
	var mine := TB.set_card(m, 0, WINGS, 1)
	assert_str(TB.ability(m, pw, 0)).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(theirs, "reveal")).is_equal(1)
	assert_int(m.status_count(mine, "reveal")).is_equal(1)
	TB.set_card(m, 1, TRAP_HOLE, 2)
	assert_str(TB.ability(m, pw, 0)).is_not_empty()                    # once per turn


# @cards 243
func test_dark_damages_whoever_controlled_the_card_that_left_the_field() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_DARK, DRAGON_DARK, WARRIOR_DARK])
	var pw := TB.power(m, 0, DARK_V)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	TB.kill(m, foe)
	assert_int(CF.hp(m, 1)).is_equal(57)
	TB.kill(m, u[2])
	assert_int(CF.hp(m, 0)).is_equal(57)
	var st := TB.set_card(m, 0, WINGS, 0)
	TB.kill(m, st)                                                      # any card, a set Spell too
	assert_int(CF.hp(m, 0)).is_equal(54)
	assert_int(int(m.cards[pw]["id"])).is_equal(DARK_V)
	TB.kill(m, u[1])                                                    # it still counts as the condition breaks
	assert_int(CF.hp(m, 0)).is_equal(51)
	assert_int(int(m.cards[pw]["id"])).is_equal(TYPE_BASE)
	TB.kill(m, u[0])                                                    # the base does nothing
	assert_int(CF.hp(m, 0)).is_equal(51)


# @cards 245
func test_mage_stops_both_players_setting_or_activating_spells() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, MAGE_FIRE])
	TB.power(m, 0, MAGE_V)
	m.players[0]["ap"] = 5
	var own := TB.card(m, 0, WINGS)
	assert_str(m.validate(0, {"t": "cast", "uid": own})).contains("cannot Set or activate Spells")
	assert_str(m.validate(0, {"t": "set", "uid": own})).contains("cannot Set or activate Spells")
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	var theirs := TB.card(m, 1, WINGS)
	assert_str(m.validate(1, {"t": "cast", "uid": theirs})).is_not_empty()
	var trap := TB.card(m, 1, TRAP_HOLE)
	assert_str(m.validate(1, {"t": "set", "uid": trap})).is_equal("")  # Traps are not Spells


# @cards 246
func test_dragon_stops_both_players_playing_powers() -> void:
	var m := TB.make()
	_units(m, 0, [DRAGON_WATER, DRAGON_FIRE])
	TB.power(m, 0, DRAGON_V)
	m.players[0]["ap"] = 5
	var own := TB.card(m, 0, POWER_OF_NORMAL)
	assert_str(m.validate(0, {"t": "power", "uid": own})).contains("cannot Set or activate Powers")
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	var theirs := TB.card(m, 1, POWER_OF_NORMAL)
	assert_str(m.validate(1, {"t": "power", "uid": theirs})).is_not_empty()


# @cards 247,50
func test_warrior_stops_traps_being_set_or_activated() -> void:
	for locked in [false, true]:
		var m := TB.make()
		var u := _units(m, 0, [WARRIOR_WATER, WARRIOR_FIRE])
		if locked:
			TB.power(m, 0, WARRIOR_V)
		TB.set_card(m, 0, EMERGENCY_EVADE, 0)
		var att := TB.unit(m, 1, MAGE_FIRE, 0)
		TB.p1_battle(m)
		assert_str(TB.attack(m, att, u[0])).is_equal("")
		assert_bool(TB.pend_kind(m) == "trap_response").override_failure_message("locked=%s" % locked).is_equal(not locked)


# @cards 247
func test_warrior_refuses_setting_a_trap() -> void:
	var m := TB.make()
	_units(m, 0, [WARRIOR_WATER, WARRIOR_FIRE])
	TB.power(m, 0, WARRIOR_V)
	m.players[0]["ap"] = 5
	var trap := TB.card(m, 0, TRAP_HOLE)
	assert_str(m.validate(0, {"t": "set", "uid": trap})).contains("cannot Set or activate Traps")


# @cards 248
func test_beast_stops_unit_abilities_and_unit_triggered_effects() -> void:
	var m := TB.make()
	_units(m, 0, [BEAST_WATER, BEAST_FIRE])
	TB.power(m, 0, BEAST_V)
	var drake := TB.unit(m, 1, FLEDGLING_DRAKE, 0)
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	assert_str(m.validate(1, {"t": "ability", "uid": drake, "idx": 0})).contains("cannot activate Unit Effects")
	var crab := TB.summon(m, 1, REAPER_CRAB, 1)
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()   # no On Summon offer
	assert_int(m.status_count(crab, "pierce")).is_equal(0)


# @cards 249
func test_monster_stops_both_players_tributing() -> void:
	var m := TB.make()
	var owl := TB.card(m, 1, OWLBEAR, "extra")
	_units(m, 1, [BEAST_WATER, DRAGON_PHYSICAL])
	assert_array(m.fusion_candidates(1, ["field"])).contains_exactly([owl])
	_units(m, 0, [MONSTER_WATER, MONSTER_FIRE])
	TB.power(m, 0, MONSTER_V)
	assert_array(m.fusion_candidates(1, ["field"])).is_empty()
	var null_u := TB.card(m, 0, CREEPING_NULL, "extra")
	assert_str(m._extra_timing_check(0, null_u)).contains("cannot Tribute Units")


# @cards 250
func test_god_takes_ten_damage_to_give_a_unit_ten_atk_once_per_turn() -> void:
	var m := TB.make()
	var u := _units(m, 0, [ZORATH, ZADUS])
	var pw := TB.power(m, 0, GOD_V)
	var before := m.atk_of(u[1])
	assert_str(TB.ability(m, pw, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [u[1]])).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(u[1])).is_equal(before + 10)
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_str(TB.ability(m, pw, 0)).is_not_empty()


# ---------------------------------------------------------------- changed cards

# @cards 144
func test_stone_guardian_has_18_def_and_searches_an_earth_unit_from_draw_only() -> void:
	assert_int(int(CardDB.get_def(STONE_GUARDIAN)["def"])).is_equal(18)
	var m := TB.make()
	var sg := TB.unit(m, 0, STONE_GUARDIAN, 0)
	var spent := TB.card(m, 0, MAGE_EARTH, "spent")
	var drawn := TB.card(m, 0, WARRIOR_EARTH, "draw")
	assert_str(TB.ability(m, sg, 0)).is_equal("")
	assert_array(CF.offered(m)).contains_exactly([drawn])
	assert_bool(CF.offered(m).has(spent)).is_false()
	TB.choose_uids(m, [drawn])
	_answer_all(m)
	assert_str(CF.zone(m, drawn)).is_equal("hand")


# @cards 50
func test_emergency_evade_answers_an_attack_on_a_protected_unit_in_its_column() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE_WATER, 0)
	var back := TB.unit(m, 0, DRAGON_WATER, 3)                         # protected by the front unit
	var ev := TB.set_card(m, 0, EMERGENCY_EVADE, 0)
	assert_bool(m.is_protected(back)).is_true()
	assert_bool(m._trap_eligible(ev, 0, {"name": "attack", "player": 1, "target": back, "attacker_column": 0})).is_true()


# @cards 50
func test_emergency_evade_applies_one_shield_and_one_paralyse() -> void:
	var m := TB.make()
	var target := TB.unit(m, 0, MAGE_WATER, 0)
	TB.set_card(m, 0, EMERGENCY_EVADE, 0)
	var att := TB.unit(m, 1, MAGE_FIRE, 0)
	TB.p1_battle(m)
	assert_str(TB.attack(m, att, target)).is_equal("")
	assert_str(TB.choose(m, ["Activate Emergency Evade"])).is_equal("")
	assert_int(m.status_count(target, "paralyse")).is_equal(1)
	assert_str(CF.zone(m, target)).is_equal("unit")                     # the Shield took the battle's destruction


# @cards 15
func test_invoker_loses_one_ap_to_apply_two_rune_once_per_turn() -> void:
	var m := TB.make()
	var inv := TB.unit(m, 0, INVOKER, 0)
	m.players[0]["ap"] = 3
	assert_str(m.submit(0, {"t": "ability", "uid": inv, "idx": 0})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(2)
	assert_int(m.status_count(inv, "rune")).is_equal(2)
	assert_str(m.validate(0, {"t": "ability", "uid": inv, "idx": 0})).is_not_empty()


# @cards 15
func test_invoker_no_longer_gains_a_rune_when_a_trap_is_activated() -> void:
	var m := TB.make()
	var inv := TB.unit(m, 0, INVOKER, 1)
	m.emit("trap_activated", {"player": 1, "card": -1})
	m.run()
	assert_int(m.status_count(inv, "rune")).is_equal(0)


# @cards 15,40
func test_invoker_transforms_back_into_the_inventor_after_you_arcane_summon() -> void:
	var m := TB.make()
	var inv := TB.unit(m, 0, INVOKER, 2)
	assert_str(m.validate(0, {"t": "ability", "uid": inv, "idx": _transform_idx(m, inv)})).is_not_empty()
	var mat := TB.unit(m, 0, BEAST_WATER, 0)
	m.apply_status(mat, "rune", 3)
	var null_u := TB.card(m, 0, CREEPING_NULL, "extra")
	assert_str(m.submit(0, {"t": "arcane_tribute", "uid": mat, "target": null_u})).is_equal("")
	CF.place(m, "Front row, column 1")
	_answer_all(m)
	assert_str(CF.zone(m, null_u)).is_equal("unit")
	assert_str(TB.ability(m, inv, _transform_idx(m, inv))).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[inv]["id"])).is_equal(INVENTOR)


# @cards 15
func test_the_opponents_arcane_summon_does_not_let_the_invoker_transform() -> void:
	var m := TB.make()
	var inv := TB.unit(m, 0, INVOKER, 0)
	var null_u := TB.card(m, 1, CREEPING_NULL, "extra")
	m.place_unit(null_u, 1, 0, "atk")
	m.emit("any_summoned", {"unit": null_u, "ctl": 1, "player": 1, "from": "extra"})
	m.run()
	assert_bool(m.cards[inv].get("marks", {}).has("arcane_summoned")).is_false()


# @cards 40,15
func test_alasdair_loops_inventor_invoker_inventor_invoker() -> void:
	var m := TB.make()
	var al := TB.unit(m, 0, INVENTOR, 0)
	var owl := TB.card(m, 0, OWLBEAR, "extra")
	var null_u := TB.card(m, 0, CREEPING_NULL, "extra")
	var events := [[owl, INVOKER], [null_u, INVENTOR], [owl, INVOKER], [null_u, INVENTOR]]
	for e in events:
		assert_str(m.validate(0, {"t": "ability", "uid": al, "idx": _transform_idx(m, al)})).is_not_empty()   # not yet
		m.emit("any_summoned", {"unit": e[0], "ctl": 0, "player": 0, "from": "extra"})
		m.run()
		assert_str(TB.ability(m, al, _transform_idx(m, al))).is_equal("")
		_answer_all(m)
		assert_int(int(m.cards[al]["id"])).is_equal(int(e[1]))


# ---------------------------------------------------------------- every Transform: a met condition is cleared off the Field

# @cards 35
func test_a_met_transform_condition_is_cleared_when_the_card_leaves_the_field() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, BATTLE_KOMODO, 0)
	m.mark(k, "destroyed_unit")                                         # it destroyed a unit and did not transform
	assert_str(m.validate(0, {"t": "ability", "uid": k, "idx": _transform_idx(m, k)})).is_equal("")
	m.move_to_pile(k, "hand")
	assert_bool(m.cards[k].get("marks", {}).is_empty()).is_true()
	m.place_unit(k, 0, 0, "atk")
	assert_str(m.validate(0, {"t": "ability", "uid": k, "idx": _transform_idx(m, k)})).is_not_empty()


# @cards 35
func test_a_card_off_the_field_does_not_take_a_transform_mark() -> void:
	# A Komodo destroyed in the same battle as its victim: its "destroyed a unit" resolves from Spent.
	var m := TB.make()
	var k := TB.unit(m, 0, BATTLE_KOMODO, 0)
	m.move_to_pile(k, "spent")
	m.mark(k, "destroyed_unit")
	assert_bool(m.cards[k].get("marks", {}).has("destroyed_unit")).is_false()


# @cards 240
# Owner, 9 Dec 2026: Lightning also triggers when the opponent activates a Power's ability (Domain Tesseract - Fire's
# once-per-turn effect here), not only when they play one.
func test_lightning_damages_the_opponent_who_activates_a_powers_ability() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHTNING, DRAGON_LIGHTNING])
	TB.power(m, 0, LIGHTNING_V)
	TB.to_turn2(m)
	_units(m, 1, [MAGE_FIRE, DRAGON_FIRE])
	var fire := TB.power(m, 1, FIRE_V)
	assert_str(m.submit(1, {"t": "ability", "uid": fire, "idx": 0})).is_equal("")
	_answer_all(m)
	# Fire: player 0 takes 6 (54); Lightning: player 1 takes 6, then Fire heals them 6 (60).
	assert_int(CF.hp(m, 0)).is_equal(54)
	assert_int(CF.hp(m, 1)).is_equal(60)


# @cards 237
# Owner, 9 Dec 2026: every version costs 1, like its base (the sheet leaves it blank).
func test_a_version_costs_one() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	var pw := TB.power(m, 0, WATER_V)
	assert_int(int(CardDB.get_def(WATER_V)["cost"])).is_equal(1)
	assert_int(m.current_cost(pw)).is_equal(1)
	assert_object(MatchView.build(m, 0)).is_not_null()
