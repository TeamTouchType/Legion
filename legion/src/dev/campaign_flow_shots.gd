extends SceneTree
## Dev-only windowed evidence and check of the campaign mode through the real Main scene (owner, 8 Dec 2026): the
## Solo page, the Campaign panel, the draft (basic unit unchosen, Confirm held), the map, a fight and its rewards
## (the card offer, gold), the map's burn, a ? room, a rest (Heal), a lost fight and the defeat page; and a normal
## series' rewards in gold, and the main menu cog's Quit. Run NOT headless:
##   godot --path legion -s res://src/dev/campaign_flow_shots.gd -- <absolute output dir>
## Prints CHECK lines; development save folder only.

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://campaign_flow"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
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


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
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


func run() -> void:
	CampaignRun.delete_save()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	var mm: MainMenu = main.menu
	# The main menu cog: Quit is offered.
	mm.toggle_cog_menu()
	await _wait(0.4)
	await _shot("f00_menu_cog_quit.png")
	_check("main menu cog offers Quit", MainMenu.COG_ITEMS.any(func(i): return i[1] == "quit"))
	mm.toggle_cog_menu()
	mm.open_page("play")
	await _wait(0.8)
	await _shot("f01_play_solo_banner.png")
	_check("Play page shows Tutorial, Solo and Online", mm.banners.keys() == ["tutorial", "solo", "online"], mm.banners.keys())
	mm.open_page("solo")
	await _wait(0.8)
	await _shot("f02_solo_bot_and_campaign.png")
	_check("Solo page shows Campaign then Versus Bot", mm.banners.keys() == ["campaign", "bot"], mm.banners.keys())
	mm.open_page("campaign")
	await _wait(0.6)
	await _shot("f03_campaign_panel.png")
	# A new run from a seed.
	mm.campaign_new_requested.emit("TESTRUN2")
	await _until(func(): return main.local_host != null and main.screen != null, 4.0)
	await _wait(1.0)
	var host: LocalHost = main.local_host
	var s: Series = host.series
	_check("campaign draft: one Unit, Spell, Trap and Power", s.draft[0]["left"] == {"unit": 1, "spell": 1, "trap": 1, "power": 1}, s.draft[0]["left"])
	for cat in ["unit", "spell", "trap", "power"]:
		host.handle(0, {"t": "draft_category", "category": cat})
		host.handle(0, {"t": "draft_pick", "index": 0})
	await _wait(1.0)
	var confirm := _find("ConfirmSelections") as BaseButton
	_check("draft: basic picker inline, unchosen, Confirm held", confirm != null and confirm.disabled
		and _find("BasicUnitPicker") != null and _find("BasicEmptySlot") != null)
	await _shot("f04_draft_done_basic_unchosen.png")
	host.handle(0, {"t": "draft_basic", "basic_type": "Fire", "basic_race": "Mage"})
	await _wait(0.6)
	await _shot("f05_draft_basic_chosen.png")
	host.handle(0, {"t": "draft_confirm"})
	await _until(func(): return main.menu is CampaignMapScreen, 6.0)
	await _wait(1.0)
	var map: CampaignMapScreen = main.menu
	var run: CampaignRun = main.campaign
	_check("after the draft: the map, a deck of 8", map != null and run.deck.size() == 8, run.deck.size())
	await _shot("f06_map_start.png")
	map.pan_by(-700.0)
	await _wait(0.3)
	await _shot("f06b_map_panned_to_the_boss.png")
	_check("the map is wider than the screen and pans", map.map_w > 1600.0 and map.layer.position.x < -600.0, [map.map_w, map.layer.position.x])
	map.focus_on(map.marker.position.x, false)
	# A fight: walk there, the bot concedes.
	var fight := -1
	for id in run.reachable():
		if String(run.room(id)["kind"]) == "combat":
			fight = id
	map._on_room_pressed(fight)
	await _wait(0.4)
	await _shot("f07_marker_walking.png")
	await _until(func(): return main.screen != null and main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 6.0)
	await _wait(2.5)
	await _shot("f08_fight.png")
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS, 4.0)
	await _wait(3.5)
	await _shot("f09_fight_rewards_card_offer.png")
	var rs: Series = main.local_host.series
	_check("won fight: 200 gold and a card offer", int(rs.rewards[0]["left"]) == 200 and String(rs.rewards[0]["pending_kind"]) == "draft", rs.rewards[0]["left"])
	main.local_host.handle(0, {"t": "reward_add", "index": 0})
	await _wait(1.2)
	await _shot("f10_fight_rewards_gold.png")
	_check("fight rewards list only Draft and Remove", _find("Reward_draft") != null and _find("Reward_remove") != null and _find("Reward_duplicate") == null)
	main.local_host.handle(0, {"t": "reward_finish"})
	await _until(func(): return main.menu is CampaignMapScreen, 6.0)
	await _wait(0.7)
	await _shot("f11_map_room_burning.png")
	await _wait(2.4)
	await _shot("f12_map_after_burn.png")
	run = main.campaign
	_check("back on the map with 200 gold, the room done", run.gold == 200 and run.position == fight, [run.gold, run.position])
	# A ? room (forced: the next reachable room is played as one for the evidence).
	var nxt: int = run.reachable()[0]
	run.room(nxt)["kind"] = "unknown"
	map = main.menu
	await _until(func(): return not main._fader.busy, 3.0)
	main._enter_room(run, nxt)
	await _until(func(): return main.menu is CampaignEventScreen, 4.0)
	await _wait(0.8)
	await _shot("f13_reward_unlocked.png")
	_check("? room: Reward unlocked, +200 gold", run.gold == 400, run.gold)
	(main.menu as CampaignEventScreen).done.emit()
	await _until(func(): return main.menu is CampaignMapScreen, 4.0)
	await _wait(0.5)
	# A rest (forced likewise), hurt so Heal applies.
	run = main.campaign
	run.hp = 22
	var rest: int = run.reachable()[0]
	run.room(rest)["kind"] = "rest"
	await _until(func(): return not main._fader.busy, 3.0)
	main._enter_room(run, rest)
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(2.0)
	var rr: GameRewardPanels = main.screen.overlays.rewards
	if rr != null:
		rr.choose_mode("heal")
	await _wait(1.0)
	await _shot("f14_rest_heal.png")
	_check("rest lists Duplicate, Upgrade and Heal", _find("Reward_duplicate") != null and _find("Reward_upgrade") != null and _find("Reward_heal") != null)
	main.local_host.handle(0, {"t": "reward_heal"})
	await _wait(0.8)
	main.local_host.handle(0, {"t": "reward_finish"})
	await _until(func(): return main.menu is CampaignMapScreen, 6.0)
	run = main.campaign
	_check("healed half max HP: 22 -> 52, 300 gold spent", run.hp == 52 and run.gold == 100, [run.hp, run.gold])
	await _wait(0.5)
	# A lost fight ends the run.
	var lose: int = run.reachable()[0]
	run.room(lose)["kind"] = "combat"
	await _until(func(): return not main._fader.busy, 3.0)
	main._enter_room(run, lose)
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 6.0)
	await _wait(1.5)
	main.local_host.handle(0, {"t": "concede"})
	# Batch 4 (9 Dec 2026): the run's gems first (PostGameScreen, after the presentation and CAMPAIGN_END_PAUSE).
	await _until(func(): return main.menu is CampaignEventScreen or main.menu is PostGameScreen, 16.0)
	if main.menu is PostGameScreen:
		(main.menu as PostGameScreen).claim_button.pressed.emit()
	await _until(func(): return main.menu is CampaignEventScreen, 16.0)
	await _wait(0.8)
	await _shot("f15_defeat.png")
	_check("lost fight: Defeat, the save gone", not CampaignRun.has_saved())
	# A normal series' rewards are in gold too.
	main._go(func(): main._start_bot({"seed": 77, "best_of": 3, "deck_mode": "starter"}))
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_DECKS, 5.0)
	main.local_host.handle(0, {"t": "pick_starter", "index": 0})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(1.5)
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(3.5)
	await _shot("f16_series_rewards_gold.png")
	_check("series rewards: 400 gold", int(main.local_host.series.rewards[0]["left"]) == 400, main.local_host.series.rewards[0]["left"])
	var failed := checks.filter(func(c): return not c[1]).size()
	print("CAMPAIGN FLOW DONE: %d passed, %d failed" % [checks.size() - failed, failed])
	quit()
