extends GdUnitTestSuite
## Card database update of 10 Dec 2026 (rules/sources/RLDB Master - Card Database (2026-12-10).csv: the owner's
## "Changes (7)" sheet applied to the 9 Dec (b) source; design/card-database-update-2026-12-10.md): every Basic Unit
## DEF 6 (was 8), the new Spells Impale (251) and Crush (252), and the new texts of Instant Gratification (228),
## Obsessive Gratification (229) and Mark of Desire (149), with the owner's rulings on them; the hand-card block query
## (GameCore.effect_block_reason) behind the red border of a card an effect forbids playing.

const MAGE_WATER := 1              # Basic Mage (Water), 8 ATK / 6 DEF since 10 Dec
const PHYS_MAGE := 115             # Basic Mage (Physical)
const FLEDGLING := 33              # Unit, cost 0
const WINGS := 80                  # Spell, cost 0
const ENERGY_CAPTURE := 85         # Trap, cost 0
const SHARED_FATE := 87            # Trap: "If your card is Destroyed by an Effect: Destroy one of your opponent's cards."
const ELEMENTAL := 88              # Power, cost 1
const BAHATIA := 141               # Fusion, Physical: the opponent cannot Summon Units of its Type
const MARK := 149                  # Mark of Desire
const TACTICAL := 168              # Power, cost 1
const OLD_WAY := 210               # Power, cost 0
const TIGER := 223                 # Tiger Mage: Protected by a Unit -> your Powers cannot be Destroyed
const INSTANT := 228
const OBSESSIVE := 229
const REGRET := 232
const IMPALE := 251
const CRUSH := 252


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Every Power zone of player p (GameCore.POWER_SLOTS) filled: zone i holds ids[i], the last id repeating. Their uids.
func _fill_powers(m: MatchEngine, p: int, ids: Array) -> Array:
	var out := []
	for s in GameCore.POWER_SLOTS:
		out.append(TB.power(m, p, int(ids[mini(s, ids.size() - 1)]), s))
	return out


# ------------------------------------------------------------ data

func test_every_basic_unit_has_six_def() -> void:
	CardDB.ensure_loaded()
	var basics := CardDB.all().filter(func(d): return String(d["category"]) == "basic_unit")
	assert_int(basics.size()).is_equal(35)                      # 7 Types x 5 Races
	for d in basics:
		assert_int(int(d["def"])).override_failure_message("%s %s" % [d["name"], d["type"]]).is_equal(6)
		assert_int(int(d["atk"])).is_equal(8)


# @cards 251,252
func test_c251_c252_new_spells_from_the_sheet() -> void:
	var imp := CardDB.get_def(IMPALE)
	var cr := CardDB.get_def(CRUSH)
	assert_str(String(imp["name"])).is_equal("Impale")
	assert_str(String(imp["category"])).is_equal("spell")
	assert_int(int(imp["cost"])).is_equal(1)
	assert_str(String(imp["on_summon"])).is_equal("Your opponent's Unit loses -8 ATK/DEF.")
	assert_str(String(cr["name"])).is_equal("Crush")
	assert_int(int(cr["cost"])).is_equal(0)
	assert_str(String(cr["on_summon"])).is_equal("Your opponent's Unit with 20 ATK or more loses -4 ATK.")
	for d in [imp, cr]:
		assert_array(d["tags"]).contains_exactly(["Revive"])
		assert_bool(CardScripts.is_implemented(int(d["id"]))).is_true()
		assert_bool(CardDB.is_collectible(int(d["id"]))).is_true()


## "the index of the two new spells should be 112 for crush, and 129 for impale"; the others keep their order.
# @cards 251,252
func test_c251_c252_sheet_index_places_crush_112_and_impale_129() -> void:
	assert_int(int(CardDB.get_def(CRUSH)["source"]["index"])).is_equal(112)
	assert_int(int(CardDB.get_def(IMPALE)["source"]["index"])).is_equal(129)
	assert_int(int(CardDB.get_def(182)["source"]["index"])).is_equal(111)      # Street Venom, before Crush
	assert_int(int(CardDB.get_def(INSTANT)["source"]["index"])).is_equal(113)  # Instant Gratification, after it
	assert_int(int(CardDB.get_def(235)["source"]["index"])).is_equal(128)      # An Auspicious Premonition
	assert_int(int(CardDB.get_def(193)["source"]["index"])).is_equal(130)      # A Great Heist, after Impale
	var idx := CardDB.all().map(func(d): return int(d["source"]["index"]))
	idx.sort()
	assert_int(idx[0]).is_equal(1)
	assert_int(idx[-1]).is_equal(idx.size())                                    # contiguous


