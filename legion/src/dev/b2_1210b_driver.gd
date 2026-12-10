extends "res://src/dev/fb1210_match_driver.gd"
## Development-only driver behind src/dev/b2_1210b_shots.gd: evidence of the owner's notes of 10 Dec 2026 (b), group
## B2, through the real LocalHost and GameScreen (seat 0 seen). Steps (`only` picks one):
##  "coin":      game 1 opens: the game-start cue's wait (board only), then the coin at full spin (motion blur) and as
##               it slows (b #8, #31).
##  "dev":       the dev window open over the board, a search typed into the card picker (b #5).
##  "menu":      the in-game menu mid-duel: Settings, then Main menu, Quit, Concede game (b #49).
##  "concede":   the Concede this game dialog, its title alone (b #50).
##  "cursor":    the opponent's turn: CursorSkin shows the "wait" mode; four of its frames drawn over the board
##               where the pointer is (an OS cursor is not in a window capture) (b #29).
##  "transform": Obsessive Gratification cast: it lands in its Power zone through the Transform set piece (b #16).

const OBSESSIVE := 229


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	DevMode.override = 1
	await _frames(5)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._clear_screens()
	await _frames(2)
	main._sessions._start_local_host({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"],
		"mode": "bot", "bot_deck_pick": false})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	if only == "" or only == "coin":
		await _coin_step()
	else:
		gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage10()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if only == "" or only == "dev":
		await _dev_step()
	if only == "" or only == "menu":
		await _menu_step()
	if only == "" or only == "concede":
		await _concede_step()
	if only == "" or only == "cursor":
		await _cursor_step()
	if only == "" or only == "transform":
		await _transform_step()
	print("B2 1210B SHOTS DONE")
	get_tree().quit()


func _coin() -> CoinFlip:
	for n in gs.get_children():
		if n is CoinFlip and not n.is_queued_for_deletion():
			return n
	return null


func _coin_step() -> void:
	var c := _coin()
	if c == null:
		print("COIN: none")
		return
	print("COIN lead %.2f s (game_start %.2f s)" % [c.lead, Sfx.length_of(CoinFlip.START_CUE)])
	await _wait(0.6)
	print("COIN during the cue: alpha %.2f phase %.2f" % [c.modulate.a, c.phase])
	await _save("b2_coin_00_game_start_cue")
	await _wait_for(func(): return c.phase > 0.0, 5.0)
	await _wait(0.12)
	print("COIN early: phase %.2f v %.1f rad/s" % [c.phase, c.spin_v])
	await _save("b2_coin_01_fast_spin")
	await _wait(0.75)
	print("COIN late: phase %.2f v %.1f rad/s" % [c.phase, c.spin_v])
	await _save("b2_coin_02_slowing")
	await _wait_for(func(): return _coin() == null, 6.0)


func _dev_step() -> void:
	gs.dev.handle_input(_keyev(KEY_QUOTELEFT))
	await _wait(0.3)
	gs.dev.search.text = "dra"
	gs.dev.filter()
	gs.dev.search.caret_column = 3
	await _wait(0.3)
	await _save("b2_dev_window")
	await _zoom("b2_dev_window_zoom", _srect(gs.dev.panel, 16), 2)
	# A step and a press: the opponent's HP down by 5.
	gs.dev.steps.buttons[1].pressed.emit()
	(gs.dev.panel.find_child("HP1", true, false).find_child("Minus", true, false) as BaseButton).pressed.emit()
	await _wait(1.0)
	gs.skip_effects()
	await _wait(0.3)
	print("DEV opp HP %d, label %s" % [int(m.players[o]["hp"]), (gs.dev.seat_rows[1]["hp"] as Label).text])
	await _save("b2_dev_window_after_hp")
	gs.dev.close()
	await _wait(0.3)


func _menu_step() -> void:
	gs.menu.toggle()
	await _wait(0.6)
	await _save("b2_menu_order")
	await _zoom("b2_menu_order_zoom", _srect(gs.menu.game_menu, 16), 2)
	gs.menu.close_menu()
	await _wait(0.5)


