extends SceneTree
## Dev-only windowed evidence of the owner's collection feedback of 9 Dec 2026, batch 4, through the real Main scene:
## the quicker Decks <-> Cards fade (a frame timeline and mid-fade frames), the card list's filter row (Sort at the
## left, Clear filters where Sort was: at rest, with a filter and a search, after Clear), the Filters popup without
## Clear, a filter icon's name shown at once on hover, and the deck builder's row. Run NOT headless:
##   godot --path legion -s res://src/dev/collection_batch4_shots.gd -- <absolute output dir> --batch4-shots --no-steam
## Prints CHECK and FADE lines (stderr); development save folder only. Launch it through the focus-safe wrapper
## (godot_bg.sh): every capture renders its frame explicitly, so a covered window still captures.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://collection_batch4"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	PlayerProgress.persist = false
	create_timer(240.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


## One drawn frame: the next process frame, rendered explicitly. The run is launched unfocused (godot_bg.sh) and its
## window may be fully covered, and Godot does not draw a covered window on its own.
func _drawn() -> void:
	await process_frame
	RenderingServer.force_draw(false)


func _shot(file: String) -> void:
	await _frames(2)
	await _drawn()
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	printerr("SHOT ", file)


## Saves `r` (global px) of the frame scaled 2x.
func _zoom(file: String, r: Rect2) -> void:
	await _drawn()
	var img := root.get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * 2, rr.size.y * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(file))
	printerr("ZOOM ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	printerr("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.05)
		t += 0.05
	return cond.call()


func _move_mouse(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev)


