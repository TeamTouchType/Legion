extends GdUnitTestSuite
## L23 (design/owner-feedback-2026-11-05.md, confirmed rules in its Clarifications): the Transform
## mechanic. Symbiote Spawn (155) transforms into Symbiote Larva (156), which transforms into Symbiote
## Siphonophore (157). At the start of its controller's turn each transformable unit gets an
## "Transform <card> into <next>?" prompt (Transform / Skip, free); the transformed card replaces the instance
## for the rest of the game and keeps its state. 2026-11-10: a transformation is a Summon.

const SPAWN := 155
const LARVA := 156
const SIPHONOPHORE := 157
const SANCT := 91                         # Sanct of the Arcane: at the start of your turn, you can apply 1 Rune to a Unit
const MAGE := TB.FILLER                  # Basic Mage (Water) 8/8
const SHEN := 21                         # "If your opponent Summons a Unit, that Unit permanently loses -10 ATK"
const SUMMON_TRAP := 49                  # a Trap answering a Summon in its column (2 Paralyse)


## Player 1's Spawn on the Field (placed on turn 1), then player 1's turn starts: the Transform prompt.
func _p1_spawn_turn(m: MatchEngine, slot: int = 3, id: int = SPAWN) -> int:
	var uid := TB.unit(m, 1, id, slot)
	TB.to_turn2(m)
	return uid


func test_spawn_at_start_of_its_turn_gets_the_transform_prompt() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m)
	assert_str(TB.pend_kind(m)).is_equal("transform")
	assert_int(int(m.pending["player"])).is_equal(1)
	assert_int(int(m.pending["source"])).is_equal(spawn)
	assert_str(String(m.pending["prompt"])).is_equal("Transform Symbiote Spawn into Symbiote Larva?")
	assert_array(m.pending["options"].map(func(o): return o["label"])).is_equal(["Transform", "Skip"])
	assert_bool(m.pending["cancellable"]).is_false()


func test_transform_replaces_the_card_and_keeps_zone_stance_statuses_and_changes() -> void:
	var m := TB.make()
	var spawn := TB.unit(m, 1, SPAWN, 4, "def")
	m.apply_status(spawn, "eternal", 2)
	m.cards[spawn]["runes"] = 1
	m.cards[spawn]["mods"].append({"atk": 6, "def": 2, "until": "perm", "src": "test"})
	m.cards[spawn]["cost_p"] = 1
	TB.to_turn2(m)
	var ap_before: int = m.players[1]["ap"]
	assert_str(TB.choose(m, ["Transform"])).is_equal("")
	var inst: Dictionary = m.cards[spawn]
	assert_int(int(inst["id"])).is_equal(LARVA)
	assert_str(m.name_of(spawn)).is_equal("Symbiote Larva")
	assert_str(String(inst["zone"])).is_equal("unit")
	assert_int(int(inst["slot"])).is_equal(4)
	assert_str(String(inst["stance"])).is_equal("def")
	assert_int(m.status_count(spawn, "eternal")).is_equal(2)
	assert_int(m.status_count(spawn, "rune")).is_equal(1)
	assert_int(m.atk_of(spawn)).is_equal(6)                     # Larva's base 0 plus the kept +6
	assert_int(m.def_of(spawn)).is_equal(2)
	assert_int(m.current_cost(spawn)).is_equal(2)               # Larva's printed 1 (2026-11-10) plus the kept +1
	assert_int(m.players[1]["ap"]).is_equal(ap_before)          # free
	assert_int(m.players[1]["units"][4]).is_equal(spawn)


func test_transform_is_a_summon() -> void:
	# 2026-11-10 (owner): a transformation is a Summon: summon effects apply and the summon-response window opens.
	var m := TB.make()
	TB.unit(m, 0, SHEN, 0, "def")                              # the opponent's Shen (Defence Stance, 2026-12-07)
	TB.set_card(m, 0, SUMMON_TRAP, 0)                          # Trap Hole of Ensnarement, column 1
	var spawn := TB.unit(m, 1, SPAWN, 3)                       # column 1
	TB.to_turn2(m)
	TB.choose(m, ["Transform"])
	assert_int(int(m.cards[spawn]["id"])).is_equal(LARVA)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	assert_bool(m.cards[spawn]["mods"].is_empty()).is_false()  # Shen's -8 applied


func test_skip_keeps_the_card() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m)
	assert_str(TB.choose(m, ["Skip"])).is_equal("")
	assert_int(int(m.cards[spawn]["id"])).is_equal(SPAWN)
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(TB.log_text(m)).contains("does not transform Symbiote Spawn")


