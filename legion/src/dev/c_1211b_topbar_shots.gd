extends SceneTree
## Dev-only windowed evidence for #24 of the owner's feedback of 11 Dec 2026 (group C): every icon button of the
## menu-side top bars in the round container (GiltIconButton.ringed). Each bar is saved as a full-width strip and a 2x
## zoom of its right end: the main menu, a menu page, the Decks page, the campaign map, the run's draft page, the map
## peeked from the draft (its Draft way back), a fight's rewards page and the map peeked from it (its Rewards way back).
## Run NOT headless (through the focus-safe wrapper):
##   godot --path legion -s res://src/dev/c_1211b_topbar_shots.gd -- <absolute output dir>
## Uses its own profile and saves; the campaign save is the test one.

const SAVES := "user://c_1211b_topbar_saves"
const PROFILE := "user://c_1211b_topbar_profile.cfg"
const TAG := "_2026_12_11b"

var out_dir := ""
var main: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://c_1211b_topbar"
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	PlayerProgress.persist = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(240.0).timeout.connect(func(): quit())   # never hang a shell
	_go.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _until(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## Saves the bar strip and its right end at 2x as topbar_round_icons_<n>.
func _bar(n: String, right_w: int = 560) -> void:
	await _frames(30)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	var strip := img.get_region(Rect2i(0, 0, 1600, 80))
	strip.save_png(out_dir.path_join("topbar_round_icons_%s%s.png" % [n, TAG]))
	var r := img.get_region(Rect2i(1600 - right_w, 0, right_w, 80))
	r.resize(right_w * 2, 160, Image.INTERPOLATE_LANCZOS)
	r.save_png(out_dir.path_join("topbar_round_icons_%s_zoom%s.png" % [n, TAG]))
	print("SHOT ", n)


func _go() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	await _bar("main_menu")
	(main.menu as MainMenu).open_page("play")
	await _bar("menu_page")
	main._show_decks()
	await _bar("decks")
	# The campaign: the map, the draft page and the map peeked from it.
	CampaignRun.delete_save()
	main._new_campaign("WOODMAP1")
	await _until(func(): return main.menu is CampaignMapScreen, 5.0)
	await _wait(1.0)
	await _bar("campaign_map")
	(main.menu as CampaignMapScreen)._on_draft_pressed()
	await _until(func(): return main.local_host != null and main.screen != null, 5.0)
	await _wait(2.5)
	await _bar("draft_page")
	(main.screen.find_child("ViewMapTool", true, false) as BaseButton).pressed.emit()
	await _wait(1.0)
	await _bar("map_from_draft", 760)
	main.campaign = null
	CampaignRun.delete_save()
	# A won fight's rewards page and the map peeked from it.
	var run := CampaignRun.create("PENNANT2")
	run.state = "map"
	run.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	run.upgrades = [[], [], [], [], [], [], [], []]
	run.gold = 300
	main._show_campaign_map(run)
	await _wait(1.0)
	(main.menu as CampaignMapScreen)._on_room_pressed(run.reachable()[0])
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME, 8.0)
	await _wait(2.0)
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(4.0)
	await _bar("rewards_page")
	# The map as peeked from the rewards (its gift way back), on its own over a cleared window.
	main.campaign = null
	main._clear_screens()
	await _frames(5)
	var m := CampaignMapScreen.new(run)
	m.name = "CampaignMapPeek"
	m.peek = true
	m.peek_back = "rewards"
	main.add_child(m)
	await _wait(1.0)
	await _bar("map_from_rewards", 760)
	main.campaign = null
	CampaignRun.delete_save()
	quit()