## Runs `start` (which begins a transition) and records the fade rect's alpha every frame until it ends; keeps the
## frames nearest 50% on the way out, fully black, and nearest 50% on the way back in. Prints the timeline.
func _record_fade(tag: String, start: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	start.call()
	var line := []
	var best_out := [2.0, null, 0.0]
	var best_in := [2.0, null, 0.0]
	var black_img: Image = null
	var black_t := 0.0
	var went_black := false
	var frames := 0
	while main._fader.busy and frames < 400:
		await _drawn()
		frames += 1
		var r := main.get_node_or_null("ScreenFade") as ColorRect
		var a := r.color.a if r != null else -1.0
		var t := (Time.get_ticks_usec() - t0) / 1000000.0
		line.append("%.3f:%.2f" % [t, a])
		if a < 0.0:
			continue
		if a >= 0.999:
			went_black = true
			if black_img == null:
				black_img = root.get_texture().get_image()
				black_t = t
			continue
		var d := absf(a - 0.5)
		var slot: Array = best_in if went_black else best_out
		if d < float(slot[0]):
			slot[0] = d
			slot[1] = root.get_texture().get_image()
			slot[2] = t
	var total := (Time.get_ticks_usec() - t0) / 1000000.0
	printerr("FADE %s total %.3f s, %d frames: %s" % [tag, total, frames, " ".join(line)])
	if best_out[1] != null:
		(best_out[1] as Image).save_png(out_dir.path_join("%s_a_fading_out_t%03d.png" % [tag, int(float(best_out[2]) * 1000)]))
	if black_img != null:
		black_img.save_png(out_dir.path_join("%s_b_black_t%03d.png" % [tag, int(black_t * 1000)]))
	if best_in[1] != null:
		(best_in[1] as Image).save_png(out_dir.path_join("%s_c_fading_in_t%03d.png" % [tag, int(float(best_in[2]) * 1000)]))
	_check("%s: quick fade ends within 0.75 s" % tag, total < 0.75, "%.3f s" % total)


func run() -> void:
	printerr("STEP run")
	Sfx._muted = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	printerr("STEP main added")
	await _frames(8)
	printerr("STEP frames")
	main._show_menu()
	await _wait(1.0)
	printerr("STEP menu shown")
	await _drawn()
	printerr("STEP first draw")
	# ---- the menu -> Decks, Decks -> Cards, Cards -> Decks fades (timelines and mid-fade frames)
	await _record_fade("f1_menu_to_decks", func(): (main.menu as MainMenu).decks_requested.emit())
	# The Decks page warms the card art on worker threads ART_WARM_DELAY after it opens (batch 4).
	var w0 := Time.get_ticks_msec()
	await _until(func(): return CollectionUi.warm_art_counts().x > 0 and CollectionUi.warm_art_counts().y == 0, 4.0)
	printerr("WARM art held %s after %d ms on the Decks page" % [CollectionUi.warm_art_counts(), Time.get_ticks_msec() - w0])
	await _wait(0.2)
	await _record_fade("f2_decks_to_cards", func(): (main.menu as DeckListScreen).collection_requested.emit())
	await _wait(0.8)
	await _record_fade("f3_cards_to_decks", func(): (main.menu as CardListScreen).decks_requested.emit())
	await _wait(0.8)
	await _record_fade("f4_decks_to_cards_again", func(): (main.menu as DeckListScreen).collection_requested.emit())
	await _wait(1.0)
	var s: CardListScreen = main.menu
	var b := s.browser
	var row_rect := func() -> Rect2: return b._search_row.get_global_rect().grow_individual(16, 14, 16, 14)
	# ---- the filter row at rest
	_move_mouse(Vector2(800, 600))
	await _wait(0.4)
	await _shot("t01_card_list_row_at_rest.png")
	await _zoom("t01z_row_at_rest_zoom.png", Rect2(0, 80, 800, 80))
	var names: Array = b._search_row.get_children().map(func(c): return String(c.name))
	_check("row order Search, Filters, Clear (Sort apart, at the right)", names == ["Search", "FilterMenu", "ClearFilters"], names)
	_check("Search starts at the cards' left edge (x 48)", absf(b.search.get_global_rect().position.x - CollectionUi.LEFT) < 1.0, b.search.get_global_rect())
	var line_r := (b.find_child("FilterLine", true, false) as Control).get_global_rect()
	_check("Sort ends at the row's right edge", absf(b.sort_opt.get_global_rect().end.x - line_r.end.x) < 1.0, [b.sort_opt.get_global_rect(), line_r])
	_check("Clear dimmed at rest", b.clear_button.disabled, b.clear_button.live_t)
	var heights := {}
	for c in b._search_row.get_children():
		heights[String(c.name)] = [(c as Control).get_global_rect().position.y, (c as Control).size.y]
	printerr("ROW geometry: ", heights, " row ", row_rect.call())
	# ---- a filter and a search in use
	b.set_filter("type", ["Fire"])
	b.set_query("dragon")
	await _wait(0.5)
	_check("Clear live with a filter and a search", not b.clear_button.disabled)
	await _shot("t02_card_list_filter_and_search.png")
	await _zoom("t02z_row_filter_and_search_zoom.png", Rect2(0, 80, 800, 80))
	# Hovering Clear: the live hover look.
	_move_mouse(b.clear_button.get_global_rect().get_center())
	await _wait(0.4)
	await _zoom("t02h_row_clear_hovered_zoom.png", Rect2(0, 80, 800, 80))
	# ---- Clear
	b.clear_button.pressed.emit()
	_move_mouse(Vector2(800, 600))
	await _wait(0.5)
	_check("after Clear: search empty, no filter, Clear dimmed", b.search.text == "" and b.active_filter_count() == 0 and b.clear_button.disabled,
		[b.search.text, b.active_filter_count()])
	await _shot("t03_card_list_after_clear.png")
	await _zoom("t03z_row_after_clear_zoom.png", Rect2(0, 80, 800, 80))
	# ---- Sort (design review m24): the order in use in the row's face, after the sort glyph; hovered
	b.sort_opt.select(2)
	b.sort_opt.item_selected.emit(2)
	await _wait(0.3)
	_check("Sort shows the order in use", b.sort_opt.text == "Cost", b.sort_opt.text)
	await _zoom("t03s_row_sort_cost_zoom.png", Rect2(0, 80, 800, 80))
	_move_mouse(b.sort_opt.get_global_rect().get_center())
	await _wait(0.3)
	await _zoom("t03h_row_sort_hovered_zoom.png", Rect2(0, 80, 800, 80))
	b.sort_opt.select(0)
	b.sort_opt.item_selected.emit(0)
	_move_mouse(Vector2(800, 600))
	await _wait(0.3)
	# ---- the Filters popup (no Clear) and an icon's name at once on hover
	b.set_filters_open(true)
	await _wait(0.5)
	_check("popup holds no button but the icons", b.filter_menu.popover.content.find_children("*", "BaseButton", true, false)
		.filter(func(c): return not c is CardFilterMenu.FilterToggle).is_empty())
	await _shot("t04_filters_popup_without_clear.png")
	var fire: Control = b.filter_menu.type_chips["Fire"]
	_move_mouse(fire.get_global_rect().get_center())
	await _frames(1)
	_check("icon tip up on the first frame of the hover", b.filter_menu.shown_tip() == "Fire", b.filter_menu.shown_tip())
	_check("Fire tip above its icon, over the Filters button", b.filter_menu.popover.tip.get_global_rect().end.y < fire.get_global_rect().position.y
		and b.filter_menu.popover.tip.get_global_rect().intersects(b.filter_menu.get_global_rect()))
	await _shot("t05_filter_icon_tip_fire_at_once.png")
	var panel: Rect2 = b.filter_menu.popover.panel.get_global_rect()
	await _zoom("t05z_filter_icon_tip_zoom.png", Rect2(panel.position - Vector2(10, 50), Vector2(panel.size.x + 20, 160)))
	var dragon: Control = b.filter_menu.race_toggles["Dragon"]
	_move_mouse(dragon.get_global_rect().get_center())
	await _frames(1)
	_check("moving to the next icon renames the tip at once", b.filter_menu.shown_tip() == "Dragon", b.filter_menu.shown_tip())
	await _wait(0.9)   # past the engine's 0.5 s tooltip delay: no second (engine) tooltip appears
	await _shot("t06_filter_icon_tip_dragon_after_0_9s.png")
	await _zoom("t06z_filter_icon_tip_dragon_zoom.png", Rect2(panel.position - Vector2(10, 50), Vector2(panel.size.x + 20, 220)))
	var cost: Control = b.filter_menu.cost_chips[5]
	_move_mouse(cost.get_global_rect().get_center())
	await _frames(1)
	await _zoom("t07z_filter_icon_tip_fusion_zoom.png", Rect2(panel.position - Vector2(10, 120), Vector2(panel.size.x + 20, panel.size.y + 140)))
	# Every tip above its icon, centred, 6 px clear (design review of batch 4, round 2), the top row's over the toolbar.
	var tip_y := {}
	for t in ["Water", "Lightning", "Physical"]:
		var c: Control = b.filter_menu.type_chips[t]
		_move_mouse(c.get_global_rect().get_center())
		await _frames(1)
		var tr: Rect2 = b.filter_menu.popover.tip.get_global_rect()
		var ir := c.get_global_rect()
		tip_y[t] = ir.position.y - tr.end.y
		_check("%s tip above its icon, centred, 6 px gap" % t, absf(ir.position.y - tr.end.y - 6.0) <= 1.0
			and absf(tr.get_center().x - ir.get_center().x) <= 1.0, [tr, ir])
		await _zoom("t05%s_tip_%s_zoom.png" % [String(t).substr(0, 1).to_lower(), String(t).to_lower()], Rect2(panel.position - Vector2(10, 80), Vector2(panel.size.x + 20, 190)))
	printerr("TIPS top row gaps: ", tip_y)
	# The Basic Units toggle (first category glyph): greyed while Basic Units are hidden (owner D1), lit in full colour.
	_move_mouse(Vector2(1300, 800))
	await _wait(0.3)
	await _zoom("t07a_category_row_basic_greyed_default_zoom.png", Rect2(panel.position + Vector2(0, panel.size.y * 0.5 - 40), Vector2(panel.size.x, 90)))
	b.filter_menu.category_toggles["basic_unit"].button_pressed = true
	await _wait(0.4)
	_check("Basic lit lists the Basic Units too", b.filter_values("category").has("basic_unit"))
	await _zoom("t07b_category_row_basic_lit_zoom.png", Rect2(panel.position + Vector2(0, panel.size.y * 0.5 - 40), Vector2(panel.size.x, 90)))
	b.filter_menu.category_toggles["basic_unit"].button_pressed = false
	await _wait(0.3)
	b.set_filters_open(false)
	_move_mouse(Vector2(800, 600))
	await _wait(0.4)
	_check("closing the popup hides the tip", b.filter_menu.shown_tip() == "")
	# ---- the deck builder's row (no Sort): Search, Filters, Clear
	await _record_fade("f5_cards_to_builder", func(): main._go(func(): main._open_deck_builder("", [], "new"), true))
	await _wait(1.0)
	var db: DeckBuilder = main.menu
	var bb := db.browser
	names = bb._search_row.get_children().map(func(c): return String(c.name))
	_check("deck builder row Search, Filters, Clear", names == ["Search", "FilterMenu", "ClearFilters"], names)
	await _shot("t08_deck_builder_row_at_rest.png")
	await _zoom("t08z_deck_builder_row_at_rest_zoom.png", Rect2(0, 80, 800, 80))
	bb.set_filter("race", ["Mage"])
	bb.set_query("water")
	await _wait(0.5)
	await _shot("t09_deck_builder_row_filter_and_search.png")
	await _zoom("t09z_deck_builder_row_filter_and_search_zoom.png", Rect2(0, 80, 800, 80))
	bb.clear_button.pressed.emit()
	await _wait(0.4)
	_check("deck builder Clear empties the search", bb.search.text == "" and bb.active_filter_count() == 0)
	# ---- the Add a card reward's row width (the same browser, Sort on, ~760 px column)
	var host := Control.new()
	host.position = Vector2(420, 120)
	host.size = Vector2(760, 700)
	root.add_child(host)
	var rb := CardBrowser.new(true)
	rb.pool = CardDB.collectible().slice(0, 24).map(func(d): return int(d["id"]))
	rb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(rb)
	await _wait(0.4)
	var last: Control = rb.clear_button
	_check("Add a card row fits on one line", absf(last.get_global_rect().position.y - rb.sort_opt.get_global_rect().position.y) < 1.0
		and last.get_global_rect().end.x <= host.get_global_rect().end.x, [last.get_global_rect(), host.get_global_rect()])
	host.queue_free()
	var failed := checks.filter(func(c): return not c[1])
	printerr("CHECKS %d/%d passed" % [checks.size() - failed.size(), checks.size()])
	quit()
