extends GdUnitTestSuite
## The new cards (ids 210-232) of the owner's 24 Nov 2026 card sheet
## (rules/sources/RLDB Master - Card Database (2026-11-24).csv), each played as its text in data/cards.json says.
## Owner rulings: Through the Looking Glass World (212) and Parasitic Carnivore Plant (220) change Race / Type
## permanently; Spirit Capture Jar (225) moves a Spirit from your own Exhaust to your own Extra Deck; Phoenix Golem
## (217) searches a Unit with the sacrificed Unit's Type OR Race; Prophecy of FATE (211) counts 3 other copies of
## itself (by id) and then its controller wins.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")

const MAGE := TB.FILLER            # Basic Mage (Water) 8/8, cost 1
const FIRE_MAGE := 110
const EARTH_MAGE := 120
const LIGHT_MAGE := 105
const FIRE_WARRIOR := 112
const EARTH_WARRIOR := 122
const WATER_MONSTER := 5
const LIGHT_DRAGON := 106
const WINGS := 80                  # Spell, 0 AP: 1 Nimble to every unit
const TACTICAL := 168              # Power, 1 AP
const ELEMENTAL := 88              # Power, 1 AP
const SANDWORM := 171              # Spirit, 1 Spirit
const KAYA := 170                  # Spirit, 1 Spirit
const TH_SPIKES := 195             # a Trap
const OLD_WAY := 210
const PROPHECY := 211
const LOOKING_GLASS := 212
const PACT := 213
const GREMLIN := 214
const FLEDGLING := 215
const OUTCAST := 216
const GOLEM := 217
const KINGPIN := 218
const UNDERWORLD := 219
const PLANT := 220
const HARPIE := 221
const ARTHUR := 222
const TIGER := 223
const LEAH := 224
const JAR := 225
const NULLIFY := 226
const SWITCHEROO := 227
const INSTANT := 228
const OBSESSIVE := 229
const REGRET := 232                # transformation-only Power of 229
const SWEEPER := 230
const TAUNT := 231
const NEW_IDS := [210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228, 229, 230, 231]


func after_test() -> void:
	BotBudget.restore()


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


## Plays Power `id` from player p's Hand into Power zone `zone` (1-based) through the real command.
func _play_power(m: MatchEngine, p: int, id: int, zone: int) -> int:
	var u := TB.card(m, p, id)
	m.players[p]["ap"] = 10
	assert_str(m.submit(p, {"t": "power", "uid": u})).is_equal("")
	assert_str(TB.choose(m, ["Power zone %d" % zone])).is_equal("")
	return u


## Arcane summons `id` from player p's Extra Deck by tributing `mat` (which gets the Runes it needs) into the
## first free zone, through the real command, and resolves what follows with first options.
func _arcane(m: MatchEngine, p: int, id: int, mat: int) -> int:
	var x := TB.card(m, p, id, "extra")
	m.cards[mat]["runes"] = 4
	assert_str(m.submit(p, {"t": "arcane", "uid": x})).is_equal("")
	if TB.pend_kind(m) == "select":
		assert_str(TB.choose_uids(m, [mat])).is_equal("")
	_answer_all(m)
	return x


## Ends player 0's turn 1 and player 1's turn 2: player 0's turn 3 starts (Setup Phase).
func _to_turn3(m: MatchEngine) -> void:
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)


# ------------------------------------------------------------ data

# @cards 210,211,212,213,214,215,216,217,218,219,220,221,222,223,224,225,226,227,228,229,230,231
func test_new_cards_are_implemented_and_offerable() -> void:
	for id in NEW_IDS:
		assert_bool(CardScripts.is_implemented(id)).override_failure_message(str(id)).is_true()
		assert_str(CardScripts.support_status(id)).override_failure_message(str(id)).is_equal("full")
		assert_bool(CardOffers.is_offerable(id)).override_failure_message(str(id)).is_true()
	# 2026-12-03 sheet: 233-235; 9 Dec batch 4: 236-250; 10 Dec: 251-252; 10 Dec (b): the 13 Tesseract versions deleted.
	assert_int(CardDB.all().size()).is_equal(239)


# ------------------------------------------------------------ 210 The Old Way

# @cards 210
## 2026-12-03 sheet: "Your 2 and 3 Cost Units cost -1 AP" (was every Unit in Hand).
func test_c210_your_2_and_3_cost_units_in_hand_cost_one_less() -> void:
	var m := TB.make()
	TB.power(m, 0, OLD_WAY)
	var unit := TB.card(m, 0, FIRE_MAGE)                      # 1 Cost
	var big := TB.card(m, 0, KINGPIN)                         # 3 Cost
	var spell := TB.card(m, 0, SWEEPER)
	assert_int(m.current_cost(unit)).is_equal(1)
	assert_int(m.current_cost(big)).is_equal(2)
	assert_int(m.current_cost(spell)).is_equal(1)
	m.players[0]["ap"] = 2
	assert_str(m.validate(0, {"t": "summon", "uid": big})).is_equal("")


# @cards 210
## 2026-12-03 sheet: "You can only activate this Power if your Extra Deck does not contain cards" (was: the discount
## was off while the Extra Deck held a Fusion, Arcane or Spirit Unit). Once on the Field, the Extra Deck no longer
## matters.
func test_c210_can_only_be_activated_with_an_empty_extra_deck() -> void:
	var m := TB.make()
	var ow := TB.card(m, 0, OLD_WAY)
	var harpie := TB.card(m, 0, HARPIE, "extra")
	m.players[0]["ap"] = 5
	assert_str(m.validate(0, {"t": "power", "uid": ow})).is_not_empty()
	m.move_to_pile(harpie, "spent")                           # no longer in the Extra Deck
	TB.card(m, 1, ARTHUR, "extra")                            # the opponent's Extra Deck does not matter
	assert_str(m.validate(0, {"t": "power", "uid": ow})).is_equal("")
	_play_power(m, 0, OLD_WAY, 1)
	var unit := TB.card(m, 0, KINGPIN)
	TB.card(m, 0, HARPIE, "extra")
	assert_int(m.current_cost(unit)).is_equal(2)