func test_transformed_card_stays_transformed_wherever_it_goes_this_game() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m)
	TB.choose(m, ["Transform"])
	m.move_to_pile(spawn, "spent")
	assert_int(int(m.cards[spawn]["id"])).is_equal(LARVA)
	m.move_to_pile(spawn, "hand")
	assert_int(int(m.cards[spawn]["id"])).is_equal(LARVA)
	m.move_to_pile(spawn, "draw")
	assert_int(int(m.cards[spawn]["id"])).is_equal(LARVA)
	var v := MatchView.card_view(m, spawn, 1)
	assert_str(String(v["name"])).is_equal("Symbiote Larva")


func test_larva_transforms_into_siphonophore_and_the_chain_ends_there() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m)
	TB.choose(m, ["Transform"])                                   # turn 2: Spawn -> Larva
	m.submit(1, {"t": "next_phase"})
	m.submit(1, {"t": "next_phase"})
	m.submit(1, {"t": "next_phase"})                           # end of turn 2
	m.submit(0, {"t": "next_phase"})
	m.submit(0, {"t": "next_phase"})
	m.submit(0, {"t": "next_phase"})                           # end of turn 3
	assert_int(m.turn).is_equal(4)
	assert_str(TB.pend_kind(m)).is_equal("transform")
	assert_str(String(m.pending["prompt"])).is_equal("Transform Symbiote Larva into Symbiote Siphonophore?")
	TB.choose(m, ["Transform"])
	assert_int(int(m.cards[spawn]["id"])).is_equal(SIPHONOPHORE)
	assert_bool(m.can_transform(spawn)).is_false()
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()


func test_new_form_start_of_turn_effect_first_fires_next_turn() -> void:
	# Spawn -> Larva at the start of the turn: Larva's "draw a card, then discard a card" waits.
	var m := TB.make()
	_p1_spawn_turn(m)
	TB.choose(m, ["Transform"])
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()
	var m2 := TB.make()
	TB.to_turn2(m2)
	assert_int(m.players[1]["hand"].size()).is_equal(m2.players[1]["hand"].size())   # no Larva draw


func test_larva_that_transforms_does_not_also_draw_and_discard() -> void:
	var m := TB.make()
	_p1_spawn_turn(m, 3, LARVA)
	TB.choose(m, ["Transform"])                                   # Larva -> Siphonophore
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()
	var m2 := TB.make()
	TB.to_turn2(m2)
	assert_int(m.players[1]["hand"].size()).is_equal(m2.players[1]["hand"].size())


## 2026-11-17: Larva's draw-then-discard is a once-per-turn ability (a button), no longer a start-of-turn
## effect, so a Larva that skips its Transform does not draw either.
func test_larva_that_skips_does_not_draw_at_the_start_of_the_turn() -> void:
	var m := TB.make()
	_p1_spawn_turn(m, 3, LARVA)
	TB.choose(m, ["Skip"])
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()
	var m2 := TB.make()
	TB.to_turn2(m2)
	assert_int(m.players[1]["hand"].size()).is_equal(m2.players[1]["hand"].size())


func test_transform_prompts_come_one_per_unit_in_field_order() -> void:
	var m := TB.make()
	var back := TB.unit(m, 1, SPAWN, 4)
	var front := TB.unit(m, 1, SPAWN, 0)
	TB.to_turn2(m)
	assert_int(int(m.pending["source"])).is_equal(front)
	TB.choose(m, ["Skip"])
	assert_str(TB.pend_kind(m)).is_equal("transform")
	assert_int(int(m.pending["source"])).is_equal(back)
	TB.choose(m, ["Transform"])
	assert_int(int(m.cards[front]["id"])).is_equal(SPAWN)
	assert_int(int(m.cards[back]["id"])).is_equal(LARVA)
	assert_bool(m.pending.is_empty()).is_true()


## 2026-11-17: Larva's start-of-turn draw/discard (the old "other" effect) is a button now; Sanct of the
## Arcane's start-of-turn "Apply 1 Rune to a unit?" was the other start-of-turn effect until 2026-12-03 (it is once
## per turn now); Wukong's start-of-turn Nimble is.
func test_transform_prompts_come_before_other_start_of_turn_effects() -> void:
	var m := TB.make()
	TB.unit(m, 1, LARVA, 0)
	TB.unit(m, 1, SPAWN, 4)
	TB.unit(m, 1, 72, 2)                                          # Wukong: start of turn, 1 Nimble to a unit
	TB.to_turn2(m)
	assert_str(TB.pend_kind(m)).is_equal("transform")
	TB.choose(m, ["Skip"])
	assert_str(TB.pend_kind(m)).is_equal("transform")             # the second unit's prompt, not the Rune
	TB.choose(m, ["Skip"])
	assert_str(String(m.pending.get("prompt", ""))).contains("Nimble")


func test_debilitated_spawn_is_not_offered() -> void:
	var m := TB.make()
	var spawn := TB.unit(m, 1, SPAWN, 3)
	m.cards[spawn]["st"]["debilitate"] = 2
	TB.to_turn2(m)
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()
	assert_int(int(m.cards[spawn]["id"])).is_equal(SPAWN)


