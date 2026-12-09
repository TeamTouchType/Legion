extends SceneTree
## Dev-only windowed evidence of the draft screen feedback (owner, 9 Dec 2026) through the real Main scene: the
## campaign's opening draft (the bigger DRAFTED gems); once the picks are done the basic unit picker inline (third
## list: no Choose step, no Back or Choose), before a basic is chosen (an empty slot, Confirm deck held), with a
## Type only, and with a basic chosen (the card in the slot with its subtle shadow, Confirm deck free, no count on
## it); then a normal series draft's gems and its finished draft (the picker beside the bonus card slot), unchosen
## and chosen. Run NOT headless:
##   godot --path legion -s res://src/dev/fb1209_draft_shots.gd -- <absolute output dir>
## Prints CHECK lines; development save folder only.

var out_dir := ""
var main: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1209_draft"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(120.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _find(nm: String) -> Node:
	return root.find_child(nm, true, false)


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return cond.call()


func _shown(nm: String) -> bool:
	var n := _find(nm) as Control
	return n != null and n.is_visible_in_tree()


func run() -> void:
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	var mm: MainMenu = main.menu
	mm.open_page("play")
	await _wait(0.5)
	mm.open_page("solo")
	await _wait(0.5)
	mm.open_page("campaign")
	await _wait(0.5)
	mm.campaign_new_requested.emit("TESTRUN2")
	await _until(func(): return main.local_host != null and main.screen != null, 4.0)
	await _wait(1.0)
	var host: LocalHost = main.local_host
	# Two of the four picks made: two gems lit, two empty.
	for cat in ["unit", "spell"]:
		host.handle(0, {"t": "draft_category", "category": cat})
		host.handle(0, {"t": "draft_pick", "index": 0})
	host.handle(0, {"t": "draft_category", "category": "trap"})
	await _wait(1.2)
	var pips := _find("DraftPips") as DeckSelectView.SpreadPips
	_check("campaign draft gems at the largest size", pips != null and pips.pip_px == DeckSelectView.DRAFT_PIP_MAX,
		pips.pip_px if pips != null else -1)
	await _shot("d01_campaign_draft_gems.png")
	for cat in ["trap", "power"]:
		host.handle(0, {"t": "draft_category", "category": cat})
		host.handle(0, {"t": "draft_pick", "index": 0})
	await _wait(1.0)
	await _shot("d02_campaign_draft_done_inline_picker.png")
	var confirm := _find("ConfirmSelections") as GiltButton
	_check("campaign done: picker inline, empty slot, no Back / Choose", _shown("BasicUnitPicker") and _shown("BasicEmptySlot")
		and _find("ChooseBasic") == null and _find("BasicBack") == null and _find("BasicChange") == null)
	_check("campaign done: Confirm deck held, no count", confirm != null and confirm.disabled and confirm.text == "Confirm deck",
		confirm.text if confirm != null else "")
	var picker := _find("BasicUnitPicker") as BasicUnitPicker
	picker.choose("Fire", "")
	await _wait(0.3)
	_check("picker: a Type alone leaves the slot empty", _shown("BasicEmptySlot") and not _shown("BasicChosen") and confirm.disabled)
	await _shot("d03_campaign_type_only.png")
	picker.choose("Fire", "Mage")
	await _wait(0.5)
	_check("picker: Type and Race show the card, Confirm deck free", _shown("BasicChosenCard") and not _shown("BasicEmptySlot")
		and not confirm.disabled)
	_check("slot shadow subtle", _find("BasicChosen") is DeckSelectView.SlotHolder)
	await _shot("d04_campaign_basic_chosen.png")
	picker.choose("Water", "Mage")
	await _wait(0.5)
	_check("another Type changes the basic", int((_find("BasicChosenCard") as CardWidget).view.get("id", -1)) == Series.basic_for("Water", "Mage"))
	# A normal series draft (12 picks): the shared gems still fit; finished, the picker beside the bonus card slot.
	main.queue_free()
	await _frames(4)
	var h: LocalHost = LocalHost.new()
	root.add_child(h)
	h.start({"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["You", "Bot"], "mode": "local"})
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	root.add_child(gs)
	await gs.attach(h.seats[0])
	for i in 5:
		h.handle(0, {"t": "draft_pick", "index": 0})
	await _wait(0.6)
	gs.overlays.refresh()
	await _wait(1.2)
	pips = _find("DraftPips") as DeckSelectView.SpreadPips
	_check("series draft gems bigger than before (11 px)", pips != null and pips.pip_px > 11.0, pips.pip_px if pips != null else -1)
	await _shot("d05_series_draft_gems.png")
	var guard := 0
	while not h.series.draft_complete(0) and guard < 80:
		h.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	await _wait(0.6)
	gs.overlays.refresh()
	await _wait(1.0)
	confirm = _find("ConfirmSelections") as GiltButton
	_check("series done: picker inline beside the bonus slot, Confirm deck held, no count", _shown("BasicUnitPicker")
		and _shown("BonusSlot") and confirm.disabled and confirm.text == "Confirm deck", confirm.text)
	await _shot("d06_series_draft_done_inline_picker.png")
	picker = _find("BasicUnitPicker") as BasicUnitPicker
	picker.choose("Fire", "Mage")
	await _wait(0.5)
	_check("series: basic chosen, Confirm deck free", _shown("BasicChosenCard") and not confirm.disabled)
	await _shot("d07_series_basic_chosen.png")
	_check("rules: gold with the coin icon", DeckSelectView.mode_rules().any(func(r): return r[0] == "coins" and String(r[1]).contains("gold")))
	_check("rules: no gem for gold", not DeckSelectView.mode_rules().any(func(r): return r[0] == "gem" and String(r[1]).contains("gold")))
	quit()
