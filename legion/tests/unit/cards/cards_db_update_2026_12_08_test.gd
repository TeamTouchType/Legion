extends GdUnitTestSuite
## Card database update of 8 Dec 2026 (rules/sources/RLDB Master - Card Database (2026-12-08).csv;
## design/card-database-update-2026-12-08.md): Tribute Materials hold a bare Arcane / Spirit number, Alasdair the
## Invoker (15) sits after Alasdair the Inventor (40), and 16 cards changed behaviour (9, 11, 19, 57, 67, 70, 79, 104,
## 172, 175, 181, 198, 201, 211; 146 and 40 text only). Also the owner's An Auspicious Premonition (235) bug: a
## declared Basic Unit name shows the Type the player's own deck holds (was always the Water one).

const TAG_TEAM_F := 9
const TAG_TEAM_W := 10
const TAG_TEAM_J := 11
const INVOKER := 15
const LOAK := 19
const INVENTOR := 40
const GEOLOCK := 57
const VOID_BASILISK := 67
const KRAKESHIN := 70
const AKAKAIJU := 79
const EARTHQUAKE := 104
const AKIRAMARI := 146
const TYDE := 172
const BOOM := 175
const SOLOMON_TYRANT := 181
const SOLOMON_CAPTAIN := 37        # a 3-cost Unit, used as a card in Hand
const TRAP_HOLE := 194             # Trap Hole of Suppression, a Trap to set
const MUSCLE := 198
const HERETIC := 201
const PROPHECY := 211
const PREMONITION := 235
const MAGE_WATER := 1              # Basic Mage (Water) 8/8
const MAGE_FIRE := 110             # Basic Mage (Fire) 8/8, same name as 1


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


## A match whose player 0 deck is `deck0` (player 1 has filler); player 0's Main Phase 1, turn 1.
func _match_with_deck(deck0: Array) -> MatchEngine:
	var m := MatchEngine.new()
	var filler := []
	for i in 20:
		filler.append(MAGE_WATER)
	m.setup([deck0, filler], 0, CF.SEED, {"hidden_response_windows": false})
	return m


# ------------------------------------------------------------ source and data

# @cards 9,11,19,40,57,67,70,79,104,146,172,175,181,198,201,211
func test_changed_cards_carry_the_new_sheet_text() -> void:
	var opt := {
		TAG_TEAM_F: "You can apply 1 Paralyse to a Unit in this Column.",
		TAG_TEAM_J: "You can apply 1 Curse to a Unit in this Column.",
		GEOLOCK: "You can apply 1 Infiltrate and 1 Nimble to a Unit.",
		KRAKESHIN: "You can apply 1 Curse and 1 Blind to a Unit in this Column.",
		AKIRAMARI: "You can Summon a Basic Unit from Draw to an Adjacent Zone. You can Destroy one of your Adjacent Basic Units to make this Unit gain +4 ATK/DEF.",
		TYDE: "You can Destroy a Spell or Trap.",
		BOOM: "You can remove 1 Rune from a Unit, then apply 1 Rune to a Unit.",
		SOLOMON_TYRANT: "You can Exhaust one of your Adjacent Units to make this Unit gain +4 ATK.",
		MUSCLE: "",
		HERETIC: "You can take -8 HP Damage to choose one: Destroy a Power; apply 1 Retain to a card in Hand.",
		# Superseded by 9 Dec sheet: Nimble replaces Reveal (cards_db_update_2026_12_09_test.gd).
		PROPHECY: "You can apply 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse to a Unit.",
	}
	for id in opt:
		assert_str(String(CardDB.get_def(id)["once_per_turn"])).override_failure_message(str(id)).is_equal(opt[id])
	var summon := {
		LOAK: "Apply 1 Curse to one of your opponent's Unprotected Units in this Column, then this Unit's Base ATK/DEF become the ATK/DEF of that Unit.",
		GEOLOCK: "You can change the Stance of your opponent's Unprotected Units.",
		VOID_BASILISK: "You can apply 1 Debilitate to a Unit in this Column.",
		AKAKAIJU: "You can apply 1 Infiltrate to a Unit.",
		EARTHQUAKE: "Change one of your opponent's Units to Defence Stance.",
		BOOM: "You can Destroy a Unit with a Rune.",
	}
	for id in summon:
		assert_str(String(CardDB.get_def(id)["on_summon"])).override_failure_message(str(id)).is_equal(summon[id])
	assert_str(String(CardDB.get_def(MUSCLE)["ongoing"])).is_equal(
		"If this Unit's Attack does not Destroy the Attacked Unit: this Unit gains +4 ATK.")
	assert_str(String(CardDB.get_def(INVENTOR)["transform"])).is_equal("If you Fusion Summon: you can Transform this Unit.")   # 9 Dec (b): "Unit"
	assert_int(int(CardDB.get_def(SOLOMON_TYRANT)["atk"])).is_equal(26)


