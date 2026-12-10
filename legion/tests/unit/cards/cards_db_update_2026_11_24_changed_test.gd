extends GdUnitTestSuite
## Card database update of 24 Nov 2026 (rules/sources/RLDB Master - Card Database (2026-11-24).csv): the CHANGED
## existing cards. The tribute bonuses become optional, targeted and also on Sacrifice; the Souls bless ONE chosen
## adjacent unit; Divine Serpent Head and Tail swap effects; Solomon, the Tyrannical exhausts one of your units in its
## column; Akiramari and Bahatia get new materials; and many effects become optional ("You can").

const MAGE := TB.FILLER            # Basic Mage (Water) 8/8
const DRAGON_W := 2                # Basic Dragon (Water)
const WARRIOR := 3                 # Basic Warrior (Water)
const FIRE_MAGE := 110
const PHYS_MAGE := 115
const EARTH_MAGE := 120
const DARK_MAGE := 125
const LIGHT_MAGE := 105
const LIGHTNING_MAGE := 130

const AVATAR := 14
const DA_MAGE := 15
const SHEN := 21
const ZORATH := 22
const AURIC := 23
const TAG_C := 26
const SWEEPER := 29
const ACCIO := 30
const SILVER_COSMIC := 31
const FROST_WYVERN := 32
const DRAGON_CAVE := 34
const BATTLE_KOMODO := 35
const DANTE := 36
const SOLOMON_CAPTAIN := 37
const GORD := 39
const TAG_F := 9
const TAG_W := 10
const TAG_J := 11
const HERO_APPEARS := 52
const STRENGTH_IN_UNITY := 54
const RAZEON := 56
const ROTMAW := 60
const NULL_ROMA := 65
const VOID_BASILISK := 67
const MAGENTRIC := 69
const FAERIE_FLIGHT := 71
const WUKONG := 72
const MANS_BEST_FRIEND := 73
const SPARKY := 74
const TRAVELWARDEN := 75
const RADABLAST := 77
const ABRAXUS := 78
const AKAKAIJU := 79
const RUNE_STONE := 83             # Spell: apply 1 Rune to a unit
const WINGS := 80                  # Spell: 1 Nimble to every unit
const FUSION_CEREMONY := 82
const ASSASSINATE := 84
const MIRRORFLESH := 94
const MIMIC := 95
const ROMA := 96
const FLAME_ARBRIN := 98
const ANDURAS := 99
const WAANG := 102
const EQUALISER := 136
const BAHATIA := 141
const GOJIRUN := 142
const STONE_GUARDIAN := 144
const AKIRAMARI := 146
const DEMENTED := 147
const MUMEN := 150
const HEAD := 158
const BODY := 159
const OCEAN_SOUL := 160
const SECRET_VENOM := 164
const BOOM := 175
const TRITU := 176
const SOLOMON_TYRANT := 181
const SNOW_TIGER := 190
const TAIL := 196
const HERETIC := 201
const BASTION_WYRM := 93
const JAR := 92                    # a Power
const EMERGENCY_EVADE := 50        # a Trap (set, never answering the events used here)


func _first(m: MatchEngine) -> void:
	m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Answers every pending choice with its first option (Skip for a Trap window or an optional choice).
func _answer_all(m: MatchEngine, n: int = 10) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		_first(m)


## Index of the ability labelled `label` of unit `uid` (-1 when it has none).
func _abil(m: MatchEngine, uid: int, label: String) -> int:
	var abs: Array = m.script_of(uid).get("abilities", [])
	for i in abs.size():
		if String(abs[i]["label"]) == label:
			return i
	return -1


## Puts Fusion unit `id` on the Field for player p as a Fusion Summon whose Tributes were `mats` (their stats as
## tributed), and resolves its On Summon.
func _fusion_landed(m: MatchEngine, p: int, id: int, slot: int, mats: Array) -> int:
	var uid := m._create_instance(id, p)
	m.cards[uid]["zone"] = "limbo"
	m.place_unit(uid, p, slot, "atk")
	m.cards[uid]["fusion_mats"] = mats
	m.emit("summoned", {"self": uid, "ctl": p, "player": p})
	m.run()
	return uid


## Moves unit `uid` to `slot` through the engine's zone-move op (Nimble move, Wukong) and resolves.
func _move(m: MatchEngine, uid: int, slot: int) -> void:
	m.push_frame(m.make_frame(uid, int(m.cards[uid]["ctl"]), [{"op": "move_slot", "target": uid, "slot": slot}], "move"))
	m.run()


# ------------------------------------------------------------ Sacrificed or Tributed: you can apply X to a Unit

# @cards 74,15,77,69,14,31
func test_tribute_bonuses_are_triggers_not_automatic() -> void:
	for id in [SPARKY, DA_MAGE, RADABLAST, MAGENTRIC, AVATAR, SILVER_COSMIC]:
		var e := CardScripts.get_entry(id)
		assert_bool(e.has("tribute_bonus")).override_failure_message(str(id)).is_false()
		var whens: Array = e.get("on", []).map(func(t): return String(t["when"]))
		assert_bool(whens.has("tribute_or_sacrifice")).override_failure_message(str(id)).is_true()


