extends GdUnitTestSuite
## Card database update of 18 Nov 2026 (rules/sources/RLDB Master - Card Database (2026-11-18).csv): the Gods
## become transformation-only 3-cost Units that cannot be Tributed or Sacrificed, each the form of a new Soul;
## Auric's Disciple; Mithral Dome becomes a Trap; and the changed cards of the sheet.

const MAGE := TB.FILLER            # Basic Mage (Water) 8/8
const FIRE_MAGE := 110
const PHYS_MAGE := 115
const EARTH_MAGE := 120
const DARK_MAGE := 125
const LIGHT_MAGE := 105
const LIGHTNING_MAGE := 130
const WARRIOR := 3                 # Basic Warrior (Water)
const SHEN := 21
const HERETIC := 201
const ZORATH := 22
const AURIC := 23
const NEVA := 161
const ZADUS := 203
const LEVIATHAN := 197
const GODS := [SHEN, HERETIC, ZORATH, AURIC, NEVA, ZADUS, LEVIATHAN]
const STORM_SOUL := 209
const BALANCE_SOUL := 204
const DESTRUCTION_SOUL := 205
const CREATION_SOUL := 206
const PROTECTION_SOUL := 208
const DISCIPLE := 207
const OCEAN_SOUL := 160
const HEAD := 158
const BODY := 159
const TAIL := 196
const DANTE := 36
const TAG_TEAM_S := 8
const ANGERED := 199
const BLOODLUST := 200
const KAYA := 170
const SANDWORM := 171
const CLIFF := 174
const THUNDERCLAP := 173
const NECROVAST := 64
const CHAINS := 90
const LARVA := 156
const SIPHONOPHORE := 157
const HEIST := 193
const LANTERN := 179
const NECRO := 188
const SOLOMON := 181
const ROMA := 96
const LOAK := 19
const MIMIC := 95
const MIRRORFLESH := 94
const ULTIMATE_DRAGON := 151
const MITHRAL_DOME := 192
const RULER_NO_MORE := 152         # Spell: destroy a Power
const TH_SPIKES := 195             # a Trap that never answers the events used here
const YAMATA := 183                # Spirit, cost 3
const ABYSS := 149                 # Power
const TACTICAL := 168              # Power, cost 1
const JAR := 92                    # Power


func _first(m: MatchEngine) -> void:
	m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Answers every pending choice with its first option (Skip for a Trap window or optional choice).
func _answer_all(m: MatchEngine, n: int = 10) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		_first(m)


## Answers first options until a Trap response prompt is pending (or nothing is).
func _until_trap(m: MatchEngine, n: int = 10) -> void:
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


## The Transform action through the real command (no AP top-up, unlike TB.ability).
func _transform(m: MatchEngine, uid: int) -> String:
	return m.submit(int(m.cards[uid]["ctl"]), {"t": "ability", "uid": uid, "idx": _transform_idx(m, uid)})


## Puts `n` filler cards into player p's Exhaust.
func _exhaust(m: MatchEngine, p: int, n: int) -> void:
	for i in n:
		TB.card(m, p, MAGE, "exhaust")


## Places Soul of Crashing Ocean with Head, Body and Tail for player 0 and transforms it into The Great
## Leviathan; resolves up to its first Trap prompt. Returns the Soul's uid.
func _leviathan(m: MatchEngine) -> int:
	TB.unit(m, 0, HEAD, 0)
	TB.unit(m, 0, BODY, 1)
	TB.unit(m, 0, TAIL, 2)
	var soul := TB.unit(m, 0, OCEAN_SOUL, 3)
	assert_str(_transform(m, soul)).is_equal("")
	_until_trap(m)
	return soul


# ------------------------------------------------------------ data