func test_arcane_and_spirit_costs_read_from_a_bare_number() -> void:
	var costs := {62: ["arcane", 2], 63: ["arcane", 3], 222: ["arcane", 1], 224: ["arcane", 4],
		160: ["spirit", 2], 170: ["spirit", 1], 177: ["spirit", 3]}
	for id in costs:
		var d := CardDB.get_def(id)
		assert_str(String(d["cost_kind"])).is_equal(costs[id][0])
		assert_int(int(d["cost"])).is_equal(costs[id][1])
	assert_that(CardDB.get_def(96)["cost"]).is_null()            # Roma: "?"
	assert_str(String(CardDB.get_def(62)["material"])).is_empty()


func test_alasdair_the_invoker_follows_alasdair_the_inventor() -> void:
	var ids: Array = CardDB.all().map(func(d): return int(d["id"]))
	assert_int(ids.find(INVOKER)).is_equal(ids.find(INVENTOR) + 1)


# ------------------------------------------------------------ Tag Teams

# @cards 9
func test_c009_tag_team_f_applies_paralyse_in_its_column() -> void:
	var m := TB.make()
	var tf := TB.unit(m, 0, TAG_TEAM_F, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, tf)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_int(m.status_count(foe, "paralyse")).is_equal(1)
	assert_int(m.status_count(foe, "debilitate")).is_equal(0)


# @cards 11
func test_c011_tag_team_j_applies_curse_in_its_column() -> void:
	var m := TB.make()
	var tj := TB.unit(m, 0, TAG_TEAM_J, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, tj)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_int(m.status_count(foe, "curse")).is_equal(1)
	assert_int(m.status_count(foe, "debilitate")).is_equal(0)


# @cards 10
func test_c010_tag_team_w_still_applies_debilitate() -> void:
	var m := TB.make()
	var tw := TB.unit(m, 0, TAG_TEAM_W, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, tw)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_int(m.status_count(foe, "debilitate")).is_equal(1)


# ------------------------------------------------------------ 19 Shapeshifter Loak

# @cards 19
func test_c019_loak_curses_the_unit_then_copies_its_atk_def() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 0, "atk", 14, 12)
	var loak := TB.special(m, 0, LOAK, 0)
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "curse")).is_equal(1)
	assert_int(m.status_count(foe, "debilitate")).is_equal(0)
	assert_int(m.atk_of(loak)).is_equal(14)
	assert_int(m.def_of(loak)).is_equal(12)


# ------------------------------------------------------------ 57 Geolock Colossus

# @cards 57
func test_c057_geolock_changes_unprotected_stances_on_summon() -> void:
	var m := TB.make()
	var front := TB.unit(m, 1, MAGE_WATER, 0, "atk")
	var behind := TB.unit(m, 1, MAGE_WATER, 3, "atk")            # protected by `front`
	var other := TB.unit(m, 1, MAGE_WATER, 2, "def")
	TB.special(m, 0, GEOLOCK, 1)
	assert_str(TB.choose(m, ["Yes"])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[front]["stance"])).is_equal("def")
	assert_str(String(m.cards[other]["stance"])).is_equal("atk")
	assert_str(String(m.cards[behind]["stance"])).is_equal("atk")


# @cards 57
func test_c057_geolock_once_per_turn_is_only_infiltrate_and_nimble() -> void:
	var abs: Array = CardScripts.get_entry(GEOLOCK)["abilities"]
	assert_int(abs.size()).is_equal(1)
	assert_str(String(abs[0]["label"])).is_equal("Apply 1 Infiltrate and 1 Nimble to a unit")


# ------------------------------------------------------------ 67 Void Basilisk

