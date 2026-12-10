extends GdUnitTestSuite
## Card database update of 9 Dec 2026 (rules/sources/RLDB Master - Card Database (2026-12-09).csv, the owner's
## "Changes (4)" sheet applied to the 8 Dec source; design/card-database-update-2026-12-09.md): 18 cards changed.

const MAGE_WATER := 1              # Basic Mage (Water) 8/8
const CHIDORI := 24
const HYDRA := 27
const SPY := 55
const RAZEON := 56
const CERBERUS := 58
const NATUREWRATH := 62
const NULL_ROMA := 65
const SACRED_OFFERINGS := 83       # a Spell to set
const BASTION := 93
const DRAGON_RIDER := 135
const MAGICAL_COUNCIL := 139       # a Power, for Counter Transmutation's Spent
const TRIGONAM := 145
const THUNDERCLAP := 173
const COUNTER_TRANSMUTATION := 184
const DO_NOT_OPEN_BOX := 191
const MUSCLE := 198
const SOUL_JUST_BALANCE := 204
const PROPHECY := 211
const KINGPIN := 218
const SUCCUBUS := 221


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


func _labels(m: MatchEngine) -> Array:
	return [] if m.pending.is_empty() else m.pending["options"].map(func(o): return String(o["label"]))


# ------------------------------------------------------------ data

# @cards 56,58,65,93,145,173,221
func test_changed_stats_and_name() -> void:
	var atk := {RAZEON: 38, NULL_ROMA: 32, BASTION: 34, TRIGONAM: 30, THUNDERCLAP: 16, SUCCUBUS: 28}
	for id in atk:
		assert_int(int(CardDB.get_def(id)["atk"])).override_failure_message(str(id)).is_equal(atk[id])
	assert_str(String(CardDB.get_def(CERBERUS)["name"])).is_equal("Underworld Cerberus")


# @cards 24,55,93,184,191,204,211
func test_changed_texts_are_the_sheet_verbatim() -> void:
	assert_str(String(CardDB.get_def(CHIDORI)["once_per_turn"])).is_equal("You can apply 1 Nimble to this Unit, then if this Unit is in the Front Row: apply Reveal to one of your opponent's Spells or Traps; if it is in the Back Row: apply 1 Infiltrate to this Unit.")
	assert_str(String(CardDB.get_def(SPY)["once_per_turn"])).is_equal("You can take -2 HP Damage to choose one: apply Reveal to a Spell or Trap; apply 1 Infiltrate to your Unit.")
	assert_str(String(CardDB.get_def(BASTION)["on_summon"])).is_equal("Apply 1 Shield to this Unit.")
	assert_str(String(CardDB.get_def(DO_NOT_OPEN_BOX)["condition"])).is_equal("If your opponent Reveals or Destroys this Trap:")
	assert_str(String(CardDB.get_def(COUNTER_TRANSMUTATION)["condition"])).is_equal("If your Spell or Trap is Revealed or Destroyed:")
	assert_str(String(CardDB.get_def(SOUL_JUST_BALANCE)["transform"])).is_equal("You can lose -3 AP to Transform this Unit.")
	assert_str(String(CardDB.get_def(PROPHECY)["start_turn"])).is_equal("You can add a Power from Draw to Hand.")


# ------------------------------------------------------------ Units

# @cards 24
func test_c024_chidori_front_row_nimble_then_reveal() -> void:
	var m := TB.make()
	var ch := TB.unit(m, 0, CHIDORI, 0)
	var foe_trap := TB.set_card(m, 1, SACRED_OFFERINGS, 1)
	assert_int(m.status_count(ch, "infiltrate")).is_equal(0)
	assert_str(TB.ability(m, ch)).is_equal("")
	assert_str(TB.choose_uids(m, [foe_trap])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(ch, "nimble")).is_equal(1)
	assert_bool(m.is_face_up(foe_trap)).is_true()
	assert_int(m.status_count(ch, "infiltrate")).is_equal(0)


# @cards 24
func test_c024_chidori_back_row_nimble_then_infiltrate_and_no_on_summon() -> void:
	var m := TB.make()
	var ch := TB.special(m, 0, CHIDORI, 3)
	assert_int(m.status_count(ch, "infiltrate")).is_equal(0)
	assert_str(TB.ability(m, ch)).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(ch, "nimble")).is_equal(1)
	assert_int(m.status_count(ch, "infiltrate")).is_equal(1)


# @cards 27
func test_c027_hydra_infiltrates_itself_on_summon() -> void:
	var m := TB.make()
	var h := TB.special(m, 0, HYDRA, 0)
	_answer_all(m)
	assert_int(m.status_count(h, "infiltrate")).is_equal(1)