# @cards 21,201,22,23,161,203,197,209,204,205,206,208,207,192
func test_gods_are_transformation_only_units_of_the_new_souls() -> void:
	var chains := {STORM_SOUL: SHEN, BALANCE_SOUL: HERETIC, DESTRUCTION_SOUL: ZORATH, CREATION_SOUL: AURIC, PROTECTION_SOUL: NEVA}
	for soul in chains:
		assert_int(CardDB.transforms_into(soul)).override_failure_message(str(soul)).is_equal(chains[soul])
		assert_str(String(CardDB.get_def(soul)["category"])).is_equal("spirit")
		assert_bool(CardScripts.is_implemented(soul)).is_true()
	for god in GODS:
		assert_bool(CardDB.is_collectible(god)).override_failure_message(str(god)).is_false()
		assert_str(String(CardDB.get_def(god)["category"])).override_failure_message(str(god)).is_equal("unit")
		assert_bool(CardScripts.get_entry(god).get("flags", []).has("no_tribute")).override_failure_message(str(god)).is_true()
	assert_bool(CardScripts.is_implemented(DISCIPLE)).is_true()
	assert_bool(CardDB.is_collectible(DISCIPLE)).is_true()
	assert_str(String(CardDB.get_def(MITHRAL_DOME)["category"])).is_equal("trap")


# ------------------------------------------------------------ "cannot be Tributed or Sacrificed"

# @cards 21,201,22,23,161,203,197
func test_no_tribute_units_cannot_be_sacrificed() -> void:
	for god in GODS:
		var m := TB.make()
		var u := TB.unit(m, 0, god, 0)
		assert_str(m.sacrifice_check(0, u)).override_failure_message(str(god)).is_equal(MatchEngine.NO_TRIBUTE_SACRIFICE)
		assert_str(m.submit(0, {"t": "sacrifice", "uid": u})).is_equal(MatchEngine.NO_TRIBUTE_SACRIFICE)
		assert_array(m.sacrificable_units(0)).is_empty()
		assert_str(m.sacrifice_pick_check(0)).is_equal(MatchEngine.NO_TRIBUTE_SACRIFICE)
		assert_bool(m.on_field(u)).is_true()


# @cards 203,36
func test_no_tribute_unit_is_never_a_fusion_material() -> void:
	var m := TB.make()
	var dante := TB.card(m, 0, DANTE, "extra")                   # Warrior Unit + Fire Unit
	TB.unit(m, 0, WARRIOR, 0)
	var zadus := TB.unit(m, 0, ZADUS, 1)                         # a Fire unit, but no_tribute
	assert_array(m.fusion_candidates(0, ["field", "spent"])).is_empty()
	assert_bool(m._fusion_pool(0, ["field", "spent"]).has(zadus)).is_false()
	TB.unit(m, 0, FIRE_MAGE, 2)                                  # an ordinary Fire unit can be used
	assert_array(m.fusion_candidates(0, ["field"])).contains([dante])


# @cards 21,96
func test_no_tribute_unit_is_never_an_arcane_material() -> void:
	var m := TB.make()
	var roma := TB.card(m, 0, ROMA, "extra")
	var shen := TB.unit(m, 0, SHEN, 0)
	m.apply_status(shen, "rune", 3)
	assert_array(m._arcane_materials(0, roma)).is_empty()
	assert_array(m.arcane_tribute_targets(0, shen)).is_empty()
	var mage := TB.unit(m, 0, MAGE, 1)
	m.apply_status(mage, "rune", 1)
	assert_array(m._arcane_materials(0, roma)).contains_exactly([mage])


# @cards 22,183
func test_no_tribute_unit_in_spent_is_never_a_spirit_material() -> void:
	var m := TB.make()
	var yamata := TB.card(m, 0, YAMATA, "extra")                 # needs exactly 3
	var zorath := TB.card(m, 0, ZORATH, "spent")                 # a 3-cost Unit, but no_tribute
	assert_bool(m.spirit_materials(0).has(zorath)).is_false()
	assert_str(m.validate(0, {"t": "spirit", "uid": yamata})).is_not_empty()


# ------------------------------------------------------------ Gods

# @cards 21
func test_c021_shen_counts_both_players_exhaust_piles() -> void:
	var m := TB.make()
	var shen := TB.unit(m, 0, SHEN, 0)
	_exhaust(m, 0, 2)
	_exhaust(m, 1, 3)
	assert_int(m.atk_of(shen)).is_equal(20)                       # +4 per card (2026-11-24; was +6), 5 cards
	assert_int(m.def_of(shen)).is_equal(20)


