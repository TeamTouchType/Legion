extends GdUnitTestSuite
## The Domain Tesseracts as of the owner's 10 Dec 2026 (b) sheet ("Changes (8)", design/card-database-update-2026-12-10b.md):
## Domain Tesseract - Type (236) and - Race (244) are single Powers whose Ongoing text lists one effect per Type / Race,
## each active while "you have 2 or more Units of the following Types [Races] and only Units of that Type [Race]"; the
## 13 versions (237-243, 245-250) of the 9 Dec batch 4 sheet are deleted. Also the 9 Dec batch 4 cards Stone Guardian
## (144), Emergency Evade (50) and Alasdair the Invoker (15), and the owner's rule for every Transform: a met condition
## is not kept when the card leaves the Field. Texts: data/cards.json; behaviour: CardScripts._build_2026_12_09_domain,
## GameCore (domain_*).

const TYPE_TESS := 236
const RACE_TESS := 244
const TACTICAL_ARRANGEMENTS := 169   # Power: "You can draw a card, then you can discard a card."
const DELETED_VERSIONS := [237, 238, 239, 240, 241, 242, 243, 245, 246, 247, 248, 249, 250]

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


## Index of the ability of field card `uid` whose label starts with `prefix` ("Fire:", "God:"...); -1 when none.
func _abil(m: MatchEngine, uid: int, prefix: String) -> int:
	var abs: Array = m.script_of(uid).get("abilities", [])
	for i in abs.size():
		if String(abs[i].get("label", "")).begins_with(prefix):
			return i
	return -1


func _transform_idx(m: MatchEngine, uid: int) -> int:
	var abs: Array = m.script_of(uid).get("abilities", [])
	for i in abs.size():
		if abs[i].get("transform", false):
			return i
	return -1


# ---------------------------------------------------------------- the two cards

# @cards 236,244
func test_the_versions_are_deleted_and_the_tesseracts_no_longer_transform() -> void:
	for id in DELETED_VERSIONS:
		assert_bool(CardDB.has(id)).override_failure_message(str(id)).is_false()
		assert_int(CardDB.current_id(id)).is_equal(RACE_TESS if id > RACE_TESS else TYPE_TESS)
		assert_bool(CardScripts.get_entry(id).is_empty()).override_failure_message(str(id)).is_true()
	for id in [TYPE_TESS, RACE_TESS]:
		assert_array(CardDB.transform_targets(id)).is_empty()
		assert_bool(CardDB.is_collectible(id)).is_true()
		assert_int(int(CardDB.get_def(id)["cost"])).is_equal(1)
		assert_bool(_has_transform(id)).is_false()
	# A deck or record that still names a version reads as its base.
	assert_array(CardDB.sanitize_deck([238, 250, 1])).is_equal([TYPE_TESS, RACE_TESS, 1])


func _has_transform(id: int) -> bool:
	return (CardScripts.get_entry(id).get("abilities", []) as Array).any(func(a): return a.get("transform", false))


# @cards 236
func test_a_line_is_active_only_with_two_or_more_units_all_of_its_type() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TYPE_TESS)
	TB.unit(m, 0, MAGE_FIRE, 0)
	assert_bool(m.domain_active(pw, "FIRE")).is_false()                 # 1 Fire Unit
	var dragon := TB.unit(m, 0, DRAGON_FIRE, 1)
	assert_bool(m.domain_active(pw, "FIRE")).is_true()
	assert_array(m.domain_active_subs(pw).map(func(x): return x["key"])).contains_exactly(["FIRE"])
	assert_int(_abil(m, pw, "Fire:")).is_greater_equal(0)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": _abil(m, pw, "Fire:")})).is_equal("")
	var water := TB.unit(m, 0, MAGE_WATER, 2)                           # not only Fire Units any more
	assert_bool(m.domain_active(pw, "FIRE")).is_false()
	assert_bool(m.domain_active(pw, "WATER")).is_false()
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": _abil(m, pw, "Fire:")})).is_not_empty()
	TB.kill(m, water)                                                   # back to 2 Fire Units: on again, no action needed
	assert_bool(m.domain_active(pw, "FIRE")).is_true()
	TB.kill(m, dragon)
	assert_bool(m.domain_active(pw, "FIRE")).is_false()
	assert_int(int(m.cards[pw]["id"])).is_equal(TYPE_TESS)              # it never changes card


