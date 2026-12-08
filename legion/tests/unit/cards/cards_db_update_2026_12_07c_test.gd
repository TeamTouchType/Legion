extends GdUnitTestSuite
## Third card change list of 7 Dec 2026 ("Legion - Master - Changes (2)", adopted as rules/sources/RLDB Master - Card
## Database (2026-12-07c).csv; design/card-database-update-2026-12-07.md): K1 Arcane Sanct (91) back to a
## start-of-turn Rune, K2 Fusion Laboratory (89) costs 2 and its Fusion Summon no longer loses 1 AP, K3 Venom
## Injection (164) unchanged, K4 Solomon, the Tyrannical (181) +4 ATK and no Eternal, K5 Akiramari (146) two separate
## once-per-turn abilities and no aura, K6 Earthquake (104) one opponent's unit.

const ARCANE_SANCT := 91
const FUSION_LAB := 89
const VENOM_INJECTION := 164
const SOLOMON_TYRANT := 181
const AKIRAMARI := 146
const EARTHQUAKE := 104
const MAGE_WATER := 1              # Basic Mage (Water) 8/8
const MAGE_FIRE := 110
const BEAST_WATER := 4
const PHYS_DRAGON := 116           # Basic Dragon (Physical)
const OWLBEAR := 189               # Fusion: Beast Unit + Physical Unit
const TAG_TEAM_L := 26             # a non-Basic unit


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


func _ability_idx(id: int, label_part: String) -> int:
	var abs: Array = CardScripts.get_entry(id).get("abilities", [])
	for i in abs.size():
		if String(abs[i]["label"]).contains(label_part):
			return i
	return -1


# ------------------------------------------------------------ source and data

# @cards 91,89,164,181,146,104
func test_changed_cards_carry_the_new_sheet_text() -> void:
	var sanct := CardDB.get_def(ARCANE_SANCT)
	assert_str(String(sanct["start_turn"])).is_equal("You can apply 1 Rune to a Unit.")
	assert_str(String(sanct["once_per_turn"])).is_empty()
	var lab := CardDB.get_def(FUSION_LAB)
	assert_int(int(lab["cost"])).is_equal(2)
	assert_str(String(lab["once_per_turn"])).is_equal("You can Fusion Summon using your Units as Tribute.")
	assert_str(String(CardDB.get_def(VENOM_INJECTION)["name"])).is_equal("Venom Injection")
	# 2026-12-08 sheet: Solomon, Akiramari and Earthquake changed again (cards_db_update_2026_12_08_test.gd).
	assert_str(String(CardDB.get_def(SOLOMON_TYRANT)["once_per_turn"])).is_equal(
		"You can Exhaust one of your Adjacent Units to make this Unit gain +4 ATK.")
	var aki := CardDB.get_def(AKIRAMARI)
	assert_str(String(aki["once_per_turn"])).is_equal(
		"You can Summon a Basic Unit from Draw to an Adjacent Zone. You can Destroy one of your Adjacent Basic Units to make this Unit gain +4 ATK/DEF.")
	assert_str(String(aki["ongoing"])).is_empty()
	assert_str(String(CardDB.get_def(EARTHQUAKE)["on_summon"])).is_equal("Change one of your opponent's Units to Defence Stance.")


# ------------------------------------------------------------ K1 Arcane Sanct

# @cards 91
func test_c091_arcane_sanct_rune_is_asked_at_the_start_of_its_controllers_turn() -> void:
	var m := TB.make()
	TB.power(m, 1, ARCANE_SANCT)
	var u := TB.unit(m, 1, MAGE_WATER, 0)
	TB.to_turn2(m)
	assert_str(String(m.pending.get("prompt", ""))).is_equal("Apply 1 Rune to a unit?")
	assert_int(int(m.pending["player"])).is_equal(1)
	assert_str(TB.choose_uids(m, [u])).is_equal("")
	assert_int(m.status_count(u, "rune")).is_equal(1)
	assert_bool(m.pending.is_empty()).is_true()


# ------------------------------------------------------------ K2 Fusion Laboratory

# @cards 89
func test_c089_fusion_laboratory_costs_2_to_play() -> void:
	var m := TB.make()
	var lab := TB.card(m, 0, FUSION_LAB)
	m.players[0]["ap"] = 1
	assert_str(m.validate(0, {"t": "power", "uid": lab})).contains("Not enough AP")
	m.players[0]["ap"] = 2
	assert_str(m.validate(0, {"t": "power", "uid": lab})).is_equal("")


# @cards 89,189
func test_c089_fusion_laboratory_fusion_summon_does_not_lose_ap() -> void:
	var m := TB.make()
	var lab := TB.power(m, 0, FUSION_LAB)
	var b := TB.unit(m, 0, BEAST_WATER, 0)
	var d := TB.unit(m, 0, PHYS_DRAGON, 1)
	var fu := TB.card(m, 0, OWLBEAR, "extra")
	m.players[0]["ap"] = 0
	assert_str(m.submit(0, {"t": "ability", "uid": lab, "idx": 0})).is_equal("")
	assert_str(CF.finish_fusion(m, fu, [b, d], "Front row, column 1")).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, fu)).is_equal("unit")
	assert_int(CF.ap(m, 0)).is_equal(0)
	assert_str(TB.ability(m, lab)).is_equal("Already used this turn.")