# @cards 74
func test_c074_sparky_sacrificed_can_apply_a_rune_to_any_unit() -> void:
	var m := TB.make()
	var sparky := TB.unit(m, 0, SPARKY, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(m.submit(0, {"t": "sacrifice", "uid": sparky})).is_equal("")
	assert_bool(CF.offered(m).has(foe)).is_true()
	assert_bool(CF.labels(m).has("Skip")).is_true()                # optional
	TB.choose_uids(m, [foe])
	_answer_all(m)
	assert_int(m.status_count(foe, "rune")).is_equal(1)
	assert_int(m.status_count(foe, "infiltrate")).is_equal(0)


# @cards 74
func test_c074_sparky_sacrificed_rune_can_be_skipped() -> void:
	var m := TB.make()
	var sparky := TB.unit(m, 0, SPARKY, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	m.submit(0, {"t": "sacrifice", "uid": sparky})
	assert_str(CF.decline(m)).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(mage, "rune")).is_equal(0)


# @cards 15,93
func test_c015_da_mage_tributed_for_a_fusion_can_pierce_the_fusion_unit() -> void:
	var m := TB.make()
	var da := TB.unit(m, 0, DA_MAGE, 0)                            # 20 ATK: "Unit with 20 or more ATK or DEF"
	var phys := TB.unit(m, 0, PHYS_MAGE, 1)                        # Physical
	var other := TB.unit(m, 0, MAGE, 2)
	var wyrm := TB.card(m, 0, BASTION_WYRM, "extra")
	TB.cast(m, 0, FUSION_CEREMONY)
	TB.choose_uids(m, [wyrm])
	TB.choose_uids(m, [da])
	TB.choose_uids(m, [phys])
	CF.place(m, "Front row, column 1")
	assert_str(CF.zone(m, wyrm)).is_equal("unit")
	# Da Mage's "you can apply 1 Pierce to a Unit": the Fusion unit just summoned or any other.
	assert_bool(CF.offered(m).has(wyrm)).is_true()
	assert_bool(CF.offered(m).has(other)).is_true()
	TB.choose_uids(m, [wyrm])
	_answer_all(m)
	assert_int(m.status_count(wyrm, "pierce")).is_equal(1)


# @cards 15
func test_c015_da_mage_gains_no_rune_from_a_spell_or_since_9_dec_a_trap() -> void:
	var m := TB.make()
	var da := TB.unit(m, 0, DA_MAGE, 0)
	TB.cast(m, 0, WINGS)
	_answer_all(m)
	assert_int(m.status_count(da, "rune")).is_equal(0)
	m.emit("trap_activated", {"player": 1, "card": -1})
	m.run()
	assert_int(m.status_count(da, "rune")).is_equal(0)          # 9 Dec batch 4 sheet: the Trap trigger is gone too


# @cards 77
func test_c077_radablast_gains_a_rune_when_a_spell_is_activated_not_a_trap() -> void:
	var m := TB.make()
	var rb := TB.unit(m, 0, RADABLAST, 0)
	m.emit("trap_activated", {"player": 1, "card": -1})
	m.run()
	assert_int(m.status_count(rb, "rune")).is_equal(0)
	TB.cast(m, 0, WINGS)
	_answer_all(m)
	assert_int(m.status_count(rb, "rune")).is_equal(1)


# @cards 77
func test_c077_radablast_sacrificed_can_apply_infiltrate() -> void:
	var m := TB.make()
	var rb := TB.unit(m, 0, RADABLAST, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	m.submit(0, {"t": "sacrifice", "uid": rb})
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "infiltrate")).is_equal(1)


# @cards 69
func test_c069_magentric_sacrificed_can_apply_cleanse() -> void:
	var m := TB.make()
	var mg := TB.unit(m, 0, MAGENTRIC, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	m.submit(0, {"t": "sacrifice", "uid": mg})
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "cleanse")).is_equal(1)


# @cards 14
func test_c014_avatar_has_no_on_summon_and_sacrificed_can_apply_eternal() -> void:
	var m := TB.make()
	TB.unit(m, 1, MAGE, 0)
	var av := TB.special(m, 0, AVATAR, 0)
	assert_bool(m.pending.is_empty()).is_true()                     # its Debilitate On Summon is gone
	var mage := TB.unit(m, 0, MAGE, 1)
	m.cards[av]["summoned_turn"] = m.turn - 1
	m.submit(0, {"t": "sacrifice", "uid": av})
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "eternal")).is_equal(1)


# @cards 31
func test_c031_silver_cosmic_dragon_fusion_ability_and_eternal_when_sacrificed() -> void:
	var m := TB.make()
	var sc := TB.special(m, 0, SILVER_COSMIC, 0)
	assert_int(m.status_count(sc, "pierce")).is_equal(0)            # no On Summon Pierce
	assert_int(_abil(m, sc, "Fusion Summon (Field)")).is_equal(0)
	var mage := TB.unit(m, 0, MAGE, 1)
	m.cards[sc]["summoned_turn"] = m.turn - 1
	m.submit(0, {"t": "sacrifice", "uid": sc})
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "eternal")).is_equal(1)
	assert_int(m.status_count(mage, "medic")).is_equal(0)           # no On Destruction Medic


# ------------------------------------------------------------ Souls: ONE adjacent unit of their Type

# @cards 160,202,204,205,206,208,209
func test_souls_bless_only_one_chosen_adjacent_unit_of_their_type() -> void:
	var types := {OCEAN_SOUL: MAGE, 202: FIRE_MAGE, 204: PHYS_MAGE, 205: DARK_MAGE, 206: LIGHT_MAGE, 208: EARTH_MAGE, 209: LIGHTNING_MAGE}
	for soul in types:
		var m := TB.make()
		var a := TB.unit(m, 0, types[soul], 0)
		var b := TB.unit(m, 0, types[soul], 2)
		TB.special(m, 0, soul, 1)
		assert_array(CF.offered(m)).override_failure_message(str(soul)).contains_exactly_in_any_order([a, b])
		assert_bool(CF.labels(m).has("Skip")).override_failure_message(str(soul)).is_false()   # mandatory
		TB.choose_uids(m, [b])
		_answer_all(m)
		assert_int(m.status_count(b, "eternal")).override_failure_message(str(soul)).is_equal(1)
		assert_int(m.status_count(b, "cleanse")).override_failure_message(str(soul)).is_equal(1)
		assert_int(m.status_count(a, "eternal")).override_failure_message(str(soul)).is_equal(0)
		assert_int(m.status_count(a, "cleanse")).override_failure_message(str(soul)).is_equal(0)


