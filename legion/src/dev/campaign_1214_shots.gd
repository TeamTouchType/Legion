extends SceneTree
## Dev-only windowed evidence of the campaign feedback of 14 Dec 2026 (group F) through the real Main scene: a new run's
## empty deck modal with its Draft cards button (#6), the map's bar with the appendix book and the appendix open over
## the map (#27), an elite's intro waiting for the player once its line is complete (#9), and the run history's Path
## taken with a room's map card shown on hover (#30). Run NOT headless, through the focus-safe wrapper:
##   godot --path legion -s res://src/dev/campaign_1214_shots.gd -- <absolute output dir>
## Prints CHECK lines (stderr); development save folders and a test history file only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://campaign_1214"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	RunHistory.PATH = "user://dev_run_history_shots_1214.json"
	PlayerProgress.persist = false
	create_timer(240.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	printerr("SHOT ", file)
	return img


## Saves the region `r` of shot `img`, `k` times larger.
func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var sub := img.get_region(rr)
	sub.resize(int(rr.size.x * k), int(rr.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file))
	printerr("SHOT ", file)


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
	Input.warp_mouse(root.get_final_transform() * p)
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev, true)


func run() -> void:
	Sfx._muted = true
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	await _map()
	await _intro()
	await _history()
	CampaignRun.delete_save()
	var bad := checks.filter(func(c): return not c[1]).size()
	printerr("CAMPAIGN 1214 DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


func _map() -> void:
	main._new_campaign("WOODMAP1")
	await _until(func(): return main.menu is CampaignMapScreen and not main._fader.busy, 6.0)
	await _wait(0.8)
	var map: CampaignMapScreen = main.menu
	_move_mouse(Vector2(800, 990))
	# #6: the empty deck modal, its Draft cards button.
	var m := map.show_deck()
	await _wait(0.6)
	var b := m.find_child("DraftCards", true, false) as GiltButton
	_check("#6 the empty deck modal has Draft cards", b != null and b.kind == "primary")
	var img := await _shot("campaign_draft_cards_modal_2026_12_14.png")
	_zoom(img, Rect2(480, 290, 640, 420), 1.5, "campaign_draft_cards_modal_zoom_2026_12_14.png")
	_move_mouse(b.get_global_rect().get_center())
	await _wait(0.4)
	img = await _shot("campaign_draft_cards_hover_2026_12_14.png")
	_zoom(img, Rect2(480, 290, 640, 420), 1.5, "campaign_draft_cards_hover_zoom_2026_12_14.png")
	_move_mouse(Vector2(800, 990))
	m.close()
	await _wait(0.5)
	# #27: the bar's book and the appendix over the map.
	var book := map.find_child("AppendixButton", true, false) as Control
	_check("#27 the map's bar has the appendix book", book != null)
	img = await _shot("campaign_map_appendix_button_2026_12_14.png")
	_zoom(img, Rect2(1180, 0, 420, 80), 3.0, "campaign_map_appendix_button_zoom_2026_12_14.png")
	_move_mouse(book.get_global_rect().get_center())
	await _wait(1.2)
	img = await _shot("campaign_map_appendix_tooltip_2026_12_14.png")
	_zoom(img, Rect2(1180, 0, 420, 140), 3.0, "campaign_map_appendix_tooltip_zoom_2026_12_14.png")
	(book as BaseButton).pressed.emit()
	await _wait(0.7)
	_check("#27 the book opens the appendix over the map", map.appendix.is_open())
	await _shot("campaign_map_appendix_open_2026_12_14.png")
	map.appendix.close_box()
	await _wait(0.4)
	_move_mouse(Vector2(800, 990))


func _intro() -> void:
	var data := CampaignIntro.load_data()
	var elite := CampaignIntro.pick(data, "elite", "t07-e1", 7, "Witches of the Shifting Hue")
	var page := CampaignIntroScreen.new(elite)
	root.add_child(page)
	page.set_process(false)
	await _frames(2)
	page.advance(CampaignIntroScreen.TYPE_AT + 0.4)
	_check("#9 Skip while typing", page.skip.visible and not page.fight.visible)
	await _shot("campaign_elite_intro_typing_2026_12_14.png")
	var n := page.line.get_total_character_count()
	page.advance(CampaignIntroScreen.wait_at(n) - page.t + 0.05)
	await _shot("campaign_elite_intro_fight_fading_in_2026_12_14.png")
	page.advance(10.0)
	_check("#9 still waiting 10 s after the line", page.phase() == "waiting" and page.fight.visible, page.phase())
	var img := await _shot("campaign_elite_intro_waiting_2026_12_14.png")
	_zoom(img, Rect2(1200, 860, 400, 140), 2.5, "campaign_elite_intro_fight_zoom_2026_12_14.png")
	var boss := CampaignIntro.pick(data, "boss", "t13-b1", 3, "The Cartographer")
	page.queue_free()
	page = CampaignIntroScreen.new(boss)
	root.add_child(page)
	page.set_process(false)
	await _frames(2)
	page.advance(CampaignIntroScreen.wait_at(page.line.get_total_character_count()) + 5.0)
	await _shot("campaign_boss_intro_waiting_2026_12_14.png")
	page.queue_free()
	await _frames(2)


func _history() -> void:
	RunHistory.clear()
	for r in HistoryFixtures.sample():
		RunHistory.add(r)
	main._show_history()
	await _wait(1.6)
	var hs := main.menu as HistoryScreen
	_check("history page", hs != null)
	if hs == null:
		return
	var strip := hs.detail.find_child("PathTaken", true, false) as HistoryParts.PathStrip
	var tip := strip.get_node_or_null("Tip1") as Control
	_check("#30 the path's rooms have hover cards", tip != null)
	# A fight room (the first) and a ? room (the second).
	for pair in [["Tip0", "fight"], ["Tip1", "unknown"], ["Tip4", "elite"]]:
		var t := strip.get_node_or_null(String(pair[0])) as Control
		if t == null:
			continue
		_move_mouse(Vector2(800, 990))
		await _wait(0.3)
		_move_mouse(t.get_global_rect().get_center())
		await _wait(0.1)
		_move_mouse(t.get_global_rect().get_center() + Vector2(1, 0))
		await _wait(1.3)
		var img := await _shot("history_room_card_tooltip_%s_2026_12_14.png" % pair[1])
		_zoom(img, Rect2(t.get_global_rect().position - Vector2(80, 60), Vector2(480, 420)), 1.5,
			"history_room_card_tooltip_%s_zoom_2026_12_14.png" % pair[1])
	_move_mouse(Vector2(800, 990))
	RunHistory.clear()
