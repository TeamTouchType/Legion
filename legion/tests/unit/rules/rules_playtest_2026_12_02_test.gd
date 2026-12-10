extends GdUnitTestSuite
## Rules fixes from the owner's playtest of 2 Dec 2026:
##   1. Obsessive Gratification (229): "Until the end of this turn: your cards cost -1 AP" is a player-wide change
##      (every card its controller plays this turn, the cards drawn or searched later included).
##   2. Parasitic Carnivore Plant (220): the Earth change is an optional On Summon (no once-per-turn ability).
##   3. A mode choice with exactly one available effect (and no Skip) is not asked: the player goes straight to
##      that effect's card pick, still cancellable when the step was (Heretic of Divine Pantheon 201, Auric 23).
##   4. Log privacy: a card the opponent may not see is never named in their (or a spectator's) log.

const MAGE := TB.FILLER            # Basic Mage (Water) 8/8, cost 1
const FIRE_MAGE := 110
const LIGHT_MAGE := 105
const EARTH_MAGE := 120
const WINGS := 80                  # Spell, 0 AP
const SWEEPER := 230               # Spell, 1 AP
const TRAP_2 := 45                 # Dimensional Redirect, Trap, 2 AP
const TACTICAL := 168              # Power, 1 AP: draw a card, then discard a card
const KINGPIN := 218               # Unit, 3 AP
const FROST_WYVERN := 32           # Unit, 2 AP
const SHEN := 21                   # Unit, 3 AP
const AURIC := 23
const ROTMAW := 60
const HERETIC := 201
const TYDE := 172
const LEAH := 224
const PLANT := 220
const OBSESSIVE := 229
const REGRET := 232
const CLIFF := 174                 # Spirit, 2 Spirit
const DA_MAGE := 15                # 2 AP; "If this Unit is Sacrificed or Tributed: you can apply 1 Pierce to a Unit"
const TAG_B := 7                   # On Summon with a partner in its column: add a Spell from Draw, -1 AP this turn
const BAHATIA := 141               # Physical Fusion: the opponent cannot Summon Physical units


func _first(m: MatchEngine) -> void:
	m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		_first(m)


func _cancel(m: MatchEngine) -> String:
	return m.submit(m.pending["player"], {"t": "cancel", "id": m.pending["id"]})


## Ends player 0's turn 1 and player 1's turn 2: player 0's turn 3 starts.
func _to_turn3(m: MatchEngine) -> void:
	CF.end_turn(m)
	_answer_all(m)
	CF.end_turn(m)
	_answer_all(m)


## Puts card `id` on top of player p's Draw pile.
func _top_of_draw(m: MatchEngine, p: int, id: int) -> int:
	var u := TB.card(m, p, id, "draw")
	m.players[p]["draw"].erase(u)
	m.players[p]["draw"].append(u)
	return u


## The log as seat `viewer` sees it (-1: a spectator), as one string.
func _log(m: MatchEngine, viewer: int) -> String:
	return JSON.stringify(MatchView.log_for(m, viewer))


## The opponent (and a spectator) never read `secret`; its owner `p` does.
func _private_to(m: MatchEngine, p: int, secret: String) -> void:
	assert_bool(_log(m, 1 - p).contains(secret)).override_failure_message("opponent's log names " + secret).is_false()
	assert_bool(_log(m, -1).contains(secret)).override_failure_message("spectator's log names " + secret).is_false()
	assert_bool(_log(m, p).contains(secret)).override_failure_message("owner's log lacks " + secret).is_true()


# ------------------------------------------------------------ 1. 229 Obsessive Gratification

# @cards 229
func test_c229_cards_drawn_later_this_turn_cost_one_less() -> void:
	var m := TB.make()
	var late := _top_of_draw(m, 0, KINGPIN)
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(m.current_cost(late)).is_equal(3)                 # still in Draw: not a card you play from
	m.draw_cards(0, 1)
	assert_str(CF.zone(m, late)).is_equal("hand")
	assert_int(m.current_cost(late)).is_equal(2)