# @cards 208
func test_c208_soul_without_an_adjacent_unit_of_its_type_asks_nothing() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE, 0)                                         # Water, not Earth
	TB.special(m, 0, 208, 1)
	assert_bool(m.pending.is_empty()).is_true()
	assert_bool(TB.log_text(m).contains("no legal target")).is_false()


# ------------------------------------------------------------ Units

# @cards 99
func test_c099_anduras_spent_to_draw_is_optional() -> void:
	var m := TB.make()
	var s := TB.card(m, 0, MAGE, "spent")
	TB.special(m, 0, ANDURAS, 0)
	assert_str(CF.decline(m)).is_equal("")
	assert_str(CF.zone(m, s)).is_equal("spent")


# @cards 150
func test_c150_mumens_bounty_can_put_a_draw_card_on_top_of_draw() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, FROST_WYVERN, "draw")
	m.players[0]["draw"].erase(c)
	m.players[0]["draw"].insert(0, c)                               # the bottom of Draw
	TB.special(m, 0, MUMEN, 0)
	assert_bool(CF.labels(m).has("Skip")).is_true()
	TB.choose_uids(m, [c])
	_answer_all(m)
	assert_int(int(m.players[0]["draw"].back())).is_equal(c)        # top of Draw = end of the array


# @cards 73
func test_c073_mans_best_friend_reveals_a_spell_trap_in_its_column() -> void:
	var m := TB.make()
	var here := TB.set_card(m, 1, EMERGENCY_EVADE, 0)
	var there := TB.set_card(m, 1, EMERGENCY_EVADE, 2)
	TB.special(m, 0, MANS_BEST_FRIEND, 0)
	assert_array(CF.offered(m)).contains_exactly([here])
	assert_bool(CF.labels(m).has("Skip")).is_true()
	TB.choose_uids(m, [here])
	_answer_all(m)
	assert_bool(m.is_revealed(here)).is_true()
	assert_str(CF.zone(m, here)).is_equal("backrow")
	assert_bool(m.is_revealed(there)).is_false()


# @cards 29
func test_c029_sweeper_destroys_a_revealed_spell() -> void:
	var m := TB.make()
	var sw := TB.unit(m, 0, SWEEPER, 0)
	var spell := TB.set_card(m, 1, RUNE_STONE, 1)
	m.cards[spell]["revealed"] = true
	assert_str(TB.ability(m, sw, _abil(m, sw, "Lose 1 AP: destroy a Revealed Spell or Trap"))).is_equal("")
	TB.choose_uids(m, [spell])
	_answer_all(m)
	assert_str(CF.zone(m, spell)).is_equal("spent")


# @cards 26
func test_c026_tag_team_c_has_no_on_destruction() -> void:
	var m := TB.make()
	var c := TB.unit(m, 0, TAG_C, 0)
	var own := TB.set_card(m, 0, EMERGENCY_EVADE, 1)
	TB.kill(m, c)
	_answer_all(m)
	assert_str(CF.zone(m, own)).is_equal("backrow")


# @cards 9,10,11
# 2026-12-08 sheet: F applies 1 Paralyse and J 1 Curse (W keeps Debilitate).
func test_tag_teams_f_j_w_apply_their_status_in_their_column_and_have_no_on_destruction() -> void:
	var status := {TAG_F: "paralyse", TAG_W: "debilitate", TAG_J: "curse"}
	for id in [TAG_F, TAG_W, TAG_J]:
		var m := TB.make()
		var tt := TB.unit(m, 0, id, 0)
		var foe := TB.unit(m, 1, MAGE, 0)                            # column 1
		var far := TB.unit(m, 1, MAGE, 1)
		var cheap := TB.unit(m, 0, MAGE, 3)                          # 1 cost, in its column
		var st := TB.set_card(m, 1, EMERGENCY_EVADE, 0)
		var pw := TB.power(m, 1, JAR)
		var i := _abil(m, tt, "Apply 1 %s to a unit in this column" % String(status[id]).capitalize())
		assert_int(i).override_failure_message(str(id)).is_greater_equal(0)
		assert_str(TB.ability(m, tt, i)).is_equal("")
		assert_bool(CF.offered(m).has(far)).override_failure_message(str(id)).is_false()
		TB.choose_uids(m, [foe])
		_answer_all(m)
		assert_int(m.status_count(foe, status[id])).override_failure_message(str(id)).is_equal(1)
		assert_str(TB.ability(m, tt, i)).is_not_empty()             # once per turn
		TB.kill(m, tt)
		_answer_all(m)
		assert_bool(m.on_field(cheap)).override_failure_message(str(id)).is_true()
		assert_bool(m.on_field(st)).override_failure_message(str(id)).is_true()
		assert_bool(m.on_field(pw)).override_failure_message(str(id)).is_true()


# @cards 39
func test_c039_gord_survives_battle_with_22_atk_but_not_20() -> void:
	var m := TB.make()
	var g := TB.unit(m, 0, GORD, 0)
	assert_bool(m.destroy(g, "battle", -1, 1, {"atk": 22, "type": ""})).is_false()
	assert_bool(m.on_field(g)).is_true()
	assert_str(m._battle_survives(g, {"atk": 22, "type": ""})).is_not_empty()
	assert_str(m._battle_survives(g, {"atk": 21, "type": ""})).is_empty()
	assert_bool(m.destroy(g, "battle", -1, 1, {"atk": 20, "type": ""})).is_true()


