extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026 (design/owner-feedback-2026-12-14.md):
##   #23 "a sound effect for an effect being activated but not resolving, i.e. snow tiger paladin prevents contracted
##       sweeper, or plan B prevents a battle from resolving": a public "fizzle" presentation event at the moment a
##       resolution is stopped, played as the "effect_fizzle" cue (Sfx.for_fx) with a puff on the card.
##   #24 "When selecting a trap/power to destroy, we should not allow selecting one that can't be destroyed by effects
##       like snow tiger paladins": a choice feeding a destroy offers only cards that can be destroyed (the selector's
##       "destroyable" flag, set by CardScripts on every such choice; EffectEngine.destroyable_for).

const SNOW_TIGER := 190            # Protected by a Unit: your Traps cannot be Destroyed
const TIGER_MAGE := 223            # Protected by a Unit: your Powers cannot be Destroyed
const SHAMEFUL_REGRET := 232       # "This Power cannot be Destroyed."
const SWEEPER := 230               # Contracted Sweeper: Destroy a Spell or Trap
const DESTROY_POWER := 152         # Spell: Destroy a Power
const PLAN_B := 163
const ENERGY_DISPEL := 140
const TH_SPIKES := 195             # a Trap (answers a Summon in its column)
const RUNE_SPELL := 83             # a Spell (Apply 1 Rune to a unit)
const TACTICAL := 211              # a Power
const HYDRA := 27                  # On Summon: Infiltrate
const MAGE := TB.FILLER


func _events(m: MatchEngine, viewer: int, kind: String) -> Array:
	var out := []
	for row in MatchView.log_for(m, viewer):
		for e in row["fx"]:
			if String(e.get("k", "")) == kind:
				out.append(e)
	return out


func _answer_all(m: MatchEngine, n: int = 8) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## Player `p`'s Snow Tiger Paladin in the back row behind a unit (Protected: their Traps cannot be Destroyed).
func _protected_snow_tiger(m: MatchEngine, p: int) -> int:
	TB.unit(m, p, MAGE, 0)
	return TB.unit(m, p, SNOW_TIGER, 3)


# ---------------------------------------------------------------- #23 fizzle events

func test_snow_tiger_stopping_contracted_sweeper_emits_one_public_fizzle_on_the_trap() -> void:
	# Arrange: player 1 casts Contracted Sweeper at player 0's set card, a Trap Snow Tiger Paladin protects. Set, it is
	# hidden from player 1, so it is still offered (#24 hides only what the chooser can see is protected).
	var m := TB.make()
	TB.to_turn2(m)
	_protected_snow_tiger(m, 0)
	var trap := TB.set_card(m, 0, TH_SPIKES, 1)
	var sw := TB.card(m, 1, SWEEPER)
	m.players[1]["ap"] = 5
	assert_str(m.submit(1, {"t": "cast", "uid": sw})).is_equal("")
	assert_array(CF.offered(m)).contains([trap])
	# Act
	TB.choose_uids(m, [trap])
	_answer_all(m)
	# Assert
	assert_bool(m.on_field(trap)).is_true()
	assert_str(TB.log_text(m)).contains("cannot be destroyed (Snow Tiger Paladin)")
	for viewer in [0, 1, -1]:
		var fz := _events(m, viewer, "fizzle")
		assert_int(fz.size()).override_failure_message("viewer %d: %s" % [viewer, fz]).is_equal(1)
		if fz.size() != 1:
			return
		assert_dict(fz[0]["at"]).is_equal({"p": 0, "zone": "backrow", "slot": 1})
		assert_bool(fz[0].has("id")).override_failure_message("a set card's identity leaked").is_false()


func test_plan_b_stopping_a_battle_emits_one_fizzle_on_the_attacker() -> void:
	# Arrange: player 1 attacks; player 0 answers with Plan B and destroys the attacked unit, so the battle never happens.
	var m := TB.make()
	TB.to_turn2(m)
	TB.to_battle(m)
	TB.set_card(m, 0, PLAN_B, 2)
	var target := TB.unit(m, 0, MAGE, 0)
	TB.unit(m, 0, MAGE, 1)
	var attacker := TB.unit(m, 1, MAGE, 0, "atk", 5)
	TB.attack(m, attacker, target)
	assert_str(TB.choose(m, ["Activate Plan B"])).is_equal("")
	# Act
	TB.choose_uids(m, [target])
	_answer_all(m)
	# Assert
	assert_str(TB.log_text(m)).contains("The attack does not resolve (target left the Field).")
	for viewer in [0, 1, -1]:
		var fz := _events(m, viewer, "fizzle")
		assert_int(fz.size()).override_failure_message("viewer %d: %s" % [viewer, fz]).is_equal(1)
		if fz.size() != 1:
			return
		assert_dict(fz[0]["at"]).is_equal({"p": 1, "zone": "unit", "slot": 0})
	assert_int(_events(m, 0, "battle").size()).is_equal(0)


func test_negated_on_summon_effect_emits_a_fizzle_on_its_unit() -> void:
	# Arrange: Energy Dispel negates Hydra's On Summon effect.
	var m := TB.make()
	TB.to_turn2(m)
	TB.set_card(m, 0, ENERGY_DISPEL, 0)
	var u := TB.summon(m, 1, HYDRA, 0)
	assert_str(m.pending["kind"]).is_equal("trap_response")
	# Act
	TB.choose(m, ["Activate Energy Dispel"])
	_answer_all(m)
	# Assert
	assert_int(m.status_count(u, "infiltrate")).is_equal(0)
	var fz := _events(m, 0, "fizzle")
	assert_int(fz.size()).is_equal(1)
	if fz.size() == 1:
		assert_dict(fz[0]["at"]).is_equal({"p": 1, "zone": "unit", "slot": 0})


