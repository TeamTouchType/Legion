extends GdUnitTestSuite
## Owner feedback of 17 Dec 2026 (#2, design/owner-feedback-2026-12-16.md): "any time an effect is reacting to something,
## like faerie flight and travel warden both reacting to a unit moving zone, we should use a similar prompt like this"
## (the Trap choice layout of #1). The engine passes the triggering event into the prompts of reacting effects (an order
## of triggered effects, a triggered effect's choice to be used, Man's Best Friend's guard), MatchView shows it (hidden
## cards stay hidden), and the panel lays them out as the Trap prompt: the card the event is about, a chevron, a tile
## per reacting effect; prompts that are not reactions keep their layout.

const FAERIE := 71        # If a Unit moves Zone: apply 4 Medic to this Unit
const TRAVELWARDEN := 75  # If a Unit moves Zone: apply 1 Rune to this Unit
const MBF := 73           # Man's Best Friend: guards a Warrior in its column (Yes / No); On Summon: you can Reveal ...
const WARRIOR := 3        # Basic Warrior (Water)
const SMALLEST := Vector2(1600, 1000)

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
	CardInspector.close_all()


func after_test() -> void:
	CardInspector.close_all()
	UIStyle.reduce_motion = false


func _frames(n: int) -> void:
	for i in n:
		await await_idle_frame()


func _drain() -> void:
	for i in 12:
		if m.pending.is_empty():
			return
		m.submit(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})


func _clear(p: int) -> void:
	for s in 6:
		var u := int(m.players[p]["units"][s])
		if u != -1:
			m.players[p]["units"][s] = -1
			m.cards[u]["zone"] = "spent"
			m.players[p]["spent"].append(u)
	for s in 3:
		var b := int(m.players[p]["backrow"][s])
		if b != -1:
			m.players[p]["backrow"][s] = -1
			m.cards[b]["zone"] = "spent"
			m.players[p]["spent"].append(b)


## Turn 2, the active player's Main phase, both sides cleared. Returns the active seat.
func _turn2() -> int:
	var guard := 0
	while m.turn < 2 and guard < 8:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	_clear(0)
	_clear(1)
	return m.active


## Faerie Flight and Travelwarden on my side, a Nimble unit of mine moving to the zone beside it: the order prompt of
## their two triggered effects. Returns [me, mover, faerie, travelwarden].
func _order_window() -> Array:
	var p := _turn2()
	var faerie := TB.unit(m, p, FAERIE, 0, "atk")
	var tw := TB.unit(m, p, TRAVELWARDEN, 1, "atk")
	var mover := TB.unit(m, p, WARRIOR, 3, "atk")
	m.cards[mover]["st"]["nimble"] = 1
	assert_str(m.submit(p, {"t": "move", "uid": mover})).is_equal("")
	assert_str(m.submit(p, {"t": "choose", "id": m.pending["id"], "indices": [0]})).is_equal("")
	assert_str(TB.pend_kind(m)).override_failure_message(str(m.pending)).is_equal("order")
	return [p, mover, faerie, tw]


func _attach(p: int) -> void:
	var holder: Control = auto_free(Control.new())
	holder.size = SMALLEST
	add_child(holder)
	gs = GameScreen.new()
	gs.size = SMALLEST
	holder.add_child(gs)
	await gs.attach(host.seats[p])
	await await_idle_frame()


func _show(p: int) -> void:
	await _attach(p)
	host.broadcast()
	await await_idle_frame()
	for i in 4:
		gs.skip_effects()
		await _frames(3)
	await _frames(30)


func _tiles() -> Array:
	return gs.prompt.trap_tiles.get_children().filter(func(t): return not (t as Node).is_queued_for_deletion())


func _buttons() -> Array:
	return gs.prompt.ctx_banner.find_children("*", "Button", true, false).filter(
		func(b): return (b as Control).is_visible_in_tree() and not (b is PromptPlate.CancelButton) and not (b is GamePromptBanner.AnswerTile))


func _assert_in_left_column() -> void:
	var pb := gs.prompt
	assert_bool(pb.ctx_banner.visible).is_true()
	assert_bool(pb._in_top_strip).is_false()
	assert_float(pb.ctx_banner.position.x).is_equal_approx(FieldGeo.PLATE_X, 1.0)
	var col_bottom := (gs.board.plates[1] as Control).position.y - GamePromptBanner.BANNER_GAP
	assert_float(pb.ctx_banner.position.y + pb.ctx_banner.size.y).override_failure_message(
		"bottom %.0f over the column's %.0f" % [pb.ctx_banner.position.y + pb.ctx_banner.size.y, col_bottom]).is_less_equal(col_bottom + 0.5)