# @cards 35
func test_c035_battle_komodo_has_no_on_summon_pierce() -> void:
	var m := TB.make()
	var k := TB.special(m, 0, BATTLE_KOMODO, 0)
	assert_int(m.status_count(k, "pierce")).is_equal(0)


# @cards 67
# 2026-12-08 sheet: 1 Debilitate (was 2).
func test_c067_void_basilisk_applies_1_debilitate_in_its_column() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE, 0)
	TB.special(m, 0, VOID_BASILISK, 0)
	TB.choose_uids(m, [foe])
	_answer_all(m)
	assert_int(m.status_count(foe, "debilitate")).is_equal(1)
	assert_int(m.status_count(foe, "paralyse")).is_equal(0)


# @cards 34
func test_c034_dragon_of_the_cave_gains_10_def_only_while_protecting() -> void:
	var m := TB.make()
	var dc := TB.unit(m, 0, DRAGON_CAVE, 0)
	var side := TB.unit(m, 0, MAGE, 1)
	assert_int(m.def_of(dc)).is_equal(8)
	assert_int(m.def_of(side)).is_equal(6)                          # no adjacent DEF any more
	TB.unit(m, 0, MAGE, 3)                                         # behind it: it is Protecting
	assert_int(m.def_of(dc)).is_equal(18)


# @cards 30
func test_c030_accio_applies_retain_to_a_hand_unit_without_a_draw_cost() -> void:
	var m := TB.make()
	var h := TB.card(m, 0, MAGE)
	var draw_before: int = m.players[0]["draw"].size()
	TB.special(m, 0, ACCIO, 0)
	assert_bool(CF.labels(m).has("Skip")).is_true()
	TB.choose_uids(m, [h])
	_answer_all(m)
	assert_int(m.status_count(h, "retain")).is_equal(1)
	assert_int(m.players[0]["draw"].size()).is_equal(draw_before)


# @cards 71
func test_c071_faerie_flight_gets_4_medic_when_any_unit_moves() -> void:
	var m := TB.make()
	var ff := TB.unit(m, 0, FAERIE_FLIGHT, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	_move(m, foe, 3)
	_answer_all(m)
	assert_int(m.status_count(ff, "medic")).is_equal(4)


# @cards 75
func test_c075_travelwarden_gets_a_rune_when_an_opponents_unit_moves() -> void:
	var m := TB.make()
	var tw := TB.unit(m, 0, TRAVELWARDEN, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	_move(m, foe, 3)
	_answer_all(m)
	assert_int(m.status_count(tw, "rune")).is_equal(1)


# @cards 158
func test_c158_serpent_head_makes_an_opponents_unit_permanently_lose_4_atk() -> void:
	var m := TB.make()
	var head := TB.unit(m, 0, HEAD, 0)
	var mine := TB.unit(m, 0, MAGE, 1)
	var foe := TB.unit(m, 1, MAGE, 2)
	assert_str(TB.ability(m, head, 0)).is_equal("")
	assert_bool(CF.offered(m).has(mine)).is_false()
	TB.choose_uids(m, [foe])
	_answer_all(m)
	assert_int(m.atk_of(foe)).is_equal(4)
	assert_str(String(m.cards[foe]["mods"][0]["until"])).is_equal("field")   # permanent


# @cards 196
func test_c196_serpent_tail_paralyses_a_unit_in_its_column() -> void:
	var m := TB.make()
	var tail := TB.unit(m, 0, TAIL, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	var far := TB.unit(m, 1, MAGE, 1)
	assert_str(TB.ability(m, tail, 0)).is_equal("")
	assert_bool(CF.offered(m).has(far)).is_false()
	TB.choose_uids(m, [foe])
	_answer_all(m)
	assert_int(m.status_count(foe, "paralyse")).is_equal(1)


# @cards 159
func test_c159_serpent_body_gives_adjacent_units_6_def() -> void:
	var m := TB.make()
	TB.unit(m, 0, BODY, 0)
	var side := TB.unit(m, 0, MAGE, 1)
	assert_int(m.def_of(side)).is_equal(12)


# @cards 102
func test_c102_waang_can_debilitate_a_unit_of_its_type() -> void:
	var m := TB.make()
	var w := TB.unit(m, 0, WAANG, 0)                                # Water
	var foe := TB.unit(m, 1, MAGE, 0)                               # Water
	var i := _abil(m, w, "Apply 1 Curse or 1 Debilitate to a unit with the same Type")
	assert_str(TB.ability(m, w, i)).is_equal("")
	TB.choose_uids(m, [foe])
	assert_str(TB.choose(m, ["1 Debilitate"])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "debilitate")).is_equal(1)
	assert_int(m.status_count(foe, "curse")).is_equal(0)


# @cards 32
func test_c032_frost_wyvern_power_destruction_is_optional() -> void:
	var m := TB.make()
	var pw := TB.power(m, 1, JAR)
	TB.special(m, 0, FROST_WYVERN, 0)
	assert_str(CF.decline(m)).is_equal("")
	_answer_all(m)
	assert_bool(m.on_field(pw)).is_true()


# @cards 176
func test_c176_tritu_gains_the_combined_stats_of_adjacent_water_units() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE, 0)                                         # Water 8/8
	TB.unit(m, 0, WARRIOR, 2)                                      # Water 8/8
	TB.unit(m, 0, FIRE_MAGE, 4)                                    # Fire: not counted
	var tritu := TB.special(m, 0, TRITU, 1)
	_answer_all(m)
	assert_int(m.atk_of(tritu)).is_equal(16)
	assert_int(m.def_of(tritu)).is_equal(12)
	assert_int(m.base_atk(tritu)).is_equal(0)                        # a gain, not a new Base


# @cards 78
func test_c078_abraxus_medic_on_summon_and_debilitate_with_poison() -> void:
	var m := TB.make()
	var ab := TB.special(m, 0, ABRAXUS, 0)
	assert_int(m.status_count(ab, "medic")).is_equal(5)
	assert_int(m.status_count(ab, "cleanse")).is_equal(0)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, ab, 0)).is_equal("")
	TB.choose_uids(m, [foe])
	_answer_all(m)
	assert_int(m.status_count(foe, "debilitate")).is_equal(1)
	assert_int(m.status_count(foe, "poison")).is_equal(4)


