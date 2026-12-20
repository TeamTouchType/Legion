extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026 (b), group B2, on the real GameScreen bound to a LocalHost:
## #5  the dev window: backtick toggles it (dev build, local play only); AP / HP steppers and the card picker send dev
##     commands and show the result;
## #8  the game-start cue plays as the board loads in and the coin flips once it has played;
## #16 the Transform set piece covers a Power zone too;
## #17 the match's top icons name themselves in short tooltips;
## #25 a double click runs a card's only action, does nothing with several, and never toggles the selection;
## #29 the cursor is the animated stopwatch arrow while the opponent decides (owner, 11 Dec #7: only while the
##     "Opponent is choosing" notice is up);
## #31 the coin's spin starts fast and slows down with its cue.

const PREFS := "user://test_cursor_b2_1210b.cfg"
const OBSESSIVE := 229
const REGRET := 232


func before_test() -> void:
	DevMode.override = 1
	CursorSkin.uninstall()
	CursorSkin.settings_path_override = PREFS


func after_test() -> void:
	DevMode.override = -1
	UIStyle.reduce_motion = false
	CursorSkin.uninstall()
	CursorSkin.settings_path_override = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFS))


## A screen on game 1 of a bot-style series, on the seat going first (it holds its opening hand).
func _screen() -> GameScreen:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"], "mode": "bot"})
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": 1})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[host.series.game.active])
	await await_idle_frame()
	gs.skip_effects()
	return gs


func _host(gs: GameScreen) -> LocalHost:
	return gs.client.get("host") as LocalHost


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	return e


func _value(gs: GameScreen, stat: String, side: int) -> int:
	return int((gs.dev.seat_rows[side][stat] as Label).text)


# ---------------------------------------------------------------- #5 dev window

func test_backtick_opens_the_dev_window_with_both_players_and_esc_closes_it() -> void:
	# Arrange
	var gs := await _screen()
	# Act
	var used := gs.dev.handle_input(_key(KEY_QUOTELEFT))
	# Assert
	assert_bool(used).is_true()
	assert_bool(gs.dev.is_open()).is_true()
	assert_str((gs.dev.seat_rows[0]["name"] as Label).text).is_equal(String(gs.pv(gs.me())["name"]))
	assert_str((gs.dev.seat_rows[1]["name"] as Label).text).is_equal(String(gs.pv(1 - gs.me())["name"]))
	assert_int(_value(gs, "hp", 0)).is_equal(int(gs.pv(gs.me())["hp"]))
	assert_int(_value(gs, "ap", 1)).is_equal(int(gs.pv(1 - gs.me())["ap"]))
	assert_bool(gs.dev.handle_input(_key(KEY_ESCAPE))).is_true()
	assert_bool(gs.dev.is_open()).is_false()
	# Backtick toggles it shut too.
	gs.dev.handle_input(_key(KEY_QUOTELEFT))
	gs.dev.handle_input(_key(KEY_QUOTELEFT))
	assert_bool(gs.dev.is_open()).is_false()


func test_dev_window_is_not_offered_outside_the_dev_build_or_online() -> void:
	var gs := await _screen()
	DevMode.override = 0
	assert_bool(gs.dev.handle_input(_key(KEY_QUOTELEFT))).is_false()
	assert_bool(gs.dev.is_open()).is_false()
	DevMode.override = 1
	gs.view["net"] = {"opponent_connected": true}
	assert_bool(gs.dev.handle_input(_key(KEY_QUOTELEFT))).is_false()
	assert_bool(gs.dev.is_open()).is_false()


func test_steppers_change_either_players_ap_and_hp_and_show_it() -> void:
	# Arrange
	var gs := await _screen()
	var host := _host(gs)
	gs.dev.open()
	var me := gs.me()
	var hp1 := int(host.series.game.players[1 - me]["hp"])
	var ap0 := int(host.series.game.players[me]["ap"])
	# Act: the opponent's HP down by the 5 step, my AP up by 1
	gs.dev.steps.buttons[1].pressed.emit()
	(gs.dev.panel.find_child("HP1", true, false).find_child("Minus", true, false) as BaseButton).pressed.emit()
	(gs.dev.panel.find_child("AP0", true, false).find_child("Plus", true, false) as BaseButton).pressed.emit()
	gs.skip_effects()
	# Assert
	assert_int(int(host.series.game.players[1 - me]["hp"])).is_equal(hp1 - 5)
	assert_int(int(host.series.game.players[me]["ap"])).is_equal(ap0 + 1)
	assert_int(_value(gs, "hp", 1)).is_equal(hp1 - 5)
	assert_int(_value(gs, "ap", 0)).is_equal(ap0 + 1)