# @cards 210
func test_c210_only_your_hand_units_and_copies_do_not_stack() -> void:
	var m := TB.make()
	TB.power(m, 0, OLD_WAY, 0)
	TB.power(m, 0, OLD_WAY, 1)
	var mine := TB.card(m, 0, KINGPIN)
	var theirs := TB.card(m, 1, KINGPIN)
	var in_draw := TB.card(m, 0, KINGPIN, "draw")
	assert_int(m.current_cost(mine)).is_equal(2)
	assert_int(m.current_cost(theirs)).is_equal(3)
	assert_int(m.current_cost(in_draw)).is_equal(3)


# ------------------------------------------------------------ 211 Prophecy of FATE

# @cards 211
func test_c211_playing_a_fourth_copy_wins_the_duel() -> void:
	var m := TB.make()
	for s in 3:
		TB.power(m, 0, PROPHECY, s)
	_play_power(m, 0, PROPHECY, 4)
	_answer_all(m)
	assert_int(m.winner).is_equal(0)
	assert_str(m.phase).is_equal(MatchEngine.PHASE_OVER)


# @cards 211
func test_c211_fewer_than_three_other_copies_do_not_win() -> void:
	var m := TB.make()
	TB.power(m, 0, PROPHECY, 0)
	TB.power(m, 0, PROPHECY, 1)
	TB.power(m, 0, TACTICAL, 2)
	_play_power(m, 0, PROPHECY, 4)
	_answer_all(m)
	assert_int(m.winner).is_equal(-1)


# @cards 211
func test_c211_the_opponents_copies_do_not_count() -> void:
	var m := TB.make()
	for s in 3:
		TB.power(m, 1, PROPHECY, s)
	_play_power(m, 0, PROPHECY, 1)
	_answer_all(m)
	assert_int(m.winner).is_equal(-1)


# @cards 211
func test_c211_once_per_turn_applies_one_of_four_statuses() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, PROPHECY)
	var foe := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	# 2026-12-08 sheet: Reveal replaces Debilitate. Superseded by 9 Dec sheet: Nimble replaces Reveal.
	assert_array(CF.labels(m)).contains(["1 Nimble", "1 Pierce", "1 Infiltrate", "1 Curse"])
	assert_str(TB.choose(m, ["1 Pierce"])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "pierce")).is_equal(1)
	assert_str(TB.ability(m, pw)).is_equal("Already used this turn.")


# ------------------------------------------------------------ 212 Through the Looking Glass World

# @cards 212
func test_c212_every_unit_on_the_field_becomes_the_declared_race_while_the_power_stays() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, LOOKING_GLASS)
	var a := TB.unit(m, 0, MAGE, 0)
	var b := TB.unit(m, 1, FIRE_WARRIOR, 0)
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_array(CF.labels(m)).contains(["Dragon", "Monster"])
	assert_str(TB.choose(m, ["Dragon"])).is_equal("")
	_answer_all(m)
	assert_str(m.unit_race(a)).is_equal("Dragon")
	assert_str(m.unit_race(b)).is_equal("Dragon")
	_to_turn3(m)
	assert_str(m.unit_race(a)).is_equal("Dragon")
	assert_str(m.unit_race(b)).is_equal("Dragon")


# @cards 212
func test_c212_once_per_turn() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, LOOKING_GLASS)
	TB.unit(m, 0, MAGE, 0)
	assert_str(TB.ability(m, pw)).is_equal("")
	_answer_all(m)
	assert_str(TB.ability(m, pw)).is_equal("Already used this turn.")


# ------------------------------------------------------------ 213 Faustian Pact with Roma

# @cards 213
func test_c213_your_extra_deck_summon_gains_one_ap() -> void:
	var m := TB.make()
	var pact := TB.power(m, 0, PACT)
	var mat := TB.unit(m, 0, MAGE, 0)
	var ap_before := 0
	var x := TB.card(m, 0, ARTHUR, "extra")
	m.cards[mat]["runes"] = 1
	m.players[0]["ap"] = 3
	ap_before = 3
	assert_str(m.submit(0, {"t": "arcane", "uid": x})).is_equal("")
	if TB.pend_kind(m) == "select":
		TB.choose_uids(m, [mat])
	_answer_all(m)
	assert_bool(m.unit_on_field(x)).is_true()
	assert_int(CF.ap(m, 0)).is_equal(ap_before + 1)
	assert_bool(m.on_field(pact)).is_true()


# @cards 213
func test_c213_an_opponents_extra_deck_summon_destroys_it_and_deals_ten() -> void:
	var m := CF.p1_main()
	var pact := TB.power(m, 0, PACT)
	var mat := TB.unit(m, 1, MAGE, 0)
	_arcane(m, 1, ARTHUR, mat)
	assert_bool(m.on_field(pact)).is_false()
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_int(CF.hp(m, 1)).is_equal(60)


# @cards 213
func test_c213_a_summon_from_hand_does_nothing() -> void:
	var m := TB.make()
	var pact := TB.power(m, 0, PACT)
	TB.summon(m, 0, MAGE, 0)
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(19)                       # 20 - 1, no gain
	assert_bool(m.on_field(pact)).is_true()


# @cards 213
func test_c213_an_opponents_summon_from_hand_does_nothing() -> void:
	var m := CF.p1_main()
	var pact := TB.power(m, 0, PACT)
	TB.summon(m, 1, MAGE, 0)
	_answer_all(m)
	assert_bool(m.on_field(pact)).is_true()
	assert_int(CF.hp(m, 0)).is_equal(60)