# @cards 244
func test_race_lines_read_the_units_race() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, RACE_TESS)
	var u := _units(m, 0, [MAGE_WATER, MAGE_FIRE])
	assert_bool(m.domain_active(pw, "MAGE")).is_true()
	m.cards[u[1]]["race_o"] = "Dragon"                                  # a Race change counts at once
	assert_bool(m.domain_active(pw, "MAGE")).is_false()
	assert_bool(m.domain_active(pw, "DRAGON")).is_false()


# @cards 236
func test_a_debilitated_tesseract_does_nothing() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_FIRE, DRAGON_FIRE])
	var pw := TB.power(m, 0, TYPE_TESS)
	m.apply_status(pw, "debilitate", 1)
	assert_bool(m.domain_active(pw, "FIRE")).is_false()


# @cards 236
func test_several_tesseracts_each_apply_on_their_own() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_FIRE, DRAGON_FIRE])
	var a := TB.power(m, 0, TYPE_TESS, 0)
	var b := TB.power(m, 0, TYPE_TESS, 1)
	assert_str(TB.ability(m, a, _abil(m, a, "Fire:"))).is_equal("")
	_answer_all(m)
	assert_str(TB.ability(m, b, _abil(m, b, "Fire:"))).is_equal("")    # each once per turn
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(48)


# ---------------------------------------------------------------- Domain Tesseract - Type: each line

# @cards 236
func test_water_stops_an_opponent_with_three_units_summoning() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, DRAGON_WATER])
	TB.power(m, 0, TYPE_TESS)
	var foes := _units(m, 1, [MAGE_FIRE, DRAGON_FIRE, WARRIOR_FIRE])
	TB.to_turn2(m)
	var hand := TB.card(m, 1, MAGE_FIRE)
	m.players[1]["ap"] = 5
	assert_str(m.validate(1, {"t": "summon", "uid": hand})).is_equal(
		"Domain Tesseract - Type: If your opponent has 3 or more Units: your opponent cannot Summon Units")
	assert_bool(m.domain_summon_locked(0)).is_false()                   # its controller is not stopped
	TB.kill(m, foes[2])                                                 # 2 Units: they may Summon again
	assert_str(m.validate(1, {"t": "summon", "uid": hand})).is_equal("")


# @cards 236
# Owner, 9 Dec 2026: Fire's effect is once per turn (not at the start of the turn).
func test_fire_deals_six_then_heals_six_once_per_turn() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_FIRE, DRAGON_FIRE])
	var pw := TB.power(m, 0, TYPE_TESS)
	var fire := _abil(m, pw, "Fire:")
	m.players[0]["hp"] = 40
	assert_str(m.submit(0, {"t": "ability", "uid": pw, "idx": fire})).is_equal("")
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(54)
	assert_int(CF.hp(m, 0)).is_equal(46)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": fire})).is_not_empty()   # once per turn
	# Nothing happens on its own at the start of the next turn.
	TB.to_turn2(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(54)


# @cards 236
func test_earth_gains_one_ap_per_earth_unit_tributed() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_EARTH, WARRIOR_EARTH, DRAGON_EARTH])
	var pw := TB.power(m, 0, TYPE_TESS)
	m.players[0]["ap"] = 1
	m.push_frame(m.make_frame(-1, 0, [{"op": "tribute", "target": [u[0], u[1]]}], "test tribute"))
	m.run()
	assert_int(CF.ap(m, 0)).is_equal(3)                                 # both Tributed together: +1 each
	assert_bool(m.domain_active(pw, "EARTH")).is_false()               # one Earth Unit left: off


# @cards 236
func test_earth_gives_nothing_for_a_sacrifice() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_EARTH, WARRIOR_EARTH, DRAGON_EARTH])
	TB.power(m, 0, TYPE_TESS)
	m.players[0]["ap"] = 0
	assert_str(m.submit(0, {"t": "sacrifice", "uid": u[2]})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(1)                                 # the Sacrifice's own +1 only


# @cards 236
func test_lightning_damages_the_opponent_who_activates_a_spell_or_plays_a_power() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHTNING, DRAGON_LIGHTNING])
	TB.power(m, 0, TYPE_TESS)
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