# @cards 135
func test_c135_dragon_rider_gives_nimble_to_its_column() -> void:
	var m := TB.make()
	var front := TB.unit(m, 0, MAGE_WATER, 0)
	var rider := TB.unit(m, 0, DRAGON_RIDER, 3)
	var other := TB.unit(m, 0, MAGE_WATER, 1)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, rider)).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(front, "nimble")).is_equal(1)
	assert_int(m.status_count(rider, "nimble")).is_equal(1)
	assert_int(m.status_count(other, "nimble")).is_equal(0)
	assert_int(m.status_count(foe, "nimble")).is_equal(0)


# @cards 198
func test_c198_muscle_blind_and_infiltrate_on_summon_and_start_of_turn() -> void:
	var m := TB.make()
	var mu := TB.special(m, 0, MUSCLE, 0)
	_answer_all(m)
	assert_int(m.status_count(mu, "blind")).is_equal(1)
	assert_int(m.status_count(mu, "infiltrate")).is_equal(1)
	m.emit("start_turn", {"player": 0})
	m.run()
	_answer_all(m)
	assert_int(m.status_count(mu, "blind")).is_equal(2)
	assert_int(m.status_count(mu, "infiltrate")).is_equal(2)


# @cards 218
func test_c218_kingpin_infiltrates_an_adjacent_unit_at_start_of_turn() -> void:
	var m := TB.make()
	var kp := TB.unit(m, 0, KINGPIN, 0)
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	m.emit("start_turn", {"player": 0})
	m.run()
	assert_str(TB.choose_uids(m, [ally])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(ally, "infiltrate")).is_equal(1)
	assert_int(m.status_count(kp, "infiltrate")).is_equal(0)


# ------------------------------------------------------------ Extra Deck

# @cards 56
func test_c056_razeon_reveals_its_own_spells_and_traps_when_destroyed() -> void:
	var m := TB.make()
	var rz := TB.unit(m, 0, RAZEON, 0)
	var mine := TB.set_card(m, 0, SACRED_OFFERINGS, 1)
	var theirs := TB.set_card(m, 1, SACRED_OFFERINGS, 1)
	TB.kill(m, rz, 1)
	_answer_all(m)
	assert_bool(m.is_face_up(mine)).is_true()
	assert_bool(m.is_face_up(theirs)).is_false()


# @cards 62
func test_c062_naturewrath_curse_and_five_poison_on_summon() -> void:
	var m := TB.make()
	var nw := TB.special(m, 0, NATUREWRATH, 0)
	_answer_all(m)
	assert_int(m.status_count(nw, "curse")).is_equal(1)
	assert_int(m.status_count(nw, "poison")).is_equal(5)


# @cards 65
func test_c065_null_applies_rune_and_paralyse() -> void:
	var m := TB.make()
	var nl := TB.unit(m, 0, NULL_ROMA, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, nl)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "rune")).is_equal(1)
	assert_int(m.status_count(foe, "paralyse")).is_equal(1)


# @cards 93
func test_c093_bastion_wyrm_gains_shield() -> void:
	var m := TB.make()
	var bw := TB.special(m, 0, BASTION, 0)
	_answer_all(m)
	assert_int(m.status_count(bw, "eternal")).is_equal(1)


# @cards 145
func test_c145_trigonam_burns_only_your_units_and_burns_to_heal() -> void:
	var m := TB.make()
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var ally := TB.unit(m, 0, MAGE_WATER, 1)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	var tg := TB.special(m, 0, TRIGONAM, 0)
	_answer_all(m)
	assert_int(m.status_count(tg, "burn")).is_equal(8)
	assert_int(m.status_count(ally, "burn")).is_equal(8)
	assert_int(m.status_count(foe, "burn")).is_equal(0)
	var hp: int = m.players[0]["hp"]
	var ap: int = 5
	m.players[0]["ap"] = ap
	assert_str(m.submit(0, {"t": "ability", "uid": tg, "idx": 0})).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(tg, "burn")).is_equal(14)
	assert_int(m.status_count(ally, "burn")).is_equal(14)
	assert_int(m.players[0]["hp"]).is_equal(hp + 10)
	assert_int(m.players[0]["ap"]).is_equal(ap)                   # no AP price any more


# @cards 173
func test_c173_thunderclap_both_players_take_4_per_own_unit() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE_WATER, 1)
	for s in 3:
		TB.unit(m, 1, MAGE_WATER, s)
	var hp0: int = m.players[0]["hp"]
	var hp1: int = m.players[1]["hp"]
	TB.special(m, 0, THUNDERCLAP, 0)
	_answer_all(m)
	assert_int(m.players[1]["hp"]).is_equal(hp1 - 12)
	assert_int(m.players[0]["hp"]).is_equal(hp0 - 8)              # the Thunderclap and the Mage


# @cards 204
func test_c204_soul_of_just_balance_transform_costs_3_ap() -> void:
	var m := TB.make()
	var soul := TB.unit(m, 0, SOUL_JUST_BALANCE, 0)
	var idx := -1
	var abs: Array = CardScripts.get_entry(SOUL_JUST_BALANCE)["abilities"]
	for i in abs.size():
		if abs[i].get("transform", false):
			idx = i
	m.players[0]["ap"] = 2
	assert_str(m.submit(0, {"t": "ability", "uid": soul, "idx": idx})).is_not_empty()
	m.players[0]["ap"] = 3
	assert_str(m.submit(0, {"t": "ability", "uid": soul, "idx": idx})).is_equal("")
	_answer_all(m)
	assert_int(m.players[0]["ap"]).is_equal(0)
	assert_int(int(m.cards[soul]["id"])).is_equal(201)


