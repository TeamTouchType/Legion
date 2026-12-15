extends Node
## Development-only driver behind src/dev/e1214_series_end_shots.gd (owner feedback of 14 Dec 2026, group E): a real
## bot series (Main._start_bot: the LocalHost, the BotPlayer, the GameScreen), drafted, played into game 1 and conceded
## by the bot, then:
##   - the series page's top bar during the draft (its ringed tools, #19 at the root);
##   - the post-game gem screen and its round menu button zoomed (#19);
##   - the series result over the field with its buttons (#18): Main menu and Save deck alike, Try again under them;
##   - the pointer over the close button (#17), the OS cursor composited at the pointer from the control's cursor shape;
##   - the final board after a real click on the close button (#17);
##   - the Versus Bot page after Try again, with the series' choices (#18), and its top bar's menu button zoomed.

const SUFFIX := "_2026_12_14"

var main: Node
var out_dir := ""
var host: LocalHost
var gs: GameScreen


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	GameScreen._coin_shown.clear()
	main.options.choose_bot_deck = false
	main.opts["best_of"] = 1
	main.opts["deck_mode"] = "draft"
	main._start_bot(main.opts.duplicate(true))
	await _wait_for(func(): return main.screen != null and main.local_host != null, 5.0)
	host = main.local_host
	gs = main.screen
	await _wait(1.2)
	# The draft page's top bar (#19: the ringed tools and menu button, round).
	await _save("series_page_top_bar_round" + SUFFIX)
	await _zoom("series_page_top_bar_round_zoom" + SUFFIX, Rect2(1180, 0, 420, 72), 3)
	# The player's draft, made by the bot's drafter for seat 0 (a real draft through the host's commands).
	var drafter := BotDrafter.new(0)
	for i in 200:
		if String(gs.view.get("stage", "")) != "decks":
			break
		var cmd := drafter.series_command(host.series)
		if cmd.is_empty():
			await _frames(2)
			continue
		host.handle(0, cmd)
		await _frames(1)
	await _wait_for(func(): return String(gs.view.get("stage", "")) == "game", 20.0)
	print("STAGE ", gs.view.get("stage"))
	await _wait(2.5)
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	await _wait_for(func(): return not gs.coin_playing(), 8.0)
	await _wait(1.0)
	# The bot concedes the series.
	host.handle(1, {"t": "concede_series"})
	await _wait_for(func(): return gs.overlays.post_game != null and is_instance_valid(gs.overlays.post_game), 20.0)
	var pg := gs.overlays.post_game
	await _wait_for(func(): return pg.state == PostGameScreen.State.READY, 10.0)
	await _wait(1.6)
	await _save("post_game_menu_button_round" + SUFFIX)
	await _zoom("post_game_menu_button_round_zoom" + SUFFIX, _srect(pg.find_child("Balance", true, false) as Control, 14), 4)
	pg.claim()
	var t0 := Time.get_ticks_msec()
	await _wait(1.2)
	await _save("post_game_gems_landing_mid" + SUFFIX)
	await _wait_for(func(): return not is_instance_valid(pg) or pg.state != PostGameScreen.State.CLAIMING, 10.0)
	print("LANDED %d gems in %.2f s (cap %.1f)" % [pg._fly_n if is_instance_valid(pg) else -1, (Time.get_ticks_msec() - t0) / 1000.0, PostGameScreen.LANDING_MAX_S])
	await _wait_for(func(): return not is_instance_valid(gs.overlays.post_game), 20.0)
	await _wait_for(func(): return gs.overlays.results_open() and gs.overlays.overlay.modulate.a > 0.99, 5.0)
	await _wait(0.6)
	var ov := gs.overlays.overlay
	print("RESULT save ", ov.modal_panel.find_child("SaveDeck", true, false) != null, " again ",
		ov.modal_panel.find_child("TryAgain", true, false) != null)
	await _hover_at(Vector2(700, 40))
	await _save("series_end_buttons" + SUFFIX)
	await _zoom("series_end_buttons_zoom" + SUFFIX, _srect(ov.modal_panel, 16), 1)
	# The pointer over the close button.
	var at := ov.close_button.get_global_rect().get_center()
	await _hover_at(at)
	await _wait(0.3)
	var hov := get_viewport().gui_get_hovered_control()
	var shape := hov.get_cursor_shape(hov.get_global_transform().affine_inverse() * at) if hov != null else Control.CURSOR_ARROW
	print("HOVER ", hov, " shape ", shape)
	await _save_with_cursor("series_end_close_hover", CursorSkin.art_for(shape, &""), at)
	# A real click through the viewport.
	await _click(at)
	await _wait(0.8)
	print("CLOSED overlay ", ov.visible, " closed ", gs.overlays.results_closed)
	await _hover_at(Vector2(640, 420))
	await _save("series_end_after_close" + SUFFIX)
	# Back through the menu's Results, then Try again.
	gs.menu.toggle()
	await _wait(0.4)
	gs.menu.item("results").pressed.emit()
	await _wait(0.8)
	var again := ov.modal_panel.find_child("TryAgain", true, false) as Control
	await _hover_at(again.get_global_rect().get_center())
	await _wait(0.3)
	await _save_with_cursor("series_end_try_again_hover", &"pointer", again.get_global_rect().get_center())
	await _click(again.get_global_rect().get_center())
	await _wait_for(func(): return main.menu is MainMenu and not main._fader.busy, 6.0)
	await _wait(1.2)
	print("MENU page ", (main.menu as MainMenu).page, " deck ", main.opts.get("deck_mode"), " bo ", main.opts.get("best_of"))
	await _hover_at(Vector2(1300, 600))
	await _save("series_end_try_again_bot_lobby" + SUFFIX)
	await _zoom("main_menu_top_bar_round_zoom" + SUFFIX, Rect2(1400, 0, 200, 90), 4)
	_finish()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _wait_for(cond: Callable, limit: float) -> void:
	var until := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < until and not bool(cond.call()):
		await get_tree().process_frame


func _hover_at(pos: Vector2) -> void:
	for i in 3:
		var ev := InputEventMouseMotion.new()
		ev.position = pos + Vector2(i, 0) - Vector2(2, 0)
		ev.global_position = ev.position
		ev.relative = Vector2(1, 0)
		get_viewport().push_input(ev, true)
		await _frames(1)


func _click(at: Vector2) -> void:
	await _hover_at(at)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await _frames(1)


func _srect(c: Control, pad: float) -> Rect2:
	return c.get_global_rect().grow(pad)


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


## Saves the frame with cursor art `key` drawn at window point `at` (its hotspot there): the OS cursor is not in a frame
## grab. Also a 2x zoom around it.
func _save_with_cursor(n: String, key: StringName, at: Vector2) -> void:
	await _frames(2)
	await _drawn()
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var px := 32
	var tex := CursorSkin.texture(key, px)
	if tex != null:
		var ci := tex.get_image()
		ci.convert(Image.FORMAT_RGBA8)
		var hot := CursorSkin.hotspot_px(CursorSkin.hotspot_units(key), px)
		img.blend_rect(ci, Rect2i(Vector2i.ZERO, ci.get_size()), Vector2i(at) - hot)
	img.save_png(out_dir.path_join(n + SUFFIX + ".png"))
	var z := img.get_region(Rect2i(Vector2i(at) - Vector2i(200, 90), Vector2i(400, 180)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	z.resize(z.get_width() * 2, z.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	z.save_png(out_dir.path_join(n + "_zoom" + SUFFIX + ".png"))
	print("SHOT ", n, " cursor ", key)


func _finish() -> void:
	print("DONE")
	get_tree().quit()