# @cards 67
func test_c067_void_basilisk_applies_one_debilitate_on_summon() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	TB.special(m, 0, VOID_BASILISK, 0)
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "debilitate")).is_equal(1)


# ------------------------------------------------------------ 70 Krakeshin

# @cards 70
func test_c070_krakeshin_applies_curse_and_blind_in_its_column() -> void:
	var m := TB.make()
	var kr := TB.unit(m, 0, KRAKESHIN, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, kr)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_int(m.status_count(foe, "curse")).is_equal(1)
	assert_int(m.status_count(foe, "blind")).is_equal(1)
	assert_int(m.status_count(foe, "debilitate")).is_equal(0)


# ------------------------------------------------------------ 79 Akakaiju

# @cards 79
func test_c079_akakaiju_can_apply_infiltrate_to_any_unit_on_summon() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 2, "atk")               # another column
	TB.special(m, 0, AKAKAIJU, 0)
	assert_bool(foe in CF.offered(m)).is_true()
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "infiltrate")).is_equal(1)
	assert_str(String(m.cards[foe]["stance"])).is_equal("atk")


# ------------------------------------------------------------ 104 Earthquake

# @cards 104
func test_c104_earthquake_puts_an_opposing_attack_stance_unit_in_defence() -> void:
	var m := TB.make()
	var a := TB.unit(m, 1, MAGE_WATER, 0, "atk")
	var b := TB.unit(m, 1, MAGE_WATER, 1, "def")
	var c := TB.unit(m, 1, MAGE_WATER, 4, "atk")                 # protected: still a legal target
	TB.cast(m, 0, EARTHQUAKE)
	var offered := CF.offered(m)
	assert_bool(a in offered and c in offered).is_true()
	assert_bool(b in offered).is_false()                          # already in Defence: nothing to change
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[c]["stance"])).is_equal("def")
	assert_str(String(m.cards[a]["stance"])).is_equal("atk")


# @cards 104
func test_c104_earthquake_needs_an_opposing_unit_in_attack_stance() -> void:
	var m := TB.make()
	TB.unit(m, 1, MAGE_WATER, 0, "def")
	var q := TB.card(m, 0, EARTHQUAKE)
	m.players[0]["ap"] = 5
	assert_str(m.validate(0, {"t": "cast", "uid": q})).is_not_empty()


# ------------------------------------------------------------ 146 Akiramari (text only)

# @cards 146
func test_c146_akiramari_destroys_only_your_own_adjacent_basic_units() -> void:
	var abs: Array = CardScripts.get_entry(AKIRAMARI)["abilities"]
	var ab: Dictionary = abs[_ability_idx(AKIRAMARI, "Destroy")]
	assert_str(String(ab["ops"][0]["sel"]["side"])).is_equal("self")
	assert_bool(bool(ab["ops"][0]["sel"]["adjacent"])).is_true()


# ------------------------------------------------------------ 172 Tyde

# @cards 172
func test_c172_tyde_destroys_a_spell_or_trap() -> void:
	var m := TB.make()
	var tyde := TB.unit(m, 0, TYDE, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	var trap := TB.set_card(m, 1, TRAP_HOLE, 0)
	assert_str(TB.ability(m, tyde)).is_equal("")
	var offered := CF.offered(m)
	assert_bool(trap in offered).is_true()
	assert_bool(foe in offered).is_false()
	assert_str(TB.choose_uids(m, [trap])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, trap)).is_equal("spent")
	assert_int(m.status_count(foe, "debilitate")).is_equal(0)


# ------------------------------------------------------------ 175 Boom

# @cards 175
func test_c175_boom_destroys_a_unit_with_a_rune_on_summon_and_leaves_stances() -> void:
	var m := TB.make()
	var runed := TB.unit(m, 1, MAGE_WATER, 0, "atk")
	var plain := TB.unit(m, 1, MAGE_WATER, 1, "atk")
	m.apply_status(runed, "rune", 1)
	TB.special(m, 0, BOOM, 0)
	assert_array(CF.offered(m)).contains_exactly([runed])
	assert_str(TB.choose_uids(m, [runed])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, runed)).is_equal("spent")
	assert_str(String(m.cards[plain]["stance"])).is_equal("atk")