# @cards 72
func test_c072_wukong_no_longer_moves_and_gives_nimble_at_the_start_of_turn() -> void:
	var m := TB.make()
	var wk := TB.unit(m, 0, WUKONG, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	CF.end_turn(m)                                                 # player 0's turn ends
	_answer_all(m)
	assert_int(int(m.cards[wk]["slot"])).is_equal(0)               # did not move
	CF.end_turn(m)                                                 # player 1's turn ends; player 0 starts
	assert_bool(CF.offered(m).has(mage)).is_true()
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "nimble")).is_equal(1)
	assert_int(int(m.cards[wk]["slot"])).is_equal(0)


# @cards 79
# 2026-12-08 sheet: On Summon "You can apply 1 Infiltrate to a Unit." (any unit; was a Stance change in its column).
func test_c079_akakaiju_can_apply_infiltrate_to_any_unit() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE, 0)
	var far := TB.unit(m, 1, MAGE, 1)
	var ak := TB.special(m, 0, AKAKAIJU, 0)
	assert_array(CF.offered(m)).contains_exactly_in_any_order([foe, far, ak])
	assert_bool(CF.labels(m).has("Skip")).is_true()
	TB.choose_uids(m, [far])
	_answer_all(m)
	assert_int(m.status_count(far, "infiltrate")).is_equal(1)
	assert_str(String(m.cards[foe]["stance"])).is_equal("atk")
	assert_str(String(m.cards[far]["stance"])).is_equal("atk")


# @cards 79
func test_c079_akakaiju_adds_a_spell_from_spent_or_draw() -> void:
	var m := TB.make()
	var ak := TB.unit(m, 0, AKAKAIJU, 0)
	var sp := TB.card(m, 0, RUNE_STONE, "spent")
	var unit_card := TB.card(m, 0, MAGE, "spent")
	assert_str(TB.ability(m, ak, 0)).is_equal("")
	assert_bool(CF.offered(m).has(unit_card)).is_false()
	TB.choose_uids(m, [sp])
	_answer_all(m)
	assert_str(CF.zone(m, sp)).is_equal("hand")
	TB.kill(m, ak)
	assert_bool(m.pending.is_empty()).is_true()                     # no On Destruction


# @cards 37
func test_c037_solomon_captain_gets_1_pierce_and_10_atk_while_protecting() -> void:
	var m := TB.make()
	var sol := TB.special(m, 0, SOLOMON_CAPTAIN, 0)
	assert_int(m.status_count(sol, "pierce")).is_equal(1)
	var base := m.atk_of(sol)
	TB.unit(m, 0, MAGE, 3)
	assert_int(m.atk_of(sol)).is_equal(base + 10)


# @cards 181
# 2026-12-08 sheet: one of your Adjacent Units (was one in its column).
func test_c181_solomon_exhausts_one_of_your_adjacent_units() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON_TYRANT, 3)                     # back row: protected, not Protecting
	var front := TB.unit(m, 0, MAGE, 0)                             # adjacent (in front)
	var other := TB.unit(m, 0, MAGE, 1)                             # adjacent (diagonal)
	var far := TB.unit(m, 0, MAGE, 2)                               # not adjacent
	var foe := TB.unit(m, 1, MAGE, 0)
	var base := m.atk_of(sol)
	assert_str(TB.ability(m, sol, 0)).is_equal("")
	assert_array(CF.offered(m)).contains_exactly_in_any_order([front, other])
	TB.choose_uids(m, [front])
	_answer_all(m)
	assert_str(CF.zone(m, front)).is_equal("exhaust")
	assert_int(m.status_count(sol, "eternal")).is_equal(0)          # 2026-12-07c: no Eternal (was 1)
	assert_int(m.atk_of(sol)).is_equal(base + 4)                    # 2026-12-07c: +4 (was +6)
	assert_bool(m.on_field(other) and m.on_field(far) and m.on_field(foe)).is_true()
	assert_str(TB.ability(m, sol, 0)).is_not_empty()               # once per turn


# @cards 181
# 2026-12-08 sheet: needs an Adjacent unit of yours (the opponent's and a non-adjacent one do not count).
func test_c181_solomon_needs_an_adjacent_unit_of_yours() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON_TYRANT, 0)
	TB.unit(m, 1, MAGE, 0)
	TB.unit(m, 0, MAGE, 2)
	assert_str(TB.ability(m, sol, 0)).is_not_empty()


# @cards 181
func test_c181_solomon_destroyed_applies_12_burn_to_your_units() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON_TYRANT, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	TB.kill(m, sol)
	_answer_all(m)
	assert_int(m.status_count(mage, "burn")).is_equal(12)


# @cards 36
func test_c036_dante_ability_applies_8_burn() -> void:
	var m := TB.make()
	var d := TB.unit(m, 0, DANTE, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, d, 0)).is_equal("")
	TB.choose_uids(m, [foe])
	TB.choose(m, ["8 Burn"])
	_answer_all(m)
	assert_int(m.status_count(foe, "burn")).is_equal(8)


