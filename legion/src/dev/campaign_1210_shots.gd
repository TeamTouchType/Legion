extends SceneTree
## Dev-only windowed evidence of the campaign feedback of 10 Dec 2026, through the real Main scene: a new run opens on
## its map at the Draft node (the first floor locked), the map's torn edges over the wooden table, the map menu's
## Settings, the opening draft (3 units, 2 spells, 2 traps, 1 power) with the map icon top right, the map viewed from
## the draft (Draft button left of HP and gold, the cog top right), a won fight's rewards (the map icon, Draft a card's
## category pennants), the map viewed from the rewards, and the end of a run's buttons. Run NOT headless:
##   godot --path legion -s res://src/dev/campaign_1210_shots.gd -- <absolute output dir>
## Prints CHECK lines and a summary; development save folder only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://campaign_1210"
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
	create_timer(300.0).timeout.connect(func(): quit())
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
	print("SHOT ", file)
	return img


## Saves the region `r` (UI pixels of the 1600 x 1000 window) of shot `img`, `k` times larger.
func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file))
	print("SHOT ", file)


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


func _idle() -> void:
	await _until(func(): return not main._fader.busy, 4.0)


func run() -> void:
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	await _new_run_and_draft()
	await _rewards()
	await _run_over()
	CampaignRun.delete_save()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("CAMPAIGN 1210 DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


func _new_run_and_draft() -> void:
	main._new_campaign("WOODMAP1")
	await _until(func(): return main.menu is CampaignMapScreen, 5.0)
	await _idle()
	await _wait(0.8)
	var map: CampaignMapScreen = main.menu
	_check("a new run opens on the map, in its draft", main.local_host == null and main.campaign.drafting())
	_check("the Draft node is the only room that can be entered", map.draft_node.reachable and map.rooms.values().all(func(n): return not n.reachable))
	await _shot("c01_new_run_map_draft_node.png")
	map.draft_node.set_hover(true)
	await _wait(0.4)
	var img := await _shot("c02_draft_node_hover.png")
	_zoom(img, Rect2(140, 300, 560, 480), 2.0, "c02b_draft_node_zoom.png")
	map.draft_node.set_hover(false)
	# The map's far end: its torn edge over the wooden table.
	map.pan_by(-100000)
	await _wait(0.3)
	img = await _shot("c03_map_end_wood.png")
	_zoom(img, Rect2(1100, 0, 500, 330), 2.5, "c03b_map_edge_zoom.png")
	_zoom(img, Rect2(0, 0, 1600, 90), 1.0, "c01b_map_bar.png")
	map.focus_on(map.marker.position.x, false)
	await _wait(0.2)
	# The map menu's Settings.
	var dd := map._open_menu(map.menu_cog)
	await _wait(0.4)
	await _shot("c04_map_menu_settings.png")
	dd.chosen.emit("settings")
	dd.close()
	await _wait(0.6)
	_check("Settings opens over the map", map.menu_cog.section != null)
	await _shot("c05_map_settings_open.png")
	map.menu_cog.section.close()
	await _wait(0.4)
	# The Draft node -> the draft.
	map._on_draft_pressed()
	await _until(func(): return main.local_host != null and main.screen != null, 5.0)
	await _idle()
	await _wait(2.5)
	var left: Dictionary = main.local_host.series.draft[0]["left"]
	_check("the draft: 3 units, 2 spells, 2 traps, 1 power", left == {"unit": 3, "spell": 2, "trap": 2, "power": 1}, left)
	var tool := main.screen.find_child("ViewMapTool", true, false) as BaseButton
	_check("the draft's top bar has the map icon", tool != null)
	img = await _shot("c06_draft_map_icon.png")
	_zoom(img, Rect2(1300, 0, 300, 72), 3.0, "c06b_draft_top_right_zoom.png")
	tool.pressed.emit()
	await _wait(1.0)
	var peek := main.find_child("CampaignMapPeek", false, false) as CampaignMapScreen
	_check("the map from the draft, read-only", peek != null and peek.peek)
	img = await _shot("c07_map_from_draft.png")
	_zoom(img, Rect2(700, 0, 900, 110), 1.8, "c07b_map_from_draft_hud_zoom.png")
	(peek.find_child("RewardsButton", true, false) as BaseButton).pressed.emit()
	await _wait(0.6)
	_check("Draft returns to the draft", main.find_child("CampaignMapPeek", false, false) == null and main.screen.visible)
	# Owner, 10 Dec 2026: Your draft, larger cards three to a row.
	for cat in ["unit", "unit", "unit", "spell", "spell"]:
		main.local_host.handle(0, {"t": "draft_category", "category": cat})
		main.local_host.handle(0, {"t": "draft_pick", "index": 0})
		await _wait(0.5)
	await _wait(1.5)
	var grid := main.screen.find_child("YourDraft", true, false) as DeckCardGrid
	_check("Your draft: three cards to a row", grid != null and grid.columns == 3, grid.tile_size if grid != null else null)
	img = await _shot("c06c_draft_pane_three_per_row.png")
	_zoom(img, Rect2(1200, 90, 370, 560), 1.6, "c06d_draft_pane_zoom.png")
	main.campaign = null
	main._go(main._show_menu)
	await _idle()


func _rewards() -> void:
	var run := CampaignRun.create("PENNANT2")
	run.state = "map"
	run.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	run.upgrades = [[], [], [], [], [], [], [], []]
	run.gold = 300
	main._show_campaign_map(run)
	await _wait(1.0)
	var id: int = run.reachable()[0]
	(main.menu as CampaignMapScreen)._on_room_pressed(id)
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(2.0)
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(4.0)
	var rp: GameRewardPanels = main.screen.overlays.rewards
	rp.claim_card(1)
	await _wait(1.6)
	rp.choose_mode("draft")
	await _wait(1.2)
	var row := main.screen.find_child("CategoryBanners", true, false) as Control
	var keys: Array = row.get_children().map(func(c): return String(c.name)) if row != null else []
	_check("Draft a card: the five category pennants", keys == ["Type_unit", "Type_spell", "Type_trap", "Type_power", "Type_extra"], keys)
	_check("no View map button in the footer", main.screen.find_child("ViewMapButton", true, false) == null)
	var img := await _shot("c08_rewards_draft_pennants.png")
	_zoom(img, Rect2(1300, 0, 300, 72), 3.0, "c08b_rewards_top_right_zoom.png")
	# Spend down to less than any paid reward: the rewards finish by themselves and the map shows (owner, 10 Dec 2026).
	(main.screen.find_child("ViewMapTool", true, false) as BaseButton).pressed.emit()
	await _wait(1.0)
	img = await _shot("c09_map_from_rewards.png")
	_zoom(img, Rect2(0, 0, 1600, 90), 1.0, "c09b_map_from_rewards_bar.png")
	var peek := main.find_child("CampaignMapPeek", false, false) as CampaignMapScreen
	if peek != null:
		var next: int = peek.run.reachable()[0]
		peek._on_room_pressed(next)
		await _wait(0.4)
		_check("a next room click shows the toast", peek.toast != null and peek.toast.visible and peek.toast.text == CampaignMapScreen.PEEK_TOAST)
		await _shot("c09c_map_from_rewards_toast.png")
		peek.menu_cog.pressed.emit()
		await _wait(0.6)
		await _shot("c10_map_from_rewards_settings.png")
		_check("the peek's cog opens Settings", peek.menu_cog.section != null)
		peek.menu_cog.section.close()
		await _wait(0.4)
		(peek.find_child("RewardsButton", true, false) as BaseButton).pressed.emit()
		await _wait(0.6)
	# 150 gold, then Remove a card (100): 50 left, less than any paid reward.
	main.local_host.series.rewards[0]["left"] = 150
	main.local_host.handle(0, {"t": "reward_remove", "deck_index": 0})
	var went := await _until(func(): return main.menu is CampaignMapScreen, 6.0)
	_check("nothing affordable: straight to the map", went and main.find_child("RewardsSpent", true, false) == null)
	await _idle()
	await _wait(2.5)
	await _shot("c09d_skipped_to_map.png")
	main.campaign = null
	main._go(main._show_menu)
	await _idle()


func _run_over() -> void:
	var lost := CampaignRun.create("RUNOVER2")
	lost.state = "lost"
	lost.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	main.campaign = lost
	main._go(func(): main._show_run_over(lost))
	await _idle()
	await _wait(1.0)
	await _shot("c11_run_over_buttons.png")
	var won := CampaignRun.create("RUNWON22")
	won.state = "won"
	won.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	main.campaign = won
	main._go(func(): main._show_run_over(won))
	await _idle()
	await _wait(1.0)
	await _shot("c12_run_complete_buttons.png")
	main.campaign = null
