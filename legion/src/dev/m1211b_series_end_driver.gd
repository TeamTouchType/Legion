extends "res://src/dev/fb1210_match_driver.gd"
## Development-only driver behind src/dev/m1211b_series_end_shots.gd (owner feedback of 11 Dec 2026, group M): a best-of-3
## series won 2-0 whose last game ends on a full board (the 10 Dec board of fb1210_match_driver), then the series result
## with its round close button, the final board after closing it (read-only: no glows, no action row; a card's details and
## the log readable), the game menu after the series (Results, Settings, Main menu, Quit: none red) and the result
## reopened from Results. Not a paying mode (no gem screen) and the scratch profile of the shots script.

const SUFFIX := "_2026_12_11b"


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	GameScreen._coin_shown.clear()
	main._clear_screens()
	await _frames(2)
	main._sessions._start_local_host({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"],
		"mode": ""})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	# Game 1: the player wins at once; on to game 2.
	host.series.award_game(0, "shots")
	host.broadcast()
	await _wait_for(func(): return not gs.fx.game_end_hold, 15.0)
	for p in 2:
		host.handle(p, {"t": "reward_finish"})
	host.handle(host.series.last_loser, {"t": "first_player", "who": 0})
	host.handle(0, {"t": "start_duel"})
	host.handle(1, {"t": "start_duel"})
	await _wait(1.0)
	m = host.series.game
	_stage10()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	# The last game ends: the bot concedes, the series is won 2-0.
	host.handle(1, {"t": "concede_series"})
	await _wait_for(func(): return host.series.stage == Series.STAGE_OVER and not gs.fx.game_end_hold, 20.0)
	await _wait(1.6)
	print("STAGE ", gs.view.get("stage"), " overlay ", gs.overlays.overlay.visible, " close ", gs.overlays.overlay.close_button.visible)
	await _save("series_end_modal_close" + SUFFIX)
	var mp: Control = gs.overlays.overlay.modal_panel
	await _zoom("series_end_modal_close_zoom" + SUFFIX, _srect(mp, 16), 1)
	# Close it with its round x.
	gs.overlays.overlay.close_button.pressed.emit()
	await _wait(0.8)
	print("CLOSED overlay ", gs.overlays.overlay.visible, " locked ", gs.locked(), " ready ", gs.board.ready_uids.size(),
		" turn panel ", gs.sidebar.turn_panel.visible, " controls ", gs.board.controls.visible)
	gs.sidebar.tabs.show_tab(SideTabs.LOG, true)
	await _hover_at(Vector2(800, 990))
	await _wait(0.4)
	await _save("series_end_board_after_close" + SUFFIX)
	# A card of mine selected: its details, no action row.
	gs.selection.select(uids["earth"])
	await _wait(0.4)
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
	await _wait(0.8)
	print("SELECTED row stack ", gs.action_row.stack != null and is_instance_valid(gs.action_row.stack) and (gs.action_row.stack as Control).visible)
	await _save("series_end_board_card_details" + SUFFIX)
	gs.selection.deselect()
	await _wait(0.3)
	# The pile browser.
	gs.inspect.open_pile("spent")
	await _wait(0.9)
	await _save("series_end_board_pile_browser" + SUFFIX)
	gs.inspect.close_all()
	await _wait(0.4)
	# The menu after the series.
	gs.menu.toggle()
	await _wait(0.6)
	await _save("series_end_menu" + SUFFIX)
	await _zoom("series_end_menu_zoom" + SUFFIX, _srect(gs.menu.game_menu, 20), 2)
	gs.menu.item("results").pressed.emit()
	await _wait(1.0)
	await _save("series_end_results_reopened" + SUFFIX)
	_finish()


## A drawn frame (macOS stops drawing a covered window: then one is drawn by hand), never a hang.
func _drawn() -> void:
	var drawn := [false]
	var on_draw := func(): drawn[0] = true
	RenderingServer.frame_post_draw.connect(on_draw, CONNECT_ONE_SHOT)
	var until := Time.get_ticks_msec() + 700
	while not drawn[0] and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if not drawn[0]:
		RenderingServer.frame_post_draw.disconnect(on_draw)
		RenderingServer.force_draw(false)


func _save(n: String) -> void:
	await _frames(2)
	await _drawn()
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _zoom(n: String, r: Rect2, k: int = 2) -> void:
	await _drawn()
	var img := get_viewport().get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * k, rr.size.y * k, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(n + ".png"))
	print("ZOOM ", n)