func _concede_step() -> void:
	gs.menu._confirm_concede()
	await _wait(0.6)
	await _save("b2_concede_modal")
	var d := gs.menu.dialog()
	if d != null:
		await _zoom("b2_concede_modal_zoom", _srect(d.modal.panel, 16), 2)
	gs.menu.close_dialog()
	await _wait(0.4)


func _cursor_step() -> void:
	# The opponent's turn, nothing asked of me.
	var g := 0
	while m.active == a and g < 8:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		g += 1
	_drain()
	host.broadcast()
	await _wait(0.4)
	gs.skip_effects()
	await _wait(0.4)
	print("CURSOR active %d me %d deciding %s mode %s" % [m.active, gs.me(), gs.cursor.opponent_deciding(), CursorSkin.active_mode()])
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var at := Vector2i(560, 520)
	var n := 56
	var strip := Image.create(4 * 150, 150, false, Image.FORMAT_RGBA8)
	for i in 4:
		var bg := img.get_region(Rect2i(at - Vector2i(30, 30), Vector2i(75, 75)))
		bg.convert(Image.FORMAT_RGBA8)
		bg.resize(150, 150, Image.INTERPOLATE_LANCZOS)
		var tex := CursorSkin.texture(CursorSkin.frame_art(&"wait", i * 3), n)
		var ci := tex.get_image()
		ci.convert(Image.FORMAT_RGBA8)
		ci.resize(112, 112, Image.INTERPOLATE_LANCZOS)
		bg.blend_rect(ci, Rect2i(Vector2i.ZERO, ci.get_size()), Vector2i(60 - 6, 60 - 6))
		strip.blit_rect(bg, Rect2i(0, 0, 150, 150), Vector2i(i * 150, 0))
	strip.save_png(out_dir.path_join("b2_timer_cursor_frames.png"))
	# The whole board with the cursor drawn where the pointer is.
	var full := img.duplicate() as Image
	full.convert(Image.FORMAT_RGBA8)
	var c0 := CursorSkin.texture(CursorSkin.frame_art(&"wait", 2), 36).get_image()
	c0.convert(Image.FORMAT_RGBA8)
	full.blend_rect(c0, Rect2i(Vector2i.ZERO, c0.get_size()), at)
	full.save_png(out_dir.path_join("b2_timer_cursor_board.png"))
	print("SHOT b2_timer_cursor_frames / b2_timer_cursor_board")


func _transform_step() -> void:
	# Back to my turn with AP, then cast Obsessive Gratification into a free Power zone.
	var guard := 0
	while m.active != a and guard < 8:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	m.players[a]["ap"] = 8
	host.broadcast()
	await _wait(0.6)
	gs.skip_effects()
	await _wait(0.4)
	var u := _new(a, OBSESSIVE, "hand")
	host.broadcast()
	await _wait(0.4)
	gs.skip_effects()
	host.handle(a, {"t": "cast", "uid": u})
	guard = 0
	while not m.pending.is_empty() and guard < 10:
		var pd: Dictionary = m.pending
		var pick := 0
		var opts: Array = pd.get("options", [])
		for i in opts.size():
			if String(opts[i].get("label", "")) in ["Skip", "No", "Decline", "Don't activate"]:
				pick = i
		host.handle(int(pd["player"]), {"t": "choose", "id": pd["id"], "indices": [pick] if not opts.is_empty() else []})
		guard += 1
	print("TRANSFORM card now %d zone %s" % [int(m.cards[u]["id"]), String(m.cards[u]["zone"])])
	var arts := func() -> bool:
		return gs.find_children("*", "", true, false).any(func(n): return n is FxTransform.Art)
	await _wait_for(arts, 8.0)
	print("TRANSFORM art showing %s" % arts.call())
	await _wait(0.75)
	await _save("b2_transform_spell_charge")
	await _wait(0.55)
	await _save("b2_transform_spell_burst")
	await _wait(1.6)
	await _save("b2_transform_spell_after")


func _keyev(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	return e
