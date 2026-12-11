extends GdUnitTestSuite
## Owner feedback of 11 Dec 2026, group M (design/owner-feedback-2026-12-11.md): "on this final screen you should be
## able to close the modal so that you can view the final game board/log etc but shouldn't be able to activate any
## cards or anything, just read the log/inspect cards/piles etc, then they can use the menu to return to game (make
## sure the options are white not red if the game is over)". On the real GameScreen bound to a LocalHost:
## - the series result has the Gilt round close button; it and Esc close it, nothing is sent;
## - behind it the final board is read-only: locked, no ready glows, no action row, no phase button or duel controls,
##   keys act on nothing, while hover, right-click inspect, the pile browser, the pile list and both tabs work;
## - the engine refuses every command once the series is over;
## - the game menu after the series: Results (reopens the result), Settings, Main menu, Quit; nothing red, no Concede.

const DIR := "user://test_saves_series_review_1211"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)


func after_test() -> void:
	CardInspector.close_all()
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A best-of-3 series (no gems: not a paying mode) that seat 0 won 2-0, both games conceded by seat 1 at their start.
func _finished_host() -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Rival"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	for g in 2:
		host.handle(1, {"t": "concede_series"})
		if host.series.stage == Series.STAGE_OVER:
			break
		for p in 2:
			host.handle(p, {"t": "reward_finish"})
		host.handle(1, {"t": "first_player", "who": 0})
		for q in 2:
			host.handle(q, {"t": "start_duel"})
	return host


func _screen(host: LocalHost) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await await_idle_frame()
	return gs


func _esc() -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.pressed = true
	return k


func _key(code: int) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	return k


## Visible menu rows, top to bottom, by key.
func _shown(gs: GameScreen) -> Array:
	var out := []
	for c in gs.menu.menu_body.get_children():
		if c is GiltDropdown.Row and (c as Control).visible and (c as GiltDropdown.Row).active:
			out.append((c as GiltDropdown.Row).id)
	return out


## A face-up card widget of mine (hand first, then the field), or null.
func _my_card(gs: GameScreen) -> CardWidget:
	for uid in gs.hand.order:
		return gs.hand.items[uid]["widget"] as CardWidget
	for k in gs.board.slots:
		var w: CardWidget = gs.board.slots[k]["widget"]
		if not w.view.is_empty() and not w.view.get("hidden", false) and w.view.has("uid"):
			return w
	return null


# ---------------------------------------------------------------- closing

func test_series_result_has_the_round_close_button() -> void:
	var gs := await _screen(_finished_host())
	var ov := gs.overlays.overlay
	assert_bool(ov.visible).is_true()
	assert_str(ov.mode).is_equal("modal")
	assert_object(ov.close_button).is_instanceof(GiltRoundButton)
	assert_bool(ov.close_button.visible).is_true()
	# Top right of the panel, inside its padding (GiltModal's place), not in the centred column.
	var panel := ov.modal_panel
	assert_float(ov.close_button.position.x + ov.close_button.size.x).is_equal_approx(panel.size.x - panel.padding.z, 1.0)
	assert_float(ov.close_button.position.y).is_equal_approx(panel.padding.y, 1.0)
	assert_object(ov.close_button.get_parent()).is_same(panel)


func test_close_button_hides_the_result_and_sends_nothing() -> void:
	var gs := await _screen(_finished_host())
	var sent := gs.debug_sent
	gs.overlays.overlay.close_button.pressed.emit()
	await await_millis(400)
	assert_bool(gs.overlays.results_closed).is_true()
	assert_bool(gs.overlays.overlay.visible).is_false()
	assert_bool(gs.overlays.overlay_dim.visible).is_false()
	assert_int(gs.debug_sent).is_equal(sent)   # local only: an online opponent sees nothing change
	# A later view (say the opponent leaving) keeps it closed.
	gs.render_all()
	assert_bool(gs.overlays.overlay.visible).is_false()


func test_esc_closes_the_result_then_opens_the_menu() -> void:
	var gs := await _screen(_finished_host())
	assert_bool(gs.keyboard.handle_key(_esc())).is_true()
	await await_millis(400)
	assert_bool(gs.overlays.overlay.visible).is_false()
	assert_bool(gs.menu.game_menu.visible).is_false()
	# With the result closed, Esc is the game menu again.
	gs.keyboard.handle_key(_esc())
	assert_bool(gs.menu.game_menu.visible).is_true()


func test_close_is_only_offered_on_the_series_result() -> void:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Rival"]})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "concede_series"})
	for p in 2:
		host.handle(p, {"t": "reward_finish"})   # on to who goes first (a modal too)
	var gs := await _screen(host)
	assert_str(String(gs.view["stage"])).is_equal(Series.STAGE_FIRST)
	assert_bool(gs.overlays.overlay.close_button.visible).is_false()
	assert_bool(gs.overlays.close_results()).is_false()
	assert_bool(gs.overlays.overlay.visible).is_true()


# ---------------------------------------------------------------- read-only board

func test_engine_refuses_every_command_after_the_series() -> void:
	var host := _finished_host()
	var s := host.series
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	var before: Dictionary = s.view_for(0)["match"]
	for p in 2:
		for cmd in [{"t": "next_phase"}, {"t": "concede"}, {"t": "concede_series"}, {"t": "play", "uid": 1},
				{"t": "attack", "uid": 1, "target": -1}, {"t": "choose", "id": 0, "indices": [0]},
				{"t": "sacrifice_pick"}, {"t": "start_duel"}, {"t": "reward_finish"}, {"t": "forfeit_series"}]:
			assert_str(s.submit(p, cmd)).override_failure_message(str(cmd)).is_equal("The series is over.")
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	assert_array(s.scores).is_equal([2, 0])
	assert_dict(s.view_for(0)["match"]).is_equal(before)


