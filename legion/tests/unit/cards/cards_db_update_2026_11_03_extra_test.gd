extends GdUnitTestSuite
## Behaviour of the Extra Deck cards (Fusion, Arcane, Spirit) changed or added by the 3 November
## 2026 card database (design/card-database-update-2026-11-03.md, "Extra Deck"). Test names carry
## the card id (test_cNNN_...) for the support ledger; shared tests list their ids in an `# @cards`
## comment. Each new effect is tested with its target rules and its no-target case, and each
## removed effect is shown not to run.

const MAGE_WATER := 1
const DRAGON_WATER := 2
const BEAST_WATER := 4
const MONSTER_WATER := 5
const MAGE_LIGHT := 105
const BEAST_LIGHT := 108
const MAGE_FIRE := 110
const DRAGON_FIRE := 111
const MAGE_PHYSICAL := 115
const BEAST_PHYSICAL := 118
const MAGE_EARTH := 120
const MAGE_DARK := 125
const MONSTER_DARK := 129
const MAGE_LIGHTNING := 130
const DRAGON_LIGHTNING := 131
const TAG_TEAM_L := 6                # ordinary unit, cost 1
const KRAKESHIN := 70                # ordinary unit, cost 3
const HYDRA := 27                    # Fire Dragon, cost 2
const FROST_WYVERN := 32             # Water Dragon, cost 2
const DIGGIE := 162                  # can attack directly
const FUSION_CEREMONY := 82
const SACRED_OFFERINGS := 83         # Spell
const MAGIC_CYLINDER := 45           # Trap (Dimensional Redirect), cost 2 since 2026-11-10
const MIRROR_FORCE := 46             # Trap, cost 2
const RAZEON := 56
const GEOLOCK := 57
const INFERNOGATE := 58
const SANCTIFIED_BLADE := 61
const LAST_FOUNDATION := 63
const NECROVAST := 64
const CREEPING_NULL := 65
const BASTION_WYRM := 93
const ROMA := 96
const SWORDSMAN := 97
const BAHATIA := 141
const SIMORGH := 143
const AKIRAMARI := 146
const APPARITION := 147
const ULTIMATE_DRAGON := 151
const KAYA := 170
const THUNDERCLAP := 173
const CLIFF := 174
const BOOM := 175
const TRITU := 176
const ILLUSIONIST := 177
const YAMATA := 183
const NECRO := 188
const OWLBEAR := 189
const SNOW_TIGER := 190


func _opts(m: MatchEngine) -> Array:
	return m.pending.get("options", []).map(func(o): return int(o["v"]))


## Puts a unit on the Field as a summon after `fields` are written on its instance, and resolves
## its On Summon triggers (TB.special with a pre-set instance, e.g. Roma's Runes used).
func _special_with(m: MatchEngine, p: int, id: int, slot: int, fields: Dictionary) -> int:
	var uid := TB.instance(m, id, p)
	m.cards[uid]["zone"] = "limbo"
	for k in fields:
		m.cards[uid][k] = fields[k]
	m.place_unit(uid, p, slot, "atk")
	m.emit("summoned", {"self": uid, "ctl": p, "player": p})
	m.run()
	return uid


## Fusion Summons `fusion_uid` with Fusion Ceremony from player 0's Field materials `mats`.
func _fuse(m: MatchEngine, fusion_uid: int, mats: Array, zone_label: String) -> String:
	TB.cast(m, 0, FUSION_CEREMONY)
	return CF.finish_fusion(m, fusion_uid, mats, zone_label)


## Adds a this-game ATK/DEF modifier to a unit (its current stats change, its base does not).
func _buff(m: MatchEngine, uid: int, atk: int, def: int) -> void:
	m.cards[uid]["mods"].append({"atk": atk, "def": def, "until": "field", "src": "test"})


## Ends turns until it is player p's turn again (the start-of-turn triggers have resolved).
func _to_turn_of(m: MatchEngine, p: int) -> void:
	CF.end_turn(m)
	if m.active != p:
		CF.end_turn(m)


# ---------------------------------------------------------------- "Unit with 20 or more ATK or DEF"

# @cards 56,57,58,61,93,143,147
func test_unit_with_20_or_more_atk_or_def_material_reads_either_current_stat() -> void:
	var partner_type := {RAZEON: MAGE_LIGHTNING, GEOLOCK: MAGE_EARTH, INFERNOGATE: MAGE_FIRE,
		SANCTIFIED_BLADE: MAGE_LIGHT, BASTION_WYRM: MAGE_PHYSICAL, SIMORGH: MAGE_WATER, APPARITION: MAGE_DARK}
	for fid in partner_type:
		var m := TB.make()
		var partner := TB.unit(m, 0, partner_type[fid], 0)                  # 8/6: never the stat material
		var other := MAGE_FIRE if partner_type[fid] != MAGE_FIRE else MAGE_WATER
		var def20 := TB.unit(m, 0, other, 1, "atk", 4, 20)
		var atk20 := TB.unit(m, 0, other, 2, "atk", 20, 0)
		var low := TB.unit(m, 0, other, 3, "atk", 19, 19)
		var buffed := TB.unit(m, 0, other, 4)                               # 8/6 printed (Basic DEF 6 since 10 Dec) ...
		_buff(m, buffed, 0, 14)                                             # ... 8/20 now
		var name: String = CardDB.get_def(fid)["name"]
		assert_bool(CF.fusion_mats_ok(m, fid, [def20, partner])).override_failure_message("%s DEF 20" % name).is_true()
		assert_bool(CF.fusion_mats_ok(m, fid, [atk20, partner])).override_failure_message("%s ATK 20" % name).is_true()
		assert_bool(CF.fusion_mats_ok(m, fid, [buffed, partner])).override_failure_message("%s current DEF" % name).is_true()
		assert_bool(CF.fusion_mats_ok(m, fid, [low, partner])).override_failure_message("%s 19/19" % name).is_false()
		assert_bool(CF.fusion_mats_ok(m, fid, [def20, atk20])).override_failure_message("%s no Type partner" % name).is_false()