# ------------------------------------------------------------ 214 Demolitions Gremlin

# @cards 214
func test_c214_destroyed_by_an_effect_destroys_your_adjacent_units() -> void:
	var m := TB.make()
	var g := TB.unit(m, 0, GREMLIN, 0)
	var adj1 := TB.unit(m, 0, MAGE, 1)
	var adj2 := TB.unit(m, 0, MAGE, 4)                          # diagonal
	var far := TB.unit(m, 0, MAGE, 2)
	var foe := TB.unit(m, 1, MAGE, 0)
	TB.kill(m, g)
	_answer_all(m)
	assert_bool(m.unit_on_field(adj1)).is_false()
	assert_bool(m.unit_on_field(adj2)).is_false()
	assert_bool(m.unit_on_field(far)).is_true()
	assert_bool(m.unit_on_field(foe)).is_true()


# @cards 214
func test_c214_destroyed_in_battle_destroys_the_attacker_too() -> void:
	var m := CF.p1_battle()
	var g := TB.unit(m, 0, GREMLIN, 0)
	var adj := TB.unit(m, 0, MAGE, 1)
	var att := TB.unit(m, 1, MAGE, 0)
	assert_str(TB.attack(m, att, g)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(g)).is_false()
	assert_bool(m.unit_on_field(adj)).is_false()
	assert_bool(m.unit_on_field(att)).is_false()


# @cards 214
func test_c214_debilitated_gremlin_does_nothing() -> void:
	var m := TB.make()
	var g := TB.unit(m, 0, GREMLIN, 0)
	var adj := TB.unit(m, 0, MAGE, 1)
	m.cards[g]["st"]["debilitate"] = 1
	TB.kill(m, g)
	_answer_all(m)
	assert_bool(m.unit_on_field(adj)).is_true()


# ------------------------------------------------------------ 215 Fledgling Cosmic Dragon

# @cards 215
func test_c215_sacrificed_applies_one_nimble_to_a_unit() -> void:
	var m := TB.make()
	var dr := TB.unit(m, 0, FLEDGLING, 0)
	var other := TB.unit(m, 0, MAGE, 1)
	assert_str(m.submit(0, {"t": "sacrifice", "uid": dr})).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_str(TB.choose_uids(m, [other])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(other, "nimble")).is_equal(1)


# @cards 215
func test_c215_tributed_for_an_arcane_summon_applies_nimble() -> void:
	var m := TB.make()
	var dr := TB.unit(m, 0, FLEDGLING, 0)
	var x := TB.card(m, 0, ARTHUR, "extra")
	m.cards[dr]["runes"] = 1
	m.players[0]["ap"] = 3
	assert_str(m.submit(0, {"t": "arcane", "uid": x})).is_equal("")
	if TB.pend_kind(m) == "select" and CF.offered(m).has(dr):
		TB.choose_uids(m, [dr])
	CF.place(m, "Front row, column 1")
	for i in 6:
		if m.pending.is_empty():
			break
		if CF.offered(m).has(x) and String(m.pending["prompt"]).contains("Nimble"):
			TB.choose_uids(m, [x])
		else:
			_first(m)
	assert_bool(m.unit_on_field(x)).is_true()
	assert_int(m.status_count(x, "nimble")).is_equal(1)


# ------------------------------------------------------------ 216 Draconic Outcast

# @cards 216
func test_c216_doubles_the_burn_on_a_unit() -> void:
	var m := TB.make()
	var o := TB.unit(m, 0, OUTCAST, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	m.cards[foe]["st"]["burn"] = 5
	assert_str(TB.ability(m, o)).is_equal("")
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "burn")).is_equal(10)
	assert_str(TB.ability(m, o)).is_equal("Already used this turn.")


# @cards 216
func test_c216_needs_a_unit_with_burn() -> void:
	var m := TB.make()
	var o := TB.unit(m, 0, OUTCAST, 0)
	TB.unit(m, 1, MAGE, 0)
	assert_str(TB.ability(m, o)).is_equal("No legal target.")


# ------------------------------------------------------------ 217 Phoenix Golem

## Player 0: Golem in the front middle zone, Draw holding a Fire Warrior, an Earth Warrior and an Earth Mage.
func _golem_board(m: MatchEngine) -> Dictionary:
	var g := TB.unit(m, 0, GOLEM, 1)
	m.players[0]["draw"] = []
	var fire_w := TB.card(m, 0, FIRE_WARRIOR, "draw")
	var earth_w := TB.card(m, 0, EARTH_WARRIOR, "draw")
	var earth_m := TB.card(m, 0, EARTH_MAGE, "draw")
	return {"golem": g, "fire_w": fire_w, "earth_w": earth_w, "earth_m": earth_m}


# @cards 217
func test_c217_sacrificing_an_adjacent_unit_searches_its_type_or_race() -> void:
	var m := TB.make()
	var b := _golem_board(m)
	var fm := TB.unit(m, 0, FIRE_MAGE, 0)                       # adjacent: a Fire Mage
	assert_str(m.submit(0, {"t": "sacrifice", "uid": fm})).is_equal("")
	var offered := CF.offered(m)
	assert_array(offered).contains([b["fire_w"], b["earth_m"]])   # same Type, same Race
	assert_bool(offered.has(b["earth_w"])).is_false()
	assert_str(TB.choose_uids(m, [b["fire_w"]])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, b["fire_w"])).is_equal("hand")


# @cards 217
func test_c217_a_non_adjacent_sacrifice_does_not_trigger() -> void:
	var m := TB.make()
	var b := _golem_board(m)
	m.move_unit_slot(b["golem"], 0)                             # Golem front left
	var far := TB.unit(m, 0, FIRE_MAGE, 5)                      # back right: not adjacent to it
	assert_str(m.submit(0, {"t": "sacrifice", "uid": far})).is_equal("")
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(CF.zone(m, b["fire_w"])).is_equal("draw")