func test_final_board_takes_no_action() -> void:
	var gs := await _screen(_finished_host())
	gs.overlays.close_results()
	await await_millis(400)
	assert_bool(gs.reviewing()).is_true()
	assert_bool(gs.locked()).is_true()
	assert_dict(gs.board.ready_uids).is_empty()          # no ready glows
	assert_bool(gs.sidebar.turn_panel.visible).is_false()   # no phase / End Turn button, no turn clock
	assert_bool(gs.board.controls.visible).is_false()       # no Sacrifice or Trap prompts controls
	gs.sacrifice.start()                                    # no sacrifice mode
	assert_bool(gs.sacrifice.active).is_false()
	assert_bool(IdleClock.awaiting(gs)).is_false()          # no idle tick
	var sent := gs.debug_sent
	# A click on my card selects it (its details) but opens no action row.
	var w := _my_card(gs)
	assert_object(w).is_not_null()
	gs.selection.on_widget_pressed(w)
	assert_int(gs.selected_uid).is_equal(int(w.view["uid"]))
	assert_array(gs.action_row.actions_for_card(int(w.view["uid"]))).is_empty()
	gs.selection.on_widget_double(w)
	# Keys that act in a game do nothing.
	for code in [KEY_ENTER, KEY_SPACE, KEY_TAB]:
		gs.keyboard.handle_key(_key(code))
	assert_int(gs.debug_sent).is_equal(sent)


func test_final_board_can_be_read() -> void:
	var gs := await _screen(_finished_host())
	assert_bool(gs.hover_blocked()).is_true()   # under the result
	gs.overlays.close_results()
	await await_millis(400)
	assert_bool(gs.hover_blocked()).is_false()   # hover works on the board
	# Right-click inspect.
	var w := _my_card(gs)
	assert_bool(gs.inspect.inspect_widget(w)).is_true()
	assert_int(CardInspector.open_count()).is_equal(1)
	gs.render_all()   # a view while it is open keeps it
	assert_int(CardInspector.open_count()).is_equal(1)
	gs.inspect.close_all()
	# The pile browser and the pile list in the right pane.
	assert_bool(gs.inspect.open_pile("draw")).is_true()
	gs.render_all()
	assert_bool(gs.inspect.is_open()).is_true()
	gs.inspect.close_all()
	gs.selection.open_pile("draw")
	gs.render_all()
	assert_str(gs.details.pile_zone).is_equal("draw")
	gs.details.close_pile()
	# Both tabs of the right pane.
	var tabs := gs.sidebar.tabs
	assert_bool((tabs.tabs[SideTabs.LOG] as Control).visible).is_true()
	assert_bool((tabs.tabs[SideTabs.DETAILS] as Control).visible).is_true()
	tabs.show_tab(SideTabs.LOG, true)
	assert_str(tabs.current).is_equal(SideTabs.LOG)
	tabs.show_tab(SideTabs.DETAILS, true)
	assert_str(tabs.current).is_equal(SideTabs.DETAILS)


# ---------------------------------------------------------------- the menu after the series

func test_menu_after_the_series_is_plain_with_results_first() -> void:
	var gs := await _screen(_finished_host())
	gs.menu.refresh_items()
	# Under the open result Results would do nothing: not shown.
	assert_array(_shown(gs)).is_equal(["settings", "return", "quit"])
	gs.overlays.close_results()
	await await_millis(400)
	gs.menu.toggle()
	assert_array(_shown(gs)).is_equal(["results", "settings", "return", "quit"])
	for k in _shown(gs):
		assert_bool(gs.menu.item(k).danger).override_failure_message(k).is_false()
	assert_bool(gs.menu.danger_divider.visible).is_false()
	assert_bool(gs.menu.item("concede").visible).is_false()
	assert_str(gs.menu.item("results").label).is_equal("Results")
	assert_str(gs.menu.item("return").label).is_equal("Main menu")


func test_results_reopens_the_series_result_with_its_buttons() -> void:
	var gs := await _screen(_finished_host())
	gs.overlays.close_results()
	await await_millis(400)
	gs.menu.toggle()
	gs.menu.item("results").pressed.emit()
	await await_millis(400)
	assert_bool(gs.menu.game_menu.visible).is_false()
	assert_bool(gs.overlays.results_closed).is_false()
	assert_bool(gs.overlays.overlay.visible).is_true()
	assert_bool(gs.overlays.overlay_dim.visible).is_true()
	assert_float(gs.overlays.overlay.modulate.a).is_equal_approx(1.0, 0.01)
	assert_bool(gs.overlays.overlay.close_button.visible).is_true()
	var menu_b := gs.overlays.overlay.find_child("BackToMenu", true, false) as GiltButton
	assert_object(menu_b).is_not_null()
	var left := [false]
	gs.back_to_menu.connect(func(): left[0] = true)
	menu_b.pressed.emit()
	assert_bool(left[0]).is_true()
	# Results is gone from the menu again while the result shows.
	gs.menu.refresh_items()
	assert_bool(gs.menu.item("results").visible).is_false()


func test_main_menu_row_after_the_series_leaves_without_a_question() -> void:
	var gs := await _screen(_finished_host())
	gs.overlays.close_results()
	await await_millis(400)
	var left := [false]
	gs.leave_to_menu.connect(func(): left[0] = true)
	gs.menu.item("return").pressed.emit()
	assert_bool(left[0]).is_true()
	assert_object(gs.menu.dialog()).is_null()