func test_c056_razeon_material_prompt_names_the_new_requirement() -> void:
	var m := TB.make()
	var tall := TB.unit(m, 0, MAGE_WATER, 0, "atk", 2, 24)
	var bolt := TB.unit(m, 0, MAGE_LIGHTNING, 1)
	var razeon := TB.card(m, 0, RAZEON, "extra")
	TB.cast(m, 0, FUSION_CEREMONY)
	TB.choose_uids(m, [razeon])
	assert_str(String(m.pending["prompt"])).contains("a unit with 20 or more ATK or DEF")
	assert_array(CF.offered(m)).contains_exactly([tall])
	assert_str(CF.finish_fusion(m, razeon, [tall, bolt], "Front row, column 1")).is_empty()
	assert_str(CF.zone(m, razeon)).is_equal("unit")


# ---------------------------------------------------------------- Fusion effects

# 2026-12-08 sheet: its On Summon is a Stance change of the opponent's Unprotected Units, not asked here (none); the
# Infiltrate / Nimble ability is its only one (index 0).
func test_c057_geolock_ability_targets_one_unit() -> void:
	var m := TB.make()
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	var other := TB.unit(m, 0, MAGE_FIRE, 2)
	var geo := TB.special(m, 0, GEOLOCK, 0)
	assert_bool(m.pending.is_empty()).is_true()                          # no opposing unit: nothing asked
	assert_int(m.status_count(ally, "infiltrate") + m.status_count(ally, "nimble")).is_equal(0)
	assert_str(TB.ability(m, geo, 0)).is_empty()
	TB.choose_uids(m, [ally])
	assert_int(m.status_count(ally, "infiltrate")).is_equal(1)
	assert_int(m.status_count(ally, "nimble")).is_equal(1)
	assert_int(m.status_count(other, "nimble")).is_equal(0)
	assert_str(TB.ability(m, geo, 0)).is_equal("Already used this turn.")


func test_c058_infernogate_draws_a_card_then_discards_and_burns_nothing() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	var ig := TB.unit(m, 0, INFERNOGATE, 0)
	var hand: Array = m.players[0]["hand"].duplicate()
	var draw_n: int = m.players[0]["draw"].size()
	assert_str(TB.ability(m, ig)).is_empty()
	assert_int(m.players[0]["draw"].size()).is_equal(draw_n - 1)          # 2026-12-03: draw first
	var offered: Array = CF.offered(m)
	assert_int(offered.size()).is_equal(hand.size() + 1)                  # the drawn card can be discarded too
	assert_array(offered).contains(hand)
	TB.choose_uids(m, [hand[0]])
	assert_str(CF.zone(m, hand[0])).is_equal("spent")
	assert_int(m.players[0]["hand"].size()).is_equal(hand.size())        # one in, one out
	assert_int(m.status_count(foe, "burn")).is_equal(0)


func test_c058_infernogate_with_an_empty_hand_draws_then_discards_the_drawn_card() -> void:
	var m := TB.make()
	var ig := TB.unit(m, 0, INFERNOGATE, 0)
	for h in m.players[0]["hand"].duplicate():
		m.move_to_pile(h, "spent")
	var top: int = m.players[0]["draw"].back()
	assert_str(TB.ability(m, ig)).is_empty()                              # 2026-12-03: no longer needs a Hand card
	assert_array(CF.offered(m)).contains_exactly([top])
	TB.choose_uids(m, [top])
	assert_str(CF.zone(m, top)).is_equal("spent")


func test_c061_sanctified_blade_on_summon_offers_8_medic_to_an_adjacent_ally() -> void:
	var m := TB.make()
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	var far := TB.unit(m, 0, MAGE_FIRE, 2)
	TB.unit(m, 1, MAGE_WATER, 0)
	TB.special(m, 0, SANCTIFIED_BLADE, 0)
	assert_array(_opts(m)).contains_exactly_in_any_order([-1, ally])      # optional, own adjacent only
	TB.choose_uids(m, [ally])
	assert_int(m.status_count(ally, "medic")).is_equal(8)
	assert_int(m.status_count(far, "medic")).is_equal(0)


func test_c061_sanctified_blade_on_summon_can_be_declined() -> void:
	var m := TB.make()
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	TB.special(m, 0, SANCTIFIED_BLADE, 0)
	CF.decline(m)
	assert_int(m.status_count(ally, "medic")).is_equal(0)


func test_c061_sanctified_blade_discards_a_unit_for_one_ap() -> void:
	var m := TB.make()
	var sb := TB.unit(m, 0, SANCTIFIED_BLADE, 0)
	var spell := TB.card(m, 0, SACRED_OFFERINGS)
	var units: Array = m.players[0]["hand"].filter(func(u): return m.is_unit(u))
	assert_str(TB.ability(m, sb)).is_empty()
	var ap := CF.ap(m, 0)
	assert_array(CF.offered(m)).contains_exactly_in_any_order(units)       # the Spell is not offered
	TB.choose_uids(m, [units[0]])
	assert_str(CF.zone(m, units[0])).is_equal("spent")
	assert_str(CF.zone(m, spell)).is_equal("hand")
	assert_int(CF.ap(m, 0)).is_equal(ap + 1)


func test_c061_sanctified_blade_ability_needs_a_unit_in_hand() -> void:
	var m := TB.make()
	var sb := TB.unit(m, 0, SANCTIFIED_BLADE, 0)
	for h in m.players[0]["hand"].duplicate():
		m.move_to_pile(h, "spent")
	TB.card(m, 0, SACRED_OFFERINGS)
	assert_str(TB.ability(m, sb)).is_equal("No legal target.")