# 2026-11-24: Shen has an On Summon again (1 Cleanse on itself; cards_db_update_2026_11_24_changed_test).
# @cards 201,22
func test_c021_gods_without_an_on_summon_get_no_eternal_or_cleanse() -> void:
	for god in [HERETIC, ZORATH]:
		var m := TB.make()
		var u := TB.special(m, 0, god, 0)
		_answer_all(m)
		assert_int(m.status_count(u, "eternal")).override_failure_message(str(god)).is_equal(0)
		assert_int(m.status_count(u, "cleanse")).override_failure_message(str(god)).is_equal(0)


# @cards 21
func test_c021_shen_still_weakens_the_opponents_summons() -> void:
	var m := TB.make()
	TB.unit(m, 1, SHEN, 0)
	var mage := TB.summon(m, 0, FIRE_MAGE, 0)
	_answer_all(m)
	var losses: Array = m.cards[mage]["mods"].filter(func(md): return int(md["atk"]) == -10)
	assert_int(losses.size()).is_equal(1)


# 2026-11-24: Auric's On Summon Cleanse is gone.
# @cards 23
func test_c023_auric_no_longer_cleanses_itself_on_summon() -> void:
	var m := TB.make()
	var u := TB.special(m, 0, AURIC, 0)
	_answer_all(m)
	assert_int(m.status_count(u, "cleanse")).is_equal(0)
	assert_int(m.status_count(u, "eternal")).is_equal(0)


# @cards 161
func test_c161_neva_gets_eternal_on_summon() -> void:
	var m := TB.make()
	var u := TB.special(m, 0, NEVA, 0)
	_answer_all(m)
	assert_int(m.status_count(u, "eternal")).is_equal(1)
	assert_int(m.status_count(u, "cleanse")).is_equal(0)


# @cards 203
func test_c203_zadus_drains_10_on_summon_and_costs_10_on_destruction() -> void:
	var m := TB.make()
	var z := TB.special(m, 0, ZADUS, 0)
	_answer_all(m)
	assert_int(int(m.players[1]["hp"])).is_equal(GameCore.START_HP - 10)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP + 10)
	TB.kill(m, z)
	_answer_all(m)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP)
	assert_int(int(m.players[1]["hp"])).is_equal(GameCore.START_HP - 10)   # no longer damages the opponent


# @cards 203
func test_c203_zadus_cleanses_a_unit_once_per_turn() -> void:
	var m := TB.make()
	var z := TB.unit(m, 0, ZADUS, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	assert_str(TB.ability(m, z, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [mage])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(mage, "cleanse")).is_equal(1)
	assert_str(TB.ability(m, z, 0)).is_not_empty()               # once per turn


# ------------------------------------------------------------ Souls and their Transformations

# @cards 209,204,205,206,208
func test_new_souls_give_adjacent_units_of_their_type_eternal_and_cleanse() -> void:
	var types := {STORM_SOUL: [LIGHTNING_MAGE, MAGE], BALANCE_SOUL: [PHYS_MAGE, MAGE], DESTRUCTION_SOUL: [DARK_MAGE, MAGE],
		CREATION_SOUL: [LIGHT_MAGE, MAGE], PROTECTION_SOUL: [EARTH_MAGE, MAGE]}
	for soul in types:
		var m := TB.make()
		var same := TB.unit(m, 0, types[soul][0], 1)
		var other := TB.unit(m, 0, types[soul][1], 3)
		TB.special(m, 0, soul, 0)
		_answer_all(m)
		assert_int(m.status_count(same, "eternal")).override_failure_message(str(soul)).is_equal(1)
		assert_int(m.status_count(same, "cleanse")).override_failure_message(str(soul)).is_equal(1)
		assert_int(m.status_count(other, "eternal")).override_failure_message(str(soul)).is_equal(0)


# @cards 209,21
func test_c209_storm_soul_transforms_at_5_cards_in_both_exhaust_piles() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, STORM_SOUL, 0)
	_exhaust(m, 0, 2)
	_exhaust(m, 1, 2)
	assert_str(_transform(m, soul)).is_not_empty()               # 4 cards
	_exhaust(m, 1, 1)
	assert_str(_transform(m, soul)).is_equal("")                  # 5 cards, combined
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(SHEN)


