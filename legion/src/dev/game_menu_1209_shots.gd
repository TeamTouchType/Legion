extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 9 Dec 2026 on the in-game menu and the leave / forfeit
## prompts (design/ui-feedback-2026-12-09-menus.md), through the real Main scene: the menu in a bot duel (red), its
## forfeit and concede dialogs, the menu and leave dialog on the rewards stage (plain, Save), the campaign's opening
## draft, a campaign fight (the cog button, the seed line in the menu, red leave rows, Abandon campaign last, the
## abandon dialogs), its rewards after a win (plain, Save and leave) and the map it resumes on. Run NOT headless:
##   godot --path legion -s res://src/dev/game_menu_1209_shots.gd -- <absolute output dir> --menu-shots --no-steam
## Prints CHECK lines; development save folder only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://game_menu_1209"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(240.0).timeout.connect(func(): quit())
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
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return cond.call()


func _shown(gs: GameScreen) -> Array:
	var out := []
	for c in gs.menu.menu_body.get_children():
		if c is GiltDropdown.Row and (c as Control).visible and (c as GiltDropdown.Row).active:
			out.append((c as GiltDropdown.Row).id)
	return out


func _red(gs: GameScreen) -> Array:
	return _shown(gs).filter(func(k): return gs.menu.item(k).danger)


func _dialog_shot(gs: GameScreen, file: String) -> void:
	await _wait(0.5)
	await _shot(file)
	var d := gs.menu.dialog()
	print("DIALOG %s: %s | %s | %s" % [file, d.modal.title_label.text if d != null else "-",
		String(d.find_child("Message", true, false).text) if d != null else "-",
		str(d.choices.map(func(c): return [c["text"], c["style"]])) if d != null else "-"])
	gs.menu.close_dialog()
	await _wait(0.3)


func run() -> void:
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	# ---- a bot duel (best of 3)
	main._go(func(): main._start_bot({"seed": 77, "best_of": 3, "deck_mode": "starter"}))
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_DECKS, 5.0)
	main.local_host.handle(0, {"t": "pick_starter", "index": 0})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(3.0)
	var gs: GameScreen = main.screen
	gs.menu.toggle()
	await _wait(0.6)
	await _shot("m01_bot_duel_menu.png")
	_check("bot duel: Settings, then the red group", _shown(gs) == ["settings", "return", "concede", "quit"]
		and _red(gs) == ["return", "concede", "quit"], [_shown(gs), _red(gs)])
	gs.menu.item("return").pressed.emit()
	await _dialog_shot(gs, "m02_bot_duel_return_forfeit.png")
	gs.menu.toggle()
	await _wait(0.4)
	gs.menu.item("concede").pressed.emit()
	await _dialog_shot(gs, "m03_bot_duel_concede.png")
	# ---- the rewards stage between duels
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(4.0)
	gs.overlays.open_menu()
	await _wait(0.6)
	await _shot("m04_rewards_menu.png")
	_check("rewards: no Concede, nothing red", _shown(gs) == ["settings", "return", "quit"] and _red(gs).is_empty(), [_shown(gs), _red(gs)])
	gs.menu.item("return").pressed.emit()
	await _dialog_shot(gs, "m05_rewards_leave_series.png")
	# ---- a campaign run: the opening draft, then a fight
	await _until(func(): return not main._fader.busy, 3.0)
	CampaignRun.delete_save()
	main._go(func(): main._campaign_draft(CampaignRun.create("TESTRUN2")))
	await _until(func(): return main.local_host != null and main.screen != null and main.local_host.series.is_campaign(), 5.0)
	await _wait(1.5)
	gs = main.screen
	gs.menu.toggle()
	await _wait(0.6)
	await _shot("m06_campaign_draft_menu.png")
	_check("campaign draft: plain leave rows, Abandon campaign last in red", _red(gs) == ["abandon"] and _shown(gs).back() == "abandon", [_shown(gs), _red(gs)])
	gs.menu.item("return").pressed.emit()
	await _dialog_shot(gs, "m07_campaign_draft_save.png")
	var host: LocalHost = main.local_host
	for cat in ["unit", "spell", "trap", "power"]:
		host.handle(0, {"t": "draft_category", "category": cat})
		host.handle(0, {"t": "draft_pick", "index": 0})
	host.handle(0, {"t": "draft_basic", "basic_type": "Fire", "basic_race": "Mage"})
	host.handle(0, {"t": "draft_confirm"})
	await _until(func(): return main.menu is CampaignMapScreen, 6.0)
	await _wait(1.0)
	var run: CampaignRun = main.campaign
	var fight := -1
	for id in run.reachable():
		if String(run.room(id)["kind"]) == "combat":
			fight = id
	(main.menu as CampaignMapScreen)._on_room_pressed(fight)
	await _until(func(): return main.screen != null and main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 6.0)
	await _wait(3.0)
	gs = main.screen
	await _shot("m08_campaign_fight_cog.png")
	var strip_text := gs.menu.top_strip.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	_check("campaign fight: no seed on the field", not strip_text.any(func(t): return String(t).contains("TEST")), strip_text)
	_check("campaign fight: the Menu button is the cog", gs.menu.menu_button.icon == Gilt.icon_tex("settings", 17, Color.WHITE))
	gs.menu.toggle()
	await _wait(0.6)
	await _shot("m09_campaign_fight_menu_seed.png")
	_check("campaign fight: the seed line in the menu", gs.menu.seed_row.is_visible_in_tree() and gs.menu.seed_row.label == "TEST-RUN2", gs.menu.seed_row.label)
	_check("campaign fight: leave rows red, Abandon campaign last", _shown(gs) == ["settings", "return", "quit", "abandon"]
		and _red(gs) == ["return", "quit", "abandon"], [_shown(gs), _red(gs)])
	gs.menu.item("return").pressed.emit()
	await _dialog_shot(gs, "m10_campaign_fight_return_abandon.png")
	gs.menu.toggle()
	await _wait(0.4)
	gs.menu.item("abandon").pressed.emit()
	await _dialog_shot(gs, "m11_campaign_abandon_campaign.png")
	# ---- the fight won: its rewards
	host = main.local_host
	host.handle(1, {"t": "concede"})
	await _until(func(): return host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(4.0)
	gs.overlays.open_menu()
	await _wait(0.6)
	await _shot("m12_campaign_rewards_menu.png")
	_check("campaign rewards: plain leave rows, Abandon campaign last in red", _red(gs) == ["abandon"] and _shown(gs).back() == "abandon", [_shown(gs), _red(gs)])
	gs.menu.item("return").pressed.emit()
	await _wait(0.5)
	await _shot("m13_campaign_rewards_save.png")
	var gold := host.series.campaign_gold
	gs.menu.dialog().press("Save and leave")
	await _until(func(): return main.menu is MainMenu and not main._fader.busy, 5.0)
	var saved := CampaignRun.load_saved()
	_check("campaign rewards: saved with the room done and the gold", saved != null and saved.just_done == fight and saved.gold == gold,
		[saved.just_done if saved != null else "-", saved.gold if saved != null else "-", fight, gold])
	main._go(func(): main._show_campaign_map(CampaignRun.load_saved()))
	await _until(func(): return main.menu is CampaignMapScreen, 5.0)
	await _wait(1.0)
	await _shot("m14_campaign_resumed_map.png")
	CampaignRun.delete_save()
	var failed := checks.filter(func(c): return not c[1]).size()
	print("GAME MENU SHOTS DONE: %d passed, %d failed" % [checks.size() - failed, failed])
	quit()