# @cards 236
func test_lightning_is_silent_while_its_condition_does_not_hold() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHTNING, MAGE_FIRE])                          # mixed Types
	TB.power(m, 0, TYPE_TESS)
	TB.to_turn2(m)
	TB.cast(m, 1, WINGS)
	_answer_all(m)
	assert_int(CF.hp(m, 1)).is_equal(60)


# @cards 236
# Owner, 9 Dec 2026: Lightning also triggers when the opponent activates a Power's ability (the other player's
# Tesseract's Fire line here), not only when they play one.
func test_lightning_damages_the_opponent_who_activates_a_powers_ability() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHTNING, DRAGON_LIGHTNING])
	TB.power(m, 0, TYPE_TESS)
	TB.to_turn2(m)
	_units(m, 1, [MAGE_FIRE, DRAGON_FIRE])
	var fire := TB.power(m, 1, TYPE_TESS)
	assert_str(m.submit(1, {"t": "ability", "uid": fire, "idx": _abil(m, fire, "Fire:")})).is_equal("")
	_answer_all(m)
	# Fire: player 0 takes 6 (54); Lightning: player 1 takes 6, then Fire heals them 6 (60).
	assert_int(CF.hp(m, 0)).is_equal(54)
	assert_int(CF.hp(m, 1)).is_equal(60)


# @cards 236
# Owner, 9 Dec 2026: Physical's effect is once per turn (not at the start of the turn).
func test_physical_moves_a_spent_card_to_the_top_of_draw_once_per_turn() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_PHYSICAL, DRAGON_PHYSICAL])
	var pw := TB.power(m, 0, TYPE_TESS)
	var phys := _abil(m, pw, "Physical:")
	var c := TB.card(m, 0, WINGS, "spent")
	assert_str(m.submit(0, {"t": "ability", "uid": pw, "idx": phys})).is_equal("")
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, c)).is_equal("draw")
	assert_int(int(m.players[0]["draw"].back())).is_equal(c)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": phys})).is_not_empty()   # once per turn


# @cards 236
# 10 Dec 2026 (b) #9: Reveal is not a status: the cards are Revealed (face up), with no Reveal stacks.
func test_light_reveals_every_spell_and_trap_once_per_turn() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHT, DRAGON_LIGHT])
	var pw := TB.power(m, 0, TYPE_TESS)
	var light := _abil(m, pw, "Light:")
	var theirs := TB.set_card(m, 1, TRAP_HOLE, 0)
	var mine := TB.set_card(m, 0, WINGS, 1)
	assert_str(TB.ability(m, pw, light)).is_equal("")
	_answer_all(m)
	for u in [theirs, mine]:
		assert_bool(m.is_revealed(u)).is_true()
		assert_bool(m.is_face_up(u)).is_true()
		assert_int(m.status_count(u, "reveal")).is_equal(0)
	TB.set_card(m, 1, TRAP_HOLE, 2)
	assert_str(TB.ability(m, pw, light)).is_not_empty()                # once per turn


# @cards 236
func test_dark_damages_whoever_controlled_the_card_that_left_the_field() -> void:
	var m := TB.make()
	var u := _units(m, 0, [MAGE_DARK, DRAGON_DARK, WARRIOR_DARK])
	var pw := TB.power(m, 0, TYPE_TESS)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	TB.kill(m, foe)
	assert_int(CF.hp(m, 1)).is_equal(57)
	TB.kill(m, u[2])
	assert_int(CF.hp(m, 0)).is_equal(57)
	var st := TB.set_card(m, 0, WINGS, 0)
	TB.kill(m, st)                                                      # any card, a set Spell too
	assert_int(CF.hp(m, 0)).is_equal(54)
	TB.kill(m, u[1])                                                    # it still counts as the condition breaks
	assert_int(CF.hp(m, 0)).is_equal(51)
	assert_bool(m.domain_active(pw, "DARK")).is_false()
	TB.kill(m, u[0])                                                    # 1 Dark Unit: off
	assert_int(CF.hp(m, 0)).is_equal(51)


# ---------------------------------------------------------------- Domain Tesseract - Race: each line

