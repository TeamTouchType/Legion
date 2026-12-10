extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026, engine items:
##  1. "When a unit effect lets you summon a unit, it should give you the choice of attack or defense, as should extra
##     deck summons in the prompt window" (SummonOps._op_pick_stance `ask`): effect summons (SpecialOps._op_summon,
##     Ambush), Fusion summons and an Arcane Tribute picked in the tray ask the stance in the player's own Setup Phase
##     too; a stance the card text fixes ("in Attack Stance") is never asked; the bot answers the prompt.
##  2. "Any effect that lets you pick a card from the opponent's spent ... should not let you cancel once you've seen
##     into the opponent's spent": Into the Void (101) and Kingpin of the Marked Claw (218) pay first, then pick with
##     no Cancel (MatchEngine.reveals_opp_pile / _lead_choices).
##  3. "Retain should not persist once you play a card to the field" (GameCore._remove_from_zone).

const TAG_TEAM_X := 12             # once per turn: lose 1 AP to summon a unit with 20 ATK or less from Spent in this column
const POLY := 82                   # Fusion Configuration (Spell): Fusion Summon using your units
const BASTION_WYRM := 93           # Fusion: a 20+ ATK-or-DEF unit + a Physical unit
const BEAST := 4                   # Basic Beast (Water)
const DRAGON := 116                # Basic Dragon (Physical)
const MIMIC := 95                  # Arcane unit, 2 Runes
const AMBUSH := 42                 # Spell: Summon as many Basic Units as possible from your Hand and Draw
const INTO_THE_VOID := 101         # Spell: Exhaust a card from your opponent's Spent
const KINGPIN := 218               # Once per turn: take 10 HP Damage to Exhaust a card from your opponent's Spent
const DELAYED_GRAT := 41           # Spell: Apply 1 Retain to a card in Hand
const KINGPIN_HP_COST := 10


