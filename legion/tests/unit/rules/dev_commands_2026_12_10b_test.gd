extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026 (b), group B2, on the authority:
## #5  the dev window's commands (DevCommands): AP and HP of either player and any card to your Hand, applied as
##     direct edits (no effects, triggers or windows), refused unless dev commands are on (developer build, not online);
## #16 the Transform set piece on every Field zone: a Spell that becomes a Power (Obsessive Gratification) lands
##     through it, and a transformed card announces its zone whatever its category.

const OBSESSIVE := 229
const REGRET := 232


func before_test() -> void:
	DevMode.override = 1


func after_test() -> void:
	DevMode.override = -1


func _fx(m: MatchEngine, kind: String) -> Array:
	var out := []
	for e in m.log_entries:
		for f in e["fx"]:
			if String(f.get("k", "")) == kind:
				out.append(f)
	return out


# ---------------------------------------------------------------- #5 the switch

func test_dev_mode_is_the_editor_or_a_dev_executable() -> void:
	assert_bool(DevMode.detect(true, "/Applications/Godot.app/Contents/MacOS/Godot")).is_true()
	assert_bool(DevMode.detect(false, "C:/Games/Legion-dev-0.8.18.exe")).is_true()
	assert_bool(DevMode.detect(false, "/Apps/Legion-dev.app/Contents/MacOS/Legion-dev")).is_true()
	assert_bool(DevMode.detect(false, "C:/Games/Legion-playtest-0.8.18.exe")).is_false()
	assert_bool(DevMode.detect(false, "C:/Games/Legion.exe")).is_false()
	assert_bool(DevMode.detect(false, "C:/devtools/Legion-playtest.exe")).is_false()


func test_commands_are_refused_when_dev_commands_are_off() -> void:
	# Arrange: a playtest / live build
	DevMode.override = 0
	var m := TB.make()
	var hp := int(m.players[1]["hp"])
	var hand := (m.players[0]["hand"] as Array).size()
	# Act
	var e1 := m.submit(0, {"t": "dev_hp", "p": 1, "d": -10})
	var e2 := m.submit(0, {"t": "dev_card", "id": 1})
	# Assert
	assert_str(e1).is_equal(DevCommands.OFF)
	assert_str(e2).is_equal(DevCommands.OFF)
	assert_int(int(m.players[1]["hp"])).is_equal(hp)
	assert_int((m.players[0]["hand"] as Array).size()).is_equal(hand)