func test_the_card_picker_filters_by_name_and_adds_the_card_to_my_hand() -> void:
	# Arrange
	var gs := await _screen()
	var host := _host(gs)
	gs.dev.open()
	# Act
	gs.dev.search.text = "obsessive"
	gs.dev.filter()
	var shown: Array = gs.dev.rows.filter(func(r): return (r as Control).visible)
	(shown[0] as BaseButton).pressed.emit()
	gs.skip_effects()
	# Assert
	assert_int(shown.size()).is_equal(1)
	assert_int((shown[0] as GameDevWindow.CardRow).id).is_equal(OBSESSIVE)
	var ids: Array = (host.series.game.players[gs.me()]["hand"] as Array).map(func(u): return int(host.series.game.cards[u]["id"]))
	assert_bool(OBSESSIVE in ids).is_true()
	assert_bool(gs.mv["players"][gs.me()]["hand"].any(func(c): return int(c.get("id", -1)) == OBSESSIVE)).is_true()


func test_typing_in_the_card_search_is_not_a_game_shortcut() -> void:
	var gs := await _screen()
	gs.dev.open()
	gs.dev.search.grab_focus()
	await await_idle_frame()
	assert_bool(gs.dev.typing()).is_true()
	gs.dev.close()
	assert_bool(gs.dev.typing()).is_false()


# ---------------------------------------------------------------- #25 double click

func test_a_double_click_is_sent_as_double_pressed_only_where_it_is_listened_to() -> void:
	# Arrange
	var w: CardWidget = auto_free(CardWidget.new())
	var got := {"press": 0, "double": 0}
	w.pressed.connect(func(_w): got["press"] += 1)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.double_click = true
	# Act: nothing listens to double_pressed (a deck builder): two presses
	w._gui_input(e)
	# Assert
	assert_int(got["press"]).is_equal(1)
	# Act: the match listens: the second press is the double, not a press
	w.double_pressed.connect(func(_w): got["double"] += 1)
	w._gui_input(e)
	assert_int(got["press"]).is_equal(1)
	assert_int(got["double"]).is_equal(1)


## The first hand widget, worn as a Trap: owner, 14 Dec 2026 (#7), a double click on a Unit or a Spell in the Hand
## plays its Summon Attack or Cast (enter_double_click_2026_12_14_test); b #25's one-action rule stays for the others.
func _hand_card(gs: GameScreen) -> CardWidget:
	var uid: int = gs.hand.order[0]
	var w := gs.hand.items[uid]["widget"] as CardWidget
	w.view["category"] = "trap"
	return w


func test_a_double_click_on_a_card_with_one_action_runs_it() -> void:
	# Arrange: my turn, the first hand card with exactly one action
	var gs := await _screen()
	var w := _hand_card(gs)
	var uid := int(w.view["uid"])
	gs.mv["active"] = gs.me()
	gs.mv["actions"] = [{"t": "set", "uid": uid, "ok": true, "label": "Set", "full": "Set"}]
	gs.client = null   # catch the command here (send counts it)
	var sent := gs.debug_sent
	# Act: press (selects), then the double click's second press
	gs.selection.on_widget_pressed(w)
	gs.selection.on_widget_double(w)
	# Assert
	assert_int(gs.debug_sent).is_equal(sent + 1)
	assert_int(gs.acting_uid).is_equal(uid)


func test_a_double_click_with_several_actions_does_nothing_and_keeps_the_selection() -> void:
	var gs := await _screen()
	var w := _hand_card(gs)
	var uid := int(w.view["uid"])
	gs.mv["active"] = gs.me()
	gs.mv["actions"] = [{"t": "set", "uid": uid, "ok": true, "label": "Set", "full": "Set"},
		{"t": "cast", "uid": uid, "ok": true, "label": "Cast", "full": "Cast"}]
	gs.client = null
	var sent := gs.debug_sent
	gs.selection.on_widget_pressed(w)
	gs.selection.on_widget_double(w)
	assert_int(gs.debug_sent).is_equal(sent)
	assert_int(gs.selected_uid).is_equal(uid)   # not toggled off by the second press
	assert_bool(gs.row_open).is_true()