# @cards 229
func test_c229_every_kind_of_play_pays_one_ap_less() -> void:
	var m := TB.make()
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	var u := TB.card(m, 0, KINGPIN)                              # added after it resolved (as a search would)
	var tr := TB.card(m, 0, TRAP_2)
	var pw := TB.card(m, 0, TACTICAL)
	var sp := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 10
	assert_str(m.submit(0, {"t": "summon", "uid": u})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(8)                          # 3 - 1
	assert_str(m.submit(0, {"t": "set", "uid": tr})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(7)                          # 2 - 1
	assert_str(m.submit(0, {"t": "power", "uid": pw})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(7)                          # 1 - 1
	TB.set_card(m, 1, TRAP_2, 0)                                 # a Spell/Trap for the Sweeper to destroy
	assert_str(m.submit(0, {"t": "cast", "uid": sp})).is_equal("")
	_answer_all(m)
	assert_int(CF.ap(m, 0)).is_equal(7)                          # 1 - 1


# @cards 229
func test_c229_a_cost_is_floored_at_zero() -> void:
	var m := TB.make()
	var free := TB.card(m, 0, WINGS)
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(m.current_cost(free)).is_equal(0)
	m.players[0]["ap"] = 0
	assert_str(m.validate(0, {"t": "cast", "uid": free})).is_equal("")


# @cards 229
func test_c229_lasts_until_the_end_of_this_turn_only() -> void:
	var m := TB.make()
	var h := TB.card(m, 0, KINGPIN)
	m.cards[h]["st"]["retain"] = 5
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(m.current_cost(h)).is_equal(2)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.turn).is_equal(2)
	assert_int(m.current_cost(h)).is_equal(3)                    # the opponent's turn: over
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.current_cost(h)).is_equal(3)


# @cards 229
func test_c229_only_its_controllers_hand_cards() -> void:
	var m := TB.make()
	var theirs := TB.card(m, 1, KINGPIN)
	var on_field := TB.unit(m, 0, KINGPIN, 0)
	var in_spent := TB.card(m, 0, FROST_WYVERN, "spent")
	TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_int(m.current_cost(theirs)).is_equal(3)
	assert_int(m.current_cost(on_field)).is_equal(3)             # a Tribute's / Spirit material's cost is unchanged
	assert_int(m.current_cost(in_spent)).is_equal(2)


# @cards 229,232
## 2026-12-10 sheet: no Power returns to Hand any more; a Power played from Hand after it costs one less.
func test_c229_a_power_in_hand_costs_one_less_and_the_spell_becomes_regret() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TACTICAL, 0)
	var h := TB.card(m, 0, TACTICAL)
	var u := TB.cast(m, 0, OBSESSIVE)
	_answer_all(m)
	assert_str(CF.zone(m, pw)).is_equal("power")
	assert_int(m.current_cost(h)).is_equal(0)
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	assert_bool(TB.log_text(m).contains("cards cost -1 AP until the end of this turn")).is_true()


# ------------------------------------------------------------ 2. 220 Parasitic Carnivore Plant

# @cards 220
func test_c220_on_summon_can_change_every_unit_to_earth() -> void:
	var m := TB.make()
	var a := TB.unit(m, 0, FIRE_MAGE, 1)
	var b := TB.unit(m, 1, LIGHT_MAGE, 0)
	TB.summon(m, 0, PLANT, 0)
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_str(TB.choose(m, ["Yes"])).is_equal("")
	_answer_all(m)
	assert_str(m.unit_type(a)).is_equal("Earth")
	assert_str(m.unit_type(b)).is_equal("Earth")


# @cards 220
func test_c220_the_change_is_optional() -> void:
	var m := TB.make()
	var a := TB.unit(m, 0, FIRE_MAGE, 1)
	TB.summon(m, 0, PLANT, 0)
	assert_str(CF.decline(m)).is_equal("")
	_answer_all(m)
	assert_str(m.unit_type(a)).is_equal("Fire")


# @cards 220
func test_c220_not_asked_while_every_unit_is_earth() -> void:
	var m := TB.make()
	TB.unit(m, 1, EARTH_MAGE, 0)
	TB.summon(m, 0, PLANT, 0)
	assert_str(TB.pend_kind(m)).is_not_equal("confirm")


# @cards 220
func test_c220_has_no_activated_ability() -> void:
	var m := TB.make()
	var pl := TB.unit(m, 0, PLANT, 0)
	assert_array(CardScripts.get_entry(PLANT).get("abilities", [])).is_empty()
	assert_bool(CardScripts.get_entry(PLANT).get("flags", []).has("battle_immune_earth")).is_true()
	assert_str(TB.ability(m, pl)).is_equal("No such ability.")


# ------------------------------------------------------------ 3. single-option effect choices