func test_c093_bastion_wyrm_fuses_from_a_tall_unit_and_a_physical_unit() -> void:
	var m := TB.make()
	var tall := TB.unit(m, 0, MAGE_WATER, 0, "atk", 20, 4)
	var phys := TB.unit(m, 0, MAGE_PHYSICAL, 1)
	var wyrm := TB.card(m, 0, BASTION_WYRM, "extra")
	assert_str(_fuse(m, wyrm, [tall, phys], "Front row, column 1")).is_empty()
	assert_str(CF.zone(m, wyrm)).is_equal("unit")
	assert_int(m.status_count(wyrm, "eternal")).is_equal(1)
	# The old Beast + Dragon pair no longer qualifies.
	var m2 := TB.make()
	assert_bool(CF.fusion_mats_ok(m2, BASTION_WYRM, [TB.unit(m2, 0, BEAST_WATER, 0), TB.unit(m2, 0, DRAGON_WATER, 1)])).is_false()


func test_c141_bahatia_destroyed_takes_12_atk_def_from_a_unit_of_its_type() -> void:
	var m := TB.make()
	var bah := TB.unit(m, 0, BAHATIA, 0)                                  # Physical
	var foe := TB.unit(m, 1, MAGE_PHYSICAL, 0, "atk", 20, 20)
	TB.kill(m, bah)
	assert_array(_opts(m)).contains_exactly_in_any_order([-1, foe])
	TB.choose_uids(m, [foe])
	assert_int(m.atk_of(foe)).is_equal(8)
	assert_int(m.def_of(foe)).is_equal(8)


func test_c143_simorgh_blinds_the_opponent_twice_on_summon() -> void:
	var m := TB.make()
	var foe_a := TB.unit(m, 1, MAGE_WATER, 0)
	var foe_b := TB.unit(m, 1, MAGE_FIRE, 1)
	var ally := TB.unit(m, 0, MAGE_FIRE, 1)
	TB.special(m, 0, SIMORGH, 0)
	assert_int(m.status_count(foe_a, "blind")).is_equal(2)
	assert_int(m.status_count(foe_b, "blind")).is_equal(2)
	assert_int(m.status_count(ally, "blind")).is_equal(0)


## 2026-11-10: the switch is your units only (it was every unit on the Field); Simorgh is 16/38 (2026-11-24).
func test_c143_simorgh_second_ability_switches_atk_and_def_of_your_units_only_this_turn() -> void:
	var m := TB.make()
	var sim := TB.unit(m, 0, SIMORGH, 0)                                  # 16/38
	var ally := TB.unit(m, 0, MAGE_WATER, 1, "atk", 6, 16)
	var foe := TB.unit(m, 1, MAGE_WATER, 0, "atk", 4, 18)
	assert_str(TB.ability(m, sim, 1)).is_empty()
	assert_int(m.atk_of(sim)).is_equal(38)
	assert_int(m.def_of(sim)).is_equal(16)
	assert_int(m.atk_of(ally)).is_equal(16)
	assert_int(m.atk_of(foe)).is_equal(4)                                 # the opponent's units keep theirs
	assert_int(m.def_of(foe)).is_equal(18)
	assert_int(m.status_count(foe, "blind")).is_equal(0)                  # the old Blind ability is gone
	CF.end_turn(m)
	assert_int(m.atk_of(sim)).is_equal(16)                                # until the end of this turn
	assert_int(m.atk_of(ally)).is_equal(6)


# ---------------------------------------------------------------- Akiramari

## 2026-11-24 (owner): "3 Basic Units with the same Type".
func test_c146_akiramari_needs_three_basic_units_of_the_same_type() -> void:
	var m := TB.make()
	var b1 := TB.unit(m, 0, MAGE_WATER, 0)
	var b2 := TB.unit(m, 0, DRAGON_WATER, 1)
	var b3 := TB.unit(m, 0, MAGE_PHYSICAL, 2)
	var tt := TB.unit(m, 0, TAG_TEAM_L, 3)
	var b4 := TB.unit(m, 0, BEAST_WATER, 4)
	assert_bool(CF.fusion_mats_ok(m, AKIRAMARI, [b1, b2, b4])).is_true()
	assert_bool(CF.fusion_mats_ok(m, AKIRAMARI, [b1, b2, b3])).is_false()   # mixed Types
	assert_bool(CF.fusion_mats_ok(m, AKIRAMARI, [b1, b2, tt])).is_false()
	assert_bool(CF.fusion_mats_ok(m, AKIRAMARI, [b1, b3])).is_false()      # the old Basic + Physical pair


func test_c146_akiramari_on_summon_only_takes_the_tributes_type() -> void:
	var m := TB.make()
	var b1 := TB.unit(m, 0, MAGE_WATER, 0)
	var b2 := TB.unit(m, 0, DRAGON_WATER, 1)                               # 2026-11-24: the same Type
	var b3 := TB.unit(m, 0, BEAST_WATER, 2)
	var spell := TB.card(m, 0, SACRED_OFFERINGS, "draw")
	var aki := TB.card(m, 0, AKIRAMARI, "extra")
	assert_str(_fuse(m, aki, [b1, b2, b3], "Front row, column 2")).is_not_equal("fusion flow did not finish")
	assert_str(CF.zone(m, aki)).is_equal("unit")
	assert_str(m.unit_type(aki)).is_equal("Water")                         # 2026-11-24: the Tributes' Type
	assert_bool(m.pending.is_empty()).is_true()                            # 2026-12-03: the search is gone
	assert_str(CF.zone(m, spell)).is_equal("draw")
	assert_int(m.status_count(aki, "medic")).is_equal(0)                   # the old 5 Medic is gone


