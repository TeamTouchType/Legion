extends GdUnitTestSuite
## Owner feedback of 16 Nov 2026 (design/owner-feedback-2026-11-16.md), rules items.

const TH_SPIKES := 195
const SOLOMON_CAPTAIN := 37      # 20 ATK: Trap Hole of Spikes has no target
const MAGE := TB.FILLER          # 8 ATK
const MAGICAL_COUNCIL := 139
const HOT_STOVE := 153
const DELAYED_GRATIFICATION := 41
const REINFORCEMENTS := 178


## Answers the pending choice with its first option.
func _first(m: MatchEngine) -> void:
	m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


# @cards 195
func test_c195_trap_hole_of_spikes_is_not_offered_without_a_target() -> void:
	var m := TB.make()
	TB.set_card(m, 0, TH_SPIKES, 0)
	TB.to_turn2(m)
	TB.summon(m, 1, SOLOMON_CAPTAIN, 0)                   # column 1, but 20 ATK
	assert_str(TB.pend_kind(m)).is_not_equal("trap_response")
	TB.summon(m, 1, MAGE, 3)                              # column 1 again, 8 ATK: a target
	assert_str(TB.pend_kind(m)).is_equal("trap_response")


## Owner, 10 Dec 2026 (b) #42: a Power's cost reduction is a regular Ongoing effect, not an activated Power Effect, so
## Hot Stove ("If your opponent activates a Power Effect") does not answer a card played for less. Until then
## (2026-11-16) a lowered cost opened an "activate" window for each Power that lowered it.
## Plays card `uid` of player p (summon, or cast with `cmd`), answering every prompt that is not a Trap response;
## returns true when Hot Stove was offered on the way.
func _stove_offered_while(m: MatchEngine, p: int, cmd: Dictionary) -> bool:
	assert_str(m.submit(p, cmd)).is_equal("")
	for i in 8:
		if m.pending.is_empty():
			return false
		if TB.pend_kind(m) == "trap_response" and CF.labels(m).any(func(l): return String(l).contains("Hot Stove")):
			return true
		_first(m)
	return false


# @cards 139,153
func test_c153_hot_stove_does_not_answer_magical_council_lowering_a_spells_cost() -> void:
	var m := TB.make()
	var council := TB.power(m, 0, MAGICAL_COUNCIL, 0)
	TB.set_card(m, 1, HOT_STOVE, 0)
	var spell := TB.card(m, 0, DELAYED_GRATIFICATION)
	assert_int(m.current_cost(spell)).is_less(int(CardDB.get_def(DELAYED_GRATIFICATION)["cost"]))   # it is cheaper
	m.players[0]["ap"] = 5
	assert_bool(_stove_offered_while(m, 0, {"t": "cast", "uid": spell})).is_false()
	assert_bool(m.on_field(council)).is_true()
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP)


# @cards 178,153
func test_c178_a_unit_summoned_for_less_by_reinforcements_does_not_offer_hot_stove() -> void:
	var m := TB.make()
	var reinf := TB.power(m, 0, REINFORCEMENTS, 0)
	var stove := TB.set_card(m, 1, HOT_STOVE, 0)
	var unit := TB.card(m, 0, SOLOMON_CAPTAIN)
	assert_int(m.current_cost(unit)).is_equal(2)                    # 3 - 1: Reinforcements lowers it
	m.players[0]["ap"] = 5
	assert_bool(_stove_offered_while(m, 0, {"t": "summon", "uid": unit})).is_false()
	assert_str(CF.zone(m, unit)).is_equal("unit")
	assert_int(CF.ap(m, 0)).is_equal(3)                             # paid the lowered cost
	assert_bool(m.on_field(reinf)).is_true()
	assert_str(CF.zone(m, stove)).is_equal("backrow")
	assert_int(int(m.players[0]["hp"])).is_equal(GameCore.START_HP)


# @cards 178
func test_c178_reinforcements_lowers_only_cards_in_hand() -> void:
	var m := TB.make()
	TB.power(m, 0, REINFORCEMENTS, 0)
	TB.unit(m, 1, MAGE, 0)                                # only the opponent controls a unit
	var in_hand := TB.card(m, 0, SOLOMON_CAPTAIN)
	var in_draw := TB.card(m, 0, SOLOMON_CAPTAIN, "draw")
	assert_int(m.current_cost(in_hand)).is_equal(2)       # 3 - 1
	assert_int(m.current_cost(in_draw)).is_equal(3)
