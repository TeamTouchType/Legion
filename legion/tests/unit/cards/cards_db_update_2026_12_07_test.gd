extends GdUnitTestSuite
## Card database update of 7 Dec 2026 (rules/sources/RLDB Master - Card Database (2026-12-07).csv): nine cards
## renamed, 168 and 169 swapped names (168 Options is disabled, 169 is Tactical Arrangements with an optional
## discard), Shen (21) lost its On Summon Cleanse and now weakens the opponent's summons only from Defence Stance,
## and Dragon Rider's (135) Dragon gains +10 ATK/DEF. The Arcane and Spirit costs moved to Tribute Materials.

const SHEN := 21
const BATTLE_KOMODO := 35          # 12/6, cost 1, no On Summon
const DRAGON_RIDER := 135
const DRAGON_WATER := 2            # Basic Dragon (Water) 8/8
const OPTIONS := 168
const TACTICAL := 169
const INVENTOR := 40               # Alasdair the Inventor: transforms into 15 after you Fusion Summon
const INVOKER := 15                # Alasdair the Invoker: transformation-only
const OWLBEAR := 189               # Fusion: Beast Unit + Physical Unit
const BEAST := 4                   # Basic Beast (Water)
const PHYS_DRAGON := 116           # Basic Dragon (Physical)


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


func _transform_idx(m: MatchEngine, uid: int) -> int:
	var abs: Array = m.script_of(uid).get("abilities", [])
	for i in abs.size():
		if abs[i].get("transform", false):
			return i
	return -1


# ------------------------------------------------------------ names

func test_renamed_cards_carry_the_new_names() -> void:
	var names := {24: "Chidori, Monk of Stealth", 34: "Cave Dragon", 72: "Wukong, Monk of Agility",
		100: "Cragg Urchin", 149: "Mark of Desire", 212: "Mirror of Metamorphosis", 213: "Faustian Pact",
		233: "Reaper Crab", 234: "Bottomless Sinkhole", OPTIONS: "Options", TACTICAL: "Tactical Arrangements",
		164: "Venom Injection", INVENTOR: "Alasdair the Inventor", INVOKER: "Alasdair the Invoker"}
	for id in names:
		assert_str(String(CardDB.get_def(id)["name"])).is_equal(names[id])


# ------------------------------------------------------------ Arcane / Spirit costs from Tribute Materials

func test_arcane_and_spirit_costs_still_read_from_the_sheet() -> void:
	var costs := {62: ["arcane", 2], 63: ["arcane", 3], 64: ["arcane", 1], 97: ["arcane", 4], 224: ["arcane", 4],
		160: ["spirit", 2], 170: ["spirit", 1], 177: ["spirit", 3], 209: ["spirit", 2]}
	for id in costs:
		var d := CardDB.get_def(id)
		assert_str(String(d["cost_kind"])).is_equal(costs[id][0])
		assert_int(int(d["cost"])).is_equal(costs[id][1])
		assert_str(String(d["material"])).not_contains("Arcane")
	assert_that(CardDB.get_def(96)["cost"]).is_null()            # Roma: "? Arcane"


# ------------------------------------------------------------ 168 / 169

# @cards 168
func test_c168_options_is_disabled() -> void:
	assert_bool(CardDB.is_disabled(OPTIONS)).is_true()
	assert_bool(CardDB.is_disabled(TACTICAL)).is_false()


# @cards 169
func test_c169_tactical_arrangements_draws_then_may_keep_its_hand() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TACTICAL, 0)
	var top: int = m.players[0]["draw"].back()
	var hand: int = m.players[0]["hand"].size()
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_str(String(m.cards[top]["zone"])).is_equal("hand")
	assert_str(TB.choose(m, ["Skip"])).is_equal("")               # the discard is optional
	assert_int(m.players[0]["hand"].size()).is_equal(hand + 1)
	assert_str(TB.ability(m, pw)).is_not_equal("")                 # once per turn


# @cards 169
func test_c169_tactical_arrangements_can_discard() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TACTICAL, 0)
	var top: int = m.players[0]["draw"].back()
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_str(TB.choose_uids(m, [top])).is_equal("")
	assert_str(String(m.cards[top]["zone"])).is_equal("spent")


# @cards 169
func test_c169_no_longer_draws_at_the_start_of_the_turn() -> void:
	assert_bool(CardScripts.get_entry(TACTICAL).has("on")).is_false()


# ------------------------------------------------------------ 21 Shen the World Dragon