# @cards 217
func test_c217_the_search_is_optional_and_reads_a_changed_race() -> void:
	var m := TB.make()
	var b := _golem_board(m)
	var u := TB.unit(m, 0, WATER_MONSTER, 2)
	m.cards[u]["race_o"] = "Warrior"                            # its Race was changed on the Field
	assert_str(m.submit(0, {"t": "sacrifice", "uid": u})).is_equal("")
	assert_array(CF.offered(m)).contains([b["fire_w"], b["earth_w"]])
	assert_str(CF.decline(m)).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, b["fire_w"])).is_equal("draw")
	assert_str(CF.zone(m, b["earth_w"])).is_equal("draw")


# ------------------------------------------------------------ 218 Kingpin of the Marked Claw

# @cards 218
func test_c218_lose_ten_hp_to_exhaust_an_opponents_spent_card() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KINGPIN, 0)
	var s := TB.card(m, 1, MAGE, "spent")
	TB.card(m, 0, MAGE, "spent")
	assert_str(TB.ability(m, k)).is_equal("")
	assert_array(CF.offered(m)).contains_exactly([s])
	assert_str(TB.choose_uids(m, [s])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, s)).is_equal("exhaust")
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_str(TB.ability(m, k)).is_equal("Already used this turn.")


# @cards 218
func test_c218_needs_a_card_in_the_opponents_spent() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KINGPIN, 0)
	assert_str(TB.ability(m, k)).is_equal("No legal target.")
	assert_int(CF.hp(m, 0)).is_equal(60)


# ------------------------------------------------------------ 219 Underworld King

# @cards 219
func test_c219_on_summon_can_apply_eight_burn() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE, 0)
	TB.special(m, 0, UNDERWORLD, 0)
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(foe, "burn")).is_equal(8)
	var m2 := TB.make()
	var foe2 := TB.unit(m2, 1, MAGE, 0)
	TB.special(m2, 0, UNDERWORLD, 0)
	assert_str(CF.decline(m2)).is_equal("")
	assert_int(m2.status_count(foe2, "burn")).is_equal(0)


# @cards 219
func test_c219_once_per_turn_adds_a_power_from_spent_or_draw() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, UNDERWORLD, 0)
	var in_spent := TB.card(m, 0, TACTICAL, "spent")
	var in_draw := TB.card(m, 0, ELEMENTAL, "draw")
	TB.card(m, 0, SWEEPER, "spent")
	assert_str(TB.ability(m, k)).is_equal("")
	assert_array(CF.offered(m)).contains_exactly_in_any_order([in_spent, in_draw])
	assert_str(TB.choose_uids(m, [in_spent])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, in_spent)).is_equal("hand")
	assert_str(TB.ability(m, k)).is_equal("Already used this turn.")


# ------------------------------------------------------------ 220 Parasitic Carnivore Plant

# @cards 220
## 2026-12-02 (owner: "Parasite should be on summon"): On Summon, optional; the once-per-turn ability is gone.
## Full coverage: tests/unit/rules/rules_playtest_2026_12_02_test.gd.
func test_c220_changes_every_unit_on_the_field_to_earth_permanently() -> void:
	var m := TB.make()
	var a := TB.unit(m, 0, FIRE_MAGE, 1)
	var b := TB.unit(m, 1, LIGHT_MAGE, 0)
	var pl := TB.summon(m, 0, PLANT, 0)
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_str(TB.choose(m, ["Yes"])).is_equal("")
	_answer_all(m)
	assert_str(m.unit_type(a)).is_equal("Earth")
	assert_str(m.unit_type(b)).is_equal("Earth")
	_to_turn3(m)
	assert_str(m.unit_type(b)).is_equal("Earth")
	assert_array(CardScripts.get_entry(PLANT).get("abilities", [])).is_empty()
	assert_str(TB.ability(m, pl)).is_equal("No such ability.")


# @cards 220
func test_c220_not_destroyed_by_battle_with_an_earth_unit() -> void:
	var m := CF.p1_battle()
	var pl := TB.unit(m, 0, PLANT, 0)
	var att := TB.unit(m, 1, EARTH_MAGE, 0, "atk", 40)
	assert_str(TB.attack(m, att, pl)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(pl)).is_true()
	assert_int(CF.hp(m, 0)).is_equal(44)                        # the battle Damage still applies (40 - 24)


# @cards 220
func test_c220_destroyed_by_battle_with_another_type() -> void:
	var m := CF.p1_battle()
	var pl := TB.unit(m, 0, PLANT, 0)
	var att := TB.unit(m, 1, LIGHT_MAGE, 0, "atk", 40)
	assert_str(TB.attack(m, att, pl)).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(pl)).is_false()


# ------------------------------------------------------------ 221 Succubus Harpie

# @cards 221
func test_c221_fusion_of_a_monster_unit_and_a_light_unit() -> void:
	var m := TB.make()
	var mon := TB.unit(m, 0, WATER_MONSTER, 0)
	var light := TB.unit(m, 0, LIGHT_DRAGON, 1)
	var h := TB.card(m, 0, HARPIE, "extra")
	assert_bool(CF.fusion_mats_ok(m, HARPIE, [mon, light])).is_true()
	assert_bool(CF.fusion_mats_ok(m, HARPIE, [mon, TB.unit(m, 0, MAGE, 2)])).is_false()
	assert_array(m.fusion_candidates(0, ["field"])).contains([h])


