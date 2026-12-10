extends GdUnitTestSuite
## F04-22 / F07 (2026-10-17): every Fusion method makes all its choices first (Fusion unit, each
## material, zone, stance). The last choice is the committing step (no separate Confirm). B3 (owner feedback
## 2026-10-20) had dropped the stance in the player's own Setup Phase (the zone committed); since the owner's
## 10 Dec 2026 feedback a Fusion summon asks the stance in every phase, so the stance commits again.
## Before it the action is cancellable and nothing has changed; after it the cost /
## self-destruction resolves, then the summon. Choices are asked
## with the method's source still on the Field (pending `source`).
## Methods: Seppuku (68), Void Basilisk (67), Magentric (69), Alasdair the Inventor (40),
## Fusion Laboratory (89), Fusion Ceremony cast (82) and set-activated, Tag Team - S (8, On Summon),
## and Unstable Fusions (137, Hand materials through Fusion Ceremony).
## 2026-11-03 (card sheet, changed on purpose): Seppuku and Void Basilisk Fusion Summon first; their
## "then Destroy / Exhaust this Unit" runs right after the Fusion unit lands. So their own zone is not
## free for the Fusion unit, and the self-destruction comes after the response window and the summon.

## The Fusion unit every method summons. Bastion Wyrm (Beast + Dragon before 3 Nov) now needs a
## 20+ ATK-or-DEF unit, so the flow uses Owlbear Druid (Beast + Physical, new on 3 Nov): two plain
## Basic Unit materials and no On Summon prompt, as Bastion Wyrm had.
const WYRM := 189           # Owlbear Druid: Beast Unit + Physical Unit
const WYRM_NAME := "Owlbear Druid"
const BEAST := 4            # Basic Beast (Water)
const DRAGON := 116         # Basic Dragon (Physical): the Physical material
const SEPUKKU := 68
const BASILISK := 67
const MAGENTRIC := 69
const ALEISTER := 40
const NETHER_PORTAL := 89
const POLY := 82
const BRONZE_SALAMAN := 186 # On Summon: "You can Fusion Summon using Units you Control as Tribute"

const UNSTABLE := 137
const TRAP := 85            # any Trap: a face-down card opens hidden response windows


## Relevant state: every card instance and both players (AP, HP, zones), plus the stack.
func _state(m: MatchEngine) -> Dictionary:
	return {"cards": m.cards.duplicate(true), "players": m.players.duplicate(true), "stack": m.stack.size(),
		"triggers": m.trigger_queue.size(), "windows": m.window_queue.size()}


func _answer(m: MatchEngine, v: int) -> String:
	return m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "values": [v]})


func _cancel(m: MatchEngine) -> String:
	return m.submit(m.pending["player"], {"t": "cancel", "id": m.pending["id"]})