# @cards 204,201
func test_c204_balance_soul_pays_2_ap_to_transform() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, BALANCE_SOUL, 0)
	m.players[0]["ap"] = 1
	assert_str(_transform(m, soul)).is_not_empty()               # needs 2 AP
	m.players[0]["ap"] = 3
	assert_str(_transform(m, soul)).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(HERETIC)
	assert_int(int(m.players[0]["ap"])).is_equal(1)


# @cards 205,22
func test_c205_destruction_soul_paralyses_itself_and_exhausts_an_adjacent_dark_unit() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, DESTRUCTION_SOUL, 0)
	var far_dark := TB.unit(m, 0, DARK_MAGE, 2)                   # not adjacent to slot 0
	assert_str(_transform(m, soul)).is_not_empty()
	var dark := TB.unit(m, 0, DARK_MAGE, 1)
	var not_dark := TB.unit(m, 0, MAGE, 3)
	assert_str(_transform(m, soul)).is_equal("")
	var offered: Array = m.pending["options"].map(func(o): return int(o.get("uid", -1)))
	assert_bool(offered.has(dark)).is_true()
	assert_bool(offered.has(far_dark) or offered.has(not_dark)).is_false()
	assert_str(TB.choose_uids(m, [dark])).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(ZORATH)
	assert_str(String(m.cards[dark]["zone"])).is_equal("exhaust")
	assert_int(m.status_count(soul, "paralyse")).is_equal(1)


# @cards 205
func test_c205_destruction_soul_transform_can_be_cancelled_at_the_choice() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, DESTRUCTION_SOUL, 0)
	TB.unit(m, 0, DARK_MAGE, 1)
	assert_str(_transform(m, soul)).is_equal("")
	assert_str(m.submit(0, {"t": "cancel", "id": m.pending["id"]})).is_equal("")
	assert_int(int(m.cards[soul]["id"])).is_equal(DESTRUCTION_SOUL)
	assert_int(m.status_count(soul, "paralyse")).is_equal(0)


# @cards 206,207,23
func test_c206_creation_soul_needs_aurics_disciple_and_takes_8_damage() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, CREATION_SOUL, 0)
	assert_str(_transform(m, soul)).is_not_empty()
	var disciple := TB.unit(m, 0, DISCIPLE, 2)
	assert_str(_transform(m, soul)).is_equal("")
	assert_str(TB.choose_uids(m, [disciple])).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(AURIC)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP - 8)
	assert_str(String(m.cards[disciple]["zone"])).is_equal("exhaust")
	assert_int(m.status_count(soul, "cleanse")).is_equal(0)        # 2026-11-24: Auric has no On Summon any more


# @cards 208,161
func test_c208_protection_soul_transforms_when_the_opponent_has_3_more_units() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, PROTECTION_SOUL, 0)
	for s in 3:
		TB.unit(m, 1, MAGE, s)
	assert_str(_transform(m, soul)).is_not_empty()               # 3 vs 1: only 2 more
	TB.unit(m, 1, MAGE, 3)
	assert_str(_transform(m, soul)).is_equal("")                  # 4 vs 1
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(NEVA)
	assert_int(m.status_count(soul, "eternal")).is_equal(1)


# @cards 209
func test_soul_transform_is_refused_in_the_battle_phase() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 1, STORM_SOUL, 0)
	_exhaust(m, 0, 5)
	TB.p1_battle(m)
	assert_str(_transform(m, soul)).is_equal(MatchEngine.TRANSFORM_MAIN_ONLY)


# @cards 207
func test_c207_aurics_disciple_applies_4_medic_to_itself() -> void:
	var m := TB.make()
	var d := TB.unit(m, 0, DISCIPLE, 0)
	assert_str(TB.ability(m, d, 0)).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(d, "medic")).is_equal(4)
	assert_str(TB.ability(m, d, 0)).is_not_empty()


# ------------------------------------------------------------ other changed cards

# @cards 36
func test_c036_dante_heals_6_on_summon_and_burns_no_one() -> void:
	var m := TB.make()
	var other := TB.unit(m, 1, MAGE, 0)
	var dante := TB.special(m, 0, DANTE, 0)
	_answer_all(m)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP + 6)
	assert_int(m.status_count(other, "burn")).is_equal(0)
	assert_int(m.status_count(dante, "burn")).is_equal(0)