## Answers the pending choice that is not a stance prompt: its declining option (Skip / No) when it has one, else its
## first option.
func _step(m: MatchEngine) -> void:
	for o in m.pending["options"]:
		if String(o["label"]) in ["Skip", "No"]:
			TB.choose(m, [String(o["label"])])
			return
	m.submit(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Answers pending choices (_step) up to `n` times, stopping at a stance prompt. True when one is pending.
func _until_stance(m: MatchEngine, n: int = 8) -> bool:
	for i in n:
		if m.pending.is_empty():
			return false
		if TB.pend_kind(m) == "stance":
			return true
		_step(m)
	return TB.pend_kind(m) == "stance"


## Answers whatever is left (bounded), so the summon resolves.
func _drain(m: MatchEngine) -> void:
	for i in 12:
		if m.pending.is_empty():
			return
		_step(m)


func _stance_labels(m: MatchEngine) -> Array:
	return CF.labels(m)


# ---------------------------------------------------------------- 1. stance choice

func test_effect_summon_in_own_setup_phase_offers_the_stance_and_honours_defense() -> void:
	var m := TB.make()
	assert_str(m.phase).is_equal(MatchEngine.PHASE_MAIN1)
	var x := TB.unit(m, 0, TAG_TEAM_X, 0)
	var dead := TB.card(m, 0, TB.WATER, "spent")
	assert_str(TB.ability(m, x)).is_empty()
	assert_str(TB.choose_uids(m, [dead])).is_empty()
	assert_str(TB.pend_kind(m)).is_equal("slot")
	TB.choose(m, ["column 1"])                       # the zone in this column
	assert_str(TB.pend_kind(m)).is_equal("stance")
	assert_array(_stance_labels(m)).contains_exactly([SummonOps.STANCE_ATK_LABEL, SummonOps.STANCE_DEF_LABEL])
	assert_int(int(m.pending.get("placing", -1))).is_equal(dead)   # the prompt pane shows the unit being summoned
	assert_str(TB.choose(m, ["Defense"])).is_empty()
	_drain(m)
	assert_str(m.cards[dead]["zone"]).is_equal("unit")
	assert_str(m.cards[dead]["stance"]).is_equal("def")


func test_effect_summon_attack_answer_is_honoured() -> void:
	var m := TB.make()
	var x := TB.unit(m, 0, TAG_TEAM_X, 0)
	var dead := TB.card(m, 0, TB.WATER, "spent")
	TB.ability(m, x)
	TB.choose_uids(m, [dead])
	assert_bool(_until_stance(m)).is_true()
	TB.choose(m, ["Attack"])
	_drain(m)
	assert_str(m.cards[dead]["stance"]).is_equal("atk")


func test_a_stance_the_card_text_fixes_is_not_asked() -> void:
	# Hero Appears / Saviour Appears: "Summon ... in Attack Stance" (`stance` "atk" on the summon op).
	var m := TB.make()
	var src := TB.unit(m, 0, TB.WATER, 0)
	var dead := TB.card(m, 0, TB.WATER, "spent")
	m.push_frame(m.make_frame(src, 0, [{"op": "summon", "target": dead, "place": "any", "stance": "atk"}], "test summon"))
	m.run()
	assert_str(TB.pend_kind(m)).is_equal("slot")
	TB.choose(m, [TB.slot_label(1)])
	assert_str(TB.pend_kind(m)).is_not_equal("stance")
	_drain(m)
	assert_str(m.cards[dead]["stance"]).is_equal("atk")


func test_ambush_summons_in_attack_without_asking_the_stance() -> void:
	# Owner, 10 Dec 2026 (later): Ambush reads "... in Attack Stance": no stance prompt, the unit enters in Attack.
	var m := TB.make()
	m.players[0]["hand"].clear()
	m.players[0]["draw"].clear()
	var a := TB.card(m, 0, BEAST, "hand")
	var sp := TB.cast(m, 0, AMBUSH)
	assert_bool(sp != -1).is_true()
	var stances := 0
	for i in 20:
		if m.pending.is_empty():
			break
		if TB.pend_kind(m) == "stance":
			stances += 1
			TB.choose(m, ["Defense"])
		else:
			_step(m)
	assert_int(stances).is_equal(0)
	assert_str(m.cards[a]["stance"]).is_equal("atk")
	assert_str(CardDB.get_def(AMBUSH)["on_summon"]).is_equal("Summon as many Basic Units as possible from Hand and Draw in Attack Stance.")


func test_fusion_summon_in_the_prompt_window_offers_the_stance() -> void:
	var m := TB.make()
	var b := TB.unit(m, 0, BEAST, 0, "atk", 20, 8)
	var d := TB.unit(m, 0, DRAGON, 1)
	var wyrm := TB.card(m, 0, BASTION_WYRM, "extra")
	TB.cast(m, 0, POLY)
	for v in [wyrm, b, d]:
		assert_str(TB.choose_uids(m, [v])).is_empty()
	assert_str(TB.pend_kind(m)).is_equal("slot")
	TB.choose(m, [TB.slot_label(0)])
	assert_str(TB.pend_kind(m)).is_equal("stance")
	assert_bool(bool(m.pending["cancellable"])).is_true()       # still part of the cancellable plan
	assert_str(TB.choose(m, ["Defense"])).is_empty()
	_drain(m)
	assert_str(m.cards[wyrm]["zone"]).is_equal("unit")
	assert_str(m.cards[wyrm]["stance"]).is_equal("def")


func test_arcane_tribute_picked_in_the_tray_offers_the_stance() -> void:
	var m := TB.make()
	var mat := TB.unit(m, 0, BEAST, 0)
	m.apply_status(mat, "rune", 2)
	var mimic := TB.card(m, 0, MIMIC, "extra")
	assert_str(m.submit(0, {"t": "arcane_tribute", "uid": mat})).is_empty()
	TB.choose_uids(m, [mimic])
	TB.choose(m, [TB.slot_label(0)])
	assert_str(TB.pend_kind(m)).is_equal("stance")
	TB.choose(m, ["Defense"])
	_drain(m)
	assert_str(m.cards[mimic]["zone"]).is_equal("unit")
	assert_str(m.cards[mimic]["stance"]).is_equal("def")


func test_summon_commands_keep_their_own_stance_and_ask_nothing() -> void:
	# F8: "Summon Attack" / "Summon Defense" carry the stance; a command naming none keeps the B3 default (Attack).
	var m := TB.make()
	m.players[0]["ap"] = 20
	var u := TB.card(m, 0, TB.WATER)
	assert_str(m.submit(0, {"t": "summon", "uid": u, "stance": "def"})).is_empty()
	TB.choose(m, [TB.slot_label(0)])
	assert_str(TB.pend_kind(m)).is_not_equal("stance")
	assert_str(m.cards[u]["stance"]).is_equal("def")
	var v := TB.card(m, 0, TB.WATER)
	assert_str(m.submit(0, {"t": "summon", "uid": v})).is_empty()
	TB.choose(m, [TB.slot_label(1)])
	assert_str(TB.pend_kind(m)).is_not_equal("stance")
	assert_str(m.cards[v]["stance"]).is_equal("atk")


func test_bot_answers_an_effect_summon_stance_prompt() -> void:
	var m := TB.make()
	var x := TB.unit(m, 0, TAG_TEAM_X, 0)
	var dead := TB.card(m, 0, TB.WATER, "spent")
	TB.ability(m, x)
	TB.choose_uids(m, [dead])
	assert_bool(_until_stance(m)).is_true()
	var bot := BotBrain.new(0, 5)
	bot.deep = false
	var cmd := bot.decide(m)
	assert_str(String(cmd.get("t", ""))).is_equal("choose")
	assert_str(m.submit(0, cmd)).is_empty()
	assert_str(TB.pend_kind(m)).is_not_equal("stance")
	_drain(m)
	assert_str(m.cards[dead]["zone"]).is_equal("unit")
	assert_bool(String(m.cards[dead]["stance"]) in ["atk", "def"]).is_true()


func test_bot_quick_stance_rule_defends_a_unit_that_would_lose_in_attack() -> void:
	var m := TB.make()
	var mine := TB.card(m, 0, TB.WATER, "spent")
	m.cards[mine]["base_atk"] = 6
	m.cards[mine]["base_def"] = 30
	TB.unit(m, 1, TB.WATER, 0, "atk", 20, 8)               # beats ATK 6, not DEF 30
	assert_str(BotStance.summon_stance(m, mine, 0)).is_equal("def")
	var strong := TB.card(m, 0, TB.WATER, "spent")
	m.cards[strong]["base_atk"] = 30
	m.cards[strong]["base_def"] = 4
	assert_str(BotStance.summon_stance(m, strong, 0)).is_equal("atk")
	# Deep in a look-ahead the bot answers a stance prompt with that rule.
	var x := TB.unit(m, 0, TAG_TEAM_X, 1)
	TB.ability(m, x)
	TB.choose_uids(m, [mine])
	assert_bool(_until_stance(m)).is_true()
	var bot := BotBrain.new(0, 5)
	var i := bot._cheap_index(m, m.pending)
	assert_str(String(m.pending["options"][i]["label"])).is_equal(SummonOps.STANCE_DEF_LABEL)


# ---------------------------------------------------------------- 2. no free look at the opponent's Spent

func test_into_the_void_pays_first_and_its_spent_pick_cannot_be_cancelled() -> void:
	var m := TB.make()
	var theirs := TB.card(m, 1, TB.WATER, "spent")
	var sp := TB.cast(m, 0, INTO_THE_VOID)
	assert_str(m.cards[sp]["zone"]).is_not_equal("hand")          # cast (committed) before the Spent is shown
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_bool(bool(m.pending.get("reveal_pile", false))).is_true()
	assert_bool(bool(m.pending["cancellable"])).is_false()
	assert_bool(m.pending["options"].any(func(o): return String(o["label"]) == "Skip")).is_false()
	assert_str(m.submit(0, {"t": "cancel", "id": m.pending["id"]})).is_not_empty()
	assert_str(TB.choose_uids(m, [theirs])).is_empty()
	assert_str(m.cards[theirs]["zone"]).is_equal("exhaust")


func test_kingpin_takes_the_damage_before_the_spent_is_shown_and_cannot_cancel() -> void:
	var m := TB.make()
	var kp := TB.unit(m, 0, KINGPIN, 0)
	var theirs := TB.card(m, 1, TB.WATER, "spent")
	var hp0: int = m.players[0]["hp"]
	assert_str(TB.ability(m, kp)).is_empty()
	assert_str(TB.pend_kind(m)).is_equal("select")
	assert_int(int(m.players[0]["hp"])).is_equal(hp0 - KINGPIN_HP_COST)   # the choice to look is the payment
	assert_bool(bool(m.pending["cancellable"])).is_false()
	assert_str(m.submit(0, {"t": "cancel", "id": m.pending["id"]})).is_not_empty()
	assert_str(TB.choose_uids(m, [theirs])).is_empty()
	assert_str(m.cards[theirs]["zone"]).is_equal("exhaust")


func test_kingpin_cannot_be_activated_into_an_empty_spent() -> void:
	var m := TB.make()
	var kp := TB.unit(m, 0, KINGPIN, 0)
	m.players[1]["spent"].clear()
	var hp0: int = m.players[0]["hp"]
	assert_str(TB.ability(m, kp)).is_not_empty()
	assert_int(int(m.players[0]["hp"])).is_equal(hp0)


func test_reveals_opp_pile_covers_the_opponents_hidden_piles_only() -> void:
	var own := CardScripts.ch({"kind": "spent", "side": "self"}, "u")
	var theirs := CardScripts.ch({"kind": "spent", "side": "opp"}, "u")
	var their_hand := CardScripts.ch({"kind": "hand", "side": "opp"}, "u")
	var they_pick := CardScripts.ch({"kind": "spent_or_draw", "side": "opp"}, "u", true, "", "opp")
	var field := CardScripts.ch({"kind": "unit", "side": "opp"}, "u")
	assert_bool(MatchEngine.reveals_opp_pile(own)).is_false()
	assert_bool(MatchEngine.reveals_opp_pile(theirs)).is_true()
	assert_bool(MatchEngine.reveals_opp_pile(their_hand)).is_true()
	assert_bool(MatchEngine.reveals_opp_pile(they_pick)).is_false()
	assert_bool(MatchEngine.reveals_opp_pile(field)).is_false()


## Every catalogue card whose activation would show its player the opponent's hidden pile: none may lead with that
## pick (it would be cancellable before paying). Lists them so a new one is noticed.
func test_no_activation_leads_with_a_look_at_the_opponents_pile() -> void:
	var m := TB.make()
	var found := []
	for d in CardDB.all():
		var e := CardScripts.get_entry(int(d["id"]))
		var bodies := []
		if e.has("spell"):
			bodies.append(e["spell"])
		for ab in e.get("abilities", []):
			bodies.append(ab["ops"])
		for ops in bodies:
			if ops.any(func(o): return MatchEngine.reveals_opp_pile(o)):
				found.append(int(d["id"]))
			var lead: Array = m._lead_choices(ops)[0]
			assert_bool(lead.any(func(o): return MatchEngine.reveals_opp_pile(o))).override_failure_message("card %d" % int(d["id"])).is_false()
	found.sort()
	assert_array(found).contains_exactly([INTO_THE_VOID, KINGPIN])


# ---------------------------------------------------------------- 3. Retain

func test_retain_is_gone_once_the_unit_is_summoned_and_does_not_come_back() -> void:
	var m := TB.make()
	m.players[0]["ap"] = 20
	var u := TB.card(m, 0, TB.WATER)
	m.apply_status(u, "retain", 1)
	assert_int(m.status_count(u, "retain")).is_equal(1)
	assert_str(m.submit(0, {"t": "summon", "uid": u, "stance": "atk"})).is_empty()
	TB.choose(m, [TB.slot_label(0)])
	assert_str(m.cards[u]["zone"]).is_equal("unit")
	assert_int(m.status_count(u, "retain")).is_equal(0)
	m.move_to_pile(u, "hand")
	assert_int(m.status_count(u, "retain")).is_equal(0)


func test_retain_is_gone_once_a_spell_is_set_or_cast() -> void:
	var m := TB.make()
	m.players[0]["ap"] = 20
	var s := TB.card(m, 0, DELAYED_GRAT)
	m.apply_status(s, "retain", 1)
	assert_str(m.submit(0, {"t": "set", "uid": s})).is_empty()
	TB.choose(m, ["column 1"])
	assert_str(m.cards[s]["zone"]).is_equal("backrow")
	assert_int(m.status_count(s, "retain")).is_equal(0)
	var c := TB.card(m, 0, INTO_THE_VOID)
	TB.card(m, 1, TB.WATER, "spent")
	m.apply_status(c, "retain", 2)
	assert_str(m.submit(0, {"t": "cast", "uid": c})).is_empty()
	_drain(m)
	assert_int(m.status_count(c, "retain")).is_equal(0)