func _enter() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	return e


# ---------------------------------------------------------------- engine and view

func test_the_order_prompt_carries_the_move_that_set_the_triggers_off() -> void:
	# Arrange / Act
	var r := _order_window()
	# Assert: a reaction, its event the move of my unit, each option naming what set it off
	assert_bool(bool(m.pending.get("reaction", false))).is_true()
	# Owner, 17 Dec 2026: the short headline (the long one ran to three lines in the column).
	assert_str(String(m.pending.get("prompt", ""))).is_equal("Which resolves first?")
	var ev: Dictionary = m.pending.get("event", {})
	assert_str(String(ev.get("name", ""))).is_equal("own_unit_moved")
	assert_int(int(ev.get("unit", -1))).is_equal(r[1])
	assert_bool(ev.has("lks") or ev.has("snapshot")).is_false()
	for o in m.pending["options"]:
		assert_str(String(o["when"])).is_equal("own_unit_moved")


func test_the_view_shows_the_moved_unit_and_each_effects_own_text() -> void:
	var r := _order_window()
	var p: int = r[0]
	# Act
	var mine := MatchView._pending_view(m, p)
	var theirs := MatchView._pending_view(m, 1 - p)
	# Assert: the moved unit as the trigger; each option's card with the text it reacts with, verbatim
	assert_bool(bool(mine.get("reaction", false))).is_true()
	assert_array((mine["mentions"] as Array).map(func(e): return [String(e["role"]), int(e["card"]["uid"])])).is_equal([["moved", r[1]]])
	var by_uid := {}
	for o in mine["options"]:
		by_uid[int(o["card"]["uid"])] = String(o["effect"])
	assert_str(String(by_uid[r[2]])).is_equal(String(CardDB.get_def(FAERIE)["ongoing"]))
	assert_str(String(by_uid[r[3]])).is_equal(String(CardDB.get_def(TRAVELWARDEN)["ongoing"]))
	# The other seat only waits
	assert_bool(theirs.has("mentions") or theirs.has("reaction")).is_false()


func test_a_reaction_to_an_opponents_hidden_card_keeps_it_hidden() -> void:
	var p := _turn2()
	var set_card := TB.set_card(m, 1 - p, 47, 1)
	var cards := MatchView.event_cards(m, {"name": "trap_activated", "card": set_card}, p)
	assert_int(cards.size()).is_equal(1)
	assert_bool(bool(cards[0]["card"].get("hidden", false))).is_true()
	assert_bool(cards[0]["card"].has("name") or cards[0]["card"].has("id")).is_false()


func test_the_guard_prompt_carries_the_warrior_about_to_be_destroyed() -> void:
	var war := TB.unit(m, 0, WARRIOR, 0)
	var dog := TB.unit(m, 0, MBF, 3)
	var f := m.make_frame(-1, 1, [{"op": "destroy", "target": "$v"}], "test effect")
	f["vars"]["v"] = [war]
	m.push_frame(f)
	m.run()
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_bool(bool(m.pending.get("reaction", false))).is_true()
	var v := MatchView._pending_view(m, 0)
	assert_array((v["mentions"] as Array).map(func(e): return int(e["card"]["uid"]))).is_equal([war])
	assert_int(int(v["reactor"]["uid"])).is_equal(dog)
	assert_str(String(v["reactor_effect"])).is_equal(String(CardDB.get_def(MBF)["ongoing"]))


func test_a_confirm_that_is_not_a_reaction_carries_no_event() -> void:
	var f := m.make_frame(-1, 0, [{"op": "confirm", "prompt": "Use it?"}], "test effect")
	m.push_frame(f)
	m.run()
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_bool(m.pending.has("reaction")).is_false()
	assert_bool(MatchView._pending_view(m, 0).has("mentions")).is_false()


# ---------------------------------------------------------------- the panel: an order of triggered effects