# @cards 221
func test_c221_an_opponents_sacrifice_costs_them_one_ap() -> void:
	var m := CF.p1_main()
	TB.unit(m, 0, HARPIE, 0)
	var u := TB.unit(m, 1, MAGE, 0)
	m.players[1]["ap"] = 2
	assert_str(m.submit(1, {"t": "sacrifice", "uid": u})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 1)).is_equal(2)                         # +1 for the sacrifice, -1 Harpie


# @cards 221
func test_c221_your_own_sacrifice_costs_nothing() -> void:
	var m := TB.make()
	TB.unit(m, 0, HARPIE, 0)
	var u := TB.unit(m, 0, MAGE, 1)
	m.players[0]["ap"] = 2
	assert_str(m.submit(0, {"t": "sacrifice", "uid": u})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(3)


# @cards 221
# Superseded by 9 Dec sheet: On Leave now loses 1 AP at the start of your next turn (was: gain 1 AP).
func test_c221_on_destruction_gain_one_ap_next_turn() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HARPIE, 0)
	TB.kill(m, h)
	_answer_all(m)
	_to_turn3(m)
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 1)


# ------------------------------------------------------------ 222 Noble Arthur

# @cards 222
func test_c222_on_summon_can_double_the_runes_on_a_unit() -> void:
	var m := TB.make()
	var u := TB.unit(m, 1, MAGE, 0)
	m.apply_status(u, "rune", 3)
	TB.special(m, 0, ARTHUR, 0)
	assert_array(CF.offered(m)).contains_exactly([u])
	assert_str(TB.choose_uids(m, [u])).is_equal("")
	_answer_all(m)
	assert_int(m.status_count(u, "rune")).is_equal(6)


# @cards 222
func test_c222_optional_and_skipped_without_runes() -> void:
	var m := TB.make()
	var u := TB.unit(m, 1, MAGE, 0)
	m.apply_status(u, "rune", 2)
	TB.special(m, 0, ARTHUR, 0)
	assert_str(CF.decline(m)).is_equal("")
	assert_int(m.status_count(u, "rune")).is_equal(2)
	var m2 := TB.make()
	TB.unit(m2, 1, MAGE, 0)
	TB.special(m2, 0, ARTHUR, 0)
	assert_bool(m2.pending.is_empty()).is_true()


# ------------------------------------------------------------ 223 Tiger Mage

# @cards 223
func test_c223_protecting_a_unit_your_powers_cost_one_less() -> void:
	var m := TB.make()
	var t := TB.unit(m, 0, TIGER, 0)
	var pw := TB.card(m, 0, TACTICAL)
	var their_pw := TB.card(m, 1, TACTICAL)
	assert_int(m.current_cost(pw)).is_equal(1)
	TB.unit(m, 0, MAGE, 3)                                      # behind the Tiger Mage: it is Protecting
	assert_int(m.current_cost(pw)).is_equal(0)
	assert_int(m.current_cost(their_pw)).is_equal(1)
	m.cards[t]["st"]["debilitate"] = 1
	assert_int(m.current_cost(pw)).is_equal(1)


# @cards 223
func test_c223_protected_by_a_unit_your_powers_cannot_be_destroyed() -> void:
	var m := TB.make()
	TB.unit(m, 0, TIGER, 3)
	var mine := TB.power(m, 0, TACTICAL)
	var theirs := TB.power(m, 1, TACTICAL)
	TB.kill(m, mine)
	assert_bool(m.on_field(mine)).is_false()                    # not protected yet
	mine = TB.power(m, 0, TACTICAL, 1)
	TB.unit(m, 0, MAGE, 0)                                      # in front of the Tiger Mage
	TB.kill(m, mine)
	TB.kill(m, theirs)
	assert_bool(m.on_field(mine)).is_true()
	assert_bool(m.on_field(theirs)).is_false()


# ------------------------------------------------------------ 224 Leah

# @cards 224
func test_c224_on_summon_eternal_and_pierce_on_itself() -> void:
	var m := TB.make()
	var l := TB.special(m, 0, LEAH, 0)
	_answer_all(m)
	assert_int(m.status_count(l, "eternal")).is_equal(1)
	assert_int(m.status_count(l, "pierce")).is_equal(1)


# @cards 224
func test_c224_once_per_turn_permanently_reduces_a_hand_cards_cost() -> void:
	var m := TB.make()
	var l := TB.unit(m, 0, LEAH, 0)
	var h := TB.card(m, 0, KINGPIN)
	m.cards[h]["st"]["retain"] = 5
	assert_str(TB.ability(m, l)).is_equal("")
	assert_str(TB.choose_uids(m, [h])).is_equal("")
	_answer_all(m)
	assert_int(m.current_cost(h)).is_equal(2)
	assert_str(TB.ability(m, l)).is_equal("Already used this turn.")
	_to_turn3(m)
	assert_int(m.current_cost(h)).is_equal(2)


# ------------------------------------------------------------ 225 Spirit Capture Jar

## Player 1 (active, Main Phase) Spirit summons Flying Sandworm with one 1-cost unit from their Spent; resolves
## up to player 0's Trap prompt.
func _p1_spirit(m: MatchEngine) -> int:
	var worm := TB.card(m, 1, SANDWORM, "extra")
	var mat := TB.card(m, 1, MAGE, "spent")
	assert_str(m.submit(1, {"t": "spirit", "uid": worm})).is_equal("")
	assert_str(TB.choose_uids(m, [mat])).is_equal("")
	_until_trap(m)
	return worm


# @cards 225
func test_c225_destroys_a_summoned_spirit_then_recovers_your_own_spirit() -> void:
	var m := CF.p1_main()
	var jar := TB.set_card(m, 0, JAR, 0)
	var mine := TB.card(m, 0, KAYA, "exhaust")
	var worm := _p1_spirit(m)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_str(TB.choose(m, ["Activate Spirit Capture Jar"])).is_equal("")
	assert_bool(m.unit_on_field(worm)).is_false()
	assert_str(CF.zone(m, worm)).is_equal("exhaust")
	assert_array(CF.offered(m)).contains_exactly([mine])        # your own Exhaust only (not the Sandworm)
	assert_str(TB.choose_uids(m, [mine])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, mine)).is_equal("extra")
	assert_str(CF.zone(m, jar)).is_equal("spent")