## Builds one method's scenario. Returns {m, start: Callable(m) -> String, src, answers, cost}.
## `answers`: Fusion unit, materials, zone, stance (0 = Attack: the committing step, asked since 10 Dec 2026).
## `cost`: a log needle for the cost / activation that must come before the summon.
## `after`: (Seppuku, Void Basilisk) a log needle for the self-destruction / exhaustion that must
## come after the summon (2026-11-03).
func _setup(method: String) -> Dictionary:
	var m := TB.make()
	m.players[0]["ap"] = 5
	var wyrm := TB.card(m, 0, WYRM, "extra")
	var d := {"m": m, "wyrm": wyrm}
	match method:
		"sepukku":
			var sp := TB.unit(m, 0, SEPUKKU, 0)
			var b := TB.unit(m, 0, BEAST, 1)
			var dr := TB.unit(m, 0, DRAGON, 2)
			# Seppuku keeps its zone until after the summon: the Fusion unit takes a material's zone.
			d.merge({"src": sp, "mats": [b, dr], "cmd": {"t": "ability", "uid": sp, "idx": 0},
				"answers": [wyrm, b, dr, 1, 0], "cost": "activates Zeph, Monk of Ancient Wisdom", "after": "Zeph, Monk of Ancient Wisdom is destroyed"})
		"basilisk":
			var vb := TB.unit(m, 0, BASILISK, 0)
			var b := TB.card(m, 0, BEAST, "spent")
			var dr := TB.card(m, 0, DRAGON, "spent")
			d.merge({"src": vb, "mats": [b, dr], "cmd": {"t": "ability", "uid": vb, "idx": 0},
				"answers": [wyrm, b, dr, 1, 0], "cost": "Void Basilisk moves from Unit to Exhaust"})   # 2026-11-16: exhausted first
		"magentric":
			var mg := TB.unit(m, 0, MAGENTRIC, 0)
			var dr := TB.unit(m, 0, DRAGON, 1)
			d.merge({"src": mg, "mats": [mg, dr], "cmd": {"t": "ability", "uid": mg, "idx": 0},
				"answers": [wyrm, mg, dr, 1, 0], "cost": "activates Magentric"})
		"aleister":
			var al := TB.unit(m, 0, ALEISTER, 0)
			var b := TB.unit(m, 0, BEAST, 1)
			var dr := TB.unit(m, 0, DRAGON, 2)
			d.merge({"src": al, "mats": [b, dr], "cmd": {"t": "ability", "uid": al, "idx": 0},
				"answers": [wyrm, b, dr, 1, 0], "cost": "loses 1 AP"})
		"nether_portal":
			var np := TB.power(m, 0, NETHER_PORTAL)
			var b := TB.unit(m, 0, BEAST, 1)
			var dr := TB.unit(m, 0, DRAGON, 2)
			# 2026-12-07c: Fusion Laboratory's Fusion Summon no longer loses 1 AP; its activation is the commit.
			d.merge({"src": np, "mats": [b, dr], "cmd": {"t": "ability", "uid": np, "idx": 0},
				"answers": [wyrm, b, dr, 1, 0], "cost": "activates Fusion Laboratory"})
		"poly_cast":
			var poly := TB.card(m, 0, POLY, "hand")
			var b := TB.unit(m, 0, BEAST, 1)
			var dr := TB.unit(m, 0, DRAGON, 2)
			d.merge({"src": poly, "mats": [b, dr], "cmd": {"t": "cast", "uid": poly},
				"answers": [wyrm, b, dr, 1, 0], "cost": "pays 1 AP"})
		"poly_set":
			var poly := TB.set_card(m, 0, POLY, 0)
			var b := TB.unit(m, 0, BEAST, 1)
			var dr := TB.unit(m, 0, DRAGON, 2)
			d.merge({"src": poly, "mats": [b, dr], "cmd": {"t": "activate_set", "uid": poly},
				"answers": [wyrm, b, dr, 1, 0], "cost": "activates set Spell Fusion Configuration"})
		"unstable":
			TB.power(m, 0, UNSTABLE)
			var poly := TB.card(m, 0, POLY, "hand")
			var b := TB.card(m, 0, BEAST, "hand")
			var dr := TB.unit(m, 0, DRAGON, 2)
			d.merge({"src": poly, "mats": [b, dr], "cmd": {"t": "cast", "uid": poly},
				"answers": [wyrm, b, dr, 2, 0], "cost": "pays 1 AP"})
	return d


const METHODS := ["sepukku", "basilisk", "magentric", "aleister", "nether_portal", "poly_cast", "poly_set", "unstable"]


func test_f04_22_cancel_at_every_step_restores_state() -> void:
	for method in METHODS:
		var steps: int = _setup(method)["answers"].size()
		for k in steps:
			var d := _setup(method)
			var m: MatchEngine = d["m"]
			var before := _state(m)
			var log_n := m.log_entries.size()
			assert_str(m.submit(0, d["cmd"])).override_failure_message("%s start" % method).is_empty()
			for i in k:
				assert_str(_answer(m, d["answers"][i])).override_failure_message("%s step %d" % [method, i]).is_empty()
			assert_bool(m.pending.get("cancellable", false)).override_failure_message("%s step %d cancellable" % [method, k]).is_true()
			assert_str(_cancel(m)).is_empty()
			assert_bool(m.pending.is_empty()).is_true()
			assert_dict(_state(m)).override_failure_message("%s: cancel at step %d changed state" % [method, k]).is_equal(before)
			# Only the private "Cancelled" line was logged: no cost, trigger or movement.
			assert_int(m.log_entries.size()).override_failure_message("%s step %d log" % [method, k]).is_equal(log_n + 1)