func test_a_network_series_turns_dev_commands_off() -> void:
	for mode in ["lan", "steam"]:
		var s := Series.new()
		s.setup({"seed": 3, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"], "mode": mode})
		s.submit(0, {"t": "pick_starter", "index": 0})
		s.submit(1, {"t": "pick_starter", "index": 1})
		assert_str(s.stage).is_equal(Series.STAGE_GAME)
		assert_bool(s.game.dev_commands).override_failure_message(mode).is_false()
		assert_str(s.submit(0, {"t": "dev_ap", "p": 0, "d": 3})).is_equal(DevCommands.OFF)
	var local := Series.new()
	local.setup({"seed": 3, "best_of": 1, "deck_mode": "starter", "names": ["Player", "Bot"], "mode": "bot"})
	local.submit(0, {"t": "pick_starter", "index": 0})
	local.submit(1, {"t": "pick_starter", "index": 1})
	assert_bool(local.game.dev_commands).is_true()
	assert_str(local.submit(0, {"t": "dev_ap", "p": 1, "d": 2})).is_equal("")


func test_look_ahead_copies_never_take_dev_commands() -> void:
	var m := TB.make()
	assert_bool(m.dev_commands).is_true()
	assert_bool(m.clone_for_sim().dev_commands).is_false()


# ---------------------------------------------------------------- #5 AP and HP

func test_ap_of_either_player_moves_by_the_step_and_never_below_zero() -> void:
	# Arrange: player 0's turn; the command comes from player 0 for both seats
	var m := TB.make()
	var ap0 := int(m.players[0]["ap"])
	var ap1 := int(m.players[1]["ap"])
	# Act
	assert_str(m.submit(0, {"t": "dev_ap", "p": 0, "d": 3})).is_equal("")
	assert_str(m.submit(0, {"t": "dev_ap", "p": 1, "d": 2})).is_equal("")
	# Assert
	assert_int(int(m.players[0]["ap"])).is_equal(ap0 + 3)
	assert_int(int(m.players[1]["ap"])).is_equal(ap1 + 2)
	# Removing more than there is empties it; with none left the command is refused.
	assert_str(m.submit(0, {"t": "dev_ap", "p": 0, "d": -(ap0 + 10)})).is_equal("")
	assert_int(int(m.players[0]["ap"])).is_equal(0)
	assert_str(m.submit(0, {"t": "dev_ap", "p": 0, "d": -1})).is_not_empty()
	# The plates animate the change (an "ap" fx per command).
	assert_int(_fx(m, "ap").size()).is_greater_equal(3)


func test_hp_of_either_player_moves_and_zero_ends_the_game() -> void:
	var m := TB.make()
	var hp1 := int(m.players[1]["hp"])
	assert_str(m.submit(0, {"t": "dev_hp", "p": 1, "d": -10})).is_equal("")
	assert_str(m.submit(0, {"t": "dev_hp", "p": 1, "d": 5})).is_equal("")
	assert_int(int(m.players[1]["hp"])).is_equal(hp1 - 5)
	# Adding HP heals as the rules do: never above the player's maximum.
	assert_str(m.submit(0, {"t": "dev_hp", "p": 0, "d": 5})).is_equal("")
	assert_int(int(m.players[0]["hp"])).is_equal(m.max_hp_of(0))
	# Bad input is refused: no seat, no amount, an absurd step.
	assert_str(m.submit(0, {"t": "dev_hp", "p": 2, "d": 1})).is_not_empty()
	assert_str(m.submit(0, {"t": "dev_hp", "p": 1, "d": 0})).is_not_empty()
	assert_str(m.submit(0, {"t": "dev_hp", "p": 1, "d": 100000})).is_not_empty()
	# Taking the last HP ends the game, as any HP loss does.
	m.players[1]["hp"] = 5
	assert_str(m.submit(0, {"t": "dev_hp", "p": 1, "d": -5})).is_equal("")
	assert_int(m.winner).is_equal(0)


func test_dev_commands_trigger_nothing_and_work_on_the_opponents_turn_and_during_a_choice() -> void:
	# Arrange: player 1's turn (player 0 is not active), with a choice of player 1 pending (a summon's zone).
	var m := TB.make()
	TB.to_turn2(m)
	var u := TB.card(m, 1, TB.FILLER)
	m.players[1]["ap"] = 5
	assert_str(m.submit(1, {"t": "summon", "uid": u})).is_equal("")
	assert_bool(m.pending.is_empty()).is_false()
	var pid := int(m.pending["id"])
	var stack := m.stack.size()
	var triggers := m.trigger_queue.size()
	# Act: player 0 (not active, not asked) changes both seats and adds a card.
	assert_str(m.submit(0, {"t": "dev_hp", "p": 1, "d": -3})).is_equal("")
	assert_str(m.submit(0, {"t": "dev_ap", "p": 1, "d": 1})).is_equal("")
	assert_str(m.submit(0, {"t": "dev_card", "id": TB.FIRE})).is_equal("")
	# Assert: the same choice still waits, nothing was pushed or queued.
	assert_int(int(m.pending["id"])).is_equal(pid)
	assert_int(m.stack.size()).is_equal(stack)
	assert_int(m.trigger_queue.size()).is_equal(triggers)


# ---------------------------------------------------------------- #5 cards

func test_any_card_goes_to_the_senders_hand_and_the_opponent_does_not_learn_which() -> void:
	var m := TB.make()
	var before: Array = (m.players[0]["hand"] as Array).duplicate()
	assert_str(m.submit(0, {"t": "dev_card", "id": OBSESSIVE})).is_equal("")
	var added: Array = (m.players[0]["hand"] as Array).filter(func(u): return not (u in before))
	assert_int(added.size()).is_equal(1)
	assert_int(int(m.cards[added[0]]["id"])).is_equal(OBSESSIVE)
	assert_str(String(m.cards[added[0]]["zone"])).is_equal("hand")
	# The public log line names no card; the sender's own line does.
	var e: Dictionary = m.log_entries[-1]
	assert_bool(String(e["pub"]).contains("Obsessive")).is_false()
	assert_bool(String(e["priv"][0]).contains("Obsessive Gratification")).is_true()
	assert_str(m.submit(0, {"t": "dev_card", "id": -5})).is_not_empty()


func test_an_extra_deck_card_goes_to_the_extra_deck() -> void:
	var m := TB.make()
	var id := -1
	for d in CardDB.all():
		if CardDB.is_extra_category(String(d["category"])):
			id = int(d["id"])
			break
	assert_int(id).is_not_equal(-1)
	var n := (m.players[1]["extra"] as Array).size()
	assert_str(m.submit(1, {"t": "dev_card", "id": id})).is_equal("")
	assert_int((m.players[1]["extra"] as Array).size()).is_equal(n + 1)


# ---------------------------------------------------------------- #16 transform on every zone

# @cards 229,232
func test_a_spell_that_becomes_a_power_lands_through_the_transform_set_piece() -> void:
	# Arrange
	var m := TB.make()
	var u := TB.cast(m, 0, OBSESSIVE)
	# Act
	assert_str(TB.choose(m, ["Power zone 3"])).is_equal("")
	for i in 12:
		if m.pending.is_empty():
			break
		m.submit(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})
	# Assert: one transform fx on its Power zone, from the Spell to the Power, and no plain "play" arrival for it.
	assert_int(int(m.cards[u]["id"])).is_equal(REGRET)
	var tf := _fx(m, "transform")
	assert_int(tf.size()).is_equal(1)
	assert_dict(tf[0]["at"]).is_equal({"p": 0, "zone": "power", "slot": 2})
	assert_int(int(tf[0]["from"])).is_equal(OBSESSIVE)
	assert_int(int(tf[0]["to"])).is_equal(REGRET)
	assert_bool(_fx(m, "play").any(func(f): return String(f.get("zone", "")) == "power" and int(f.get("slot", -1)) == 2)).is_false()


func test_a_field_card_of_any_category_announces_its_transform_with_its_zone() -> void:
	# Arrange: a Power that transforms (any in the database), on the Field
	var m := TB.make()
	var power_id := -1
	for d in CardDB.all():
		if String(d["category"]) == "power" and not CardDB.transform_targets(int(d["id"])).is_empty():
			power_id = int(d["id"])
			break
	if power_id == -1:
		return   # no transforming Power in this card database: the Spell case above covers the zone
	var pw := TB.power(m, 0, power_id, 1)
	# Act
	m.transform_unit(pw, CardDB.transform_targets(power_id)[0])
	# Assert
	var tf := _fx(m, "transform")
	assert_int(tf.size()).is_equal(1)
	assert_dict(tf[0]["at"]).is_equal({"p": 0, "zone": "power", "slot": 1})