# @cards 225
func test_c225_not_offered_for_a_non_spirit_summon() -> void:
	var m := CF.p1_main()
	TB.set_card(m, 0, JAR, 0)
	TB.summon(m, 1, MAGE, 0)
	assert_str(TB.pend_kind(m)).is_not_equal("trap_response")


# @cards 225
func test_c225_the_recovery_is_optional() -> void:
	var m := CF.p1_main()
	TB.set_card(m, 0, JAR, 0)
	var mine := TB.card(m, 0, KAYA, "exhaust")
	_p1_spirit(m)
	assert_str(TB.choose(m, ["Activate Spirit Capture Jar"])).is_equal("")
	assert_str(CF.decline(m)).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, mine)).is_equal("exhaust")


# ------------------------------------------------------------ 226 Spell Nullification

# @cards 226
## 2026-12-03 sheet: just "Negate the activation." The negated Spell goes to Spent (owner ruling: it would have gone
## there), no AP is refunded and the opponent no longer gains 1 AP.
func test_c226_negates_a_cast_spell_which_goes_to_spent() -> void:
	var m := CF.p1_main()
	TB.set_card(m, 0, NULLIFY, 0)
	var foe := TB.unit(m, 1, MAGE, 0)
	var sp := TB.cast(m, 1, WINGS)                              # 0 AP: AP stays 20
	_until_trap(m)
	assert_str(TB.choose(m, ["Activate Spell Nullification"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, sp)).is_equal("spent")
	assert_int(m.status_count(foe, "nimble")).is_equal(0)       # the Spell did nothing
	assert_int(CF.ap(m, 1)).is_equal(20)                        # no refund, no +1 AP


# @cards 226
func test_c226_negates_an_activated_set_spell() -> void:
	var m := CF.p1_main()
	TB.set_card(m, 0, NULLIFY, 0)
	var sp := TB.set_card(m, 1, WINGS, 0)
	m.players[1]["ap"] = 2
	assert_str(m.submit(1, {"t": "activate_set", "uid": sp})).is_equal("")
	_until_trap(m)
	assert_str(TB.choose(m, ["Activate Spell Nullification"])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, sp)).is_equal("spent")
	assert_int(CF.ap(m, 1)).is_equal(2)


# @cards 226
func test_c226_does_not_answer_a_power_or_an_ability() -> void:
	var m := CF.p1_main()
	TB.set_card(m, 0, NULLIFY, 0)
	_play_power(m, 1, TACTICAL, 1)
	assert_str(TB.pend_kind(m)).is_not_equal("trap_response")
	_answer_all(m)
	var o := TB.unit(m, 1, OUTCAST, 0)
	var foe := TB.unit(m, 0, MAGE, 0)
	m.cards[foe]["st"]["burn"] = 2
	assert_str(TB.ability(m, o)).is_equal("")
	TB.choose_uids(m, [foe])
	assert_str(TB.pend_kind(m)).is_not_equal("trap_response")


# ------------------------------------------------------------ 227 Localised Fissure (was The Ol' Switcheroo)

# @cards 227
func test_c227_switching_the_attacker_to_defense_stops_the_attack() -> void:
	var m := CF.p1_battle()
	TB.set_card(m, 0, SWITCHEROO, 0)
	var d := TB.unit(m, 0, MAGE, 0)
	var att := TB.unit(m, 1, MAGE, 0, "atk", 20)
	assert_str(TB.attack(m, att, d)).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_str(TB.choose(m, ["Activate Localised Fissure"])).is_equal("")
	assert_str(TB.choose_uids(m, [att])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[att]["stance"])).is_equal("def")
	assert_bool(m.unit_on_field(d)).is_true()
	assert_int(CF.hp(m, 0)).is_equal(60)


# @cards 227
func test_c227_switching_the_defender_to_defense_saves_the_hp() -> void:
	var m := CF.p1_battle()
	TB.set_card(m, 0, SWITCHEROO, 0)
	var d := TB.unit(m, 0, MAGE, 0, "atk", 8, 30)
	var att := TB.unit(m, 1, MAGE, 0, "atk", 20)
	assert_str(TB.attack(m, att, d)).is_equal("")
	assert_str(TB.choose(m, ["Activate Localised Fissure"])).is_equal("")
	assert_str(TB.choose_uids(m, [d])).is_equal("")
	_answer_all(m)
	assert_str(String(m.cards[d]["stance"])).is_equal("def")
	assert_bool(m.unit_on_field(d)).is_true()                   # 20 ATK against 30 DEF
	assert_int(CF.hp(m, 0)).is_equal(60)
	assert_int(CF.hp(m, 1)).is_equal(50)


# ------------------------------------------------------------ 228 Instant Gratification

# @cards 228
## 2026-12-10 sheet: the 10 Damage is On Leave ("If this Spell leaves the Field"): it lands as the cast Spell goes to
## Spent; next turn only -2 AP and no Battle Phase.
func test_c228_two_ap_and_ten_damage_now_then_minus_two_ap_and_no_battle_next_turn() -> void:
	var m := TB.make()
	TB.cast(m, 0, INSTANT)
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(22)
	assert_int(CF.hp(m, 0)).is_equal(50)
	CF.end_turn(m)
	_answer_all(m)
	TB.to_battle(m)                                             # player 1 is not affected
	assert_str(m.phase).is_equal(MatchEngine.PHASE_BATTLE)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.active).is_equal(0)
	assert_int(CF.hp(m, 0)).is_equal(50)                        # no Damage at the start of the turn any more
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 2)
	assert_str(m.submit(0, {"t": "next_phase"})).is_equal("")
	assert_str(m.phase).is_equal(MatchEngine.PHASE_MAIN2)       # no Battle Phase this turn