# @cards 36
func test_c036_dante_ability_applies_8_burn() -> void:
	var m := TB.make()
	var dante := TB.unit(m, 0, DANTE, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, dante, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_str(TB.choose(m, ["8 Burn"])).is_equal("")              # 8 since 2026-11-24
	_answer_all(m)
	assert_int(m.status_count(foe, "burn")).is_equal(8)


# @cards 8
func test_c008_tag_team_s_searches_a_power_at_1_ap_less() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE, 3)                                         # another unit in column 1
	var pw := TB.card(m, 0, TACTICAL, "draw")
	TB.summon(m, 0, TAG_TEAM_S, 0)
	assert_str(TB.choose(m, ["Tactical Arrangements"])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[pw]["zone"])).is_equal("hand")
	assert_int(m.current_cost(pw)).is_equal(0)


# @cards 8
func test_c008_tag_team_s_needs_a_unit_in_its_column() -> void:
	var m := TB.make()
	TB.card(m, 0, TACTICAL, "draw")
	TB.summon(m, 0, TAG_TEAM_S, 0)
	assert_str(TB.pend_kind(m)).is_not_equal("select")


# @cards 199
func test_c199_angered_komodo_gains_pierce_on_summon() -> void:
	var m := TB.make()
	var k := TB.special(m, 0, ANGERED, 0)
	_answer_all(m)
	assert_int(m.status_count(k, "pierce")).is_equal(1)
	var abs: Array = m.script_of(k).get("abilities", [])
	assert_int(abs.size()).is_equal(1)
	assert_bool(abs[0].get("transform", false)).is_true()         # the Pierce ability is gone


# @cards 200
func test_c200_bloodlust_komodo_gains_pierce_and_infiltrate_on_summon() -> void:
	var m := TB.make()
	var k := TB.special(m, 0, BLOODLUST, 0)
	_answer_all(m)
	assert_int(m.status_count(k, "pierce")).is_equal(1)
	assert_int(m.status_count(k, "infiltrate")).is_equal(1)
	assert_array(m.script_of(k).get("abilities", [])).is_empty()


# @cards 170
func test_c170_grandmother_kaya_takes_6_damage_to_recover_a_card() -> void:
	var m := TB.make()
	var kaya := TB.unit(m, 0, KAYA, 0)
	var c := TB.card(m, 0, MAGE, "spent")
	TB.kill(m, kaya)
	_answer_all(m)                                                 # Yes, then the card
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP - 6)
	assert_str(String(m.cards[c]["zone"])).is_equal("hand")
	assert_str(String(m.cards[kaya]["zone"])).is_equal("exhaust")


# @cards 171,174
func test_c171_sandworm_and_cliff_are_still_exhausted_when_destroyed() -> void:
	for id in [SANDWORM, CLIFF]:
		var m := TB.make()
		var u := TB.unit(m, 0, id, 0)
		assert_bool(CardScripts.get_entry(id).get("flags", []).has("exhaust_on_destroy")).is_false()
		TB.kill(m, u)
		_answer_all(m)
		assert_str(String(m.cards[u]["zone"])).override_failure_message(str(id)).is_equal("exhaust")


# @cards 173
func test_c173_thunderclap_paralyses_only_the_opponents_units() -> void:
	var m := TB.make()
	var tc := TB.unit(m, 0, THUNDERCLAP, 0)
	var mine := TB.unit(m, 0, MAGE, 1)
	var theirs := TB.unit(m, 1, MAGE, 0)
	TB.kill(m, tc)
	_answer_all(m)
	assert_int(m.status_count(theirs, "paralyse")).is_equal(1)
	assert_int(m.status_count(mine, "paralyse")).is_equal(0)
	assert_str(String(m.cards[tc]["zone"])).is_equal("exhaust")


# @cards 64
func test_c064_necrovast_gains_2_per_exhaust_card() -> void:
	var m := TB.make()
	var n := TB.unit(m, 0, NECROVAST, 0)
	_exhaust(m, 0, 3)
	assert_int(m.atk_of(n)).is_equal(14 + 6)                       # 14 ATK since 2026-11-24
	assert_int(m.def_of(n)).is_equal(12 + 6)