# @cards 149,228,229
func test_changed_texts_are_the_sheet_after_rows() -> void:
	assert_str(String(CardDB.get_def(INSTANT)["on_summon"])).is_equal("Gain +2 AP. At the start of your next turn: you lose -2 AP and cannot enter Battle Phase this turn.")
	assert_str(String(CardDB.get_def(INSTANT)["on_destruction"])).is_equal("If this Spell leaves the Field: you take -10 HP Damage.")
	assert_str(String(CardDB.get_def(OBSESSIVE)["on_summon"])).is_equal("Your cards cost -1 AP until the end of this turn.")
	assert_str(String(CardDB.get_def(MARK)["condition"])).is_equal("")
	assert_str(String(CardDB.get_def(MARK)["ongoing"])).is_equal("Your Base AP increases by +1 AP. You cannot play 0 Cost cards.")


# ------------------------------------------------------------ 251 Impale

# @cards 251
func test_c251_impale_one_opponent_unit_loses_8_atk_and_def() -> void:
	var m := TB.make()
	var mine := TB.unit(m, 0, MAGE_WATER, 0)
	var foe := TB.unit(m, 1, MAGE_WATER, 1, "atk", 20, 18)
	var foe2 := TB.unit(m, 1, MAGE_WATER, 4)                    # Protected: still a target
	var s := TB.cast(m, 0, IMPALE)
	assert_array(CF.offered(m)).contains_exactly_in_any_order([foe, foe2])
	assert_bool(CF.labels(m).has("Skip")).is_false()
	assert_bool(mine in CF.offered(m)).is_false()
	assert_str(TB.choose_uids(m, [foe])).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(foe)).is_equal(12)
	assert_int(m.def_of(foe)).is_equal(10)
	assert_int(CF.ap(m, 0)).is_equal(19)                        # cost 1
	assert_str(CF.zone(m, s)).is_equal("spent")


# @cards 251
func test_c251_impale_lasts_while_the_unit_stays_on_the_field() -> void:
	var m := TB.make()
	var foe := TB.unit(m, 1, MAGE_WATER, 1, "atk", 20, 18)
	TB.cast(m, 0, IMPALE)
	TB.choose_uids(m, [foe])
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.atk_of(foe)).is_equal(12)                      # no "until the end of this turn"


# @cards 251
func test_c251_impale_needs_an_opponent_unit() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE_WATER, 0)
	var s := TB.card(m, 0, IMPALE)
	assert_str(m.validate(0, {"t": "cast", "uid": s})).is_not_empty()


# ------------------------------------------------------------ 252 Crush

# @cards 252
func test_c252_crush_only_targets_an_opponent_unit_with_20_atk_or_more() -> void:
	var m := TB.make()
	var small := TB.unit(m, 1, MAGE_WATER, 0)                   # 8 ATK
	var big := TB.unit(m, 1, MAGE_WATER, 1, "atk", 20, 10)
	var own_big := TB.unit(m, 0, MAGE_WATER, 2, "atk", 24, 10)
	TB.cast(m, 0, CRUSH)
	assert_array(CF.offered(m)).contains_exactly([big])
	TB.choose_uids(m, [big])
	_answer_all(m)
	assert_int(m.atk_of(big)).is_equal(16)
	assert_int(m.def_of(big)).is_equal(10)                      # ATK only
	assert_int(m.atk_of(small)).is_equal(8)
	assert_int(m.atk_of(own_big)).is_equal(24)
	assert_int(CF.ap(m, 0)).is_equal(20)                        # cost 0


# @cards 252
func test_c252_crush_needs_a_20_atk_opponent_unit() -> void:
	var m := TB.make()
	TB.unit(m, 1, MAGE_WATER, 0)
	TB.unit(m, 0, MAGE_WATER, 1, "atk", 30, 10)
	var s := TB.card(m, 0, CRUSH)
	assert_str(m.validate(0, {"t": "cast", "uid": s})).is_not_empty()