# @cards 228
func test_c228_only_the_next_turn_is_affected() -> void:
	var m := TB.make()
	TB.cast(m, 0, INSTANT)
	_answer_all(m)
	_to_turn3(m)
	assert_int(CF.hp(m, 0)).is_equal(50)
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.turn).is_equal(5)
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP)
	assert_str(m.submit(0, {"t": "next_phase"})).is_equal("")
	assert_str(m.phase).is_equal(MatchEngine.PHASE_BATTLE)


# @cards 229
func test_c229_hand_cards_cost_one_less_this_turn() -> void:
	var m := TB.make()
	var h := TB.card(m, 0, KINGPIN)
	var s := TB.card(m, 0, SWEEPER)
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(m.current_cost(h)).is_equal(2)
	assert_int(m.current_cost(s)).is_equal(0)
	m.cards[h]["st"]["retain"] = 5
	_to_turn3(m)
	assert_int(m.current_cost(h)).is_equal(3)


# @cards 229,232
## 2026-12-10 sheet: "Move one of your Powers from the Field to Hand" is gone: with a free Power zone nothing moves.
func test_c229_keeps_your_power_and_transforms_into_shameful_regret() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TACTICAL, 0)
	var theirs := TB.power(m, 1, TACTICAL, 0)
	var u := TB.cast(m, 0, OBSESSIVE)
	assert_str(TB.pend_kind(m)).is_equal("slot")                # no Power to pick: straight to the zone
	assert_str(TB.choose(m, ["Power zone 3"])).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	assert_str(CF.zone(m, u)).is_equal("power")
	assert_int(int(m.players[0]["powers"][2])).is_equal(u)
	assert_bool(m.on_field(pw)).is_true()
	assert_bool(m.on_field(theirs)).is_true()
	assert_int(CF.ap(m, 0)).is_equal(20)                        # 0 AP Spell, nothing paid for the Power


# @cards 229,232
## 2026-12-10 (owner): every Power zone taken: the player must pick one of their Powers; it goes to Spent and Shameful
## Regret takes its zone.
func test_c229_with_full_power_zones_the_picked_power_goes_to_spent() -> void:
	var m := TB.make()
	var pws := []
	for s in GameCore.POWER_SLOTS:
		pws.append(TB.power(m, 0, TACTICAL, s))
	var u := TB.card(m, 0, OBSESSIVE)
	m.players[0]["ap"] = 3
	assert_str(m.validate(0, {"t": "cast", "uid": u})).is_equal("")
	assert_str(m.submit(0, {"t": "cast", "uid": u})).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_bool(CF.labels(m).has("Skip")).is_false()            # mandatory
	assert_str(TB.choose_uids(m, [pws[1]])).is_equal("")
	assert_array(CF.labels(m)).contains_exactly(["Power zone 2"])
	_answer_all(m)
	assert_str(CF.zone(m, pws[1])).is_equal("spent")
	assert_int(int(m.players[0]["powers"][1])).is_equal(u)
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)


# @cards 229,232
func test_c229_without_a_power_nothing_moves() -> void:
	var m := TB.make()
	var theirs := TB.power(m, 1, TACTICAL, 0)
	var u := TB.cast(m, 0, OBSESSIVE)
	assert_str(TB.pend_kind(m)).is_equal("slot")                # straight to Shameful Regret's zone
	_answer_all(m)
	assert_bool(m.on_field(theirs)).is_true()
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	assert_str(CF.zone(m, u)).is_equal("power")


# @cards 229,232
func test_c229_an_activated_set_copy_also_becomes_the_power() -> void:
	var m := TB.make()
	var u := TB.set_card(m, 0, OBSESSIVE, 0)
	assert_str(m.submit(0, {"t": "activate_set", "uid": u})).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	assert_str(CF.zone(m, u)).is_equal("power")
	assert_int(int(m.players[0]["backrow"][0])).is_equal(-1)


# @cards 232
func test_c232_is_transformation_only_and_scripted() -> void:
	assert_int(CardDB.transforms_into(OBSESSIVE)).is_equal(REGRET)
	assert_bool(CardDB.is_collectible(REGRET)).is_false()
	assert_bool(CardScripts.is_implemented(REGRET)).is_true()
	assert_bool(CardOffers.is_offerable(REGRET)).is_false()
	assert_str(String(CardDB.get_def(REGRET)["category"])).is_equal("power")


# @cards 232
func test_c232_each_copy_takes_one_ap_at_the_start_of_your_turn() -> void:
	var m := TB.make()
	TB.power(m, 0, REGRET, 0)
	TB.power(m, 0, REGRET, 1)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.ap(m, 1)).is_equal(GameCore.BASE_AP)          # the opponent is not affected
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 2)
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 2)      # every turn while on the Field


# @cards 232
## 2026-12-03 sheet: "This Power cannot be Destroyed", so the penalty stays (destroying it used to end it).
func test_c232_cannot_be_destroyed_so_the_penalty_stays() -> void:
	var m := TB.make()
	var u := TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	_to_turn3(m)
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 1)
	TB.kill(m, u)
	assert_bool(m.on_field(u)).is_true()
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 1)


# ------------------------------------------------------------ 230 Contracted Sweeper

# @cards 230
func test_c230_destroys_a_spell_or_trap() -> void:
	var m := TB.make()
	var t := TB.set_card(m, 1, TH_SPIKES, 0)
	var pw := TB.power(m, 1, TACTICAL)
	var u := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 3
	assert_str(m.submit(0, {"t": "cast", "uid": u})).is_equal("")
	assert_array(CF.offered(m)).contains_exactly([t])
	assert_str(TB.choose_uids(m, [t])).is_equal("")
	_answer_all(m)
	assert_bool(m.on_field(t)).is_false()
	assert_bool(m.on_field(pw)).is_true()
	assert_int(CF.ap(m, 0)).is_equal(2)