# @cards 21
func test_c021_shen_in_defence_weakens_an_opposing_summon_by_eight() -> void:
	var m := CF.p1_main()
	TB.unit(m, 0, SHEN, 0, "def")
	var k := TB.summon(m, 1, BATTLE_KOMODO, 0)
	_answer_all(m)
	assert_int(m.atk_of(k)).is_equal(12 - 8)


# @cards 21
func test_c021_shen_in_attack_does_nothing_to_a_summon() -> void:
	var m := CF.p1_main()
	TB.unit(m, 0, SHEN, 0, "atk")
	var k := TB.summon(m, 1, BATTLE_KOMODO, 0)
	_answer_all(m)
	assert_int(m.atk_of(k)).is_equal(12)


# @cards 21
func test_c021_shen_loss_lasts_while_the_unit_is_on_the_field() -> void:
	var m := CF.p1_main()
	TB.unit(m, 0, SHEN, 0, "def")
	var k := TB.summon(m, 1, BATTLE_KOMODO, 0)
	_answer_all(m)
	m.move_to_pile(k, "hand")
	m.place_unit(k, 1, 1, "atk")
	assert_int(m.atk_of(k)).is_equal(12)                          # not "permanently": gone after leaving


# @cards 21
func test_c021_shen_has_no_on_summon_cleanse() -> void:
	var m := TB.make()
	var s := TB.summon(m, 0, SHEN, 0)
	_answer_all(m)
	assert_int(m.status_count(s, "cleanse")).is_equal(0)


# ------------------------------------------------------------ 135 Dragon Rider

# @cards 135
func test_c135_rider_gives_its_dragon_ten_atk_and_ten_def() -> void:
	var m := TB.make()
	var dragon := TB.unit(m, 0, DRAGON_WATER, 0)
	TB.summon(m, 0, DRAGON_RIDER, 3)
	assert_int(m.atk_of(dragon)).is_equal(8 + 10)
	assert_int(m.def_of(dragon)).is_equal(6 + 10)


# ------------------------------------------------------------ 40 -> 15 Alasdair (changes sheet, 7 Dec)

# @cards 40,15
func test_c040_alasdair_transforms_into_the_invoker_and_the_invoker_is_not_collectible() -> void:
	assert_int(CardDB.transforms_into(INVENTOR)).is_equal(INVOKER)
	assert_bool(CardDB.is_collectible(INVOKER)).is_false()
	assert_str(String(CardDB.get_def(INVENTOR)["transform"])).is_equal("If you Fusion Summon: you can Transform this Unit.")   # 9 Dec (b) sheet: "Unit"


# @cards 40
func test_c040_alasdair_cannot_transform_before_a_fusion_summon() -> void:
	var m := TB.make()
	var al := TB.unit(m, 0, INVENTOR, 0)
	assert_str(TB.ability(m, al, _transform_idx(m, al))).is_not_empty()


# @cards 40,15
func test_c040_alasdair_transforms_after_you_fusion_summon() -> void:
	var m := TB.make()
	m.players[0]["ap"] = 5
	var owl := TB.card(m, 0, OWLBEAR, "extra")
	var al := TB.unit(m, 0, INVENTOR, 0)
	var b := TB.unit(m, 0, BEAST, 1)
	var dr := TB.unit(m, 0, PHYS_DRAGON, 2)
	assert_str(TB.ability(m, al, 0)).is_equal("")                  # its own Fusion Summon (Field)
	for v in [owl, b, dr, 1]:
		assert_str(m.submit(0, {"t": "choose", "id": m.pending["id"], "values": [v]})).is_empty()
	_answer_all(m)
	assert_str(String(m.cards[owl]["zone"])).is_equal("unit")
	assert_str(TB.ability(m, al, _transform_idx(m, al))).is_equal("")
	_answer_all(m)
	assert_int(int(m.cards[al]["id"])).is_equal(INVOKER)


# @cards 40
func test_c040_the_opponents_fusion_summon_does_not_count() -> void:
	var m := TB.make()
	var al := TB.unit(m, 0, INVENTOR, 0)
	var owl := TB.card(m, 1, OWLBEAR, "extra")
	m.place_unit(owl, 1, 0, "atk")
	m.emit("any_summoned", {"unit": owl, "ctl": 1, "player": 1, "from": "extra"})
	m.run()
	assert_bool(m.cards[al].get("marks", {}).has("fusion_summoned")).is_false()


# @cards 40
func test_c040_a_regular_summon_does_not_count() -> void:
	var m := TB.make()
	var al := TB.unit(m, 0, INVENTOR, 0)
	TB.summon(m, 0, BEAST, 1)
	_answer_all(m)
	assert_bool(m.cards[al].get("marks", {}).has("fusion_summoned")).is_false()