func test_a_resolving_destruction_emits_no_fizzle() -> void:
	var m := TB.make()
	var trap := TB.set_card(m, 1, TH_SPIKES, 0)
	var sw := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 5
	assert_str(m.submit(0, {"t": "cast", "uid": sw})).is_equal("")
	TB.choose_uids(m, [trap])
	_answer_all(m)
	assert_bool(m.on_field(trap)).is_false()
	assert_int(_events(m, 0, "fizzle").size()).is_equal(0)


func test_fizzle_plays_the_effect_fizzle_cue_and_the_miss_is_silent() -> void:
	assert_bool(Sfx.NAMES.has("effect_fizzle")).is_true()
	assert_str(Sfx.for_fx({"k": "fizzle", "at": {"p": 0, "zone": "backrow", "slot": 1}}, 1)).is_equal("effect_fizzle")
	assert_str(Sfx.for_fx({"k": "fizzle", "at": {}}, 0)).is_equal("effect_fizzle")
	# A stopped attack sounds once: its fizzle carries the cue, the "miss" beside it is silent.
	assert_str(Sfx.for_fx({"k": "miss", "p": 1, "at": {}}, 0)).is_equal("")
	# Until the owner's take lands, the cue borrows an existing sound (never silent).
	assert_bool(Sfx.has_asset("effect_fizzle")).is_true()


# ---------------------------------------------------------------- #24 destroy targets

func test_sweeper_does_not_offer_the_casters_own_protected_trap() -> void:
	var m := TB.make()
	_protected_snow_tiger(m, 0)
	var own_trap := TB.set_card(m, 0, TH_SPIKES, 0)
	var own_spell := TB.set_card(m, 0, RUNE_SPELL, 1)
	var opp_trap := TB.set_card(m, 1, TH_SPIKES, 0)
	var sw := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 5
	assert_str(m.submit(0, {"t": "cast", "uid": sw})).is_equal("")
	assert_array(CF.offered(m)).contains_exactly_in_any_order([own_spell, opp_trap])
	assert_bool(own_trap in CF.offered(m)).is_false()


func test_a_face_up_protected_trap_is_not_offered_to_the_opponent_but_a_set_one_is() -> void:
	var m := TB.make()
	TB.to_turn2(m)
	_protected_snow_tiger(m, 0)
	var shown := TB.set_card(m, 0, TH_SPIKES, 0)
	m.cards[shown]["revealed"] = true      # face up for both players
	var hidden := TB.set_card(m, 0, TH_SPIKES, 1)
	var sw := TB.card(m, 1, SWEEPER)
	m.players[1]["ap"] = 5
	assert_str(m.submit(1, {"t": "cast", "uid": sw})).is_equal("")
	assert_array(CF.offered(m)).contains_exactly([hidden])


func test_sweeper_with_only_a_protected_trap_has_no_legal_target() -> void:
	var m := TB.make()
	_protected_snow_tiger(m, 0)
	TB.set_card(m, 0, TH_SPIKES, 0)
	var sw := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 5
	assert_str(m.validate(0, {"t": "cast", "uid": sw})).is_equal("No legal target.")


func test_the_trap_is_offered_again_once_snow_tiger_no_longer_protects() -> void:
	var m := TB.make()
	var front := TB.unit(m, 0, MAGE, 0)
	TB.unit(m, 0, SNOW_TIGER, 3)
	var trap := TB.set_card(m, 0, TH_SPIKES, 0)
	m.move_to_pile(front, "spent")          # nothing in front: Snow Tiger Paladin is not Protected
	var sw := TB.card(m, 0, SWEEPER)
	m.players[0]["ap"] = 5
	assert_str(m.submit(0, {"t": "cast", "uid": sw})).is_equal("")
	assert_array(CF.offered(m)).contains_exactly([trap])


func test_destroy_a_power_skips_indestructible_and_tiger_mage_powers() -> void:
	var m := TB.make()
	TB.power(m, 1, SHAMEFUL_REGRET, 0)
	var spell := TB.card(m, 0, DESTROY_POWER)
	m.players[0]["ap"] = 5
	assert_str(m.validate(0, {"t": "cast", "uid": spell})).is_equal("No legal target.")
	# Tiger Mage Protected by a unit: its controller's Powers cannot be Destroyed either.
	var m2 := TB.make()
	TB.unit(m2, 1, MAGE, 0)
	TB.unit(m2, 1, TIGER_MAGE, 3)
	TB.power(m2, 1, TACTICAL, 0)
	var free_pw := TB.power(m2, 0, TACTICAL, 0)
	var spell2 := TB.card(m2, 0, DESTROY_POWER)
	m2.players[0]["ap"] = 5
	assert_str(m2.submit(0, {"t": "cast", "uid": spell2})).is_equal("")
	assert_array(CF.offered(m2)).contains_exactly([free_pw])


func test_every_choice_feeding_a_destroy_is_marked_destroyable() -> void:
	# Contracted Sweeper, Destroy a Power and Plan B are built with the flag; a choice that feeds no destroy is not.
	assert_bool(bool(CardScripts.get_entry(SWEEPER)["spell"][0]["sel"].get("destroyable", false))).is_true()
	assert_bool(bool(CardScripts.get_entry(DESTROY_POWER)["spell"][0]["sel"].get("destroyable", false))).is_true()
	assert_bool(bool(CardScripts.get_entry(PLAN_B)["trap"]["ops"][0]["sel"].get("destroyable", false))).is_true()
	assert_bool(CardScripts.get_entry(RUNE_SPELL)["spell"][0]["sel"].has("destroyable")).is_false()