# @cards 244
func test_mage_stops_both_players_setting_or_activating_spells() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_WATER, MAGE_FIRE])
	TB.power(m, 0, RACE_TESS)
	m.players[0]["ap"] = 5
	var own := TB.card(m, 0, WINGS)
	assert_str(m.validate(0, {"t": "cast", "uid": own})).is_equal("Domain Tesseract - Race: Both players cannot set or activate Spells")
	assert_str(m.validate(0, {"t": "set", "uid": own})).contains("cannot set or activate Spells")
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	var theirs := TB.card(m, 1, WINGS)
	assert_str(m.validate(1, {"t": "cast", "uid": theirs})).is_not_empty()
	var trap := TB.card(m, 1, TRAP_HOLE)
	assert_str(m.validate(1, {"t": "set", "uid": trap})).is_equal("")  # Traps are not Spells


# @cards 244
func test_dragon_also_stops_both_players_using_a_powers_effect() -> void:
	# Owner, 10 Dec 2026: "anything that says it stops 'activating powers' that includes setting them to the field AND
	# their effect" (a card that stops "activating a Power Effect" only stops the effect).
	# Arrange: Tactical Arrangements (169, "You can draw a card, then you can discard a card") on both Fields, and an
	# active Dragon line.
	var m := TB.make()
	var mine := TB.power(m, 0, TACTICAL_ARRANGEMENTS)
	var theirs := TB.power(m, 1, TACTICAL_ARRANGEMENTS)
	assert_str(m.validate(0, {"t": "ability", "uid": mine, "idx": 0})).is_equal("")   # before the Dragon line
	_units(m, 0, [DRAGON_WATER, DRAGON_FIRE])
	TB.power(m, 0, RACE_TESS)
	# Act / Assert: neither player can use a Power's effect
	assert_str(m.validate(0, {"t": "ability", "uid": mine, "idx": 0})).contains("cannot activate Powers")
	TB.to_turn2(m)
	assert_str(m.validate(1, {"t": "ability", "uid": theirs, "idx": 0})).contains("cannot activate Powers")


# @cards 244 236
func test_dragon_stops_a_powers_triggered_effect() -> void:
	# Arrange: player 0's Type Tesseract with an active LIGHTNING line ("If your opponent activates a Spell, Trap or
	# Power: your opponent takes -6 HP Damage"), and player 1's Race Tesseract with an active DRAGON line.
	var m := TB.make()
	_units(m, 0, [MAGE_LIGHTNING, DRAGON_LIGHTNING])
	TB.power(m, 0, TYPE_TESS)
	TB.to_turn2(m)
	_units(m, 1, [DRAGON_WATER, DRAGON_FIRE])
	TB.power(m, 1, RACE_TESS)
	m.players[1]["ap"] = 5
	var spell := TB.card(m, 1, WINGS)
	var hp_before := CF.hp(m, 1)
	# Act: player 1 activates a Spell (Lightning's trigger, a Power's effect, would answer it)
	m.submit(1, {"t": "cast", "uid": spell})
	_answer_all(m)
	# Assert: the Power's triggered effect does not activate while Dragon stops Powers
	assert_int(CF.hp(m, 1)).is_equal(hp_before)


# @cards 244
func test_dragon_stops_both_players_activating_powers() -> void:
	var m := TB.make()
	_units(m, 0, [DRAGON_WATER, DRAGON_FIRE])
	TB.power(m, 0, RACE_TESS)
	m.players[0]["ap"] = 5
	var own := TB.card(m, 0, POWER_OF_NORMAL)
	assert_str(m.validate(0, {"t": "power", "uid": own})).contains("cannot activate Powers")
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	var theirs := TB.card(m, 1, POWER_OF_NORMAL)
	assert_str(m.validate(1, {"t": "power", "uid": theirs})).is_not_empty()


# @cards 244,50
func test_warrior_stops_traps_being_set_or_activated() -> void:
	for locked in [false, true]:
		var m := TB.make()
		var u := _units(m, 0, [WARRIOR_WATER, WARRIOR_FIRE])
		if locked:
			TB.power(m, 0, RACE_TESS)
		TB.set_card(m, 0, EMERGENCY_EVADE, 0)
		var att := TB.unit(m, 1, MAGE_FIRE, 0)
		TB.p1_battle(m)
		assert_str(TB.attack(m, att, u[0])).is_equal("")
		assert_bool(TB.pend_kind(m) == "trap_response").override_failure_message("locked=%s" % locked).is_equal(not locked)