func test_c146_akiramari_summons_a_basic_unit_from_draw_beside_it() -> void:
	var m := TB.make()
	var aki := TB.unit(m, 0, AKIRAMARI, 1)
	TB.unit(m, 0, MAGE_FIRE, 0)
	var not_basic := TB.card(m, 0, KRAKESHIN, "draw")
	assert_str(TB.ability(m, aki)).is_empty()
	var offered := CF.offered(m)
	assert_bool(not_basic in offered).is_false()
	var pick: int = offered[0]
	TB.choose_uids(m, [pick])
	assert_str(String(m.pending.get("kind", ""))).is_equal("slot")
	var slots: Array = m.pending["options"].map(func(o): return int(o["slot"]))
	assert_array(slots).contains_exactly_in_any_order([2, 3, 4, 5])       # its free adjacent zones
	TB.choose(m, ["Back row, column 2"])
	TB.choose(m, ["Attack"])                                              # owner, 10 Dec 2026: the stance is asked
	assert_str(CF.zone(m, pick)).is_equal("unit")
	assert_int(int(m.cards[pick]["slot"])).is_equal(4)


func test_c146_akiramari_summon_ability_needs_a_free_adjacent_zone() -> void:
	var m := TB.make()
	var aki := TB.unit(m, 0, AKIRAMARI, 0)
	for s in [1, 3, 4]:
		TB.unit(m, 0, TAG_TEAM_L, s)
	assert_str(TB.ability(m, aki)).is_equal("No free zone in this column.")


# 2026-12-07c sheet (K5): the Ongoing +8 ATK/DEF per adjacent Basic Unit is gone; Akiramari stays 24/24 beside them.
func test_c146_akiramari_no_longer_gains_per_adjacent_basic_unit() -> void:
	var m := TB.make()
	var aki := TB.unit(m, 0, AKIRAMARI, 1)                                # 24/24
	TB.unit(m, 0, MAGE_WATER, 0)
	TB.unit(m, 0, MAGE_FIRE, 5)
	TB.unit(m, 0, TAG_TEAM_L, 2)                                          # adjacent, not Basic
	TB.unit(m, 1, MAGE_WATER, 1)                                          # the opponent's
	assert_bool(CardScripts.get_entry(AKIRAMARI).has("aura")).is_false()
	assert_int(m.atk_of(aki)).is_equal(24)
	assert_int(m.def_of(aki)).is_equal(24)


# ---------------------------------------------------------------- Demented Apparition

func test_c147_apparition_restricts_unit_attacks_to_itself() -> void:
	var m := CF.p1_battle()
	var app := TB.unit(m, 0, APPARITION, 0)
	var other := TB.unit(m, 0, MAGE_WATER, 1)
	var att := TB.unit(m, 1, MAGE_WATER, 0)
	assert_array(m.attack_targets(att)).contains_exactly([app])
	assert_str(TB.attack(m, att, other)).is_not_empty()


func test_c147_apparition_does_not_restrict_a_direct_attack() -> void:
	var m := CF.p1_battle()
	var app := TB.unit(m, 0, APPARITION, 0)
	TB.unit(m, 0, MAGE_WATER, 1)
	var dig := TB.unit(m, 1, DIGGIE, 0)
	assert_array(m.attack_targets(dig)).contains_exactly_in_any_order([app, -1])
	assert_array(m.attack_modes(dig)).contains_exactly(["unit", "direct"])


func test_c147_protected_apparition_restricts_only_an_attacker_that_can_reach_it() -> void:
	var m := CF.p1_battle()
	var front := TB.unit(m, 0, MAGE_WATER, 0)
	var app := TB.unit(m, 0, APPARITION, 3)                               # protected by `front`
	var side := TB.unit(m, 0, MAGE_FIRE, 1)
	var plain := TB.unit(m, 1, MAGE_WATER, 0)
	var sneak := TB.unit(m, 1, MAGE_FIRE, 1)
	m.apply_status(sneak, "infiltrate", 1)
	assert_array(m.attack_targets(plain)).contains_exactly_in_any_order([front, side])
	assert_array(m.attack_targets(sneak)).contains_exactly([app])


# ---------------------------------------------------------------- Ultimate Dragon

func test_c151_ultimate_dragon_becomes_the_combined_atk_def_of_its_tributes() -> void:
	var m := TB.make()
	var d1 := TB.unit(m, 0, DRAGON_WATER, 0, "atk", 10, 12)
	var d2 := TB.unit(m, 0, DRAGON_FIRE, 1)                              # 8/8
	_buff(m, d2, 6, 0)                                                   # current 14/8 when tributed
	var d3 := TB.unit(m, 0, DRAGON_LIGHTNING, 2, "atk", 4, 20)
	var ud := TB.card(m, 0, ULTIMATE_DRAGON, "extra")
	assert_str(_fuse(m, ud, [d1, d2, d3], "Front row, column 1")).is_empty()
	assert_int(m.atk_of(ud)).is_equal(28)
	assert_int(m.def_of(ud)).is_equal(38)
	assert_str(m.unit_type(ud)).is_equal("")                               # only ATK/DEF are taken


func test_c151_ultimate_dragon_shows_unknown_stats_off_the_field() -> void:
	var m := TB.make()
	var ud := TB.card(m, 0, ULTIMATE_DRAGON, "extra")
	var v := MatchView.card_view(m, ud, 0)
	assert_bool(v["atk"] == null and v["def"] == null).is_true()          # the card shows ?/?
	assert_bool(MatchView.def_view(ULTIMATE_DRAGON)["atk"] == null).is_true()


func test_c151_ultimate_dragon_summoned_without_a_fusion_has_no_tributes_to_add() -> void:
	var m := TB.make()
	var ud := TB.special(m, 0, ULTIMATE_DRAGON, 0)
	assert_int(m.atk_of(ud)).is_equal(0)
	assert_int(m.def_of(ud)).is_equal(0)


# ---------------------------------------------------------------- Necro