## The bot uses the new Spells when they help: Crush takes the opponent's 22 ATK unit to 18, so the bot's 20 ATK unit
## wins the battle against it.
# @cards 252
func test_c252_bot_uses_crush_to_win_a_battle() -> void:
	var m := TB.make()
	TB.to_turn2(m)                                              # seat 1 (the bot) is active, Battle allowed
	var mine := TB.unit(m, 1, MAGE_WATER, 0, "atk", 20, 10)
	var big := TB.unit(m, 0, MAGE_WATER, 0, "atk", 22, 10)
	var s := TB.card(m, 1, CRUSH)
	var bot := BotBrain.new(1, 3)
	assert_bool(bot.candidates(m).any(func(c): return c["t"] == "cast" and int(c["uid"]) == s)).is_true()
	for i in 20:
		if m.active != 1 or m.winner != -1:
			break
		var who: int = int(m.pending["player"]) if not m.pending.is_empty() else m.active
		if who != 1:
			_answer_all(m, 1)
			continue
		assert_str(m.submit(1, bot.decide(m))).is_equal("")
	assert_str(CF.zone(m, s)).is_equal("spent")
	assert_bool(m.unit_on_field(big)).is_false()
	assert_bool(m.unit_on_field(mine)).is_true()


# ------------------------------------------------------------ 228 Instant Gratification: On Leave Damage

# @cards 228
func test_c228_a_set_copy_destroyed_while_set_deals_its_ten_damage() -> void:
	var m := TB.make()
	var s := TB.set_card(m, 0, INSTANT, 0)
	assert_int(CF.hp(m, 0)).is_equal(60)
	TB.kill(m, s, 1)
	_answer_all(m)
	assert_str(CF.zone(m, s)).is_equal("spent")
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_int(CF.hp(m, 1)).is_equal(60)


# @cards 228
func test_c228_an_activated_set_copy_deals_its_damage_once_as_it_leaves() -> void:
	var m := TB.make()
	var s := TB.set_card(m, 0, INSTANT, 0)
	var ap := CF.ap(m, 0)
	assert_str(m.submit(0, {"t": "activate_set", "uid": s})).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, s)).is_equal("spent")
	assert_int(CF.hp(m, 0)).is_equal(50)
	assert_int(CF.ap(m, 0)).is_equal(ap + 2)
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(CF.hp(m, 0)).is_equal(50)                        # nothing more next turn
	assert_int(CF.ap(m, 0)).is_equal(GameCore.BASE_AP - 2)


# @cards 228
func test_c228_discarding_from_hand_is_not_leaving_the_field() -> void:
	var m := TB.make()
	var s := TB.card(m, 0, INSTANT)
	m.move_to_pile(s, "spent")
	assert_int(CF.hp(m, 0)).is_equal(60)


# ------------------------------------------------------------ 229 Obsessive Gratification: full Power zones

# @cards 229,232
func test_c229_full_zones_offer_only_your_own_powers_and_no_skip() -> void:
	var m := TB.make()
	var mine := _fill_powers(m, 0, [TACTICAL, ELEMENTAL, TACTICAL])
	TB.power(m, 1, TACTICAL, 0)
	assert_int(mine.size()).is_equal(GameCore.POWER_SLOTS)
	TB.cast(m, 0, OBSESSIVE)
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_array(CF.offered(m)).contains_exactly_in_any_order(mine)
	assert_bool(CF.labels(m).has("Skip")).is_false()
	assert_bool(bool(m.pending.get("cancellable", false))).is_false()


## "if they already have an obsessive gratification they cannot pick it to be sent to spent": a Shameful Regret
## (every one is a transformed Obsessive Gratification) is never offered.
# @cards 229,232
func test_c229_an_earlier_shameful_regret_cannot_be_picked() -> void:
	var m := TB.make()
	var pws := _fill_powers(m, 0, [TACTICAL, REGRET, ELEMENTAL])
	var u := TB.cast(m, 0, OBSESSIVE)
	assert_array(CF.offered(m)).contains_exactly_in_any_order([pws[0]] + pws.slice(2))
	TB.choose_uids(m, [pws[2]])
	_answer_all(m)
	assert_str(CF.zone(m, pws[2])).is_equal("spent")
	assert_str(CF.zone(m, pws[1])).is_equal("power")
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	assert_int(int(m.players[0]["powers"][2])).is_equal(u)