# @cards 64
func test_c064_necrovast_sacrificed_moves_a_card_from_exhaust_to_draw() -> void:
	var m := TB.make()
	var n := TB.unit(m, 0, NECROVAST, 0)
	var c := TB.card(m, 0, MAGE, "exhaust")
	assert_str(m.submit(0, {"t": "sacrifice", "uid": n})).is_equal("")
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[c]["zone"])).is_equal("draw")


# @cards 64
func test_c064_necrovast_has_no_on_destruction_any_more() -> void:
	var m := TB.make()
	var n := TB.unit(m, 0, NECROVAST, 0)
	var c := TB.card(m, 0, MAGE, "exhaust")
	TB.kill(m, n)
	assert_str(TB.pend_kind(m)).is_not_equal("select")
	_answer_all(m)
	assert_str(String(m.cards[c]["zone"])).is_equal("exhaust")


# @cards 198
func test_c198_muscle_blinds_itself_and_topples_a_unit_in_its_column() -> void:
	var m := TB.make()
	var mu := TB.special(m, 0, 198, 0)
	_answer_all(m)
	assert_int(m.status_count(mu, "blind")).is_equal(1)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, mu, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[foe]["stance"])).is_equal("def")


# @cards 90
func test_c090_chains_of_binding_costs_2_damage() -> void:
	var m := TB.make()
	var ch := TB.power(m, 0, CHAINS, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, ch, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "paralyse")).is_equal(1)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP - 2)


# @cards 157
func test_c157_siphonophore_gives_adjacent_units_atk_and_def_while_protected() -> void:
	var m := TB.make()
	TB.unit(m, 0, SIPHONOPHORE, 3)
	var side := TB.unit(m, 0, MAGE, 4)
	assert_int(m.def_of(side)).is_equal(8)                         # not protected yet
	TB.unit(m, 0, MAGE, 0)                                         # in front of it
	assert_int(m.atk_of(side)).is_equal(14)
	assert_int(m.def_of(side)).is_equal(14)


# @cards 156
func test_c156_larva_gives_its_protector_6_atk() -> void:
	var m := TB.make()
	TB.unit(m, 0, LARVA, 3)
	var front := TB.unit(m, 0, MAGE, 0)
	assert_int(m.atk_of(front)).is_equal(14)
	assert_int(m.def_of(front)).is_equal(8)


# @cards 193
func test_c193_a_great_heist_returns_the_power_at_the_end_of_the_turn() -> void:
	var m := TB.make()
	var pw := TB.power(m, 1, JAR, 1)
	TB.cast(m, 0, HEIST)
	_answer_all(m)
	assert_int(int(m.cards[pw]["ctl"])).is_equal(0)
	m.submit(0, {"t": "next_phase"})                               # turn 1: Recovery Phase
	m.submit(0, {"t": "next_phase"})                               # end of turn
	_answer_all(m)
	assert_int(int(m.cards[pw]["ctl"])).is_equal(1)
	assert_bool(m.power_cards(1).has(pw)).is_true()
	assert_int(int(m.cards[pw]["slot"])).is_equal(1)
	assert_bool(m.power_cards(0).has(pw)).is_false()


# @cards 179
func test_c179_tyrants_lantern_applies_4_burn() -> void:
	var m := TB.make()
	var mage := TB.unit(m, 0, MAGE, 0)
	TB.cast(m, 0, LANTERN)
	_answer_all(m)
	assert_int(m.status_count(mage, "burn")).is_equal(4)
	assert_int(m.atk_of(mage)).is_equal(12)


# @cards 188
func test_c188_necro_can_give_its_doubled_debuffs_to_its_own_unit() -> void:
	var m := TB.make()
	var necro := TB.unit(m, 0, NECRO, 0)
	var own := TB.unit(m, 0, MAGE, 1)
	m.apply_status(necro, "poison", 2)
	assert_str(TB.ability(m, necro, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [own])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(own, "poison")).is_equal(4)


# @cards 181
func test_c181_solomon_gains_1_ap_on_summon() -> void:
	var m := TB.make()
	var ap: int = m.players[0]["ap"]
	var sol := TB.special(m, 0, SOLOMON, 0)
	_answer_all(m)
	assert_int(int(m.players[0]["ap"])).is_equal(ap + 1)
	assert_int(m.status_count(sol, "pierce")).is_equal(0)