# @cards 144
func test_c144_stone_guardian_searches_an_earth_unit_and_cleanses_on_destruction() -> void:
	var m := TB.make()
	var sg := TB.unit(m, 0, STONE_GUARDIAN, 0)
	var earth := TB.card(m, 0, EARTH_MAGE, "draw")
	var water := TB.card(m, 0, MAGE, "spent")
	assert_str(TB.ability(m, sg, 0)).is_equal("")
	assert_bool(CF.offered(m).has(water)).is_false()
	TB.choose_uids(m, [earth])
	_answer_all(m)
	assert_str(CF.zone(m, earth)).is_equal("hand")
	var mage := TB.unit(m, 0, MAGE, 1)
	TB.kill(m, sg)
	assert_bool(CF.labels(m).has("Skip")).is_true()
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "cleanse")).is_equal(1)


# @cards 144
func test_c144_stone_guardian_has_no_lightning_immunity_or_on_summon() -> void:
	var m := TB.make()
	var sg := TB.special(m, 0, STONE_GUARDIAN, 0)
	assert_bool(m.pending.is_empty()).is_true()
	assert_bool(m.destroy(sg, "battle", -1, 1, {"atk": 40, "type": "Lightning"})).is_true()


# @cards 142
func test_c142_gojirun_permanently_gains_6_atk_and_loses_6_def_each_turn() -> void:
	var m := TB.make()
	var g := TB.unit(m, 0, GOJIRUN, 0)
	var a := m.atk_of(g)
	var df := m.def_of(g)
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.atk_of(g)).is_equal(a + 6)
	assert_int(m.def_of(g)).is_equal(df - 6)


# @cards 190
func test_c190_snow_tiger_paralyses_and_debilitates_the_unit_it_summons() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, MAGE, "draw")
	TB.special(m, 0, SNOW_TIGER, 0)
	TB.choose_uids(m, [c])
	CF.place(m, "Back row, column 1")
	_answer_all(m)
	assert_str(CF.zone(m, c)).is_equal("unit")
	assert_int(m.status_count(c, "paralyse")).is_equal(1)
	assert_int(m.status_count(c, "debilitate")).is_equal(1)


# @cards 56
## 2026-12-03 sheet: the Reveal is mandatory again ("Apply Reveal to your opponent's Spells and Traps"); still only the
## opponent's.
func test_c056_razeon_reveals_only_the_opponents() -> void:
	var m := TB.make()
	var theirs := TB.set_card(m, 1, EMERGENCY_EVADE, 0)
	var mine := TB.set_card(m, 0, EMERGENCY_EVADE, 0)
	TB.special(m, 0, RAZEON, 0)
	assert_str(TB.pend_kind(m)).is_not_equal("confirm")
	_answer_all(m)
	assert_bool(m.is_revealed(theirs)).is_true()
	assert_bool(m.is_revealed(mine)).is_false()