# ------------------------------------------------------------ K4 Solomon, the Tyrannical

# @cards 181
# 2026-12-08 sheet: ATK 26 and the +4 is no longer "permanently" (while on the Field).
func test_c181_solomon_gains_4_atk_and_no_eternal() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON_TYRANT, 0)
	var ally := TB.unit(m, 0, MAGE_WATER, 3)
	assert_str(TB.ability(m, sol)).is_equal("")
	assert_str(TB.choose_uids(m, [ally])).is_equal("")
	assert_str(CF.zone(m, ally)).is_equal("exhaust")
	assert_int(m.atk_of(sol)).is_equal(26 + 4)
	assert_int(m.def_of(sol)).is_equal(20)
	assert_int(m.status_count(sol, "eternal")).is_equal(0)
	assert_str(str(m.stat_breakdown(sol)["parts"])).not_contains("permanent")


# ------------------------------------------------------------ K5 Akiramari

# @cards 146
func test_c146_akiramari_has_two_separate_once_per_turn_abilities_and_no_aura() -> void:
	var e := CardScripts.get_entry(AKIRAMARI)
	assert_bool(e.has("aura")).is_false()
	var abs: Array = e["abilities"]
	assert_int(abs.size()).is_equal(2)
	for ab in abs:
		assert_bool(bool(ab.get("opt", false))).is_true()
	assert_int(_ability_idx(AKIRAMARI, "Destroy an adjacent Basic Unit")).is_equal(1)


# @cards 146
func test_c146_akiramari_destroys_an_adjacent_basic_unit_of_yours_for_4_atk_def() -> void:
	var m := TB.make()
	var aki := TB.unit(m, 0, AKIRAMARI, 1)                       # 24/24
	var basic := TB.unit(m, 0, MAGE_WATER, 0)                    # adjacent Basic Unit of yours
	var far := TB.unit(m, 0, MAGE_FIRE, 5)                       # adjacent (diagonal) Basic Unit of yours
	TB.unit(m, 0, TAG_TEAM_L, 2)                                 # adjacent, not Basic
	TB.unit(m, 1, MAGE_WATER, 1)                                 # the opponent's: not adjacent
	var idx := _ability_idx(AKIRAMARI, "Destroy an adjacent Basic Unit")
	assert_str(TB.ability(m, aki, idx)).is_equal("")
	var offered := CF.offered(m)
	assert_bool(basic in offered and far in offered).is_true()
	for u in offered:
		assert_str(String(m.d(u)["category"])).is_equal("basic_unit")
		assert_int(int(m.cards[u]["ctl"])).is_equal(0)
	assert_str(TB.choose_uids(m, [basic])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, basic)).is_equal("spent")
	assert_int(m.atk_of(aki)).is_equal(28)
	assert_int(m.def_of(aki)).is_equal(28)
	assert_str(TB.ability(m, aki, idx)).is_equal("Already used this turn.")
	assert_str(m.validate(0, {"t": "ability", "uid": aki, "idx": 0})).is_not_equal("Already used this turn.")   # separate


# @cards 146
func test_c146_akiramari_gains_nothing_when_the_unit_is_not_destroyed() -> void:
	var m := TB.make()
	var aki := TB.unit(m, 0, AKIRAMARI, 1)
	var basic := TB.unit(m, 0, MAGE_WATER, 0)
	m.apply_status(basic, "eternal", 1)
	assert_str(TB.ability(m, aki, _ability_idx(AKIRAMARI, "Destroy an adjacent Basic Unit"))).is_equal("")
	assert_str(TB.choose_uids(m, [basic])).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(basic)).is_true()
	assert_int(m.atk_of(aki)).is_equal(24)


# @cards 146
func test_c146_akiramari_gain_lasts_while_it_stays_on_the_field() -> void:
	var m := TB.make()
	var aki := TB.unit(m, 0, AKIRAMARI, 1)
	var basic := TB.unit(m, 0, MAGE_WATER, 0)
	assert_str(TB.ability(m, aki, _ability_idx(AKIRAMARI, "Destroy an adjacent Basic Unit"))).is_equal("")
	assert_str(TB.choose_uids(m, [basic])).is_equal("")
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.atk_of(aki)).is_equal(28)                      # no "this turn": it stays
	var mods: Array = m.cards[aki]["mods"]
	assert_str(String(mods[-1]["until"])).is_equal("field")      # not "permanently": lost if it leaves


# ------------------------------------------------------------ K6 Earthquake

# @cards 104
func test_c104_earthquake_needs_an_opposing_unit() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE_WATER, 0)
	var q := TB.card(m, 0, EARTHQUAKE)
	m.players[0]["ap"] = 5
	assert_str(m.validate(0, {"t": "cast", "uid": q})).is_not_empty()


# @cards 104
# 2026-12-08 sheet: to Defence Stance, so the chosen unit is one in Attack Stance.
func test_c104_earthquake_changes_only_the_chosen_opposing_unit() -> void:
	var m := TB.make()
	var a := TB.unit(m, 1, MAGE_WATER, 0, "atk")
	var b := TB.unit(m, 1, MAGE_WATER, 1, "atk")
	TB.cast(m, 0, EARTHQUAKE)
	assert_str(TB.choose_uids(m, [b])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[b]["stance"])).is_equal("def")
	assert_str(String(m.cards[a]["stance"])).is_equal("atk")