# 2026-11-24: +6 ATK (was +4); any unit of yours in its column (the one it protects here).
# @cards 181
func test_c181_solomon_exhausts_the_unit_it_protects_for_eternal_and_6_atk() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON, 0)
	var behind := TB.unit(m, 0, MAGE, 3)
	assert_str(TB.ability(m, sol, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [behind])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[behind]["zone"])).is_equal("exhaust")
	assert_int(m.status_count(sol, "eternal")).is_equal(1)
	assert_int(m.atk_of(sol)).is_equal(24 + 6)


# 2026-11-24 (owner): "Exhaust a Unit in this Column": one of yours in its column, the unit protecting it too.
# @cards 181
func test_c181_solomon_can_exhaust_the_unit_protecting_it() -> void:
	var m := TB.make()
	var front := TB.unit(m, 0, MAGE, 0)
	var sol := TB.unit(m, 0, SOLOMON, 3)
	assert_str(TB.ability(m, sol, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [front])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[front]["zone"])).is_equal("exhaust")


# @cards 181
func test_c181_solomon_destroyed_burns_its_controllers_units() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON, 0)
	var mine := TB.unit(m, 0, MAGE, 1)
	var theirs := TB.unit(m, 1, MAGE, 0)
	TB.kill(m, sol)
	_answer_all(m)
	assert_int(m.status_count(mine, "burn")).is_equal(12)          # 12 since 2026-11-24
	assert_int(m.status_count(theirs, "burn")).is_equal(0)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP)


## Places Roma for player p as if Arcane summoned with `runes` Runes, resolving its On Summon.
func _roma(m: MatchEngine, p: int, slot: int, runes: int) -> int:
	var uid := m._create_instance(ROMA, p)
	m.cards[uid]["zone"] = "limbo"
	m.place_unit(uid, p, slot, "atk")
	m.cards[uid]["summoned_turn"] = m.turn - 1
	m.cards[uid]["runes_used"] = runes
	m.emit("summoned", {"self": uid, "ctl": p, "player": p})
	m.run()
	return uid


# @cards 96
func test_c096_roma_sets_its_base_stats_from_runes() -> void:
	var m := TB.make()
	var roma := _roma(m, 0, 0, 2)
	assert_int(m.base_atk(roma)).is_equal(16)                      # +8 per Rune since 2026-11-24
	assert_int(m.base_def(roma)).is_equal(16)
	m.cards[roma]["mods"].append({"atk": 4, "def": 0, "until": "field", "src": "test"})
	assert_int(m.atk_of(roma)).is_equal(20)                        # a gain applies on top of the base


# @cards 96
func test_c096_roma_paralyses_itself_to_destroy_a_weaker_unit() -> void:
	var m := TB.make()
	var roma := _roma(m, 0, 0, 2)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, roma, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_bool(m.on_field(foe)).is_false()
	assert_int(m.status_count(roma, "paralyse")).is_equal(1)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP)


# @cards 19,95
func test_c019_loak_and_mimic_set_their_base_stats() -> void:
	for id in [LOAK, MIMIC]:
		var m := TB.make()
		var foe := TB.unit(m, 1, MAGE, 0, "atk", 14, 6)
		var u := TB.special(m, 0, id, 0)
		assert_str(TB.choose_uids(m, [foe])).is_equal("")
		_answer_all(m)
		assert_int(m.base_atk(u)).override_failure_message(str(id)).is_equal(14)
		assert_int(m.base_def(u)).override_failure_message(str(id)).is_equal(6)
		m.cards[u]["mods"].append({"atk": 4, "def": 4, "until": "field", "src": "test"})
		assert_int(m.atk_of(u)).override_failure_message(str(id)).is_equal(18)


# @cards 94,151
func test_c094_mirrorflesh_and_ultimate_dragon_set_their_base_stats() -> void:
	for id in [MIRRORFLESH, ULTIMATE_DRAGON]:
		var m := TB.make()
		var uid := m._create_instance(id, 0)
		m.cards[uid]["zone"] = "limbo"
		m.place_unit(uid, 0, 0, "atk")
		m.cards[uid]["fusion_mats"] = [{"atk": 8, "def": 6, "type": "Fire", "race": "Dragon"}, {"atk": 10, "def": 4, "type": "Fire", "race": "Dragon"}]
		m.emit("summoned", {"self": uid, "ctl": 0, "player": 0})
		m.run()
		_answer_all(m)
		assert_int(m.base_atk(uid)).override_failure_message(str(id)).is_equal(18)
		assert_int(m.base_def(uid)).override_failure_message(str(id)).is_equal(10)
		m.cards[uid]["mods"].append({"atk": -4, "def": 0, "until": "field", "src": "test"})
		assert_int(m.atk_of(uid)).override_failure_message(str(id)).is_equal(14)