# @cards 56
# Superseded by 9 Dec sheet: On Leave no longer destroys a Power; it must apply Reveal to your own Spells and Traps
# (cards_db_update_2026_12_09_test.gd). Still no Paralyse.
func test_c056_razeon_destroyed_can_destroy_a_power() -> void:
	var m := TB.make()
	var rz := TB.unit(m, 0, RAZEON, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	var pw := TB.power(m, 1, JAR)
	var mine := TB.set_card(m, 0, EMERGENCY_EVADE, 1)
	TB.kill(m, rz)
	assert_bool(CF.labels(m).has("Skip")).is_false()             # mandatory now
	_answer_all(m)
	assert_bool(m.on_field(pw)).is_true()                          # no Power destroyed any more
	assert_bool(m.is_face_up(mine)).is_true()
	assert_int(m.status_count(foe, "paralyse")).is_equal(0)


# @cards 147
func test_c147_demented_apparition_poisons_and_debilitates_all_opponents_units() -> void:
	var m := TB.make()
	var front := TB.unit(m, 1, MAGE, 0)
	var back := TB.unit(m, 1, MAGE, 3)                              # protected: included now
	var mine := TB.unit(m, 0, MAGE, 1)
	TB.special(m, 0, DEMENTED, 0)
	_answer_all(m)
	for u in [front, back]:
		assert_int(m.status_count(u, "poison")).is_equal(4)
		assert_int(m.status_count(u, "debilitate")).is_equal(1)
		assert_int(m.status_count(u, "paralyse")).is_equal(0)
	assert_int(m.status_count(mine, "poison")).is_equal(0)


# @cards 147
func test_c147_demented_apparition_destroyed_can_topple_only_the_opponents_units() -> void:
	var m := TB.make()
	var da := TB.unit(m, 0, DEMENTED, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	var mine := TB.unit(m, 0, MAGE, 1)
	TB.kill(m, da)
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	TB.choose(m, ["Yes"])
	_answer_all(m)
	assert_str(String(m.cards[foe]["stance"])).is_equal("def")
	assert_str(String(m.cards[mine]["stance"])).is_equal("atk")


# @cards 94
func test_c094_mirrorflesh_has_no_ability_and_no_on_destruction() -> void:
	var e := CardScripts.get_entry(MIRRORFLESH)
	assert_bool(e.has("abilities")).is_false()
	assert_array(e["on"].map(func(t): return String(t["when"]))).contains_exactly(["summoned"])


# @cards 146
func test_c146_akiramari_needs_3_basic_units_of_the_same_type() -> void:
	var m := TB.make()
	TB.card(m, 0, AKIRAMARI, "extra")
	var a := TB.unit(m, 0, MAGE, 0)
	var b := TB.unit(m, 0, DRAGON_W, 1)
	var c := TB.unit(m, 0, FIRE_MAGE, 2)
	assert_bool(CF.fusion_mats_ok(m, AKIRAMARI, [a, b, c])).is_false()
	var d := TB.unit(m, 0, WARRIOR, 3)
	assert_bool(CF.fusion_mats_ok(m, AKIRAMARI, [a, b, d])).is_true()


# @cards 146
func test_c146_akiramari_takes_the_type_of_its_tributes() -> void:
	var m := TB.make()
	var mats := [{"atk": 8, "def": 8, "type": "Fire", "race": "Mage"}, {"atk": 8, "def": 8, "type": "Fire", "race": "Dragon"}, {"atk": 8, "def": 8, "type": "Fire", "race": "Warrior"}]
	var ak := _fusion_landed(m, 0, AKIRAMARI, 0, mats)
	_answer_all(m)
	assert_str(m.unit_type(ak)).is_equal("Fire")


# @cards 60
func test_c060_rotmaw_has_any_buff_and_any_debuff_and_no_on_summon() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE, 0)
	var r := TB.special(m, 0, ROTMAW, 0)
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(TB.ability(m, r, _abil(m, r, "Apply 1 of any Debuff to a unit"))).is_equal("")
	TB.choose_uids(m, [foe])
	TB.choose(m, ["1 Poison"])
	_answer_all(m)
	assert_int(m.status_count(foe, "poison")).is_equal(1)
	assert_str(TB.ability(m, r, _abil(m, r, "Apply 1 of any Buff to a unit"))).is_equal("")
	TB.choose_uids(m, [r])
	TB.choose(m, ["1 Eternal"])
	_answer_all(m)
	assert_int(m.status_count(r, "eternal")).is_equal(1)


# @cards 141
func test_c141_bahatia_takes_two_dark_light_or_physical_units() -> void:
	var m := TB.make()
	var phys := TB.unit(m, 0, PHYS_MAGE, 0)
	var light := TB.unit(m, 0, LIGHT_MAGE, 1)
	var dark := TB.unit(m, 0, DARK_MAGE, 2)
	var fire := TB.unit(m, 0, FIRE_MAGE, 3)
	var phys2 := TB.unit(m, 0, PHYS_MAGE, 4)
	assert_bool(CF.fusion_mats_ok(m, BAHATIA, [phys, light])).is_true()
	assert_bool(CF.fusion_mats_ok(m, BAHATIA, [phys, phys2])).is_true()
	assert_bool(CF.fusion_mats_ok(m, BAHATIA, [dark, light])).is_true()
	assert_bool(CF.fusion_mats_ok(m, BAHATIA, [dark, fire])).is_false()


# @cards 201
func test_c201_heretic_takes_8_to_destroy_a_power() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	var pw := TB.power(m, 1, JAR)
	assert_str(TB.ability(m, h, 0)).is_equal("")
	assert_str(TB.choose(m, ["Destroy a Power"])).is_equal("")
	TB.choose_uids(m, [pw])
	_answer_all(m)
	assert_bool(m.on_field(pw)).is_false()
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP - 8)


# @cards 201
# 2026-12-08 sheet: the Retain no longer makes the card cost 1 AP less.
func test_c201_heretic_retains_a_hand_card_at_its_cost() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	var c := TB.card(m, 0, FROST_WYVERN)                             # costs 2
	assert_str(TB.ability(m, h, 0)).is_equal("")
	# 2026-12-02: no Power on the Field, so Retain is the only effect: no "Choose an effect" prompt.
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(c, "retain")).is_equal(1)
	assert_int(m.current_cost(c)).is_equal(2)


# @cards 22
func test_c022_zorath_heals_8_on_destruction() -> void:
	var m := TB.make()
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var z := TB.unit(m, 0, ZORATH, 0)
	TB.kill(m, z)
	_answer_all(m)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP - 20 + 8)


# @cards 23
func test_c023_auric_has_no_on_summon_and_gives_any_unit_8_atk() -> void:
	var m := TB.make()
	var au := TB.special(m, 0, AURIC, 0)
	assert_int(m.status_count(au, "cleanse")).is_equal(0)
	var mage := TB.unit(m, 0, MAGE, 1)
	assert_str(TB.ability(m, au, 0)).is_equal("")
	# 2026-12-02: no Spell/Trap on the Field, so +8 ATK is the only effect: its unit is picked at once.
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_str(TB.choose_uids(m, [mage])).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(mage)).is_equal(16)
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP - 8)


# @cards 21
func test_c021_shen_gains_4_per_exhaust_card() -> void:
	var m := TB.make()
	var shen := TB.special(m, 0, SHEN, 0)
	_answer_all(m)
	assert_int(m.status_count(shen, "cleanse")).is_equal(0)       # 2026-12-07 sheet: no On Summon Cleanse
	for i in 3:
		TB.card(m, 1, MAGE, "exhaust")
	TB.card(m, 0, MAGE, "exhaust")
	assert_int(m.atk_of(shen)).is_equal(16)
	assert_int(m.def_of(shen)).is_equal(16)


# @cards 98
func test_c098_flame_arbrin_burns_a_unit_you_control_and_8_on_destruction() -> void:
	var m := TB.make()
	var mage := TB.unit(m, 0, MAGE, 1)
	var foe := TB.unit(m, 1, MAGE, 0)
	var fa := TB.special(m, 0, FLAME_ARBRIN, 0)
	assert_bool(CF.offered(m).has(foe)).is_false()
	assert_array(CF.offered(m)).contains_exactly_in_any_order([mage, fa])
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "burn")).is_equal(8)
	assert_int(m.status_count(fa, "burn")).is_equal(0)
	m.destroy(fa, "battle", foe, 1, {"atk": 40, "type": ""})
	m.run()
	_answer_all(m)
	assert_int(m.status_count(foe, "burn")).is_equal(8)