# @cards 230
func test_c230_needs_a_target_and_never_picks_itself() -> void:
	var m := TB.make()
	var u := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 3
	assert_str(m.validate(0, {"t": "cast", "uid": u})).is_equal("No legal target.")
	var set_sw := TB.set_card(m, 0, SWEEPER, 1)
	assert_str(m.validate(0, {"t": "activate_set", "uid": set_sw})).is_equal("No legal target.")


# ------------------------------------------------------------ 231 Taunt

## Casts Taunt for player 0 with `mine` (Defense) against `theirs` (Attack) and resolves it.
func _taunt(m: MatchEngine, mine: int, theirs: int) -> void:
	var u := TB.card(m, 0, TAUNT)
	m.players[0]["ap"] = 3
	assert_str(m.submit(0, {"t": "cast", "uid": u})).is_equal("")
	assert_str(TB.choose_uids(m, [mine])).is_equal("")
	assert_str(TB.choose_uids(m, [theirs])).is_equal("")
	_answer_all(m)


# @cards 231
func test_c231_opponent_takes_the_difference_when_your_def_is_higher() -> void:
	var m := TB.make()
	var mine := TB.unit(m, 0, MAGE, 0, "def", 8, 20)
	var theirs := TB.unit(m, 1, MAGE, 0, "atk", 12, 8)
	_taunt(m, mine, theirs)
	assert_int(CF.hp(m, 1)).is_equal(52)
	assert_bool(m.unit_on_field(mine)).is_true()
	assert_bool(m.unit_on_field(theirs)).is_true()


# @cards 231
func test_c231_lower_def_destroys_your_unit_and_deals_nothing() -> void:
	var m := TB.make()
	var mine := TB.unit(m, 0, MAGE, 0, "def", 8, 10)
	var theirs := TB.unit(m, 1, MAGE, 0, "atk", 12, 8)
	_taunt(m, mine, theirs)
	assert_int(CF.hp(m, 1)).is_equal(60)
	assert_bool(m.unit_on_field(mine)).is_false()


# @cards 231
func test_c231_equal_values_do_nothing() -> void:
	var m := TB.make()
	var mine := TB.unit(m, 0, MAGE, 0, "def", 8, 12)
	var theirs := TB.unit(m, 1, MAGE, 0, "atk", 12, 8)
	_taunt(m, mine, theirs)
	assert_int(CF.hp(m, 1)).is_equal(60)
	assert_bool(m.unit_on_field(mine)).is_true()


# @cards 231
func test_c231_needs_your_defense_unit_and_their_attack_unit() -> void:
	var m := TB.make()
	var u := TB.card(m, 0, TAUNT)
	m.players[0]["ap"] = 3
	TB.unit(m, 0, MAGE, 0, "atk")
	TB.unit(m, 1, MAGE, 0, "atk")
	assert_str(m.validate(0, {"t": "cast", "uid": u})).is_equal("No legal target.")
	var m2 := TB.make()
	var u2 := TB.card(m2, 0, TAUNT)
	m2.players[0]["ap"] = 3
	TB.unit(m2, 0, MAGE, 0, "def")
	TB.unit(m2, 1, MAGE, 0, "def")
	assert_str(m2.validate(0, {"t": "cast", "uid": u2})).is_equal("No legal target.")


# @cards 228
func test_c228_the_phase_button_skips_to_recovery_on_the_blocked_turn() -> void:
	var m := TB.make()
	TB.cast(m, 0, INSTANT)
	_answer_all(m)
	_to_turn3(m)
	var label := ""
	for a in MatchView.actions_for(m, 0):
		if a["t"] == "next_phase":
			label = String(a["label"])
	assert_str(label).is_equal("Go to Recovery")


# ------------------------------------------------------------ bot

# @cards 210,211,212,213,214,215,216,217,218,219,220,221,222,223,224,225,226,227,228,229,230,231
func test_bots_play_the_new_cards_with_only_legal_commands() -> void:
	BotBudget.small()
	var deck := [210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 225, 226, 227, 228, 229, 230, 231,
		WATER_MONSTER, LIGHT_DRAGON, FIRE_MAGE, EARTH_MAGE, LIGHT_MAGE, MAGE, 221, 222, 223, 224]
	for seed_value in [3, 17]:
		var m := MatchEngine.new()
		m.setup([deck.duplicate(), deck.duplicate()], 0, seed_value, {})
		var bots := [BotBrain.new(0, seed_value), BotBrain.new(1, seed_value + 1)]
		var refused := []
		var steps := 0
		while m.winner == -1 and m.turn <= 12 and steps < 600:
			steps += 1
			var p: int = int(m.pending["player"]) if not m.pending.is_empty() else m.active
			var cmd: Dictionary = bots[p].decide(m)
			if cmd.is_empty():
				break
			var err := m.submit(p, cmd)
			if err != "":
				refused.append("%s -> %s" % [cmd, err])
				if m.pending.is_empty():
					m.submit(p, {"t": "next_phase"})
				else:
					break
		assert_array(refused).override_failure_message(str(refused)).is_empty()
		var seen := 0
		var text := TB.log_text(m)
		for id in NEW_IDS:
			if text.contains(String(CardDB.get_def(id)["name"])):
				seen += 1
		assert_int(seen).override_failure_message("new cards seen in the log: %d" % seen).is_greater_equal(6)
		assert_bool(m.winner != -1 or m.turn > 12).override_failure_message("stuck at turn %d after %d steps" % [m.turn, steps]).is_true()
