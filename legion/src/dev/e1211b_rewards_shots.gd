extends SceneTree
## Dev-only windowed evidence of the owner feedback of 11 Dec 2026, group E: the rewards page's right panel in every
## state (series: fresh, cards chosen, a draft offer open, done; campaign: the claim, cards chosen, all spent), the
## "Your deck" pages after a draft (the locked-in wait and the View deck modal: the Extra deck's count, the chart
## button's gap to the close button) and the card list with the new card art. Built without Main (screens on a themed
## host). Run NOT headless:
##   godot --path legion -s res://src/dev/e1211b_rewards_shots.gd -- <absolute output dir> [--tag=<suffix>]
## Development save folder only.

var out_dir := ""
var tag := ""
var host_ui: Control
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://e1211b"
	for a in args:
		if String(a).begins_with("--tag="):
			tag = String(a).split("=")[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(280.0).timeout.connect(func(): quit())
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
	img.save_png(out_dir.path_join(file + tag + ".png"))
	print("SHOT ", file + tag)
	return img


func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file + tag + ".png"))
	print("SHOT ", file + tag)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.05)
		t += 0.05
	return cond.call()


func _clear() -> void:
	for c in host_ui.get_children():
		c.queue_free()
	await _frames(3)


func run() -> void:
	CampaignRun.delete_save()
	host_ui = Control.new()
	host_ui.name = "Host"
	host_ui.theme = UIStyle.make_theme()
	root.add_child(host_ui)
	await _frames(4)
	host_ui.size = root.get_visible_rect().size
	await _series_rewards()
	await _campaign_rewards()
	await _draft_deck()
	await _card_list()
	CampaignRun.delete_save()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("E1211B DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


## A GameScreen on series `s` (seat 0) in the host.
func _screen(s: Series) -> GameScreen:
	var lh := LocalHost.new()
	host_ui.add_child(lh)
	lh.start({"resume": s})
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	host_ui.add_child(gs)
	await gs.attach(lh.seats[0])
	await _wait(1.6)
	return gs


## The right panel's rect and where its last child ends (the content's foot), for the report.
func _right_report(gs: GameScreen, what: String) -> void:
	var sp := gs.find_child("SeriesPanel", true, false) as Control
	if sp == null:
		sp = gs.find_child("RunPanel", true, false) as Control
	if sp == null:
		print("RIGHT %s: no panel" % what)
		return
	var foot := 0.0
	for c in sp.find_children("*", "Control", true, false):
		var cc := c as Control
		if cc.is_visible_in_tree() and cc.get_parent() is BoxContainer and not (cc.get_parent() is HBoxContainer):
			foot = maxf(foot, cc.get_global_rect().end.y)
	print("RIGHT %s: panel %s, content foot %.0f (panel inner foot %.0f)" % [what, sp.get_global_rect(), foot, sp.get_global_rect().end.y - 28.0])


func _series(game1_winner: int) -> Series:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1 - game1_winner, {"t": "concede"})
	return s


func _series_rewards() -> void:
	# Fresh: nothing chosen yet.
	var s := _series(1)
	var gs := await _screen(s)
	_right_report(gs, "series fresh")
	await _shot("rw_series_fresh")
	# A draft offer open.
	s.submit(0, {"t": "reward_type", "category": "unit"})
	gs.overlays.rewards.choose_mode("draft")
	(gs.get_parent().get_children().filter(func(n): return n is LocalHost)[0] as LocalHost).broadcast()
	await _wait(1.6)
	_right_report(gs, "series offer")
	await _shot("rw_series_offer")
	# Chosen: the drafted card, a removal.
	s.submit(0, {"t": "reward_add", "index": 0})
	print("remove: ", s.submit(0, {"t": "reward_remove", "deck_index": 0}))
	(gs.get_parent().get_children().filter(func(n): return n is LocalHost)[0] as LocalHost).broadcast()
	await _wait(1.6)
	_right_report(gs, "series chosen")
	await _shot("rw_series_chosen")
	# Two more removals: two rows of chosen cards.
	for i in 2:
		s.submit(0, {"t": "reward_remove", "deck_index": 0})
	(gs.get_parent().get_children().filter(func(n): return n is LocalHost)[0] as LocalHost).broadcast()
	await _wait(1.8)
	_right_report(gs, "series chosen two rows")
	await _shot("rw_series_chosen_two_rows")
	# Done (waiting for the opponent).
	s.submit(0, {"t": "reward_finish"})
	(gs.get_parent().get_children().filter(func(n): return n is LocalHost)[0] as LocalHost).broadcast()
	await _wait(1.6)
	_right_report(gs, "series done")
	await _shot("rw_series_done")
	await _clear()
	# The winner (more gold): a deck pick open (Remove a card).
	s = _series(0)
	gs = await _screen(s)
	gs.overlays.rewards.choose_mode("remove")
	await _wait(1.6)
	_right_report(gs, "series remove")
	await _shot("rw_series_remove_pick")
	await _clear()


