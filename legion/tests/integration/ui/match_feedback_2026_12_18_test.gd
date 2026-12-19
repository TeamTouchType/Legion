extends GdUnitTestSuite
## Owner feedback of 18 Dec 2026 (design/owner-feedback-2026-12-18.md) on the real GameScreen bound to a LocalHost seat:
## #10 a card on the field never answers a response prompt, only the prompt does; the click selects the card.
## #15 a Spell that can only be Set is Set by a double click.

const FORCEFIELD := 46    # Sorcerer's Forcefield (a Trap that answers an attack)
const ASSASSINATE := 84   # 2 AP Spell: needs a Unit with 14 DEF or less to target
const FOG_OF_WAR := 81    # 0-cost Spell, always castable

var host: LocalHost
var gs: GameScreen
var m: MatchEngine


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	gs = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[m.active])
	gs.skip_effects()
	await await_idle_frame()


func _show() -> void:
	host.broadcast()
	gs.skip_effects()
	await await_idle_frame()


## The opponent attacks directly while my set Sorcerer's Forcefield may respond; returns the Trap's uid.
func _trap_window() -> int:
	var me := m.active
	var o := 1 - me
	for i in 2:
		TB.unit(m, me, TB.WATER, i + 4, "def", 0, 10)
	var atk := TB.unit(m, me, TB.FIRE, 0, "atk", 14)
	m.turn = maxi(m.turn, 2)
	var trap := TB.set_card(m, o, FORCEFIELD, 1)
	m.phase = "battle"
	host.broadcast()
	host.handle(me, {"t": "attack", "uid": atk, "mode": "direct"})
	if String(m.pending.get("kind", "")) == "attack_target":
		for i in m.pending["options"].size():
			if not m.pending["options"][i].has("uid"):
				host.handle(me, {"t": "choose", "id": m.pending["id"], "indices": [i]})
				break
	assert_str(TB.pend_kind(m)).is_equal("trap_response")
	await gs.attach(host.seats[o])
	gs.skip_effects()
	await await_idle_frame()
	return trap


func _trap_widget() -> CardWidget:
	return gs.fx_slot_item(gs.me(), "backrow", 1)["widget"] as CardWidget


# ---------------------------------------------------------------- #10

func test_clicking_the_set_trap_on_the_field_selects_it_and_never_activates_it() -> void:
	# Arrange
	var trap := await _trap_window()
	var pid := int(m.pending["id"])
	var sent := gs.debug_sent
	# Act
	gs.selection.on_widget_pressed(_trap_widget())
	await await_idle_frame()
	# Assert: the prompt still waits, the card is the selected one (Card details shows it).
	assert_int(gs.debug_sent).is_equal(sent)
	assert_int(int(m.pending.get("id", -1))).is_equal(pid)
	assert_int(gs.selected_uid).is_equal(trap)
	# A double click does no more.
	gs.selection.on_widget_double(_trap_widget())
	assert_int(gs.debug_sent).is_equal(sent)


func test_the_tile_in_the_prompt_still_activates_the_trap() -> void:
	await _trap_window()
	var pid := int(m.pending["id"])
	var tile := gs.prompt.trap_tiles.get_child(0) as GamePromptBanner.AnswerTile
	tile.pressed.emit()
	await await_idle_frame()
	assert_int(int(m.pending.get("id", -1))).is_not_equal(pid)


func test_only_response_prompts_are_answered_in_the_prompt() -> void:
	assert_bool(GameSelection.answered_in_prompt({"kind": "trap_response"})).is_true()
	assert_bool(GameSelection.answered_in_prompt({"kind": "order", "reaction": true})).is_true()
	assert_bool(GameSelection.answered_in_prompt({"kind": "confirm", "reaction": true})).is_true()
	# A target is still picked on the board, also for a reacting effect.
	assert_bool(GameSelection.answered_in_prompt({"kind": "select", "reaction": true})).is_false()
	assert_bool(GameSelection.answered_in_prompt({"kind": "select"})).is_false()
	assert_bool(GameSelection.answered_in_prompt({"kind": "attack_target"})).is_false()
	assert_bool(GameSelection.answered_in_prompt({})).is_false()


# ---------------------------------------------------------------- #15

func _actions(uid: int) -> Dictionary:
	var out := {}
	for a in gs.mv["actions"]:
		if int(a.get("uid", -1)) == uid:
			out[String(a["t"])] = a
	return out


func test_a_double_click_sets_a_spell_that_can_only_be_set() -> void:
	# Arrange: Assassinate with no Unit anywhere to destroy.
	var p := m.active
	var s := TB.card(m, p, ASSASSINATE)
	m.players[p]["ap"] = 5
	await _show()
	var acts := _actions(s)
	assert_bool(bool(acts["cast"]["ok"])).override_failure_message(str(acts)).is_false()
	assert_bool(bool(acts["set"]["ok"])).override_failure_message(str(acts)).is_true()
	var w := gs.hand.items[s]["widget"] as CardWidget
	# Act
	gs.selection.on_widget_pressed(w)
	gs.selection.on_widget_double(w)
	gs.skip_effects()
	await await_idle_frame()
	if TB.pend_kind(m) == "slot":
		host.handle(p, {"t": "choose", "id": m.pending["id"], "indices": [0]})
	# Assert
	assert_str(String(m.cards[s]["zone"])).is_equal("backrow")


func test_a_castable_spell_is_still_cast() -> void:
	var p := m.active
	var s := TB.card(m, p, FOG_OF_WAR)
	m.players[p]["ap"] = 5
	await _show()
	assert_str(String(gs.selection.hand_play_action(s)["t"])).is_equal("cast")


func test_a_spell_that_can_be_neither_cast_nor_set_is_refused() -> void:
	var p := m.active
	var s := TB.card(m, p, ASSASSINATE)
	m.players[p]["ap"] = 0
	await _show()
	var act := gs.selection.hand_play_action(s)
	assert_str(String(act["t"])).is_equal("cast")
	assert_bool(bool(act["ok"])).is_false()