func test_f04_22_source_stays_on_field_while_choosing() -> void:
	for method in METHODS:
		var d := _setup(method)
		var m: MatchEngine = d["m"]
		var src: int = d["src"]
		var zone0: String = m.cards[src]["zone"]
		m.submit(0, d["cmd"])
		var answers: Array = d["answers"]
		for i in answers.size():
			assert_int(int(m.pending["source"])).override_failure_message("%s step %d source" % [method, i]).is_equal(src)
			assert_str(m.cards[src]["zone"]).override_failure_message("%s step %d zone" % [method, i]).is_equal(zone0)
			_answer(m, answers[i])


## Owner, 10 Dec 2026: the stance (asked again in the Setup Phase) is the committing step; the zone comes just before.
func test_f04_22_stance_commits_then_pays_and_summons_in_order() -> void:
	for method in METHODS:
		var d := _setup(method)
		var m: MatchEngine = d["m"]
		var wyrm: int = d["wyrm"]
		var log_n := m.log_entries.size()
		m.submit(0, d["cmd"])
		var answers: Array = d["answers"]
		for i in answers.size():
			if i == answers.size() - 2:
				assert_str(TB.pend_kind(m)).is_equal("slot")
			if i == answers.size() - 1:
				assert_str(TB.pend_kind(m)).is_equal("stance")
				assert_int(m.log_entries.size()).override_failure_message("%s: nothing logged before the stance" % method).is_equal(log_n)
			assert_str(_answer(m, answers[i])).override_failure_message("%s step %d" % [method, i]).is_empty()
		# 2026-11-24: a tributed Magentric asks for its optional Cleanse ("you can apply 1 Cleanse to a Unit").
		if TB.pend_kind(m) == "select" and String(m.pending.get("prompt", "")).contains("Cleanse"):
			CF.decline(m)
		assert_bool(m.pending.is_empty()).override_failure_message("%s pending %s" % [method, m.pending]).is_true()
		assert_str(m.cards[wyrm]["zone"]).override_failure_message(method).is_equal("unit")
		assert_str(m.cards[wyrm]["stance"]).override_failure_message(method).is_equal("atk")
		assert_int(m.cards[wyrm]["slot"]).override_failure_message(method).is_equal(answers[3])
		for mat in d["mats"]:
			assert_str(m.cards[mat]["zone"]).override_failure_message(method).is_not_equal("unit")
			assert_str(m.cards[mat]["zone"]).override_failure_message(method).is_not_equal("hand")
		var i_cost := TB.log_index(m, d["cost"])
		var i_sum := TB.log_index(m, "summons " + WYRM_NAME)
		assert_int(i_cost).override_failure_message("%s cost log\n%s" % [method, TB.log_text(m)]).is_greater_equal(log_n)
		assert_int(i_sum).override_failure_message("%s summon log" % method).is_greater(i_cost)
		if d.has("after"):
			var i_after := TB.log_index(m, d["after"])
			assert_int(i_after).override_failure_message("%s: self-destruction after the summon\n%s" % [method, TB.log_text(m)]).is_greater(i_sum)


# 2026-11-03 (changed on purpose): Seppuku Fusion Summons first and is destroyed afterwards, so its own
# zone is still taken at the committing zone prompt (it used to leave first and offer its zone).
func test_f04_22_sepukku_destroyed_after_the_summon_and_its_zone_is_not_offered() -> void:
	var d := _setup("sepukku")
	var m: MatchEngine = d["m"]
	var sp: int = d["src"]
	m.submit(0, d["cmd"])
	_answer(m, d["wyrm"])
	_answer(m, d["mats"][0])
	_answer(m, d["mats"][1])
	var slots: Array = m.pending["options"].map(func(o): return o["v"])
	assert_bool(0 in slots).is_false()                  # Seppuku's own zone is still taken
	assert_bool(1 in slots).is_true()                   # a material's zone, freed by the Tribute
	assert_str(m.cards[sp]["zone"]).is_equal("unit")   # still there at the zone prompt
	_answer(m, 1)
	assert_str(m.cards[sp]["zone"]).is_equal("unit")   # and at the committing stance prompt (10 Dec 2026)
	_answer(m, 0)
	assert_str(m.cards[sp]["zone"]).is_equal("spent")
	assert_int(m.cards[d["wyrm"]]["slot"]).is_equal(1)
	assert_int(TB.log_index(m, "Zeph, Monk of Ancient Wisdom is destroyed")).is_greater(TB.log_index(m, "summons " + WYRM_NAME))