func test_c188_necro_materials_are_a_monster_and_a_dark_unit() -> void:
	var m := TB.make()
	var monster := TB.unit(m, 0, MONSTER_WATER, 0)
	var dark := TB.unit(m, 0, MAGE_DARK, 1)
	var mage := TB.unit(m, 0, MAGE_WATER, 2)
	m.apply_status(mage, "burn", 1)
	assert_bool(CF.fusion_mats_ok(m, NECRO, [monster, dark])).is_true()
	assert_bool(CF.fusion_mats_ok(m, NECRO, [dark, mage])).is_false()       # the old Mage + Debuffed pair


# ---------------------------------------------------------------- new cards in the catalogue

## 2026-11-24: the owner's master gives every card (Owlbear Druid and Snow Tiger Paladin included) a sheet index, and
## CardDB.all() is in sheet index order.
# @cards 189,190
func test_new_cards_follow_the_sheet_index_order() -> void:
	var all := CardDB.all()
	var ids: Array = all.map(func(d): return int(d["id"]))
	var unindexed: Array = all.filter(func(d): return d["source"].get("index", null) == null).map(func(d): return int(d["id"]))
	assert_array(unindexed).is_empty()
	assert_bool(OWLBEAR in ids and SNOW_TIGER in ids).is_true()
	for i in range(1, all.size()):
		assert_bool(float(all[i - 1]["source"]["index"]) <= float(all[i]["source"]["index"])).is_true()


# ---------------------------------------------------------------- Owlbear Druid

func test_c189_owlbear_materials_are_a_beast_and_a_physical_unit() -> void:
	var m := TB.make()
	var beast := TB.unit(m, 0, BEAST_WATER, 0)
	var phys := TB.unit(m, 0, MAGE_PHYSICAL, 1)
	var other := TB.unit(m, 0, MAGE_FIRE, 2)
	var owl := TB.card(m, 0, OWLBEAR, "extra")
	assert_bool(CF.fusion_mats_ok(m, OWLBEAR, [beast, other])).is_false()
	assert_str(_fuse(m, owl, [beast, phys], "Front row, column 1")).is_empty()
	assert_str(CF.zone(m, owl)).is_equal("unit")


func test_c189_owlbear_changes_its_race_then_every_unit_of_yours() -> void:
	var m := TB.make()
	var owl := TB.unit(m, 0, OWLBEAR, 0)
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, owl)).is_empty()
	assert_str(String(m.pending["prompt"])).is_equal("Choose a Race.")
	assert_array(CF.labels(m)).contains_exactly(CardDB.RACES)
	TB.choose(m, ["Dragon"])
	assert_str(m.unit_race(owl)).is_equal("Dragon")
	assert_str(m.unit_race(ally)).is_equal("Dragon")
	assert_str(m.unit_race(foe)).is_equal("Mage")
	# One-shot: a unit summoned later keeps its own Race; the changed ones keep the new Race.
	var later := TB.unit(m, 0, MAGE_FIRE, 2)
	assert_str(m.unit_race(later)).is_equal("Mage")
	TB.kill(m, owl)
	assert_str(m.unit_race(ally)).is_equal("Dragon")


func test_c189_owlbear_race_choice_can_be_cancelled() -> void:
	var m := TB.make()
	var owl := TB.unit(m, 0, OWLBEAR, 0)
	assert_str(TB.ability(m, owl)).is_empty()
	assert_bool(m.pending["cancellable"]).is_true()
	assert_str(m.submit(0, {"t": "cancel", "id": m.pending["id"]})).is_empty()
	assert_str(m.unit_race(owl)).is_equal("Mage")
	assert_str(TB.ability(m, owl)).is_empty()                              # not used up


func test_c189_opponents_units_with_owlbears_race_cannot_attack() -> void:
	var m := CF.p1_battle()
	var owl := TB.unit(m, 0, OWLBEAR, 0)                                  # a Mage
	var mage := TB.unit(m, 1, MAGE_WATER, 0)
	var beast := TB.unit(m, 1, BEAST_WATER, 1)
	var own_mage := TB.unit(m, 0, MAGE_FIRE, 1)
	assert_str(m.validate(1, {"t": "attack", "uid": mage})).contains("prevents Mage units")
	assert_str(m.validate(1, {"t": "attack", "uid": beast})).is_empty()
	m.cards[owl]["race_o"] = "Beast"                                      # its current Race counts
	assert_str(m.validate(1, {"t": "attack", "uid": mage})).is_empty()
	assert_str(m.validate(1, {"t": "attack", "uid": beast})).contains("prevents Beast units")
	assert_str(m.attack_locked_reason(own_mage)).is_empty()                 # its own side is free


func test_c189_debilitated_owlbear_locks_no_attack() -> void:
	var m := CF.p1_battle()
	var owl := TB.unit(m, 0, OWLBEAR, 0)
	var mage := TB.unit(m, 1, MAGE_WATER, 0)
	m.apply_status(owl, "debilitate", 1)
	assert_str(m.validate(1, {"t": "attack", "uid": mage})).is_empty()


func test_c189_bot_values_no_attack_for_a_unit_owlbear_locks() -> void:
	var m := CF.p1_battle()
	TB.unit(m, 0, OWLBEAR, 0, "def", null, 2)                             # an easy kill otherwise
	var mage := TB.unit(m, 1, MAGE_WATER, 0)
	var off := BotStance.offense(m, mage, BotWeights.new())
	assert_float(float(off["value"])).is_equal(0.0)
	assert_str(String(off["why"])).contains("prevents")


# ---------------------------------------------------------------- Snow Tiger Paladin

func test_c190_snow_tiger_materials_are_a_beast_and_a_light_unit() -> void:
	var m := TB.make()
	var beast := TB.unit(m, 0, BEAST_WATER, 0)
	var light := TB.unit(m, 0, MAGE_LIGHT, 1)
	var other := TB.unit(m, 0, BEAST_PHYSICAL, 2)
	assert_bool(CF.fusion_mats_ok(m, SNOW_TIGER, [beast, light])).is_true()
	assert_bool(CF.fusion_mats_ok(m, SNOW_TIGER, [beast, other])).is_false()