func test_faerie_flight_and_travelwarden_show_the_moved_unit_then_a_tile_each() -> void:
	# Arrange / Act
	var r := _order_window()
	await _show(r[0])
	var pb := gs.prompt
	# Assert: the moved unit as the trigger row, the chevron, a tile per triggered effect with its own text
	var trig := pb.mention_row.get_children()
	assert_int(trig.size()).override_failure_message("no trigger row").is_equal(1)
	assert_str(String(trig[0].get_meta("role", ""))).is_equal("moved")
	assert_int(int((trig[0].find_children("*", "CardWidget", true, false)[0] as CardWidget).view["uid"])).is_equal(r[1])
	assert_bool(pb.trap_chevron.is_visible_in_tree()).is_true()
	var tiles := _tiles()
	assert_int(tiles.size()).is_equal(2)
	var uids := tiles.map(func(t): return int((t as GamePromptBanner.AnswerTile).card.view["uid"]))
	uids.sort()
	var want := [r[2], r[3]]
	want.sort()
	assert_array(uids).is_equal(want)
	for t in tiles:
		var tile := t as GamePromptBanner.AnswerTile
		var id := int(tile.card.view["id"])
		assert_str(tile.effect_label.text).is_equal(String(CardDB.get_def(id)["ongoing"]))
	# No order buttons are left; nothing is Enter's main answer
	assert_array(_buttons()).is_empty()
	assert_object(pb.enter_button()).is_null()
	_assert_in_left_column()


func test_pressing_a_tile_resolves_that_effect_first() -> void:
	var r := _order_window()
	await _show(r[0])
	var tile: GamePromptBanner.AnswerTile = _tiles().filter(func(t): return int(t.card.view["uid"]) == r[3])[0]
	# Act: Travelwarden first
	tile.pressed.emit()
	await await_idle_frame()
	# Assert: Travelwarden's effect resolved before Faerie Flight's
	var tw := TB.log_index(m, "Trigger: %s" % CardDB.get_def(TRAVELWARDEN)["name"])
	var fa := TB.log_index(m, "Trigger: %s" % CardDB.get_def(FAERIE)["name"])
	assert_int(tw).is_greater(-1)
	assert_int(fa).is_greater(tw)


func test_five_triggered_effects_still_fit_the_left_column() -> void:
	# Arrange: four reacting units of mine and a Nimble Faerie Flight moving (it reacts to its own move too): five
	var p := _turn2()
	for s in [0, 1, 3, 4]:
		TB.unit(m, p, FAERIE if s % 2 == 0 else TRAVELWARDEN, s, "atk")
	var mover := TB.unit(m, p, FAERIE, 2, "atk")
	m.cards[mover]["st"]["nimble"] = 1
	assert_str(m.submit(p, {"t": "move", "uid": mover})).is_equal("")
	if String(m.pending.get("kind", "")) != "order":
		m.submit(p, {"t": "choose", "id": m.pending["id"], "indices": [0]})
	assert_str(TB.pend_kind(m)).override_failure_message(str(m.pending)).is_equal("order")
	# Act
	await _show(p)
	# Assert: a tile each, every name and at least one line of text inside its tile, all in the column
	var tiles := _tiles()
	assert_int(tiles.size()).is_equal(m.pending["options"].size())
	assert_int(tiles.size()).is_equal(5)
	_assert_in_left_column()
	for t in tiles:
		var tile := t as GamePromptBanner.AnswerTile
		var tr := tile.get_global_rect().grow(0.5)
		assert_bool(tile.name_label.is_visible_in_tree() and tr.encloses(tile.name_label.get_global_rect())).is_true()
		assert_bool(tile.effect_label.is_visible_in_tree()).override_failure_message("no effect line").is_true()
		assert_bool(tr.encloses(tile.effect_label.get_global_rect())).is_true()
		assert_bool(tr.encloses(tile.card.get_global_rect())).is_true()


# ---------------------------------------------------------------- the panel: an optional reaction