## 2026-11-18: Tag Team - S no longer Fusion Summons (it searches a Power), so the triggered Fusion flow uses
## Bronze Salaman's On Summon ("You can Fusion Summon using Units you Control as Tribute"): Owlbear Druid
## (Beast Unit + Physical Unit) from a Basic Beast and a Basic Dragon (Physical). Each choice before the
## committing stance can be cancelled, leaving the board as it was.
func test_f04_22_triggered_fusion_cancel_and_stance() -> void:
	for k in 7:
		var m := TB.make()
		var b := TB.unit(m, 0, BEAST, 3)
		var dr := TB.unit(m, 0, DRAGON, 1)
		var wyrm := TB.card(m, 0, WYRM, "extra")
		var sal := TB.special(m, 0, BRONZE_SALAMAN, 0)
		assert_str(TB.pend_kind(m)).is_equal("confirm")    # "Fusion Summon using units you control?"
		var before := _state(m)
		var answers := [1, wyrm, b, dr, 3, 0]           # zone 3: the Beast's, freed by the Tribute; Attack stance
		for i in k:
			assert_int(int(m.pending["source"])).is_equal(sal)
			assert_str(_answer(m, answers[i])).is_empty()
		if k == 0:
			continue                                        # the opt-in itself: "No" declines
		if k < answers.size():
			assert_str(_cancel(m)).is_empty()
			var after := _state(m)
			assert_dict(after["cards"]).override_failure_message("triggered Fusion cancel at %d" % k).is_equal(before["cards"])
			assert_array(after["players"]).is_equal(before["players"])
	var m2 := TB.make()
	var b2 := TB.unit(m2, 0, BEAST, 3)
	var dr2 := TB.unit(m2, 0, DRAGON, 1)
	var wyrm2 := TB.card(m2, 0, WYRM, "extra")
	var sal2 := TB.special(m2, 0, BRONZE_SALAMAN, 0)
	for v in [1, wyrm2, b2, dr2, 3, 0]:
		assert_str(_answer(m2, v)).is_empty()
	assert_str(m2.cards[wyrm2]["zone"]).is_equal("unit")
	assert_str(m2.cards[b2]["zone"]).is_equal("spent")
	assert_str(m2.cards[dr2]["zone"]).is_equal("spent")
	assert_str(m2.cards[sal2]["zone"]).is_equal("unit")


func test_f04_22_illegal_and_stale_selections_are_rejected() -> void:
	var d := _setup("aleister")
	var m: MatchEngine = d["m"]
	var other := TB.unit(m, 0, TB.WATER, 4)               # a Water Mage: neither Beast nor Physical
	m.submit(0, d["cmd"])
	_answer(m, d["wyrm"])
	var id_mat: int = m.pending["id"]
	assert_str(_answer(m, other)).is_equal("Invalid option.")
	assert_str(_answer(m, d["mats"][1])).is_equal("Invalid option.")   # the Dragon is not a Beast
	assert_str(m.submit(1, {"t": "choose", "id": id_mat, "values": [d["mats"][0]]})).is_not_empty()
	_answer(m, d["mats"][0])
	# A stale answer to the already-answered material prompt is refused.
	assert_str(m.submit(0, {"t": "choose", "id": id_mat, "values": [d["mats"][0]]})).is_equal("No such pending choice.")
	assert_str(_answer(m, d["mats"][0])).is_equal("Invalid option.")    # same unit twice
	assert_int(m.players[0]["ap"]).is_equal(5)


## A material lost during the response window after the committing choice: the summon fails, nothing else
## is tributed, the Fusion unit stays in the Extra Deck (the cost stays paid).
func test_f04_22_material_lost_in_response_window_fails_cleanly() -> void:
	var m := TB.make(7, 20, true)
	TB.set_card(m, 1, TRAP, 0)
	m.players[0]["ap"] = 5
	var wyrm := TB.card(m, 0, WYRM, "extra")
	var al := TB.unit(m, 0, ALEISTER, 0)
	var b := TB.unit(m, 0, BEAST, 1)
	var dr := TB.unit(m, 0, DRAGON, 2)
	m.submit(0, {"t": "ability", "uid": al, "idx": 0})
	for v in [wyrm, b, dr, 1, 0]:
		assert_str(_answer(m, v)).is_empty()
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_int(m.players[0]["ap"]).is_equal(4)
	m.destroy(dr, "effect", -1, 1)                       # stands in for an opponent's response
	assert_str(TB.choose(m, ["Skip"])).is_empty()
	while not m.pending.is_empty() and TB.pend_kind(m) == "trap_response":
		TB.choose(m, ["Skip"])
	assert_str(m.cards[wyrm]["zone"]).is_equal("extra")
	assert_str(m.cards[b]["zone"]).is_equal("unit")
	assert_str(TB.log_text(m)).contains("no longer available")


