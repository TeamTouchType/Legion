extends SceneTree
## Dev-only windowed evidence of the owner's collection and decks feedback of 10 Dec 2026 (batch b, group D3) through
## the real Main scene: the search / filters / sort row centred in its band on the Decks page, the card list and the
## deck builder; the sort boxes alike with "Default"; the deck preview pane's spacing; the undo toast; the new Dark and
## Power icons. Run NOT headless, through the focus-safe wrapper (godot_bg.sh):
##   godot --path legion -s res://src/dev/d3_1210b_shots.gd -- <absolute output dir> --no-steam
## Prints CHECK lines (stderr); development save folder only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://d3_1210b"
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


func _drawn() -> void:
	await process_frame
	RenderingServer.force_draw(false)


func _shot(file: String) -> void:
	await _frames(2)
	await _drawn()
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	printerr("SHOT ", file)


## Saves `r` (canvas px) of the frame at the window's own resolution (the window is stretched, often ~2x).
func _zoom(file: String, r: Rect2) -> void:
	await _drawn()
	var img := root.get_texture().get_image()
	var k := float(img.get_width()) / root.get_visible_rect().size.x
	var rr := Rect2i(Rect2(r.position * k, r.size * k)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.save_png(out_dir.path_join(file))
	printerr("ZOOM ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	printerr("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _move_mouse(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev, true)   # canvas coordinates (the window is stretched)


func _go(f: Callable) -> void:
	f.call()
	await _wait(1.2)


func run() -> void:
	Sfx._muted = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	main._show_menu()
	await _wait(1.0)
	_move_mouse(Vector2(800, 990))
	# ---- the Decks page: the row centred (#40), the Sort box (#44), the preview pane (#45, #46)
	await _go(func(): main._show_decks())
	var dl: DeckListScreen = main.menu
	_row_checks("decks", dl.search, dl.find_child("DeckArea", true, false))
	_check("decks: the Sort box carries the sort glyph", dl.sort_select.find_child("SortGlyph", false, false) != null)
	await _shot("decks_page_2026_12_10b.png")
	await _zoom("decks_row_zoom_2026_12_10b.png", Rect2(0, 60, 1600, 130))
	await _zoom("decks_preview_pane_2026_12_10b.png", Rect2(1160, 80, 420, 900))
	var top := DeckFacts.showcase(dl.panel.deck["cards"], 3)
	printerr("PREVIEW %s -> %s" % [dl.panel.deck["name"], top.map(func(i): var d := CardDB.get_def(int(i)); return "%s %s/%s" % [d["name"], d["atk"], d["def"]])])
	# The Structure tab scrolled: the tiles meet the clip edge FILTER_GAP under the row.
	dl.set_tab("structure")
	await _wait(0.4)
	await _shot("decks_structure_2026_12_10b.png")
	var area := dl.find_child("DeckArea", true, false) as ScrollArea
	area.scroll.scroll_vertical = 150
	await _wait(0.5)
	await _shot("decks_structure_scrolled_2026_12_10b.png")
	for d in dl.shown_decks():
		if (d["cards"] as Array).any(func(i): return String(CardDB.get_def(int(i)).get("category", "")) == "power"):
			dl.select_deck(d)
			break
	await _wait(0.5)
	await _zoom("icons_power_in_deck_charts_2026_12_10b.png", Rect2(1160, 80, 420, 900))
	# The sort menu open.
	dl.sort_select.show_popup()
	await _wait(0.4)
	await _shot("decks_sort_open_2026_12_10b.png")
	dl.sort_select.get_popup().hide()
	# ---- the card list
	await _go(func(): main._show_card_list())
	var cl: CardListScreen = main.menu
	var b := cl.browser
	_row_checks("cards", b.search, b.scroll)
	_check("cards: the default sort reads Default", b.sort_opt.text == "Default", b.sort_opt.text)
	await _shot("cards_page_2026_12_10b.png")
	await _zoom("cards_row_zoom_2026_12_10b.png", Rect2(0, 60, 1600, 130))
	b.scroll.scroll_vertical = 230
	await _wait(0.5)
	await _shot("cards_scrolled_2026_12_10b.png")
	await _zoom("cards_scrolled_row_zoom_2026_12_10b.png", Rect2(0, 60, 1600, 160))
	b.scroll.scroll_vertical = 0
	b.sort_opt.show_popup()
	await _wait(0.4)
	await _shot("cards_sort_open_2026_12_10b.png")
	b.sort_opt.get_popup().hide()
	await _wait(0.2)
	# ---- the new Dark and Power icons: the Filters popup, then Dark cards and Power cards
	b.set_filters_open(true)
	await _wait(0.5)
	var panel: Rect2 = b.filter_menu.popover.panel.get_global_rect()
	await _shot("icons_filter_menu_2026_12_10b.png")
	await _zoom("icons_filter_menu_zoom_2026_12_10b.png", panel.grow(8))
	b.set_filters_open(false)
	await _wait(0.3)
	b.set_filter("type", ["Dark"])
	await _wait(0.5)
	await _shot("icons_dark_cards_2026_12_10b.png")
	await _zoom("icons_dark_card_zoom_2026_12_10b.png", Rect2(40, 150, 560, 420))
	b.set_filter("type", CardDB.ELEMENTS.duplicate())
	b.set_filter("category", ["power"])
	await _wait(0.5)
	await _shot("icons_power_cards_2026_12_10b.png")
	await _zoom("icons_power_card_zoom_2026_12_10b.png", Rect2(40, 150, 560, 420))
	# The Card Details of a Power card (its category chip) and of a Dark unit (its type chip).
	cl.inspect_card(int(b.visible_ids()[1]))
	await _wait(0.8)
	await _shot("icons_power_details_2026_12_10b.png")
	CardInspector.close_all()
	await _wait(0.4)
	b.clear_filters()
	b.set_filter("type", ["Dark"])
	await _wait(0.4)
	cl.inspect_card(int(b.visible_ids()[1]))
	await _wait(0.8)
	await _shot("icons_dark_details_2026_12_10b.png")
	CardInspector.close_all()
	await _wait(0.4)
	b.clear_filters()
	# ---- the deck builder: the row, then the undo toast (#47) held while hovered (#48)
	await _go(func(): main._open_deck_builder("", [], "new"))
	var db: DeckBuilder = main.menu
	_row_checks("builder", db.browser.search, db.browser.scroll)
	await _shot("builder_page_2026_12_10b.png")
	await _zoom("builder_row_zoom_2026_12_10b.png", Rect2(0, 60, 1600, 130))
	db.browser.scroll.scroll_vertical = 230
	await _wait(0.5)
	await _shot("builder_scrolled_2026_12_10b.png")
	db.browser.scroll.scroll_vertical = 0
	var id := int(db.browser.visible_ids()[0])
	db.add_card(id, 2)
	db._select(id)
	db.ui_remove()
	await _wait(0.4)
	var t := db.undo_toast
	await _shot("undo_toast_2026_12_10b.png")
	await _zoom("undo_toast_zoom_2026_12_10b.png", t.get_global_rect().grow(16))
	# Onto the toast's name first, then onto its Undo button: does the toast itself see the pointer leave (the old
	# hover flag followed the toast's own mouse_entered / mouse_exited)?
	var exits := [0]
	t.mouse_exited.connect(func(): exits[0] += 1)
	_move_mouse(t.get_global_rect().position + Vector2(40, 26))
	await _wait(0.2)
	_move_mouse(t.undo_button().get_global_rect().get_center())
	await _wait(0.3)
	printerr("TOAST mouse_exited on moving onto Undo: %d" % exits[0])
	var hov := root.gui_get_hovered_control()
	printerr("HOVERED ", hov, " ", hov.get_path() if hov != null else "", " mouse ", root.get_mouse_position(), " toast ", t.get_global_rect(), " hovered() ", t.hovered())
	await _wait(DeckUndoToast.LIFE_S + 1.2)
	_check("toast still up after LIFE_S + 1.5 s hovered", t.visible and t.modulate.a > 0.99, [t.visible, t.modulate.a, t.time_left()])
	await _zoom("undo_toast_hovered_after_6_5s_zoom_2026_12_10b.png", t.get_global_rect().grow(16))
	_move_mouse(Vector2(800, 600))
	await _wait(0.1)
	await _wait(t.time_left() + 0.6)
	_check("toast gone after the pointer left", not t.visible, [t.visible, t.time_left()])
	var failed := checks.filter(func(c): return not c[1])
	printerr("CHECKS %d/%d passed" % [checks.size() - failed.size(), checks.size()])
	quit()


## The row's gaps over (from the top bar) and under (to the list's clip edge) are equal.
func _row_checks(tag: String, row: Control, clip: Control) -> void:
	var r := row.get_global_rect()
	var over := r.position.y - GiltTopBar.H
	var under := clip.get_global_rect().position.y - r.end.y
	_check("%s: row centred (over %.1f, under %.1f)" % [tag, over, under], absf(over - under) < 1.0)