# @cards 175
func test_c175_boom_moves_a_rune_once_per_turn() -> void:
	var m := TB.make()
	var boom := TB.unit(m, 0, BOOM, 0)
	var runed := TB.unit(m, 1, MAGE_WATER, 0)
	var mine := TB.unit(m, 0, MAGE_WATER, 1)
	m.apply_status(runed, "rune", 2)
	assert_str(TB.ability(m, boom)).is_equal("")
	assert_str(TB.choose_uids(m, [runed])).is_equal("")
	assert_str(TB.choose_uids(m, [mine])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, runed)).is_equal("unit")
	assert_int(m.status_count(runed, "rune")).is_equal(1)
	assert_int(m.status_count(mine, "rune")).is_equal(1)
	assert_str(TB.ability(m, boom)).is_equal("Already used this turn.")


# ------------------------------------------------------------ 181 Solomon, the Tyrannical

# @cards 181
func test_c181_solomon_exhausts_an_adjacent_unit_for_4_atk_while_on_the_field() -> void:
	var m := TB.make()
	var sol := TB.unit(m, 0, SOLOMON_TYRANT, 0)                  # 26/20
	var beside := TB.unit(m, 0, MAGE_WATER, 1)                    # adjacent, another column
	var far := TB.unit(m, 0, MAGE_WATER, 2)                       # not adjacent
	assert_int(m.atk_of(sol)).is_equal(26)
	assert_str(TB.ability(m, sol)).is_equal("")
	var offered := CF.offered(m)
	assert_bool(beside in offered).is_true()
	assert_bool(far in offered).is_false()
	assert_str(TB.choose_uids(m, [beside])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, beside)).is_equal("exhaust")
	assert_int(m.atk_of(sol)).is_equal(30)
	assert_str(String((m.cards[sol]["mods"] as Array)[-1]["until"])).is_equal("field")


# ------------------------------------------------------------ 198 Muscle of the Marked Claw

# @cards 198
func test_c198_muscle_has_no_once_per_turn_ability() -> void:
	assert_bool(CardScripts.get_entry(MUSCLE).has("abilities")).is_false()


# @cards 198
func test_c198_muscle_gains_4_atk_when_its_attack_does_not_destroy() -> void:
	var m := CF.p1_battle()
	var mus := TB.unit(m, 1, MUSCLE, 0)                           # 20/6
	var wall := TB.unit(m, 0, MAGE_WATER, 0, "def", null, 30)
	assert_str(TB.attack(m, mus, wall)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(wall)).is_true()
	assert_int(m.atk_of(mus)).is_equal(24)
	assert_str(String((m.cards[mus]["mods"] as Array)[-1]["until"])).is_equal("field")


# @cards 198
func test_c198_muscle_gains_nothing_when_its_attack_destroys() -> void:
	var m := CF.p1_battle()
	var mus := TB.unit(m, 1, MUSCLE, 0)
	var foe := TB.unit(m, 0, MAGE_WATER, 0, "atk")
	assert_str(TB.attack(m, mus, foe)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(foe)).is_false()
	assert_int(m.atk_of(mus)).is_equal(20)


# @cards 198
func test_c198_muscle_gains_stack_across_attacks() -> void:
	var m := CF.p1_battle()
	var mus := TB.unit(m, 1, MUSCLE, 0)
	var wall := TB.unit(m, 0, MAGE_WATER, 0, "def", null, 40)
	assert_str(TB.attack(m, mus, wall)).is_equal("")
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.active).is_equal(1)
	TB.to_battle(m)
	assert_str(TB.attack(m, mus, wall)).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(mus)).is_equal(28)


# ------------------------------------------------------------ 201 Heretic of Divine Pantheon

# @cards 201
func test_c201_heretic_retain_no_longer_reduces_the_cost() -> void:
	var m := TB.make()
	var her := TB.unit(m, 0, HERETIC, 0)
	var h := TB.card(m, 0, SOLOMON_CAPTAIN)
	TB.power(m, 1, PROPHECY)                                       # a Power, so both choices are open
	var printed := int(CardDB.get_def(SOLOMON_CAPTAIN)["cost"])
	assert_str(TB.ability(m, her)).is_equal("")
	assert_array(CF.labels(m)).contains_exactly(["Destroy a Power", "Apply 1 Retain to a card in Hand"])
	assert_str(TB.choose(m, ["Retain"])).is_equal("")
	assert_str(TB.choose_uids(m, [h])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(h, "retain")).is_equal(1)
	assert_int(m.current_cost(h)).is_equal(printed)
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 8)