func test_mans_best_friend_guard_is_a_tile_that_says_yes_and_a_no_below() -> void:
	# Arrange: my Warrior about to be destroyed, Man's Best Friend in its column
	var p := _turn2()
	var war := TB.unit(m, p, WARRIOR, 0)
	var dog := TB.unit(m, p, MBF, 3)
	await _attach(p)
	var f := m.make_frame(-1, 1 - p, [{"op": "destroy", "target": "$v"}], "test effect")
	f["vars"]["v"] = [war]
	m.push_frame(f)
	m.run()
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	await _show(p)
	var pb := gs.prompt
	# Assert: the Warrior as the trigger row, Man's Best Friend's tile with its guard text, No below
	var trig := pb.mention_row.get_children()
	assert_int(trig.size()).is_equal(1)
	assert_int(int((trig[0].find_children("*", "CardWidget", true, false)[0] as CardWidget).view["uid"])).is_equal(war)
	var tiles := _tiles()
	assert_int(tiles.size()).is_equal(1)
	var tile := tiles[0] as GamePromptBanner.AnswerTile
	assert_int(int(tile.card.view["uid"])).is_equal(dog)
	assert_str(tile.effect_label.text).is_equal(String(CardDB.get_def(MBF)["ongoing"]))
	assert_array(_buttons().map(func(b): return (b as Button).text)).is_equal(["No"])
	_assert_in_left_column()
	# Enter answers with the tile (Yes)
	assert_object(pb.enter_button()).is_same(tile)
	gs._input(_enter())
	await await_idle_frame()
	assert_str(String(m.cards[dog]["zone"])).is_equal("exhaust")
	assert_str(String(m.cards[war]["zone"])).is_equal("unit")


func test_no_below_the_guard_tile_still_declines() -> void:
	var p := _turn2()
	var war := TB.unit(m, p, WARRIOR, 0)
	var dog := TB.unit(m, p, MBF, 3)
	await _attach(p)
	var f := m.make_frame(-1, 1 - p, [{"op": "destroy", "target": "$v"}], "test effect")
	f["vars"]["v"] = [war]
	m.push_frame(f)
	m.run()
	await _show(p)
	(_buttons()[0] as Button).pressed.emit()
	await await_idle_frame()
	assert_str(String(m.cards[dog]["zone"])).is_equal("unit")
	assert_str(String(m.cards[war]["zone"])).is_not_equal("unit")


func test_an_optional_pick_from_a_trigger_shows_its_card_as_a_passive_tile_and_skip() -> void:
	# Arrange: Man's Best Friend summoned in a column with the opponent's set card: "you can Reveal ..."
	var p := _turn2()
	TB.set_card(m, 1 - p, 47, 0)
	m.players[p]["ap"] = 10
	var dog := TB.summon(m, p, MBF, 0)
	if String(m.pending.get("kind", "")) == "order":
		_drain()
	assert_str(TB.pend_kind(m)).override_failure_message(str(m.pending)).is_equal("select")
	assert_bool(bool(m.pending.get("reaction", false))).is_true()
	await _show(p)
	var pb := gs.prompt
	# Assert: no trigger row (it reacts to its own Summon), its tile to read, Skip below; the pick is on the board
	assert_int(pb.mention_row.get_children().size()).is_equal(0)
	var tiles := _tiles()
	assert_int(tiles.size()).is_equal(1)
	var tile := tiles[0] as GamePromptBanner.AnswerTile
	assert_int(int(tile.card.view["uid"])).is_equal(dog)
	assert_bool(tile.passive).is_true()
	assert_bool(tile.has_meta("option")).is_false()
	assert_str(tile.effect_label.text).is_equal(String(CardDB.get_def(MBF)["on_summon"]))
	assert_str(Sfx.button_sound(tile)).is_empty()
	assert_array(_buttons().map(func(b): return (b as Button).text)).is_equal(["Skip"])
	assert_object(pb.enter_button()).is_null()


# ---------------------------------------------------------------- prompts that are not reactions

func test_a_confirm_that_is_not_a_reaction_keeps_its_yes_and_no_buttons() -> void:
	var p := _turn2()
	await _attach(p)
	var f := m.make_frame(-1, p, [{"op": "confirm", "prompt": "Use it?"}], "test effect")
	m.push_frame(f)
	m.run()
	await _show(p)
	assert_int(_tiles().size()).is_equal(0)
	assert_bool(gs.prompt.trap_box.visible).is_false()
	assert_array(_buttons().map(func(b): return (b as Button).text)).is_equal(["Yes", "No"])


func test_a_target_pick_of_a_spell_keeps_its_layout() -> void:
	var p := _turn2()
	var u := TB.unit(m, p, WARRIOR, 0)
	await _attach(p)
	var f := m.make_frame(-1, p, [{"op": "choose", "sel": {"kind": "unit"}, "as": "u", "prompt": "Choose a unit."}], "test spell")
	m.push_frame(f)
	m.run()
	assert_str(TB.pend_kind(m)).is_equal("select")
	await _show(p)
	assert_int(_tiles().size()).is_equal(0)
	assert_bool(gs.prompt.mention_box.visible).is_false()
	assert_int(gs.selection.option_for_uid(u)).is_not_equal(-1)