func _mid_run(code: String) -> CampaignRun:
	var r := CampaignRun.create(code)
	r.state = "map"
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40, 59]
	r.upgrades = [[], [], [], [], [], [], [], [], []]
	r.hp = 41
	r.gold = 260
	var first: int = CampaignMap.floor_ids(r.map, 0)[0]
	r.visited = [first]
	r.position = first
	return r


func _campaign_rewards() -> void:
	var rr := _mid_run("LEGN2026")
	var room: int = rr.reachable()[0]
	rr.enter(room)
	var lh := LocalHost.new()
	host_ui.add_child(lh)
	lh.start(rr.series_config("combat", room))
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	host_ui.add_child(gs)
	await gs.attach(lh.seats[0])
	await _wait(1.0)
	lh.handle(1, {"t": "concede"})
	await _until(func(): return lh.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(3.5)
	_right_report(gs, "campaign fresh")
	await _shot("rw_campaign_fresh")
	var r: Dictionary = lh.series.rewards[0]
	print("campaign rewards ", lh.series.campaign.get("rewards", []), " left ", r.get("left"), " spoils ", r.get("spoils", []))
	if not (r.get("spoils", []) as Array).is_empty():
		gs.overlays.rewards.choose_mode("claim")
		await _wait(1.4)
		await _shot("rw_campaign_claim")
		lh.handle(0, {"t": "reward_claim", "index": 0})
	lh.handle(0, {"t": "reward_type", "category": "unit"})
	lh.handle(0, {"t": "reward_add", "index": 0})
	await _wait(1.6)
	_right_report(gs, "campaign chosen")
	await _shot("rw_campaign_chosen")
	# Spend everything: the "Rewards chosen" page.
	for i in 6:
		lh.handle(0, {"t": "reward_remove", "deck_index": 0})
	await _wait(1.6)
	_right_report(gs, "campaign spent")
	await _shot("rw_campaign_spent")
	await _clear()


## A draft series: seat 0 drafts and locks in (the locked-in wait's "Your deck"), then opens View deck.
func _draft_deck() -> void:
	var s := Series.new()
	s.setup({"seed": 4242, "best_of": 3, "deck_mode": "draft", "names": ["Ana", "Ben"]})
	var guard := 0
	while not s.draft_complete(0) and guard < 120:
		s.submit(0, {"t": "draft_pick", "index": 0})
		guard += 1
	print("basic: ", s.submit(0, {"t": "draft_basic", "basic_type": "Water", "basic_race": "Mage"}))
	print("confirm: ", s.submit(0, {"t": "draft_confirm"}))
	var gs := await _screen(s)
	var img := await _shot("deck_after_draft_wait")
	var extra := gs.find_child("ExtraDeck", true, false) as Control
	_check("the wait lists an Extra deck", extra != null)
	if extra != null:
		_zoom(img, extra.get_global_rect().grow(16), 2.0, "deck_after_draft_wait_extra_zoom")
	gs.overlays._show_deck()
	await _wait(2.5)
	img = await _shot("deck_after_draft_modal")
	var modal := gs.find_child("DeckModal", true, false) as GiltModal
	if modal != null:
		var hr := modal.head.get_global_rect()
		_zoom(img, Rect2(hr.end.x - 260, hr.position.y - 12, 272, hr.size.y + 24), 3.0, "deck_after_draft_modal_head_zoom")
		var ex := modal.find_child("ExtraDeck", true, false) as Control
		if ex != null:
			var hh := (ex.find_child("Header", true, false) as Control).get_global_rect()
			_zoom(img, hh.grow(10), 2.0, "deck_after_draft_modal_extra_zoom")
		var mb := modal.find_child("MainDeck", true, false) as Control
		if mb != null:
			var hh2 := (mb.find_child("Header", true, false) as Control).get_global_rect()
			_zoom(img, hh2.grow(10), 2.0, "deck_after_draft_modal_main_zoom")
	await _clear()


## The card list's browser on the new cards (search "Tesseract", then the two Spells by name).
func _card_list() -> void:
	var b := CardBrowser.new(true)
	b.position = Vector2(40, 40)
	b.size = Vector2(1520, 920)
	host_ui.add_child(b)
	await _frames(4)
	for q in ["Domain Tesseract", "Impale", "Crush"]:
		b.set_query(q)
		await _wait(1.2)
		print("card list %s: %s" % [q, str(b.visible_ids())])
		await _shot("card_list_" + q.to_lower().replace(" ", "_"))
	await _clear()