# ------------------------------------------------------------ 211 Prophecy of FATE

# @cards 211
# Superseded by 9 Dec sheet: the options are 1 Nimble, 1 Pierce, 1 Infiltrate or 1 Curse (Reveal gone, Debilitate
# still gone); the Curse is the debuff left on the list.
func test_c211_prophecy_offers_reveal_instead_of_debilitate() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, PROPHECY)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_array(CF.labels(m)).contains_exactly(["1 Nimble", "1 Pierce", "1 Infiltrate", "1 Curse"])
	assert_str(TB.choose(m, ["1 Curse"])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "curse")).is_equal(1)
	assert_int(m.status_count(foe, "reveal")).is_equal(0)
	assert_bool(m.has_any_debuff(foe)).is_true()


# ------------------------------------------------------------ 235 An Auspicious Premonition (owner bug)

## The option of the pending choice labelled `label`, or {}.
func _option(pd: Dictionary, label: String) -> Dictionary:
	for o in pd.get("options", []):
		if String(o["label"]) == label:
			return o
	return {}


# @cards 235
func test_c235_declared_basic_is_the_type_in_your_deck() -> void:
	var deck := []
	for i in 20:
		deck.append(MAGE_FIRE)
	var m := _match_with_deck(deck)
	TB.cast(m, 0, PREMONITION)
	assert_int(int(_option(m.pending, "Basic Mage").get("def_id", -1))).is_equal(MAGE_FIRE)
	var view: Dictionary = MatchView.build(m, 0)["pending"]
	var card: Dictionary = _option(view, "Basic Mage").get("card", {})
	assert_int(int(card.get("id", -1))).is_equal(MAGE_FIRE)
	assert_str(String(card.get("type", ""))).is_equal("Fire")


# @cards 235
func test_c235_declared_name_shows_the_type_with_most_copies_in_your_deck() -> void:
	var deck := []
	for i in 12:
		deck.append(MAGE_FIRE)
	for i in 8:
		deck.append(MAGE_WATER)
	var m := _match_with_deck(deck)
	TB.cast(m, 0, PREMONITION)
	assert_int(int(_option(m.pending, "Basic Mage").get("def_id", -1))).is_equal(MAGE_FIRE)


# @cards 235
func test_c235_drawing_a_basic_of_the_declared_name_and_type_is_the_declared_card() -> void:
	var deck := []
	for i in 20:
		deck.append(MAGE_FIRE)
	var m := _match_with_deck(deck)
	var hp0 := CF.hp(m, 0)
	TB.cast(m, 0, PREMONITION)
	assert_str(TB.choose(m, ["Basic Mage"])).is_equal("")
	_answer_all(m)
	assert_str(TB.log_text(m)).contains("draws the declared card")
	assert_int(CF.hp(m, 0)).is_equal(hp0)


## Card sheet of 9 Dec 2026 (b): multi-target and reverse transforms in the data.
func test_batch4_tesseract_and_alasdair_transform_data() -> void:
	assert_array(CardDB.transform_targets(236)).is_equal([237, 238, 239, 240, 241, 242, 243])
	assert_array(CardDB.transform_targets(244)).is_equal([245, 246, 247, 248, 249, 250])
	assert_array(CardDB.transform_targets(237)).is_equal([236])
	assert_int(CardDB.transforms_from(237)).is_equal(236)
	assert_bool(CardDB.is_collectible(236)).is_true()
	assert_bool(CardDB.is_collectible(237)).is_false()
	assert_str(String(CardDB.get_def(236).get("condition", ""))).is_equal("")
	assert_str(String(CardDB.get_def(244).get("condition", ""))).is_equal("")
	assert_int(CardDB.transforms_into(15)).is_equal(40)
	assert_int(CardDB.transforms_into(40)).is_equal(15)
	assert_bool(CardDB.is_collectible(40)).is_true()
	assert_bool(CardDB.is_collectible(15)).is_false()
	assert_int(CardDB.transformation_base(15)).is_equal(40)
	assert_int(CardDB.transformation_base(40)).is_equal(40)
