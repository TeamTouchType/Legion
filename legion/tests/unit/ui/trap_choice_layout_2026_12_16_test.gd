extends GdUnitTestSuite
## Owner feedback of 16 Dec 2026 (#1, design/owner-feedback-2026-12-16.md): "I don't like how this modal goes over the
## field ... we could have three traps possible, let's make a better choice modal here that can accommodate up to three
## traps". On the real match screen at the smallest window the game draws (1600 x 1000: canvas_items / expand never
## shows less), a Trap prompt with 1, 2 or 3 responding Traps stays in the left column between the two plates.

const REDIRECT := 45   # Dimensional Redirect: the attacker's column, 3+ attacking units
const FORCEFIELD := 46 # Sorcerer's Forcefield: 3+ attacking units, any column
const RALLY := 51      # Defensive Rally: the attacked unit's column
## The column each Trap is set in for the attack below (attacker in column 1, its target in column 3).
const COLUMN := {REDIRECT: 0, FORCEFIELD: 1, RALLY: 2}
## The smallest window the game lays out (project.godot: 1600 x 1000, stretch canvas_items / expand).
const SMALLEST := Vector2(1600, 1000)

var host: LocalHost
var gs: GameScreen
var m: MatchEngine
var traps: Dictionary = {}


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 11, "best_of": 1, "deck_mode": "starter", "names": ["A", "B"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	m = host.series.game
	traps = {}
	CardInspector.close_all()


func after_test() -> void:
	CardInspector.close_all()
	UIStyle.reduce_motion = false


func _attach(p: int) -> void:
	var holder: Control = auto_free(Control.new())
	holder.size = SMALLEST
	add_child(holder)
	gs = GameScreen.new()
	gs.size = SMALLEST
	holder.add_child(gs)
	await gs.attach(host.seats[p])
	await await_idle_frame()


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


## The opponent attacks my unit in column 3 with three units on their side; I hold the Traps `ids` set. Shows the
## Trap prompt on my screen. Returns my seat.
func _trap_window(ids: Array) -> int:
	var guard := 0
	while m.turn < 2 and guard < 8:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	var a := m.active
	var me := 1 - a
	_clear(a)
	_clear(me)
	assert_str(m.submit(a, {"t": "next_phase"})).is_equal("")   # Battle Phase
	for id in ids:
		traps[id] = TB.set_card(m, me, id, COLUMN[id])
	var att := TB.unit(m, a, TB.WATER, 0, "atk", 10)
	TB.unit(m, a, TB.WATER, 4)
	TB.unit(m, a, TB.WATER, 5)
	var tgt := TB.unit(m, me, TB.WATER, 2, "atk", 8)
	await _attach(me)
	assert_str(TB.attack(m, att, tgt)).is_equal("")
	assert_str(TB.pend_kind(m)).override_failure_message(str(m.pending)).is_equal("trap_response")
	await _show_prompt()
	return me


func _show_prompt() -> void:
	host.broadcast()
	await await_idle_frame()
	for i in 4:
		gs.skip_effects()
		await _frames(3)
	await _frames(30)   # the side-fit check settles over a few frames each step


## The prompt sits in the left column under the opponent's plate and ends above mine.
func _assert_in_left_column() -> void:
	var pb := gs.prompt
	assert_bool(pb.ctx_banner.visible).is_true()
	assert_bool(pb._in_top_strip).override_failure_message("the Trap prompt moved to the top strip over the board").is_false()
	assert_float(pb.ctx_banner.position.x).is_equal_approx(FieldGeo.PLATE_X, 1.0)
	var opp_plate := gs.board.plates[0] as Control
	var my_plate := gs.board.plates[1] as Control
	assert_float(pb.ctx_banner.position.y).is_greater(opp_plate.position.y + opp_plate.size.y - 1.0)
	# The column ends BANNER_GAP above my plate (GamePromptBanner.place_banner)
	var col_bottom := my_plate.position.y - GamePromptBanner.BANNER_GAP
	assert_float(pb.ctx_banner.position.y + pb.ctx_banner.size.y).override_failure_message(
		"the prompt (bottom %.0f) overruns the column (bottom %.0f)" % [pb.ctx_banner.position.y + pb.ctx_banner.size.y, col_bottom]) \
		.is_less_equal(col_bottom + 0.5)


# ---------------------------------------------------------------- the left column, 1 to 3 Traps

func test_three_responding_traps_stay_in_the_left_column_at_the_smallest_window() -> void:
	# Arrange / Act
	await _trap_window([REDIRECT, FORCEFIELD, RALLY])
	# Assert
	var acts: Array = m.pending["options"].filter(func(o): return String(o["label"]).begins_with("Activate"))
	assert_int(acts.size()).is_equal(3)
	_assert_in_left_column()


func test_two_responding_traps_stay_in_the_left_column_at_the_smallest_window() -> void:
	await _trap_window([FORCEFIELD, RALLY])
	_assert_in_left_column()


func test_one_responding_trap_stays_in_the_left_column_at_the_smallest_window() -> void:
	await _trap_window([FORCEFIELD])
	_assert_in_left_column()


func test_traps_fit_inside_their_tiles_and_the_tiles_inside_the_prompt() -> void:
	# Arrange / Act: the most Traps a prompt can offer
	await _trap_window([REDIRECT, FORCEFIELD, RALLY])
	var pb := gs.prompt
	var tiles := _tiles()
	assert_int(tiles.size()).is_equal(3)
	var panel := pb.ctx_banner.get_global_rect()
	var prev_end := -INF
	for t in tiles:
		var tr := (t as Control).get_global_rect()
		# Assert: stacked top to bottom, inside the prompt, the card and text inside the tile
		assert_float(tr.position.y).is_greater_equal(prev_end)
		prev_end = tr.end.y
		assert_bool(panel.encloses(tr)).override_failure_message("tile %s outside the prompt %s" % [tr, panel]).is_true()
		var tile := t as GamePromptBanner.AnswerTile
		assert_float(tile.card.size.y).is_greater_equal(GamePromptBanner.TILE_CARD_MIN_H - 0.5)
		for c in [tile.card, tile.name_label, tile.effect_label]:
			if (c as Control).visible:
				var r := (c as Control).get_global_rect()
				assert_bool(tr.grow(0.5).encloses(r)).override_failure_message("%s %s spills out of its tile %s" % [c.name, r, tr]).is_true()
	# The Skips follow the tiles
	var skip := pb.decline_col.get_child(0) as Control
	assert_float(skip.get_global_rect().position.y).is_greater(prev_end)


# ---------------------------------------------------------------- one tile per Trap, the tile is the Activate

func test_each_responding_trap_is_one_tile_and_no_activate_button_or_caption_is_left() -> void:
	await _trap_window([FORCEFIELD, RALLY])
	var pb := gs.prompt
	var tiles := _tiles()
	# Assert: a tile per Trap, in the options' order, each showing that Trap face up with its name
	var acts: Array = gs.pending()["options"].filter(func(o): return String(o["label"]).begins_with("Activate"))
	assert_int(acts.size()).is_equal(2)
	assert_int(tiles.size()).is_equal(acts.size())
	for i in tiles.size():
		var tile := tiles[i] as GamePromptBanner.AnswerTile
		assert_int(int(tile.get_meta("option"))).is_equal(int(acts[i]["i"]))
		assert_int(int(tile.card.view["uid"])).is_equal(int(acts[i]["card"]["uid"]))
		assert_bool(bool(tile.card.view.get("face_up", false))).is_true()
		assert_str(tile.name_label.text).is_equal(String(tile.card.view["name"]))
		assert_str(tile.effect_label.text).is_equal(GamePromptBanner.response_effect_text(tile.card.view))
		assert_str(tile.text).is_empty()
		assert_int(tile.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	# No "Activate ..." text buttons and no "YOUR RESPONSE" captions; the triggering card is one row above, a chevron
	# pointing down between it and the tiles
	for b in pb.ctx_banner.find_children("*", "Button", true, false):
		assert_str((b as Button).text).not_contains(GamePromptBanner.ACTIVATE_LABEL)
	for l in pb.ctx_banner.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			assert_str((l as Label).text.to_upper()).is_not_equal(GamePromptBanner.RESPONSE_ROLE.to_upper())
	var trig := pb.mention_row.get_children()
	assert_int(trig.size()).is_equal(1)
	assert_str(String(trig[0].get_meta("role", ""))).is_equal("attacker")
	assert_bool(pb.trap_chevron.is_visible_in_tree() and pb.trap_chevron.down).is_true()
	assert_float(pb.trap_chevron.get_global_rect().position.y).is_greater_equal(pb.mention_box.get_global_rect().end.y)
	assert_float((tiles[0] as Control).get_global_rect().position.y).is_greater_equal(pb.trap_chevron.get_global_rect().end.y)


func test_pressing_a_tile_activates_that_trap() -> void:
	# Arrange: two Traps may answer
	await _trap_window([FORCEFIELD, RALLY])
	var tiles := _tiles()
	var rally: GamePromptBanner.AnswerTile = tiles.filter(func(t): return int(t.card.view["uid"]) == traps[RALLY])[0]
	var pid := int(m.pending["id"])
	# Act: the Defensive Rally tile
	rally.pressed.emit()
	await await_idle_frame()
	# Assert: Defensive Rally answered (it left its zone); Sorcerer's Forcefield is still set
	assert_bool(m.pending.is_empty() or int(m.pending.get("id", -1)) != pid).is_true()
	assert_str(String(m.cards[traps[RALLY]]["zone"])).is_not_equal("backrow")
	assert_str(String(m.cards[traps[FORCEFIELD]]["zone"])).is_equal("backrow")


func test_tile_clicks_like_the_activate_button_it_replaces() -> void:
	await _trap_window([FORCEFIELD])
	var tile := _tiles()[0] as GamePromptBanner.AnswerTile
	var old_activate: Button = auto_free(FieldButton.primary(GamePromptBanner.ACTIVATE_LABEL, GamePromptBanner.CONFIRM_PX))
	assert_str(Sfx.button_sound(tile)).is_equal(Sfx.button_sound(old_activate))
	assert_str(Sfx.button_sound(tile)).is_not_empty()


func test_enter_activates_a_lone_trap() -> void:
	await _trap_window([FORCEFIELD])
	var pid := int(m.pending["id"])
	assert_object(gs.prompt.enter_button()).is_same(_tiles()[0])
	# Act
	gs._input(_enter())
	await await_idle_frame()
	# Assert
	assert_bool(m.pending.is_empty() or int(m.pending.get("id", -1)) != pid).is_true()
	assert_str(String(m.cards[traps[FORCEFIELD]]["zone"])).is_not_equal("backrow")


func test_enter_does_nothing_while_several_traps_may_answer() -> void:
	await _trap_window([REDIRECT, FORCEFIELD, RALLY])
	var pid := int(m.pending["id"])
	assert_object(gs.prompt.enter_button()).is_null()
	gs._input(_enter())
	await await_idle_frame()
	assert_int(int(m.pending.get("id", -1))).is_equal(pid)
	for id in traps:
		assert_str(String(m.cards[traps[id]]["zone"])).is_equal("backrow")


func test_skip_and_skip_for_the_rest_of_the_turn_still_decline() -> void:
	# Arrange
	await _trap_window([FORCEFIELD, RALLY])
	var col := gs.prompt.decline_col.get_children()
	assert_array(col.map(func(b): return (b as Button).text)).is_equal([EffectEngine.TRAP_SKIP, EffectEngine.TRAP_PASS_TURN])
	var pid := int(m.pending["id"])
	# Act: Skip
	(col[0] as Button).pressed.emit()
	await await_idle_frame()
	# Assert: the window closed and both Traps stay set
	assert_bool(m.pending.is_empty() or int(m.pending.get("id", -1)) != pid).is_true()
	for id in traps:
		assert_str(String(m.cards[traps[id]]["zone"])).is_equal("backrow")


func test_skip_for_the_rest_of_the_turn_declines_from_the_tile_layout() -> void:
	await _trap_window([REDIRECT, FORCEFIELD, RALLY])
	var pid := int(m.pending["id"])
	(gs.prompt.decline_col.get_child(1) as Button).pressed.emit()
	await await_idle_frame()
	assert_bool(m.pending.is_empty() or int(m.pending.get("id", -1)) != pid).is_true()
	for id in traps:
		assert_str(String(m.cards[traps[id]]["zone"])).is_equal("backrow")


# ---------------------------------------------------------------- hover, inspect, motion

func test_hovering_a_tile_shows_its_trap_and_lights_its_set_card() -> void:
	await _trap_window([FORCEFIELD, RALLY])
	var tile := _tiles()[1] as GamePromptBanner.AnswerTile
	var uid := int(tile.card.view["uid"])
	var field: CardWidget = gs.fx_slot_item(gs.me(), "backrow", int(m.cards[uid]["slot"]))["widget"]
	# Act
	tile.mouse_entered.emit()
	await get_tree().create_timer(0.4).timeout
	# Assert: Card details shows the Trap; its set card on the Field glows gold
	assert_int(int(gs.details.log_card.get("uid", -1))).is_equal(uid)
	assert_object(gs.prompt.peeked()).is_same(tile.card)
	assert_float(field.fx_glow.a).is_greater(0.5)
	assert_int(gs.targeting.hover_opt).is_equal(int(tile.get_meta("option")))
	# Leaving ends both
	tile.mouse_exited.emit()
	await get_tree().create_timer(0.5).timeout
	assert_object(gs.prompt.peeked()).is_null()
	assert_float(field.fx_glow.a).is_less(0.05)
	assert_int(gs.targeting.hover_opt).is_equal(-1)


func test_right_clicking_a_tile_inspects_its_trap_and_does_not_activate_it() -> void:
	await _trap_window([FORCEFIELD])
	var tile := _tiles()[0] as GamePromptBanner.AnswerTile
	var seen := []
	tile.inspect.connect(func(): seen.append(true))
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	tile.gui_input.emit(ev)
	await await_idle_frame()
	assert_int(seen.size()).is_equal(1)
	assert_str(TB.pend_kind(m)).is_equal("trap_response")


func test_the_tiles_come_in_one_after_another_and_stay_still_under_reduce_motion() -> void:
	# With motion: the parts start hidden and fade in in turn
	await _trap_window([FORCEFIELD, RALLY])
	await _frames(40)
	for t in _tiles():
		assert_float((t as Control).modulate.a).is_equal_approx(1.0, 0.01)
	# Under Reduce motion a new prompt shows at rest at once
	UIStyle.reduce_motion = true
	gs.prompt._trap_intro_pid = -2
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	await await_idle_frame()
	for t in _tiles():
		assert_float((t as Control).modulate.a).is_equal(1.0)
		assert_bool((t as GamePromptBanner.AnswerTile).card.scale.is_equal_approx(Vector2.ONE)).is_true()


func test_the_intro_starts_each_part_hidden_with_motion_on() -> void:
	await _trap_window([FORCEFIELD, RALLY])
	gs.prompt._trap_intro_pid = -2
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	var tiles := _tiles()
	assert_float((tiles[0] as Control).modulate.a).is_less(0.05)
	assert_float((tiles[1] as Control).modulate.a).is_less(0.05)


# ---------------------------------------------------------------- helpers

func _tiles() -> Array:
	return gs.prompt.trap_tiles.get_children().filter(func(t): return not (t as Node).is_queued_for_deletion())


func _enter() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	return e