# @cards 221
func test_c221_succubus_nimble_and_loses_ap_when_destroyed() -> void:
	var m := TB.make()
	var sc := TB.unit(m, 0, SUCCUBUS, 0)
	assert_str(TB.ability(m, sc)).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(sc, "nimble")).is_equal(1)
	TB.kill(m, sc, 1)
	_answer_all(m)
	var next: Array = m.players[0]["ap_next"]
	assert_int(next.size()).is_equal(1)
	assert_int(int(next[0]["n"])).is_equal(-1)


# ------------------------------------------------------------ Powers

# @cards 55
func test_c055_spy_choose_one_reveal_or_infiltrate() -> void:
	var m := TB.make()
	var spy := TB.power(m, 0, SPY)
	var mine := TB.unit(m, 0, MAGE_WATER, 0)
	TB.set_card(m, 1, SACRED_OFFERINGS, 0)
	var hp: int = m.players[0]["hp"]
	assert_str(TB.ability(m, spy)).is_equal("")
	assert_array(_labels(m)).contains(["Reveal a Spell or Trap", "Apply 1 Infiltrate to your unit"])
	assert_str(TB.choose(m, ["Infiltrate"])).is_equal("")
	assert_str(TB.choose_uids(m, [mine])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(mine, "infiltrate")).is_equal(1)
	assert_int(m.players[0]["hp"]).is_equal(hp - 2)


# @cards 211
func test_c211_prophecy_options_and_start_of_turn_power_search() -> void:
	var m := TB.make()
	var pr := TB.power(m, 0, PROPHECY)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	assert_str(TB.ability(m, pr)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	assert_array(_labels(m)).contains_exactly(["1 Nimble", "1 Pierce", "1 Infiltrate", "1 Curse"])
	assert_str(TB.choose(m, ["1 Nimble"])).is_equal("")
	assert_int(m.status_count(foe, "nimble")).is_equal(1)
	var pw := TB.card(m, 0, MAGICAL_COUNCIL, "draw")
	m.emit("start_turn", {"player": 0})
	m.run()
	assert_str(TB.choose_uids(m, [pw])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[pw]["zone"])).is_equal("hand")


# ------------------------------------------------------------ Traps: the new Reveal trigger

# @cards 191
func test_c191_do_not_open_box_answers_the_opponent_revealing_it() -> void:
	var m := TB.make()
	var spy := TB.power(m, 0, SPY)
	var box := TB.set_card(m, 1, DO_NOT_OPEN_BOX, 1)
	var summoned := TB.card(m, 1, MAGE_WATER, "spent")
	assert_str(TB.ability(m, spy)).is_equal("")
	if m.pending.get("kind", "") == "mode":
		assert_str(TB.choose(m, ["Reveal"])).is_equal("")
	assert_str(TB.choose_uids(m, [box])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_bool(CF.labels(m).has("Activate Do Not Open Box")).is_true()
	assert_str(TB.choose(m, ["Activate Do Not Open Box"])).is_equal("")
	assert_str(TB.choose_uids(m, [summoned])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[summoned]["zone"])).is_equal("unit")
	assert_int(GameCore.slot_col(int(m.cards[summoned]["slot"]))).is_equal(1)


# @cards 191
func test_c191_do_not_open_box_ignores_its_owner_revealing_it() -> void:
	var m := TB.make()
	var box := TB.set_card(m, 0, DO_NOT_OPEN_BOX, 1)
	TB.card(m, 0, MAGE_WATER, "spent")
	var rz := TB.unit(m, 0, RAZEON, 0)
	TB.kill(m, rz, 1)                                              # Razeon reveals its owner's own cards
	assert_bool(m.is_face_up(box)).is_true()
	assert_bool(m.pending.get("kind", "") == "trap_response" and CF.labels(m).has("Activate Do Not Open Box")).is_false()


# @cards 184
func test_c184_counter_transmutation_answers_your_spell_or_trap_revealed() -> void:
	var m := TB.make()
	var spy := TB.power(m, 0, SPY)
	TB.set_card(m, 1, COUNTER_TRANSMUTATION, 0)
	var st := TB.set_card(m, 1, SACRED_OFFERINGS, 1)
	TB.card(m, 1, MAGICAL_COUNCIL, "spent")
	assert_str(TB.ability(m, spy)).is_equal("")
	if m.pending.get("kind", "") == "mode":
		assert_str(TB.choose(m, ["Reveal"])).is_equal("")
	assert_str(TB.choose_uids(m, [st])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_bool(CF.labels(m).has("Activate Counter Transmutation")).is_true()