func test_a_double_click_after_a_press_on_another_card_does_nothing() -> void:
	var gs := await _screen()
	var w := _hand_card(gs)
	var other := gs.hand.items[gs.hand.order[1]]["widget"] as CardWidget
	var uid := int(w.view["uid"])
	gs.mv["active"] = gs.me()
	gs.mv["actions"] = [{"t": "set", "uid": uid, "ok": true, "label": "Set", "full": "Set"}]
	gs.client = null
	var sent := gs.debug_sent
	gs.selection.on_widget_pressed(other)
	gs.selection.on_widget_double(w)
	assert_int(gs.debug_sent).is_equal(sent)


# ---------------------------------------------------------------- #29 the waiting cursor

func test_the_cursor_waits_while_the_opponent_decides() -> void:
	# Owner, 11 Dec 2026 (#7): only while the "Opponent is choosing" notice is up, never for the opponent's turn alone.
	# Arrange
	var gs := await _screen()
	var wn := gs.notices.wait_chip as WaitNotice
	# Act / Assert: the opponent's turn, nothing asked of them: no stopwatch
	gs.mv["active"] = 1 - gs.me()
	gs.mv["pending"] = {}
	assert_bool(gs.cursor.opponent_deciding()).is_false()
	assert_str(String(gs.cursor.want_mode())).is_not_equal("wait")
	# A choice of theirs, its notice up (after its appear delay): the stopwatch.
	gs.mv["pending"] = {"id": 4, "mine": false, "player": 1 - gs.me(), "kind": "choose"}
	gs.notices.show_wait("Opponent is choosing…")
	assert_bool(gs.cursor.opponent_deciding()).is_false()        # not before the notice shows
	await get_tree().create_timer(WaitNotice.APPEAR_DELAY + 0.15).timeout
	assert_bool(wn.shown()).is_true()
	assert_bool(gs.cursor.opponent_deciding()).is_true()
	assert_str(String(gs.cursor.want_mode())).is_equal("wait")
	# A choice of mine on their turn: my move, no stopwatch.
	gs.mv["pending"] = {"id": 3, "mine": true, "kind": "trap_response", "options": []}
	assert_bool(gs.cursor.opponent_deciding()).is_false()
	# The notice leaves: no stopwatch, even with their choice still listed.
	gs.mv["pending"] = {"id": 4, "mine": false, "player": 1 - gs.me(), "kind": "choose"}
	gs.notices.show_wait("")
	assert_bool(gs.cursor.opponent_deciding()).is_false()
	# Spectators never see it.
	gs.notices.show_wait("Opponent is choosing…")
	await get_tree().create_timer(WaitNotice.APPEAR_DELAY + 0.15).timeout
	gs.view["spectator"] = true
	assert_bool(gs.cursor.opponent_deciding()).is_false()


func test_the_wait_cursor_is_the_animated_arrow_and_buttons_keep_the_gauntlet() -> void:
	# Arrange
	CursorSkin.set_mode(&"wait")
	# Assert: the arrow shows the stopwatch frames; the gauntlet and the magnifier keep theirs.
	assert_str(String(CursorSkin.art_for(Input.CURSOR_ARROW, &"wait"))).is_equal("wait_0")
	assert_str(String(CursorSkin.art_for(Input.CURSOR_POINTING_HAND, &"wait"))).is_equal("pointer")
	assert_str(String(CursorSkin.art_for(Input.CURSOR_HELP, &"wait"))).is_equal("help")
	# Act: a little over one frame's time
	var fps := float(CursorSkin.ANIMATED[&"wait"]["fps"])
	CursorSkin.tick_anim(1.0 / fps + 0.001)
	assert_int(CursorSkin.anim_frame()).is_equal(1)
	assert_str(String(CursorSkin.current_art(Input.CURSOR_ARROW))).is_equal("wait_1")
	# A whole turn later it is back where it was.
	CursorSkin.tick_anim(float(CursorSkin.ANIMATED[&"wait"]["frames"]) / fps)
	assert_int(CursorSkin.anim_frame()).is_equal(1)
	# Cleared: the plain arrow, the animation reset.
	CursorSkin.clear_mode(&"wait")
	CursorSkin.tick_anim(0.5)
	assert_int(CursorSkin.anim_frame()).is_equal(0)
	assert_str(String(CursorSkin.current_art(Input.CURSOR_ARROW))).is_equal("normal")