## 2026-11-03 (changed on purpose; was review 2026-10-17 "the self-destruction is a cost paid before
## the response window"): Seppuku's destruction and Void Basilisk's exhaustion now follow the Fusion
## Summon ("Fusion Summon ..., then Exhaust/Destroy this Unit"). The source is still on the Field in
## the response window, and pays only once the Fusion unit has landed.
func test_f04_22_self_destruction_follows_the_summon_after_the_response_window() -> void:
	for method in ["sepukku"]:     # 2026-11-16: Void Basilisk now pays before the window (test below)
		var d := _setup(method)
		var m: MatchEngine = d["m"]
		TB.set_card(m, 1, TRAP, 0)
		m.config["hidden_response_windows"] = true
		var src: int = d["src"]
		m.submit(0, d["cmd"])
		for v in d["answers"]:
			assert_str(_answer(m, v)).override_failure_message(method).is_empty()
		assert_str(TB.pend_kind(m)).override_failure_message(method).is_equal("trap_response")
		assert_str(m.cards[src]["zone"]).override_failure_message("%s: paid before the summon" % method).is_equal("unit")
		assert_str(m.cards[d["wyrm"]]["zone"]).override_failure_message(method).is_equal("extra")
		while not m.pending.is_empty() and TB.pend_kind(m) == "trap_response":
			TB.choose(m, ["Skip"])
		var paid_zone := "spent" if method == "sepukku" else "exhaust"
		assert_str(m.cards[d["wyrm"]]["zone"]).override_failure_message(method).is_equal("unit")
		assert_str(m.cards[src]["zone"]).override_failure_message(method).is_equal(paid_zone)


## Owner, 16 Nov: Void Basilisk is exhausted before the Fusion Summon: it has already left the Field
## when the response window opens, and the Fusion unit lands after it.
func test_f04_22_basilisk_is_exhausted_before_the_response_window() -> void:
	var d := _setup("basilisk")
	var m: MatchEngine = d["m"]
	TB.set_card(m, 1, TRAP, 0)
	m.config["hidden_response_windows"] = true
	var vb: int = d["src"]
	m.submit(0, d["cmd"])
	for v in d["answers"]:
		assert_str(_answer(m, v)).is_empty()
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_str(m.cards[vb]["zone"]).is_equal("exhaust")
	assert_str(m.cards[d["wyrm"]]["zone"]).is_equal("extra")
	while not m.pending.is_empty() and TB.pend_kind(m) == "trap_response":
		TB.choose(m, ["Skip"])
	assert_str(m.cards[d["wyrm"]]["zone"]).is_equal("unit")


## 2026-11-03 (changed on purpose; it used to end the Fusion before the window): a Seppuku saved by
## Eternal still completes the Fusion Summon; Eternal is used up and Seppuku stays on the Field.
func test_f04_22_sepukku_saved_by_eternal_still_completes_the_summon() -> void:
	var d := _setup("sepukku")
	var m: MatchEngine = d["m"]
	TB.set_card(m, 1, TRAP, 0)
	m.config["hidden_response_windows"] = true
	m.apply_status(d["src"], "eternal", 1)
	m.submit(0, d["cmd"])
	for v in d["answers"]:
		_answer(m, v)
	while not m.pending.is_empty() and TB.pend_kind(m) == "trap_response":
		TB.choose(m, ["Skip"])
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()
	assert_str(m.cards[d["wyrm"]]["zone"]).is_equal("unit")
	assert_str(m.cards[d["src"]]["zone"]).is_equal("unit")
	assert_int(m.status_count(d["src"], "eternal")).is_equal(0)
	for mat in d["mats"]:
		assert_str(m.cards[mat]["zone"]).is_equal("spent")