## With only Shameful Regrets in the zones nothing can make room: the Spell finishes as a Spell (its cost reduction
## still applies).
# @cards 229,232
func test_c229_with_only_shameful_regrets_it_stays_a_spell() -> void:
	var m := TB.make()
	_fill_powers(m, 0, [REGRET, REGRET, REGRET])
	var h := TB.card(m, 0, TACTICAL)
	var u := TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(int(m.cards[u]["id"])).is_equal(OBSESSIVE)
	assert_str(CF.zone(m, u)).is_equal("spent")
	assert_int(m.current_cost(h)).is_equal(0)


## "this is not technically a destroy ... effects that stop powers being destroyed should not prevent this": Tiger Mage
## (Protected by a Unit: your Powers cannot be Destroyed) does not keep the picked Power.
# @cards 229,223
func test_c229_powers_that_cannot_be_destroyed_can_still_be_replaced() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE_WATER, 0)
	TB.unit(m, 0, TIGER, 3)                                     # behind the Mage: Protected
	assert_bool(m.tiger_mage_active(0, "protected")).is_true()
	var pws := _fill_powers(m, 0, [TACTICAL, ELEMENTAL, TACTICAL])
	var u := TB.cast(m, 0, OBSESSIVE)
	TB.choose_uids(m, [pws[0]])
	_answer_all(m)
	assert_str(CF.zone(m, pws[0])).is_equal("spent")
	assert_int(int(m.players[0]["powers"][0])).is_equal(u)


## "effects that trigger from powers being destroyed should not trigger from this": Shared Fate (If your card is
## Destroyed by an Effect) is not offered, and nothing is logged as destroyed.
# @cards 229,87
func test_c229_replacing_a_power_is_not_a_destroy() -> void:
	var m := TB.make()
	TB.set_card(m, 0, SHARED_FATE, 1)
	var foe := TB.unit(m, 1, MAGE_WATER, 0)
	var pws := _fill_powers(m, 0, [TACTICAL, ELEMENTAL, TACTICAL])
	TB.cast(m, 0, OBSESSIVE)
	TB.choose_uids(m, [pws[1]])
	assert_str(TB.pend_kind(m)).is_equal("slot")                # straight on to the zone: no Trap window
	_answer_all(m)
	assert_str(CF.zone(m, pws[1])).is_equal("spent")
	assert_bool(m.unit_on_field(foe)).is_true()
	assert_bool(TB.log_text(m).contains("destroyed")).is_false()


## The bot answers the mandatory pick with a legal Power and finishes the transformation.
# @cards 229
func test_c229_bot_picks_a_power_to_replace() -> void:
	var m := TB.make()
	var pws := _fill_powers(m, 0, [TACTICAL, REGRET, ELEMENTAL])
	var u := TB.cast(m, 0, OBSESSIVE)
	var bot := BotBrain.new(0, 3)
	for i in 4:
		if m.pending.is_empty():
			break
		assert_int(int(m.pending["player"])).is_equal(0)
		assert_str(m.submit(0, bot.decide(m))).is_equal("")
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	assert_str(CF.zone(m, u)).is_equal("power")
	assert_str(CF.zone(m, pws[1])).is_equal("power")            # the earlier Regret stays
	assert_int(([pws[0]] + pws.slice(2)).filter(func(w): return CF.zone(m, w) == "spent").size()).is_equal(1)


# ------------------------------------------------------------ 149 Mark of Desire: no 0 Cost plays

# @cards 149
func test_c149_its_controller_cannot_play_any_zero_cost_card() -> void:
	var m := TB.make()
	TB.power(m, 0, MARK, 0)
	m.players[0]["ap"] = 5
	var unit := TB.card(m, 0, FLEDGLING)
	var spell := TB.card(m, 0, WINGS)
	var trap := TB.card(m, 0, ENERGY_CAPTURE)
	var power := TB.card(m, 0, OLD_WAY)
	var paid := TB.card(m, 0, MAGE_WATER)
	assert_str(m.validate(0, {"t": "summon", "uid": unit})).contains("Mark of Desire")
	assert_str(m.validate(0, {"t": "cast", "uid": spell})).contains("Mark of Desire")
	assert_str(m.validate(0, {"t": "set", "uid": spell})).contains("Mark of Desire")
	assert_str(m.validate(0, {"t": "set", "uid": trap})).contains("Mark of Desire")
	assert_str(m.validate(0, {"t": "power", "uid": power})).contains("Mark of Desire")
	assert_str(m.validate(0, {"t": "summon", "uid": paid})).is_equal("")


