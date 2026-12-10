extends SceneTree
## Dev-only windowed evidence of the game history page (owner, 10 Dec 2026 b, #13, group D4) through the real Main
## scene: the profile chooser with History above Statistics, the page reached from it with a seeded history (the
## HistoryFixtures records: a campaign selected, a duel series selected, a lost and an abandoned run, the filters, the
## full deck), and the empty page. Run NOT headless, through the focus-safe wrapper (godot_bg.sh):
##   godot --path legion -s res://src/dev/d4_history_shots.gd -- <absolute output dir> --no-steam
## Prints CHECK lines (stderr); development save folders and a test history file only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://d4_history"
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
	RunHistory.PATH = "user://dev_run_history_shots.json"
	PlayerProgress.persist = false
	create_timer(180.0).timeout.connect(func(): quit())   # never hang a shell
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


func _move_mouse(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev)


func run() -> void:
	Sfx._muted = true
	RunHistory.clear()
	for r in HistoryFixtures.sample():
		RunHistory.add(r)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	main._show_menu()
	await _wait(1.0)
	_move_mouse(Vector2(800, 990))
	# ---- the profile chooser: History above Statistics
	var pm: ProfileMenu = main.menu.open_profile_menu()
	await _wait(0.6)
	var hist := pm.row_for("history")
	var stats := pm.row_for("stats")
	_check("chooser: a History row", hist != null)
	_check("chooser: History sits right above Statistics", hist != null and stats != null and hist.get_index() + 1 == stats.get_index())
	_move_mouse(hist.get_global_rect().get_center())
	await _wait(0.4)
	await _shot("history_profile_menu_2026_12_10b.png")
	await _zoom("history_profile_menu_zoom_2026_12_10b.png", pm.panel.get_global_rect().grow(16))
	# ---- the page, from the chooser's History row
	pm.pick("history")
	await _wait(1.6)
	var hs := main.menu as HistoryScreen
	_check("History opens the history page", hs != null)
	if hs == null:
		quit()
		return
	_move_mouse(Vector2(1580, 990))
	await _wait(0.8)
	_check("page: seven records listed", hs.rows.size() == 7, hs.rows.size())
	_check("page: the newest (a campaign run) is selected", hs.selected == 0 and hs.detail != null and String(hs.detail.record["kind"]) == "campaign")
	await _shot("history_campaign_selected_2026_12_10b.png")
	await _zoom("history_campaign_detail_zoom_2026_12_10b.png", Rect2(548, 98, 1004, 852))
	await _zoom("history_list_zoom_2026_12_10b.png", Rect2(40, 90, 490, 870))
	# A row hovered (the warm wash).
	_move_mouse(hs.rows[2].get_global_rect().get_center())
	await _wait(0.4)
	await _zoom("history_row_hover_zoom_2026_12_10b.png", Rect2(40, 150, 490, 280))
	# ---- a duel series
	hs.select(1)
	await _wait(0.1)
	await _shot("history_crossfade_midway_2026_12_10b.png")
	await _wait(0.6)
	_move_mouse(Vector2(1580, 990))
	await _wait(0.3)
	_check("page: the duel series shows its three games", hs.detail.find_child("Games", true, false) != null and \
		hs.detail.find_child("Games", true, false).get_child_count() == 3)
	await _shot("history_duel_selected_2026_12_10b.png")
	await _zoom("history_duel_detail_zoom_2026_12_10b.png", Rect2(548, 98, 1004, 852))
	# ---- a lost and an abandoned run
	hs.select(2)
	await _wait(0.6)
	await _shot("history_campaign_defeat_2026_12_10b.png")
	hs.select(4)
	await _wait(0.6)
	await _shot("history_campaign_abandoned_2026_12_10b.png")
	# ---- the filters
	hs.set_filter("series")
	await _wait(0.8)
	_check("filter Duel series: three records", hs.rows.size() == 3, hs.rows.size())
	await _shot("history_filter_duel_series_2026_12_10b.png")
	hs.set_filter("campaign")
	await _wait(0.8)
	_check("filter Campaign: four records", hs.rows.size() == 4, hs.rows.size())
	await _shot("history_filter_campaign_2026_12_10b.png")
	# ---- the full deck
	hs.set_filter("all")
	await _wait(0.5)
	hs.select(0)
	await _wait(0.5)
	var m := hs.show_full_deck()
	await _wait(1.6)
	_check("View full deck opens the deck modal", m != null)
	await _shot("history_full_deck_2026_12_10b.png")
	if m != null:
		m.close()
	await _wait(0.5)
	# ---- the empty page
	RunHistory.clear()
	main._show_menu()
	await _wait(0.8)
	main.menu.profile_choice("history")
	await _wait(1.6)
	hs = main.menu as HistoryScreen
	_check("empty page: no rows, the empty state shown", hs != null and hs.rows.is_empty() and hs.empty_state.visible)
	await _shot("history_empty_2026_12_10b.png")
	RunHistory.clear()
	var fails := checks.filter(func(c): return not c[1]).size()
	printerr("DONE %d checks, %d failed" % [checks.size(), fails])
	quit()