# ------------------------------------------------------------ Mithral Dome (a Trap)

# @cards 192,152
func test_c192_mithral_dome_answers_an_effect_destroying_a_power() -> void:
	var m := TB.make()
	var dome := TB.set_card(m, 1, MITHRAL_DOME, 0)
	var pw := TB.power(m, 1, ABYSS, 0)
	TB.cast(m, 0, RULER_NO_MORE)
	assert_str(TB.choose_uids(m, [pw])).is_equal("")
	_until_trap(m)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_int(int(m.pending["player"])).is_equal(1)
	assert_str(TB.choose(m, ["Mithral Dome"])).is_equal("")
	_answer_all(m)
	assert_bool(m.on_field(pw)).is_true()
	assert_bool(m.on_field(dome)).is_false()
	assert_str(String(m.cards[dome]["zone"])).is_equal("spent")


# @cards 192,197,160
func test_c192_mithral_dome_saves_all_its_controllers_cards_from_leviathan() -> void:
	var m := TB.make()
	var dome := TB.set_card(m, 1, MITHRAL_DOME, 0)
	var trap := TB.set_card(m, 1, TH_SPIKES, 1)
	var pw := TB.power(m, 1, JAR, 0)
	var mine := TB.power(m, 0, TACTICAL, 0)
	var soul := _leviathan(m)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_str(TB.choose(m, ["Mithral Dome"])).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[soul]["id"])).is_equal(LEVIATHAN)
	assert_bool(m.on_field(trap)).is_true()                        # the Spell/Trap destroy op
	assert_bool(m.on_field(pw)).is_true()                          # and the Power destroy op: one effect
	assert_bool(m.on_field(dome)).is_false()
	assert_bool(m.on_field(mine)).is_false()                       # only its controller's cards are saved


# @cards 192,197
func test_c192_declining_mithral_dome_lets_leviathan_destroy_everything() -> void:
	var m := TB.make()
	var dome := TB.set_card(m, 1, MITHRAL_DOME, 0)
	var pw := TB.power(m, 1, JAR, 0)
	_leviathan(m)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_str(TB.choose(m, [EffectEngine.TRAP_SKIP])).is_equal("")
	_answer_all(m)
	assert_bool(m.on_field(pw)).is_false()
	assert_bool(m.on_field(dome)).is_false()


# @cards 192,197
func test_c192_mithral_dome_is_not_offered_to_save_only_itself() -> void:
	var m := TB.make()
	var dome := TB.set_card(m, 1, MITHRAL_DOME, 0)
	_leviathan(m)
	assert_str(TB.pend_kind(m)).is_not_equal("trap_response")
	_answer_all(m)
	assert_bool(m.on_field(dome)).is_false()


# @cards 192
func test_c192_mithral_dome_no_longer_replaces_a_destruction_by_itself() -> void:
	var m := TB.make()
	var dome := TB.set_card(m, 0, MITHRAL_DOME, 0)
	var trap := TB.set_card(m, 0, TH_SPIKES, 1)
	assert_bool(m.destroy(trap, "effect", -1, 1)).is_true()
	assert_bool(m.on_field(dome)).is_true()


# @cards 192,197
func test_c192_the_bot_uses_mithral_dome_against_leviathan() -> void:
	var m := TB.make()
	TB.set_card(m, 1, MITHRAL_DOME, 0)
	TB.set_card(m, 1, TH_SPIKES, 1)
	TB.power(m, 1, JAR, 0)
	TB.power(m, 1, ABYSS, 1)
	_leviathan(m)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	var bot := BotBrain.new(1, 3)
	var cmd := bot.choose(m, 0)
	var label := String(m.pending["options"][int(cmd["indices"][0])]["label"])
	assert_str(label).contains("Mithral Dome")