# @cards 95
func test_c095_mimic_destroyed_can_change_a_units_race_and_type() -> void:
	var m := TB.make()
	var mimic := TB.unit(m, 0, MIMIC, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	TB.kill(m, mimic)
	assert_bool(CF.labels(m).has("Skip")).is_true()
	TB.choose_uids(m, [foe])
	assert_str(TB.choose(m, ["Dragon"])).is_equal("")
	assert_str(TB.choose(m, ["Fire"])).is_equal("")
	_answer_all(m)
	assert_str(m.unit_race(foe)).is_equal("Dragon")
	assert_str(m.unit_type(foe)).is_equal("Fire")


# @cards 175
# 2026-12-08 sheet: the On Summon is "You can Destroy a Unit with a Rune." (was an optional Stance change).
func test_c175_boom_rune_destruction_is_optional() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE, 0)
	m.apply_status(foe, "rune", 1)
	TB.special(m, 0, BOOM, 0)
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_str(CF.decline(m)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(foe)).is_true()
	assert_str(String(m.cards[foe]["stance"])).is_equal("atk")


# @cards 65
func test_c065_null_has_no_on_summon_and_applies_a_rune_once_per_turn() -> void:
	var m := TB.make()
	var n := TB.special(m, 0, NULL_ROMA, 0)
	assert_bool(m.pending.is_empty()).is_true()
	var mage := TB.unit(m, 0, MAGE, 1)
	assert_str(TB.ability(m, n, 0)).is_equal("")
	TB.choose_uids(m, [mage])
	_answer_all(m)
	assert_int(m.status_count(mage, "rune")).is_equal(1)
	assert_int(m.status_count(mage, "debilitate")).is_equal(0)


# @cards 96
func test_c096_roma_is_8_per_rune_and_pays_paralyse_and_rune() -> void:
	var m := TB.make()
	var r := m._create_instance(ROMA, 0)
	m.cards[r]["zone"] = "limbo"
	m.place_unit(r, 0, 0, "atk")
	m.cards[r]["runes_used"] = 3
	m.emit("summoned", {"self": r, "ctl": 0, "player": 0})
	m.run()
	_answer_all(m)
	assert_int(m.atk_of(r)).is_equal(24)
	assert_int(m.def_of(r)).is_equal(24)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, r, 0)).is_equal("")
	TB.choose_uids(m, [foe])
	_answer_all(m)
	assert_bool(m.on_field(foe)).is_false()
	assert_int(m.status_count(r, "paralyse")).is_equal(1)
	assert_int(m.status_count(r, "rune")).is_equal(1)


# ------------------------------------------------------------ Spells, Traps, Powers

# @cards 54
func test_c054_strength_in_unity_gives_atk_only() -> void:
	var m := TB.make()
	TB.power(m, 0, STRENGTH_IN_UNITY)
	var mage := TB.unit(m, 0, MAGE, 0)
	TB.unit(m, 0, WARRIOR, 1)
	assert_int(m.atk_of(mage)).is_equal(12)                         # 2 Races x 2
	assert_int(m.def_of(mage)).is_equal(6)


# @cards 164
func test_c164_secret_venom_pack_paralyses_and_debilitates_the_attacked_unit() -> void:
	var m := TB.make()
	TB.set_card(m, 0, SECRET_VENOM, 0)
	var d := TB.unit(m, 0, MAGE, 0)
	var a := TB.unit(m, 1, MAGE, 0, "atk", 12)
	TB.p1_battle(m)
	TB.attack(m, a, d)
	TB.choose(m, ["Venom Injection"])
	assert_int(m.status_count(d, "paralyse")).is_equal(1)
	assert_int(m.status_count(d, "debilitate")).is_equal(1)
	assert_int(m.status_count(d, "curse")).is_equal(0)
	_answer_all(m)


# @cards 52
func test_c052_hero_appears_answers_a_summon_with_20_atk_or_more() -> void:
	var m := TB.make()
	var trap := TB.set_card(m, 0, HERO_APPEARS, 0)
	TB.card(m, 0, MAGE, "spent")
	var big := TB.unit(m, 1, MAGE, 1, "atk", 20)                     # 1 cost, 20 ATK
	var costly_small := TB.unit(m, 1, FROST_WYVERN, 2, "atk", 10)    # 2 cost, 10 ATK
	assert_bool(m._trap_eligible(trap, 0, {"name": "summon", "player": 1, "card": big})).is_true()
	assert_bool(m._trap_eligible(trap, 0, {"name": "summon", "player": 1, "card": costly_small})).is_false()


# @cards 84
## 2026-12-03 sheet: 14 DEF or less (was 16).
func test_c084_assassinate_targets_14_def_or_less() -> void:
	var m := TB.make()
	var low := TB.unit(m, 1, MAGE, 0, "atk", 8, 14)
	var high := TB.unit(m, 1, MAGE, 1, "atk", 8, 16)
	TB.cast(m, 0, ASSASSINATE)
	assert_array(CF.offered(m)).contains_exactly([low])
	TB.choose_uids(m, [low])
	_answer_all(m)
	assert_bool(m.on_field(low)).is_false()
	assert_bool(m.on_field(high)).is_true()


# @cards 136
## 2026-12-03 sheet: 20 ATK or more (was 16).
func test_c136_equaliser_destroys_units_with_20_atk_or_more() -> void:
	var m := TB.make()
	var at20 := TB.unit(m, 1, MAGE, 0, "atk", 20)
	var at16 := TB.unit(m, 1, MAGE, 1, "atk", 16)
	TB.cast(m, 0, EQUALISER)
	_answer_all(m)
	assert_bool(m.on_field(at20)).is_false()
	assert_bool(m.on_field(at16)).is_true()