# @cards 149
func test_c149_only_binds_its_controller() -> void:
	var m := TB.make()
	TB.power(m, 1, MARK, 0)
	var spell := TB.card(m, 0, WINGS)
	assert_str(m.validate(0, {"t": "cast", "uid": spell})).is_equal("")
	var theirs := TB.card(m, 1, WINGS)
	assert_str(m.zero_cost_lock_reason(1, theirs)).contains("Mark of Desire")


## The cost read is the one the player would pay now: a 1 Cost card made 0 is barred, a 0 Cost card made dearer is
## not.
# @cards 149
func test_c149_reads_the_current_cost() -> void:
	var m := TB.make()
	TB.power(m, 0, MARK, 0)
	m.players[0]["ap"] = 5
	var cheap := TB.card(m, 0, MAGE_WATER)
	m.cards[cheap]["cost_p"] = -1
	var dear := TB.card(m, 0, WINGS)
	m.cards[dear]["cost_p"] = 1
	assert_int(m.current_cost(cheap)).is_equal(0)
	assert_str(m.validate(0, {"t": "summon", "uid": cheap})).contains("Mark of Desire")
	assert_str(m.validate(0, {"t": "cast", "uid": dear})).is_equal("")


# @cards 149
func test_c149_still_raises_base_ap_by_one() -> void:
	var m := TB.make()
	TB.power(m, 1, MARK, 0)
	TB.to_turn2(m)
	assert_int(CF.ap(m, 1)).is_equal(GameCore.BASE_AP + 1)


# @cards 149
func test_c149_bot_does_not_try_a_blocked_zero_cost_card() -> void:
	var m := TB.make()
	TB.power(m, 0, MARK, 0)
	var spell := TB.card(m, 0, WINGS)
	TB.unit(m, 0, MAGE_WATER, 0)
	var cands := BotBrain.new(0, 3).candidates(m)
	assert_bool(cands.any(func(c): return int(c.get("uid", -1)) == spell)).is_false()


# ------------------------------------------------------------ the hand-card block query

# @cards 141
func test_c141_bahatia_blocks_summoning_its_type_from_hand() -> void:
	var m := TB.make()
	var bah := TB.unit(m, 1, BAHATIA, 0)
	assert_str(m.unit_type(bah)).is_equal("Physical")
	var phys := TB.card(m, 0, PHYS_MAGE)
	var water := TB.card(m, 0, MAGE_WATER)
	var spell := TB.card(m, 0, IMPALE)
	assert_str(m.effect_block_reason(0, phys)).contains("Bahatia")
	assert_str(m.effect_block_reason(0, water)).is_equal("")
	assert_str(m.effect_block_reason(0, spell)).is_equal("")
	assert_str(m.validate(0, {"t": "summon", "uid": phys})).contains("Bahatia")
	# The view lists the blocked Hand card for its owner only.
	var v := MatchView.build(m, 0)
	assert_array(v["players"][0]["hand_blocked"]).contains_exactly([phys])
	assert_bool(MatchView.build(m, 1)["players"][0].has("hand_blocked")).is_false()
	# Bahatia gone: nothing blocked.
	TB.kill(m, bah, 0)
	_answer_all(m)
	assert_str(m.effect_block_reason(0, phys)).is_equal("")


func test_block_reason_is_not_about_ap() -> void:
	var m := TB.make()
	m.players[0]["ap"] = 0
	var u := TB.card(m, 0, MAGE_WATER)
	assert_str(m.validate(0, {"t": "summon", "uid": u})).contains("AP")
	assert_str(m.effect_block_reason(0, u)).is_equal("")


# @cards 149
func test_block_reason_names_mark_of_desire_for_a_zero_cost_card() -> void:
	var m := TB.make()
	TB.power(m, 0, MARK, 0)
	var w := TB.card(m, 0, WINGS)
	assert_str(m.effect_block_reason(0, w)).contains("Mark of Desire")
	assert_array(MatchView.build(m, 0)["players"][0]["hand_blocked"]).contains_exactly([w])
