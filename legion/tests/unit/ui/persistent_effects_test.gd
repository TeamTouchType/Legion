extends GdUnitTestSuite
## Owner, 10 Dec 2026: icons beside a player's plate for an effect the Field does not show. The player view's
## "effects" (MatchView.persistent_effects) list them for the player they affect, only while pending or active:
## Instant Gratification (228) and Delayed Gratification (41) for their caster until the next turn (Instant's "no
## Battle Phase" through that turn), Dante (36) for its owner until it may return, Succubus Harpie (221), Owlbear
## Druid (189) and Demented Apparition (147) for their controller's opponent while on the Field (not Debilitated), and
## a destroyed Succubus Harpie's lost AP for its owner. PlayerEffects quotes each effect from the card.

const IG := 228
const DG := 41
const DANTE := 36
const SUCCUBUS := 221
const OWLBEAR := 189
const DEMENTED := 147


func _ids(m: MatchEngine, p: int, when: String = "") -> Array:
	return MatchView.persistent_effects(m, p).filter(func(e): return when == "" or e["when"] == when).map(func(e): return int(e["id"]))


## Passes phases until it is player `p`'s turn (a later one than now), answering nothing.
func _to_turn_of(m: MatchEngine, p: int) -> void:
	var start := m.turn
	var guard := 0
	while (m.turn == start or m.active != p) and guard < 20:
		assert_str(m.submit(m.active, {"t": "next_phase"})).is_empty()
		guard += 1


func test_instant_gratification_waits_for_the_next_turn_then_blocks_that_battle_phase() -> void:
	# Arrange
	var m := TB.make()
	# Act
	var ig := TB.cast(m, 0, IG)
	# Assert: pending for the caster only
	assert_array(_ids(m, 0, "next_turn")).contains([IG])
	assert_array(_ids(m, 1)).not_contains([IG])
	var e: Dictionary = MatchView.persistent_effects(m, 0)[0]
	assert_int(int(e["uid"])).is_equal(ig)
	assert_str(String(e["name"])).is_equal("Instant Gratification")
	# The caster's next turn: it resolved; no Battle Phase this turn, so the icon stays (this turn)
	_to_turn_of(m, 0)
	assert_bool(m.battle_blocked(0)).is_true()
	assert_array(_ids(m, 0, "this_turn")).contains([IG])
	assert_array(_ids(m, 0, "next_turn")).not_contains([IG])
	# Once that turn is over it is gone
	_to_turn_of(m, 1)
	assert_array(_ids(m, 0)).not_contains([IG])


func test_delayed_gratification_shows_until_its_ap_arrives() -> void:
	var m := TB.make()
	TB.cast(m, 0, DG)
	if TB.pend_kind(m) != "":
		assert_str(TB.choose_uids(m, [m.players[0]["hand"][0]])).is_empty()
	assert_array(_ids(m, 0, "next_turn")).contains([DG])
	assert_array(_ids(m, 1)).is_empty()
	_to_turn_of(m, 1)
	assert_array(_ids(m, 0)).contains([DG])   # still waiting through the opponent's turn
	_to_turn_of(m, 0)
	assert_array(_ids(m, 0)).not_contains([DG])


func test_dante_shows_for_its_owner_once_while_it_may_return() -> void:
	var m := TB.make()
	var d := TB.unit(m, 0, DANTE, 0)
	TB.kill(m, d)
	assert_str(TB.choose(m, ["Yes"])).is_empty()
	m.run()
	# One icon (its revive and the AP it costs are one effect of one card)
	assert_array(_ids(m, 0)).is_equal([DANTE])
	assert_array(_ids(m, 1)).is_empty()


func test_succubus_restricts_the_opponent_while_on_the_field_and_its_owner_after_it_is_destroyed() -> void:
	var m := TB.make()
	var s := TB.unit(m, 0, SUCCUBUS, 0)
	assert_array(_ids(m, 1, "ongoing")).is_equal([SUCCUBUS])
	assert_array(_ids(m, 0)).is_empty()
	# Debilitated: its effects are off, so is the icon
	m.cards[s]["st"]["debilitate"] = 1
	assert_array(_ids(m, 1)).is_empty()
	m.cards[s]["st"].erase("debilitate")
	# Destroyed: "at the start of your next turn: lose -1 AP" waits for its owner
	TB.kill(m, s)
	assert_array(_ids(m, 1)).is_empty()
	assert_array(_ids(m, 0, "next_turn")).is_equal([SUCCUBUS])


func test_owlbear_and_demented_restrict_their_controllers_opponent() -> void:
	var m := TB.make()
	TB.unit(m, 0, OWLBEAR, 0)
	TB.unit(m, 1, DEMENTED, 1)
	var p1 := MatchView.persistent_effects(m, 1)
	assert_array(p1.map(func(e): return int(e["id"]))).is_equal([OWLBEAR])
	assert_str(String(p1[0]["race"])).is_equal(m.unit_race(m.players[0]["units"][0]))
	assert_array(_ids(m, 0)).is_equal([DEMENTED])


func test_the_player_view_carries_the_effects_for_both_seats() -> void:
	var m := TB.make()
	TB.unit(m, 0, OWLBEAR, 0)
	var v := MatchView.build(m, 0)
	assert_array(v["players"][1]["effects"].map(func(e): return int(e["id"]))).is_equal([OWLBEAR])
	assert_array(v["players"][0]["effects"]).is_empty()


func test_effect_wording_is_quoted_from_the_card() -> void:
	var dg: Dictionary = CardDB.get_def(DG)
	# A waiting effect quotes its "At the start of your next turn" sentence
	var t := PlayerEffects.describe({"id": DG, "when": "next_turn"})
	assert_str(t).starts_with(PlayerEffects.NEXT_TURN_MARK)
	assert_str(String(dg["on_summon"])).contains(t)
	# Ongoing restrictions quote the Ongoing text; a destroyed Succubus its On Leave
	assert_str(PlayerEffects.describe({"id": OWLBEAR, "when": "ongoing"})).is_equal(String(CardDB.get_def(OWLBEAR)["ongoing"]))
	assert_str(PlayerEffects.describe({"id": SUCCUBUS, "when": "ongoing"})).is_equal(String(CardDB.get_def(SUCCUBUS)["ongoing"]))
	assert_str(PlayerEffects.describe({"id": SUCCUBUS, "when": "next_turn"})).is_equal(String(CardDB.get_def(SUCCUBUS)["on_destruction"]))
	assert_str(PlayerEffects.describe({"id": DANTE, "when": "next_turn"})).is_equal(String(CardDB.get_def(DANTE)["on_destruction"]))
	assert_str(PlayerEffects.describe({"id": IG, "when": "next_turn"})).starts_with(PlayerEffects.NEXT_TURN_MARK)
	# The tooltip names the card first
	assert_str(PlayerEffects.tip_text({"id": DEMENTED, "name": "Demented Apparition", "when": "ongoing"})).starts_with("Demented Apparition\n")


func test_every_effect_card_has_a_badge() -> void:
	for id in PlayerEffects.BADGES:
		assert_object(PlayerEffects.badge(String(PlayerEffects.BADGES[id]))).override_failure_message("badge of %d" % id).is_not_null()