# @cards 201
func test_c201_without_a_power_heretic_goes_straight_to_the_hand_card() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	var c := TB.card(m, 0, FROST_WYVERN)
	assert_str(TB.ability(m, h)).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("select")              # no "Choose an effect" prompt
	assert_bool(m.pending["cancellable"]).is_true()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP)          # nothing paid before the card is picked
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 8)
	assert_int(m.status_count(c, "retain")).is_equal(1)
	assert_int(m.current_cost(c)).is_equal(2)                    # 2026-12-08 sheet: no cost reduction any more


# @cards 201
func test_c201_cancelling_the_card_pick_pays_nothing_and_keeps_the_ability() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	TB.card(m, 0, FROST_WYVERN)
	assert_str(TB.ability(m, h)).is_equal("")
	assert_str(_cancel(m)).is_equal("")
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP)
	assert_str(TB.ability(m, h)).is_equal("")                    # not used up


# @cards 201
func test_c201_with_a_power_both_effects_are_offered_and_the_pick_comes_before_the_cost() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	var pw := TB.power(m, 1, TACTICAL, 0)
	var c := TB.card(m, 0, FROST_WYVERN)
	assert_str(TB.ability(m, h)).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("mode")
	assert_int(CF.labels(m).size()).is_equal(2)
	assert_str(TB.choose(m, ["Retain"])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_bool(m.pending["cancellable"]).is_true()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP)
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 8)
	assert_int(m.status_count(c, "retain")).is_equal(1)
	assert_bool(m.on_field(pw)).is_true()


# @cards 23
func test_c023_without_a_spell_trap_auric_goes_straight_to_the_unit() -> void:
	var m := TB.make()
	var au := TB.special(m, 0, AURIC, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	assert_str(TB.ability(m, au)).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_str(TB.choose_uids(m, [mage])).is_equal("")
	_answer_all(m)
	assert_int(m.atk_of(mage)).is_equal(16)


# @cards 60
func test_c060_rotmaw_still_asks_which_of_several_buffs() -> void:
	var m := TB.make()
	var rot := TB.special(m, 0, ROTMAW, 0)
	var mage := TB.unit(m, 0, MAGE, 1)
	assert_str(TB.ability(m, rot, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [mage])).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("mode")
	assert_int(CF.labels(m).size()).is_equal(6)


## An optional mode ("You can apply 1 of any Buff") keeps its prompt: Skip is a real second answer.
func test_an_optional_single_option_mode_still_asks() -> void:
	var m := TB.make()
	var src := TB.unit(m, 0, MAGE, 0)
	m.push_frame(m.make_frame(src, 0, [{"op": "mode", "optional": true, "options": [
		{"label": "Heal 1 HP", "ops": [{"op": "hp", "who": "self", "n": 1}]}]}], "test"))
	m.run()
	assert_str(TB.pend_kind(m)).is_equal("mode")
	assert_array(CF.labels(m)).contains_exactly(["Heal 1 HP", "Skip"])


func test_a_single_option_mode_applies_it_without_asking() -> void:
	var m := TB.make()
	m.players[0]["hp"] = GameCore.START_HP - 20                      # #12: room to heal (never above the max)
	var src := TB.unit(m, 0, MAGE, 0)
	m.push_frame(m.make_frame(src, 0, [{"op": "mode", "options": [
		{"label": "Heal 1 HP", "ops": [{"op": "hp", "who": "self", "n": 1}]}]}], "test"))
	m.run()
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 20 + 1)


# @cards 201
func test_bot_uses_heretic_without_a_power_legally() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	TB.card(m, 0, FROST_WYVERN)
	assert_str(TB.ability(m, h)).is_equal("")
	assert_str(TB.pend_kind(m)).is_equal("select")              # the bot answers the card pick directly
	var bot := BotBrain.new(0, 7)
	var steps := 0
	while not m.pending.is_empty() and steps < 10:
		steps += 1
		var cmd: Dictionary = bot.decide(m)
		assert_str(m.submit(int(m.pending["player"]), cmd)).is_equal("")
	assert_bool(m.pending.is_empty()).is_true()
	assert_int(CF.hp(m, 0)).is_equal(GameCore.START_HP - 8)
	var retained: Array = m.players[0]["hand"].filter(func(u): return m.status_count(u, "retain") == 1)
	assert_int(retained.size()).is_equal(1)                      # one Hand card was Retained


# ------------------------------------------------------------ 4. log privacy