# @cards 244
func test_warrior_refuses_setting_a_trap() -> void:
	var m := TB.make()
	_units(m, 0, [WARRIOR_WATER, WARRIOR_FIRE])
	TB.power(m, 0, RACE_TESS)
	m.players[0]["ap"] = 5
	var trap := TB.card(m, 0, TRAP_HOLE)
	assert_str(m.validate(0, {"t": "set", "uid": trap})).contains("cannot set or activate Traps")


# @cards 244
func test_beast_stops_unit_abilities_and_unit_triggered_effects() -> void:
	var m := TB.make()
	_units(m, 0, [BEAST_WATER, BEAST_FIRE])
	TB.power(m, 0, RACE_TESS)
	var drake := TB.unit(m, 1, FLEDGLING_DRAKE, 0)
	TB.to_turn2(m)
	m.players[1]["ap"] = 5
	assert_str(m.validate(1, {"t": "ability", "uid": drake, "idx": 0})).contains("cannot activate Unit Effects")
	var crab := TB.summon(m, 1, REAPER_CRAB, 1)
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()   # no On Summon offer
	assert_int(m.status_count(crab, "pierce")).is_equal(0)


# @cards 244
func test_monster_stops_both_players_tributing() -> void:
	var m := TB.make()
	var owl := TB.card(m, 1, OWLBEAR, "extra")
	_units(m, 1, [BEAST_WATER, DRAGON_PHYSICAL])
	assert_array(m.fusion_candidates(1, ["field"])).contains_exactly([owl])
	_units(m, 0, [MONSTER_WATER, MONSTER_FIRE])
	TB.power(m, 0, RACE_TESS)
	assert_array(m.fusion_candidates(1, ["field"])).is_empty()
	var null_u := TB.card(m, 0, CREEPING_NULL, "extra")
	assert_str(m._extra_timing_check(0, null_u)).contains("cannot Tribute Units")


# @cards 244
func test_god_takes_ten_damage_to_give_a_unit_ten_atk_once_per_turn() -> void:
	var m := TB.make()
	var u := _units(m, 0, [ZORATH, ZADUS])
	var pw := TB.power(m, 0, RACE_TESS)
	var god := _abil(m, pw, "God:")
	var before := m.atk_of(u[1])
	assert_str(TB.ability(m, pw, god)).is_equal("")
	assert_str(TB.choose_uids(m, [u[1]])).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(u[1])).is_equal(before + 10)
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_str(TB.ability(m, pw, god)).is_not_empty()


# @cards 244
func test_god_is_not_offered_without_two_god_units() -> void:
	var m := TB.make()
	_units(m, 0, [ZORATH, MAGE_FIRE])
	var pw := TB.power(m, 0, RACE_TESS)
	assert_str(m.validate(0, {"t": "ability", "uid": pw, "idx": _abil(m, pw, "God:")})).is_not_empty()


# ---------------------------------------------------------------- the bot

# @cards 236
func test_bot_uses_fire_for_lethal() -> void:
	var m := TB.make()
	_units(m, 0, [MAGE_FIRE, DRAGON_FIRE])
	var pw := TB.power(m, 0, TYPE_TESS)
	m.players[1]["hp"] = 6
	var bot := BotBrain.new(0, 3)
	var cmd := bot.decide(m)
	assert_dict(cmd).is_equal({"t": "ability", "uid": pw, "idx": _abil(m, pw, "Fire:")})


# @cards 236,244
func test_bot_values_a_tesseract_more_in_a_one_type_deck() -> void:
	var prof := BotSynergy.profile(TYPE_TESS)
	assert_bool(prof["wants"].has("mono_type")).is_true()
	assert_bool(BotSynergy.profile(RACE_TESS)["wants"].has("mono_race")).is_true()
	var mono := [TYPE_TESS]
	var mixed := [TYPE_TESS]
	for i in 12:
		mono.append([MAGE_FIRE, DRAGON_FIRE, WARRIOR_FIRE][i % 3])
		mixed.append([MAGE_FIRE, MAGE_WATER, MAGE_EARTH, MAGE_DARK][i % 4])
	var gain_mono := BotDeckScore.score(mono, [], {}) - BotDeckScore.score(mono.slice(1), [], {})
	var gain_mixed := BotDeckScore.score(mixed, [], {}) - BotDeckScore.score(mixed.slice(1), [], {})
	assert_float(gain_mono).is_greater(gain_mixed)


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