func test_c190_snow_tiger_on_summon_calls_a_cheap_unit_from_draw_into_its_column() -> void:
	var m := TB.make()
	var dear := TB.card(m, 0, KRAKESHIN, "draw")                          # cost 3
	TB.special(m, 0, SNOW_TIGER, 0)
	var offered := CF.offered(m)
	assert_bool(-1 in _opts(m)).is_true()                                  # optional
	assert_bool(dear in offered).is_false()
	var pick: int = offered[0]
	TB.choose_uids(m, [pick])
	CF.place(m, "column 1")
	assert_str(CF.zone(m, pick)).is_equal("unit")
	assert_int(int(m.cards[pick]["slot"])).is_equal(3)                   # this column, back row


## Owner, 11 Dec 2026: "snow tiger paladin's on summon effect proc even if there's a unit in the other zone in the
## column, it shouldn't if there's no space": with the column's other Unit zone taken, no summon is offered.
func test_c190_snow_tiger_on_summon_is_not_offered_when_its_column_is_full() -> void:
	var m := TB.make()
	TB.card(m, 0, TAG_TEAM_L, "draw")
	TB.unit(m, 0, TAG_TEAM_L, 3)                                          # this column's back zone is taken
	TB.special(m, 0, SNOW_TIGER, 0)
	assert_array(CF.offered(m)).is_empty()
	assert_bool(m.pending.is_empty()).is_true()


## 2026-11-10: both Snow Tiger effects are continuous (they were checked at the start of its controller's
## turn and lasted until the next): the discount holds exactly while it is Protecting a unit.
func test_c190_snow_tiger_protecting_makes_your_traps_cheaper_only_while_it_protects() -> void:
	var m := TB.make()
	TB.unit(m, 0, SNOW_TIGER, 0)
	var behind := TB.unit(m, 0, MAGE_WATER, 3)                            # Snow Tiger protects it
	var cyl := TB.card(m, 0, MAGIC_CYLINDER)
	var mf := TB.card(m, 0, MIRROR_FORCE)
	assert_int(m.current_cost(cyl)).is_equal(2 - 1)                        # at once, no turn start needed
	assert_int(m.current_cost(mf)).is_equal(2 - 1)
	TB.kill(m, behind)                                                    # no longer Protecting
	assert_int(m.current_cost(cyl)).is_equal(2)                            # gone at once
	assert_int(m.current_cost(mf)).is_equal(2)


## 2026-11-10: continuous: the Traps cannot be Destroyed exactly while it is Protected by a unit.
func test_c190_snow_tiger_protected_makes_your_traps_indestructible_only_while_protected() -> void:
	var m := TB.make()
	var front := TB.unit(m, 0, MAGE_WATER, 0)
	TB.unit(m, 0, SNOW_TIGER, 3)                                          # protected by `front`
	var set_trap := TB.set_card(m, 0, MAGIC_CYLINDER, 0)
	var open_trap := TB.set_card(m, 0, MIRROR_FORCE, 1)
	m.cards[open_trap]["face_up"] = true
	var spell := TB.set_card(m, 0, SACRED_OFFERINGS, 2)
	assert_bool(m.destroy(set_trap, "effect", -1, 1)).is_false()
	assert_bool(m.destroy(open_trap, "effect", -1, 0)).is_false()          # any cause, either player
	assert_str(CF.zone(m, set_trap)).is_equal("backrow")
	assert_str(CF.zone(m, open_trap)).is_equal("backrow")
	assert_bool(m.destroy(spell, "effect", -1, 1)).is_true()               # Traps only
	assert_int(m.current_cost(set_trap)).is_equal(2)                      # not Protecting: no discount
	TB.kill(m, front)                                                     # no longer Protected
	assert_bool(m.destroy(set_trap, "effect", -1, 1)).is_true()            # gone at once


func test_c190_snow_tiger_alone_gives_no_discount_and_no_protection() -> void:
	var m := TB.make()
	TB.unit(m, 0, SNOW_TIGER, 0)
	TB.unit(m, 0, MAGE_WATER, 1)                                          # beside it: neither condition
	var trap := TB.set_card(m, 0, MAGIC_CYLINDER, 0)
	_to_turn_of(m, 0)
	assert_str(TB.log_text(m)).not_contains("Snow Tiger Paladin (start of turn)")
	assert_int(m.current_cost(trap)).is_equal(2)
	assert_bool(m.destroy(trap, "effect", -1, 1)).is_true()


# ---------------------------------------------------------------- Arcane

func test_c063_last_foundation_reveal_is_optional() -> void:
	var m := TB.make()
	var trap := TB.set_card(m, 1, MAGIC_CYLINDER, 0)
	TB.special(m, 0, LAST_FOUNDATION, 0)
	assert_str(String(m.pending.get("kind", ""))).is_equal("confirm")
	CF.decline(m)
	assert_bool(m.is_revealed(trap)).is_false()
	var m2 := TB.make()
	var trap2 := TB.set_card(m2, 1, MAGIC_CYLINDER, 0)
	TB.special(m2, 0, LAST_FOUNDATION, 0)
	TB.choose(m2, ["Yes"])
	assert_bool(m2.is_revealed(trap2)).is_true()


func test_c063_last_foundation_asks_nothing_with_no_spell_or_trap() -> void:
	var m := TB.make()
	TB.special(m, 0, LAST_FOUNDATION, 0)
	assert_bool(m.pending.is_empty()).is_true()