# @cards 201
func test_heretic_retain_and_cost_cut_do_not_name_the_hand_card_to_the_opponent() -> void:
	var m := TB.make()
	var h := TB.unit(m, 0, HERETIC, 0)
	var c := TB.card(m, 0, FROST_WYVERN)
	assert_str(TB.ability(m, h)).is_equal("")
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	_private_to(m, 0, "Frost Wyvern")
	assert_bool(JSON.stringify(MatchView.build(m, 1)).contains("Frost Wyvern")).is_false()
	assert_bool(JSON.stringify(MatchView.build_spectator(m, 0)).contains("Frost Wyvern")).is_false()
	assert_bool(_log(m, 1).contains("Retain")).is_true()        # the opponent still reads that a card was Retained


# @cards 224
func test_leah_cost_cut_is_private() -> void:
	var m := TB.make()
	var leah := TB.special(m, 0, LEAH, 0)
	var c := TB.card(m, 0, SHEN)
	assert_str(TB.ability(m, leah, 0)).is_equal("")
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_int(m.current_cost(c)).is_equal(2)
	_private_to(m, 0, "Shen")


# @cards 172
func test_tyde_on_summon_cost_cut_is_private() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, SHEN)
	TB.special(m, 0, TYDE, 0)
	assert_str(TB.choose_uids(m, [c])).is_equal("")
	_answer_all(m)
	assert_int(m.current_cost(c)).is_equal(2)
	_private_to(m, 0, "Shen")


## A Spirit material leaves its owner's Spent unseen: its "If this Unit is Tributed" effect is announced
## without its name.
# @cards 15,174
func test_a_spirit_materials_tributed_trigger_does_not_name_it() -> void:
	var m := TB.make()
	var cliff := TB.card(m, 0, CLIFF, "extra")
	var mat := TB.card(m, 0, DA_MAGE, "spent")
	assert_str(m.submit(0, {"t": "spirit", "uid": cliff})).is_equal("")
	assert_str(TB.choose_uids(m, [mat])).is_equal("")
	_answer_all(m)
	assert_bool(m.unit_on_field(cliff)).is_true()
	assert_int(TB.log_index(m, "Trigger: a hidden card")).is_not_equal(-1)
	_private_to(m, 0, "Alasdair the Invoker")


## The opponent's Trap prompt for that effect does not name the material either.
# @cards 15,174
func test_a_spirit_materials_tributed_trigger_window_does_not_name_it() -> void:
	var m := TB.make()
	TB.set_card(m, 1, 226, 0)                                    # Spell Nullification: a Trap, so windows open
	m.config["hidden_response_windows"] = true
	var cliff := TB.card(m, 0, CLIFF, "extra")
	var mat := TB.card(m, 0, DA_MAGE, "spent")
	assert_str(m.submit(0, {"t": "spirit", "uid": cliff})).is_equal("")
	assert_str(TB.choose_uids(m, [mat])).is_equal("")
	var seen := []
	for i in 20:
		if m.pending.is_empty():
			break
		if int(m.pending["player"]) == 1:
			seen.append(JSON.stringify(MatchView.build(m, 1)["pending"]))
		# O4 (2026-12-07): an optional effect is answered only once it is used, so its controller uses it (the
		# last option, a unit; the first is Skip).
		var last: int = m.pending["options"].size() - 1 if int(m.pending["player"]) == 0 else 0
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [last]})
	assert_bool(seen.any(func(s): return s.contains("A hidden card's effect"))).override_failure_message(str(seen)).is_true()
	assert_bool(seen.any(func(s): return s.contains("Alasdair the Invoker"))).override_failure_message(str(seen)).is_false()


func test_a_blocked_summon_from_draw_does_not_name_the_card() -> void:
	var m := TB.make()
	TB.unit(m, 1, BAHATIA, 0)                                     # Physical: player 0 cannot summon Physical units
	var src := TB.unit(m, 0, MAGE, 0)
	var hidden := TB.card(m, 0, HERETIC, "draw")
	m.push_frame(m.make_frame(src, 0, [{"op": "summon", "target": hidden}], "test"))
	m.run()
	assert_bool(m.unit_on_field(hidden)).is_false()
	_private_to(m, 0, "Heretic")


## A hidden card's own effect (here a Spell still in Hand, choosing before it is cast) never puts its name in
## public text: GameCore.add_log masks the frame's label for everyone but its controller.
func test_a_hidden_cards_effect_label_is_masked_in_public_text() -> void:
	var m := TB.make()
	var sp := TB.card(m, 0, SWEEPER)
	m.push_frame(m.make_frame(sp, 0, [{"op": "log", "text": "Contracted Sweeper: no effect can be applied."}], m.name_of(sp)))
	m.run()
	_private_to(m, 0, "Contracted Sweeper")
	assert_bool(_log(m, 1).contains("A hidden card: no effect can be applied.")).is_true()