func test_spawn_is_not_offered_on_the_opponents_turn() -> void:
	var m := TB.make()
	TB.unit(m, 0, SPAWN, 3)                                    # player 0's Spawn
	TB.to_turn2(m)                                             # player 1's turn
	assert_bool(m.pending.is_empty()).override_failure_message(str(m.pending)).is_true()


func test_transform_logs_and_shows_a_public_fx_to_both_seats() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m, 3)
	TB.choose(m, ["Transform"])
	assert_str(TB.log_text(m)).contains("transforms Symbiote Spawn into Symbiote Larva.")
	for viewer in [0, 1, -1]:
		var found := {}
		for row in MatchView.log_for(m, viewer):
			for e in row["fx"]:
				if String(e.get("k", "")) == "transform":
					found = e
		assert_int(int(found.get("from", -1))).is_equal(SPAWN)
		assert_int(int(found.get("to", -1))).is_equal(LARVA)
		assert_dict(found["at"]).is_equal({"p": 1, "zone": "unit", "slot": 3})
	var opp_view := MatchView.build(m, 0)
	assert_int(int(opp_view["players"][1]["units"][3]["id"])).is_equal(LARVA)   # face-up public info
	assert_int(int(MatchView.card_view(m, spawn, 0)["id"])).is_equal(LARVA)


func test_prompt_view_shows_both_forms_and_the_opponent_sees_only_the_wait() -> void:
	var m := TB.make()
	_p1_spawn_turn(m)
	var mine: Dictionary = MatchView.build(m, 1)["pending"]
	assert_str(String(mine["kind"])).is_equal("transform")
	assert_int(int(mine["transform_to"])).is_equal(LARVA)
	assert_array(mine["mentions"].map(func(e): return e["role"])).is_equal(["transform_from", "transform_to"])
	assert_int(int(mine["mentions"][1]["card"]["id"])).is_equal(LARVA)
	var theirs: Dictionary = MatchView.build(m, 0)["pending"]
	assert_bool(theirs["mine"]).is_false()
	assert_str(String(theirs["prompt"])).contains("deciding whether to transform a unit")
	assert_bool(theirs.has("options")).is_false()
	var spec: Dictionary = MatchView.build_spectator(m, 0)["pending"]
	assert_bool(spec.has("options")).is_false()


func test_a_saved_deck_with_transformed_forms_starts_as_base_cards() -> void:
	var m := MatchEngine.new()
	m.setup([[LARVA, SIPHONOPHORE, MAGE], [MAGE, MAGE, MAGE]], 0, 7)
	var ids := []
	for u in m.cards:
		if int(m.cards[u]["owner"]) == 0:
			ids.append(int(m.cards[u]["id"]))
	ids.sort()
	assert_array(ids).is_equal([MAGE, SPAWN, SPAWN])


func test_next_game_deck_list_is_untouched_by_transforming() -> void:
	var deck := [SPAWN, MAGE, MAGE, MAGE, MAGE, MAGE]
	var m := MatchEngine.new()
	m.setup([deck.duplicate(), deck.duplicate()], 0, 7)
	for u in m.cards:
		if int(m.cards[u]["id"]) == SPAWN:
			m.cards[u]["zone"] = "limbo"
			m.players[int(m.cards[u]["owner"])]["draw"].erase(u)
			m.players[int(m.cards[u]["owner"])]["hand"].erase(u)
			m.place_unit(u, int(m.cards[u]["owner"]), 3, "atk")
			m.transform_unit(u)
	assert_array(deck).is_equal([SPAWN, MAGE, MAGE, MAGE, MAGE, MAGE])
	var m2 := MatchEngine.new()
	m2.setup([deck.duplicate(), deck.duplicate()], 0, 8)
	var spawns := 0
	for u in m2.cards:
		if int(m2.cards[u]["id"]) == SPAWN:
			spawns += 1
	assert_int(spawns).is_equal(2)


func test_bot_always_transforms() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m)
	var bot := BotBrain.new(1, 5)
	var cmd := bot.decide(m)
	assert_str(String(cmd.get("t", ""))).is_equal("choose")
	assert_str(String(m.pending["options"][int(cmd["indices"][0])]["label"])).is_equal("Transform")
	assert_str(m.submit(1, cmd)).is_equal("")
	assert_int(int(m.cards[spawn]["id"])).is_equal(LARVA)


func test_clone_for_sim_keeps_the_transformed_card() -> void:
	var m := TB.make()
	var spawn := _p1_spawn_turn(m)
	TB.choose(m, ["Transform"])
	var sim := m.clone_for_sim()
	assert_int(int(sim.cards[spawn]["id"])).is_equal(LARVA)
	assert_int(int(sim.cards[spawn]["transformed_turn"])).is_equal(m.turn)