func test_reduce_motion_holds_the_wait_cursor_still() -> void:
	UIStyle.reduce_motion = true
	CursorSkin.set_mode(&"wait")
	CursorSkin.tick_anim(2.0)
	assert_int(CursorSkin.anim_frame()).is_equal(0)


func test_every_wait_frame_is_baked_at_every_size() -> void:
	for i in int(CursorSkin.ANIMATED[&"wait"]["frames"]):
		var key := CursorSkin.frame_art(&"wait", i)
		assert_bool(CursorSkin.ART.has(key)).is_true()
		for n in CursorSkin.SIZES:
			assert_object(CursorSkin.texture(key, n)).override_failure_message("%s_%d" % [key, n]).is_not_null()


# ---------------------------------------------------------------- #8 / #31 the coin

func test_the_coin_waits_for_the_game_start_cue_then_flips() -> void:
	# Arrange
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var coin: CoinFlip = CoinFlip.new()
	host.add_child(coin)
	coin.size = host.size
	# Act
	coin.play("Player", "Bot", true, 0)
	await get_tree().create_timer(0.3).timeout
	# Assert: the owner's take sets the wait (its length less the tail), and nothing shows or spins meanwhile.
	var cue := Sfx.length_of(CoinFlip.START_CUE)
	assert_float(cue).is_greater(2.0)
	assert_float(coin.lead).is_equal_approx(CoinFlip.lead_for(cue), 0.001)
	assert_float(coin.phase).is_equal(0.0)
	assert_float(coin.modulate.a).is_equal(0.0)
	coin.queue_free()


func test_lead_is_the_cue_less_its_tail_capped_and_zero_without_a_file() -> void:
	assert_float(CoinFlip.lead_for(0.0)).is_equal(0.0)
	assert_float(CoinFlip.lead_for(2.72)).is_equal_approx(2.72 - CoinFlip.START_TAIL, 0.0001)
	assert_float(CoinFlip.lead_for(30.0)).is_equal(CoinFlip.START_MAX)


func test_the_spin_starts_fast_and_slows_to_rest() -> void:
	assert_float(CoinFlip.spin_progress(0.0)).is_equal(0.0)
	assert_float(CoinFlip.spin_progress(1.0)).is_equal(1.0)
	# The first instant spins at least four times the average speed; it is still at the half; at rest at the end.
	assert_float(CoinFlip.spin_rate(0.0)).is_greater_equal(4.0)
	assert_float(CoinFlip.spin_rate(0.5)).is_less(1.0)
	assert_float(CoinFlip.spin_rate(1.0)).is_equal(0.0)
	# A quarter of the way in, most of the turning is done (the old cubic ease had 58 %).
	assert_float(CoinFlip.spin_progress(0.25)).is_greater(0.65)


# ---------------------------------------------------------------- #16 transform on a Power zone

func test_the_transform_set_piece_covers_a_power_zone() -> void:
	# Arrange: Shameful Regret in my first Power zone
	var gs := await _screen()
	var host := _host(gs)
	TB.power(host.series.game, gs.me(), REGRET, 0)
	host.broadcast()
	gs.skip_effects()
	var e := {"k": "transform", "at": {"p": gs.me(), "zone": "power", "slot": 0}, "from": OBSESSIVE, "to": REGRET}
	# Act
	var prep := gs.fx.transform.prepare(e, gs.mv)
	# Assert: the Spell's look covers the Power zone until the set piece plays.
	assert_bool(prep.is_empty()).is_false()
	assert_int(int((prep["ghost"] as CardWidget).view.get("id", -1))).is_equal(OBSESSIVE)
	assert_str((prep["ghost"] as CardWidget).size_kind).is_equal("power")
	gs.fx.transform.play(e, prep)
	gs.fx.finish_all()


# ---------------------------------------------------------------- #17 tooltips

func test_the_top_icons_name_themselves_in_one_word() -> void:
	var gs := await _screen()
	assert_str(gs.menu.menu_button.tooltip_text).is_equal("Menu")
	assert_str(gs.appendix.button.tooltip_text).is_equal("Appendix")
	if gs.chat.button != null:
		assert_str(gs.chat.button.tooltip_text).is_equal("Chat")