func test_a_public_cards_effect_label_stays_public() -> void:
	var m := TB.make()
	var u := TB.unit(m, 0, KINGPIN, 0)
	m.push_frame(m.make_frame(u, 0, [{"op": "log", "text": "Kingpin of the Marked Claw: no effect can be applied."}], m.name_of(u)))
	m.run()
	assert_bool(_log(m, 1).contains("Kingpin of the Marked Claw")).is_true()


# @cards 7
func test_a_searched_card_and_its_cost_cut_stay_private() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE, 3)                                       # the partner in column 1
	var found := TB.card(m, 0, SWEEPER, "draw")
	TB.summon(m, 0, TAG_B, 0)
	assert_str(TB.choose_uids(m, [found])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, found)).is_equal("hand")
	_private_to(m, 0, "Contracted Sweeper")


# @cards 168
func test_drawn_and_discarded_cards_stay_private() -> void:
	var m := TB.make()
	var pw := TB.power(m, 0, TACTICAL, 0)
	var top := _top_of_draw(m, 0, SHEN)
	assert_str(TB.ability(m, pw)).is_equal("")
	assert_str(TB.choose_uids(m, [top])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, top)).is_equal("spent")
	_private_to(m, 0, "Shen")


func test_retained_cards_stay_private_at_the_end_of_the_turn() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, SHEN)
	m.cards[c]["st"]["retain"] = 1
	CF.end_turn(m)
	_answer_all(m)
	assert_str(CF.zone(m, c)).is_equal("hand")
	_private_to(m, 0, "Shen")


# ------------------------------------------------------------ 5. Off-turn search discounts

# 2026-12-02 (owner: a card searched by Tag Team B "played from a trap on your opponents turn should keep the
# cheaper cost for your turn, it shouldn't reset when your opponents turn ends"; every "costs less this turn"
# search follows it: Tag Teams, Akiramari, Drako, Yamata). Searched on the opponent's turn, the discount lasts
# until the end of the owner's next turn; searched on the owner's own turn, it still ends with that turn.

const YAMATA := 183                # On Destruction: the opponent may add a card from Draw or Spent at 0 AP this turn


# @cards 7
func test_c007_an_off_turn_search_keeps_its_discount_on_your_next_turn() -> void:
	var m := TB.make()
	TB.to_turn2(m)                                               # player 1's turn
	TB.unit(m, 0, MAGE, 3)                                       # the partner in column 1
	var found := TB.card(m, 0, SWEEPER, "draw")
	TB.special(m, 0, TAG_B, 0)                                   # as if summoned by a Trap
	assert_str(TB.choose_uids(m, [found])).is_equal("")
	_answer_all(m)
	assert_str(CF.zone(m, found)).is_equal("hand")
	m.cards[found]["st"]["retain"] = 5
	assert_int(m.current_cost(found)).is_equal(0)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.turn).is_equal(3)
	assert_int(m.active).is_equal(0)
	assert_int(m.current_cost(found)).is_equal(0)                # still cheaper on its owner's turn
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.current_cost(found)).is_equal(1)                # over after that turn


# @cards 7
func test_c007_an_own_turn_search_still_ends_with_the_turn() -> void:
	var m := TB.make()
	TB.unit(m, 0, MAGE, 3)
	var found := TB.card(m, 0, SWEEPER, "draw")
	TB.summon(m, 0, TAG_B, 0)
	assert_str(TB.choose_uids(m, [found])).is_equal("")
	_answer_all(m)
	m.cards[found]["st"]["retain"] = 5
	assert_int(m.current_cost(found)).is_equal(0)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.current_cost(found)).is_equal(1)


# @cards 183
func test_c183_yamatas_zero_cost_card_stays_free_on_the_takers_next_turn() -> void:
	var m := TB.make()
	var yam := TB.unit(m, 0, YAMATA, 0)
	var taken := TB.card(m, 1, KINGPIN, "draw")
	TB.kill(m, yam)                                              # destroyed on player 0's turn: player 1 takes
	assert_int(int(m.pending.get("player", -1))).is_equal(1)
	assert_str(TB.choose_uids(m, [taken])).is_equal("")
	_answer_all(m)
	m.cards[taken]["st"]["retain"] = 5
	assert_int(m.current_cost(taken)).is_equal(0)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.active).is_equal(1)
	assert_int(m.current_cost(taken)).is_equal(0)
	CF.end_turn(m)
	_answer_all(m)
	assert_int(m.current_cost(taken)).is_equal(3)