func test_c063_last_foundation_switches_atk_def_of_all_units_once_per_turn() -> void:
	var m := TB.make()
	var lf := TB.unit(m, 0, LAST_FOUNDATION, 0)                            # 12/22 (2026-11-24)
	var foe := TB.unit(m, 1, MAGE_WATER, 0, "atk", 2, 16)
	assert_str(TB.ability(m, lf)).is_empty()
	assert_int(m.atk_of(lf)).is_equal(22)
	assert_int(m.atk_of(foe)).is_equal(16)
	assert_str(TB.ability(m, lf)).is_equal("Already used this turn.")
	CF.end_turn(m)
	assert_int(m.atk_of(foe)).is_equal(2)


func test_c063_last_foundation_destroyed_exhausts_a_card_from_its_controllers_spent() -> void:
	var m := TB.make()
	var lf := TB.unit(m, 0, LAST_FOUNDATION, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	var mine_a := TB.card(m, 0, MAGE_WATER, "spent")
	var mine_b := TB.card(m, 0, SACRED_OFFERINGS, "spent")
	var theirs := TB.card(m, 1, MAGE_WATER, "spent")
	TB.kill(m, lf)
	assert_array(_opts(m)).contains_exactly_in_any_order([mine_a, mine_b])   # mandatory, own Spent, not itself
	TB.choose_uids(m, [mine_b])
	assert_str(CF.zone(m, mine_b)).is_equal("exhaust")
	assert_str(CF.zone(m, theirs)).is_equal("spent")
	assert_str(CF.zone(m, foe)).is_equal("unit")                          # the old lowest-ATK kill is gone


func test_c063_last_foundation_destroyed_with_an_empty_spent_does_nothing() -> void:
	var m := TB.make()
	var lf := TB.unit(m, 0, LAST_FOUNDATION, 0)
	TB.card(m, 1, MAGE_WATER, "spent")
	TB.kill(m, lf)
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(m.players[0]["exhaust"].size() + m.players[1]["exhaust"].size()).is_equal(0)


func test_c064_necrovast_gains_2_per_card_in_exhaust() -> void:
	var m := TB.make()
	var nv := TB.unit(m, 0, NECROVAST, 0)                                 # 14/12 (Gatekeeper of the Next World, 2026-11-24)
	for i in 3:
		TB.card(m, 0, MAGE_WATER, "exhaust")
	assert_int(m.atk_of(nv)).is_equal(14 + 6)                             # +2 per card since 2026-11-18
	assert_int(m.def_of(nv)).is_equal(12 + 6)


## 2026-11-24 (Null, Familiar to Roma): no On Summon; the Rune is a once-per-turn ability.
func test_c065_null_has_no_on_summon_and_its_rune_is_an_ability() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	var null_u := TB.special(m, 0, CREEPING_NULL, 0)
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(m.status_count(foe, "paralyse")).is_equal(0)               # the old Paralyse is gone
	assert_str(TB.ability(m, null_u)).is_empty()
	TB.choose_uids(m, [foe])
	assert_int(m.status_count(foe, "rune")).is_equal(1)


func test_c065_creeping_null_destroyed_destroys_a_unit_with_a_rune() -> void:
	var m := TB.make()
	var null_u := TB.unit(m, 0, CREEPING_NULL, 0)
	var foe_r := TB.unit(m, 1, MAGE_WATER, 0)
	var own_r := TB.unit(m, 0, MAGE_FIRE, 1)
	var plain := TB.unit(m, 1, MAGE_FIRE, 1)
	m.apply_status(foe_r, "rune", 1)
	m.apply_status(own_r, "rune", 2)
	TB.kill(m, null_u)
	assert_array(_opts(m)).contains_exactly_in_any_order([foe_r, own_r])   # mandatory, either side
	TB.choose_uids(m, [foe_r])
	assert_str(CF.zone(m, foe_r)).is_equal("spent")
	assert_str(CF.zone(m, own_r)).is_equal("unit")
	assert_str(CF.zone(m, plain)).is_equal("unit")


func test_c065_creeping_null_destroyed_with_no_rune_on_the_field_does_nothing() -> void:
	var m := TB.make()
	var null_u := TB.unit(m, 0, CREEPING_NULL, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	TB.kill(m, null_u)
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(CF.zone(m, foe)).is_equal("unit")


func test_c096_roma_gains_8_per_rune_used() -> void:
	var m := TB.make()
	var roma := _special_with(m, 0, ROMA, 0, {"runes_used": 3})
	assert_int(m.atk_of(roma)).is_equal(24)                               # +8 per Rune since 2026-11-24
	assert_int(m.def_of(roma)).is_equal(24)


func test_c097_legendary_swordsman_gains_20_atk_while_behind_on_hp() -> void:
	var m := TB.make()
	var sw := TB.unit(m, 0, SWORDSMAN, 0)                                 # 40/40 since 2026-11-17
	assert_int(m.atk_of(sw)).is_equal(40)
	m.players[0]["hp"] = 40
	assert_int(m.atk_of(sw)).is_equal(60)


func test_c183_yamata_poisons_a_unit_in_its_column_instead_of_burning_hp() -> void:
	var m := TB.make()
	var yam := TB.unit(m, 0, YAMATA, 0)
	var in_col := TB.unit(m, 1, MAGE_WATER, 3)
	var off_col := TB.unit(m, 1, MAGE_WATER, 1)
	assert_str(TB.ability(m, yam)).is_empty()
	assert_array(CF.offered(m)).contains_exactly_in_any_order([yam, in_col])
	TB.choose_uids(m, [in_col])
	assert_int(m.status_count(in_col, "poison")).is_equal(4)               # 4 since 2026-11-10 (was 6)
	assert_int(m.status_count(off_col, "poison")).is_equal(0)
	var hp1 := CF.hp(m, 1)
	_to_turn_of(m, 0)
	assert_int(CF.hp(m, 1)).is_equal(hp1 - 4)                              # only the Poison's own 4, on their end turn


# ---------------------------------------------------------------- Spirit

# 2026-11-17: "If your opponent Controls the same or more Units" (was: more cards on the Field).
func test_c170_kaya_offers_the_discard_only_while_the_opponent_controls_as_many_units_or_more() -> void:
	var m := TB.make()
	TB.unit(m, 1, MAGE_WATER, 0)                                          # 1 unit against Kaya and an ally
	TB.unit(m, 0, MAGE_WATER, 1)
	TB.set_card(m, 1, MAGIC_CYLINDER, 0)                                  # a set card is not a unit
	TB.special(m, 0, KAYA, 0)
	assert_bool(m.pending.is_empty()).is_true()
	var m2 := TB.make()
	TB.unit(m2, 1, MAGE_WATER, 0)                                         # 1 unit against Kaya's 1: the same
	TB.special(m2, 0, KAYA, 0)
	var hand: Array = m2.players[0]["hand"].duplicate()
	assert_bool(-1 in _opts(m2)).is_true()
	var ap := CF.ap(m2, 0)
	TB.choose_uids(m2, [hand[0]])
	assert_str(CF.zone(m2, hand[0])).is_equal("spent")
	assert_int(CF.ap(m2, 0)).is_equal(ap + 1)


func test_c173_thunderclap_destroyed_paralyses_the_opponents_units_then_is_exhausted() -> void:
	var m := TB.make()
	var tc := TB.unit(m, 0, THUNDERCLAP, 0)
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	TB.kill(m, tc)
	assert_str(CF.zone(m, tc)).is_equal("exhaust")
	assert_int(m.status_count(ally, "paralyse")).is_equal(0)                # 2026-11-18: the opponent's units only
	assert_int(m.status_count(foe, "paralyse")).is_equal(1)



func test_c174_cliff_sacrificed_gains_one_more_ap() -> void:
	var m := TB.make()
	var cliff := TB.unit(m, 0, CLIFF, 0)
	var ap := CF.ap(m, 0)
	assert_str(m.submit(0, {"t": "sacrifice", "uid": cliff})).is_empty()
	assert_int(CF.ap(m, 0)).is_equal(ap + 2)                              # +1 sacrifice, +1 Cliff (was +2)


# 2026-11-17: Boom is an Arcane unit costing 3 Runes (was a Spirit costing 4).
func test_c175_boom_arcane_cost_3_needs_a_unit_with_three_runes() -> void:
	var m := TB.make()
	var boom := TB.card(m, 0, BOOM, "extra")
	assert_int(int(m.extra_cost(boom))).is_equal(3)
	TB.card(m, 0, HYDRA, "spent")
	TB.card(m, 0, FROST_WYVERN, "spent")
	assert_str(m.validate(0, {"t": "spirit", "uid": boom})).is_not_empty()   # Spent units no longer pay
	var two := TB.unit(m, 0, MAGE_WATER, 0)
	m.apply_status(two, "rune", 2)
	assert_str(m.validate(0, {"t": "arcane", "uid": boom})).is_not_empty()   # 2 Runes are not enough
	var three := TB.unit(m, 0, MAGE_WATER, 1)
	m.apply_status(three, "rune", 3)
	assert_str(m.validate(0, {"t": "arcane", "uid": boom})).is_empty()
	assert_str(m.submit(0, {"t": "arcane", "uid": boom, "stance": "atk"})).is_empty()
	assert_array(_opts(m)).contains_exactly([three])
	TB.choose_uids(m, [three])
	TB.choose(m, ["Front row, column 2"])
	assert_str(CF.zone(m, boom)).is_equal("unit")
	assert_str(CF.zone(m, three)).is_equal("spent")
	assert_str(CF.zone(m, two)).is_equal("unit")


func test_c176_tritu_stops_adjacent_units_attacking() -> void:
	var m := CF.p1_battle()
	var tritu := TB.unit(m, 1, TRITU, 0, "atk", 10, 10)
	var beside := TB.unit(m, 1, MAGE_WATER, 1)
	var far := TB.unit(m, 1, MAGE_FIRE, 2)
	TB.unit(m, 0, MAGE_WATER, 0)
	assert_str(m.validate(1, {"t": "attack", "uid": beside})).contains("prevents adjacent units")
	assert_str(m.validate(1, {"t": "attack", "uid": far})).is_empty()
	assert_str(m.validate(1, {"t": "attack", "uid": tritu})).is_empty()


# 2026-11-17: once per turn a Water unit from Draw to Hand (was: from Spent into its column).
func test_c176_tritu_adds_a_water_unit_from_draw_to_hand_once_per_turn() -> void:
	var m := TB.make(7, 0)
	var tritu := TB.unit(m, 0, TRITU, 1, "atk", 10, 10)
	var water := TB.card(m, 0, MAGE_WATER, "draw")
	TB.card(m, 0, MAGE_FIRE, "draw")                                       # not Water
	TB.card(m, 0, SACRED_OFFERINGS, "draw")                                # not a unit
	var spent_water := TB.card(m, 0, MAGE_WATER, "spent")                  # not from Spent any more
	assert_str(TB.ability(m, tritu)).is_empty()
	assert_array(CF.offered(m)).contains_exactly([water])
	TB.choose_uids(m, [water])
	assert_str(CF.zone(m, water)).is_equal("hand")
	assert_str(CF.zone(m, spent_water)).is_equal("spent")
	assert_str(TB.ability(m, tritu)).is_not_empty()                        # once per turn


func test_c177_illusionist_gains_30_atk_on_its_turn() -> void:
	var m := TB.make()
	var ill := TB.unit(m, 0, ILLUSIONIST, 0)
	assert_int(m.atk_of(ill)).is_equal(16 + 30)                          # 16 ATK, +30 since 2026-11-17
	CF.end_turn(m)
	assert_int(m.atk_of(ill)).is_equal(16)
