extends SceneTree
## Dev-only windowed evidence of the owner's later feedback of 8 Dec 2026 in the Collection: the Decks tab left of
## Cards, the card details without deck names, the deck list's bigger hover card. Run NOT headless:
##   godot --path legion -s res://src/dev/fb1208_collection_shots.gd -- <absolute output dir>

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1208_collection"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(240.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("  image size ", img.get_size())
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)


## Saves `r` (global px) of the frame scaled 2x.
func _zoom(file: String, r: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * 2, rr.size.y * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(file))
	print("ZOOM ", file)


func _basics_shown(b: CardBrowser) -> int:
	var n := 0
	for id in b.visible_ids():
		if String(CardDB.get_def(int(id)).get("category", "")) == CardBrowser.BASIC_CATEGORY:
			n += 1
	return n


func run() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	root.gui_disable_input = true
	PlayerProgress.persist = false
	Sfx._muted = true
	DeckStore.save_deck("Zz Evidence Deck", [102, 102, 20, 88])
	# `-- <dir> builder` runs only the deck builder step (a long windowed run can be paused by macOS when covered).
	var only_builder := OS.get_cmdline_user_args().size() > 1 and String(OS.get_cmdline_user_args()[1]) == "builder"
	if only_builder:
		await _builder_step()
		quit()
		return
	# The card list: Decks tab left of Cards; a card held by a saved deck: its details name no deck.
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.6)
	await _shot("l01_card_list_tabs_decks_then_cards.png")
	await _zoom("l01z_top_bar_tabs_zoom.png", Rect2(500, 0, 600, 80))
	var ins := s.inspect_card(102)
	await _wait(1.2)
	print("L02 pips suffix '%s'" % ins.pips().suffix)
	await _shot("l02_card_details_no_deck_names.png")
	CardInspector.close_all()
	await _wait(0.5)
	s.queue_free()
	await _frames(3)
	await _builder_step()
	DeckStore.delete_deck("Zz Evidence Deck")
	quit()


## The deck builder: the card list five across, scrolling; a deck row's floating card, bigger.
func _builder_step() -> void:
	var t0 := Time.get_ticks_msec()
	var db := DeckBuilder.new()
	root.add_child(db)
	await _frames(6)
	db.start_copy("Evidence", [102, 102, 20, 88, 1, 1, 1])
	await _wait(0.8)
	var g: DeckCardGrid = db._grid
	if g != null and not g.tiles_by_id.is_empty():
		var t = (g.tiles_by_id[g.tiles_by_id.keys()[0]] as Array)[0]
		g.show_preview(t)
		await _wait(0.5)
	print("L03 builder ready after %d ms, columns %d, card %s, panel %s, deck tile %s" % [Time.get_ticks_msec() - t0, db.browser.columns(), db.browser.card_size(), (db.find_child("DeckPanel", true, false) as Control).size, db._grid.tile_size])
	await _shot("l03_deck_builder_list_left_wide_deck_panel.png")
