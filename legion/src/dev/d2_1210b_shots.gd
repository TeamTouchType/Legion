extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 10 Dec 2026 (b), group D2 (main menu, settings, saved games),
## through the real Main scene with Steam off:
##   #36 / #38 / #17 / #37: the main menu with the burger and the version at the bottom right, the burger's dropdown
##   (Quit); #21: Settings centred over the main menu, a menu page, the campaign map, the collection, the
##   deck builder and a match; #52-#54: the box under the cards for each kind of game, Saved games with three entries,
##   the locked resume lobby (host, and the saved opponent as guest).
## Run NOT headless:
##   godot --path legion -s res://src/dev/d2_1210b_shots.gd -- <absolute output dir> --no-steam
## Uses its own saves directory and profile (never the player's). Prints CHECK lines and a summary.

const SAVES := "user://d2_1210b_shots_saves"
const PROFILE := "user://d2_1210b_shots_profile.cfg"
const TAG := "_2026_12_10b"

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://d2_1210b"
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	PlayerProgress.persist = false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	MenuCardFan.showcase_seed = 7
	create_timer(300.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(3)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file + TAG + ".png"))
	print("SHOT ", file)
	return img


func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file + TAG + ".png"))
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
	await _wait(0.35)


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])
	CampaignRun.delete_save()


## A saved series of `mode` (bot / steam) between games, stamped `at`.
func _series(mode: String, at: String, names: Array, scores: Array, best_of: int = 3, seed_value: int = 11) -> String:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": best_of, "deck_mode": "starter", "mode": mode, "names": names})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)
	var p := "%s/%s.json" % [SAVES, s.save_id]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	d["saved_at"] = at
	d["scores"] = scores
	d["game_no"] = scores[0] + scores[1]
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return s.save_id


## A saved campaign run a few floors in (HP and gold spent), stamped `at`.
func _run(at: String) -> void:
	var run := CampaignRun.create("WOODMAP1")
	run.save()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CampaignRun.path()))
	d["saved_at"] = at
	d["hp"] = 41
	d["gold"] = 75
	var rooms: Array = d["map"]["rooms"]
	for r in rooms:
		if int(r["tier"]) == 2:
			d["position"] = int(r["id"])
			break
	d["state"] = "map"
	var f := FileAccess.open(CampaignRun.path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _menu() -> MainMenu:
	main._show_menu()
	await _frames(4)
	await _wait(0.6)
	return main.menu as MainMenu


## The centre of the screen as the window has it (a covered window can be a few px off 1600 x 1000).
func _mid() -> Vector2:
	return root.get_visible_rect().size / 2.0


func _leaf_centre(leaf: Control) -> Vector2:
	return (leaf as MenuLeaf).panel.get_global_rect().get_center()


func run() -> void:
	_wipe()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	await _menu_shots()
	await _box_shots()
	await _saved_games()
	await _resume_lobby()
	await _settings_everywhere()
	_wipe()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("screen ", root.get_visible_rect().size)
	print("D2 1210b DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


# #36, #38, #17, #37
func _menu_shots() -> void:
	_wipe()
	var mm := await _menu()
	var img := await _shot("menu_main_burger_version")
	_zoom(img, Rect2(1300, 0, 300, 72), 2.5, "menu_main_burger_zoom")
	_zoom(img, Rect2(1200, 900, 400, 100), 2.5, "menu_main_version_zoom")
	var v := mm.find_child("BuildVersion", true, false) as Label
	_check("version at the bottom right", v != null and absf(v.get_global_rect().end.x - (1600.0 - MainMenu.VERSION_RIGHT)) < 1.0)
	_check("burger on the top bar", mm.cog.icon_name == "menu")
	mm.toggle_cog_menu()
	await _wait(0.4)
	_check("Quit in the main menu's menu", mm.cog_menu.rows.map(func(r): return r.id) == ["settings", "credits", "quit"])
	img = await _shot("menu_burger_dropdown_quit")
	_zoom(img, Rect2(1250, 0, 350, 260), 2.0, "menu_burger_dropdown_quit_zoom")
	mm.cog_menu.close()
	await _wait(0.3)
	var page_mm := mm
	page_mm.open_page("play")
	await _wait(0.6)
	img = await _shot("menu_page_burger_version")
	_zoom(img, Rect2(1200, 900, 400, 100), 2.5, "menu_page_version_zoom")


# #52, #54: the box under the cards for each kind
func _box_shots() -> void:
	_wipe()
	_series("bot", "2026-12-10T08:00:00", [PlayerProfile.display_name(), "Bot"], [1, 0])
	var mm := await _menu()
	_check("one series: Continue series", mm.continue_button.label_text == "Continue series")
	var img := await _shot("menu_box_series")
	_zoom(img, Rect2(820, 700, 620, 230), 2.0, "menu_box_series_zoom")
	_wipe()
	_run("2026-12-10T09:00:00")
	mm = await _menu()
	_check("one campaign: Continue campaign", mm.continue_button.label_text == "Continue campaign")
	_check("the box shows the run", mm.series_panel.kind == SavedGames.KIND_CAMPAIGN)
	img = await _shot("menu_box_campaign")
	_zoom(img, Rect2(820, 700, 620, 230), 2.0, "menu_box_campaign_zoom")
	_wipe()
	_series("steam", "2026-12-10T10:00:00", [PlayerProfile.display_name(), "Mira"], [2, 1], 5, 12)
	mm = await _menu()
	_check("the box shows the multiplayer series", mm.series_panel.kind == SavedGames.KIND_ONLINE)
	img = await _shot("menu_box_online")
	_zoom(img, Rect2(820, 700, 620, 230), 2.0, "menu_box_online_zoom")


# #53: three entries
func _saved_games() -> void:
	_wipe()
	_series("bot", "2026-12-10T08:00:00", [PlayerProfile.display_name(), "Bot"], [1, 0])
	_run("2026-12-10T09:00:00")
	_series("steam", "2026-12-10T10:00:00", [PlayerProfile.display_name(), "Mira"], [2, 1], 5, 12)
	var mm := await _menu()
	_check("several: Continue", mm.continue_button.label_text == "Continue")
	_check("the box shows the newest (multiplayer), stacked", mm.series_panel.kind == SavedGames.KIND_ONLINE and mm.series_panel.stack == 3)
	var img := await _shot("menu_box_newest_stacked")
	_zoom(img, Rect2(820, 680, 620, 250), 2.0, "menu_box_newest_stacked_zoom")
	mm.continue_button.pressed.emit()
	await _wait(0.6)
	_check("Continue opens Saved games", mm._menu_leaf == "saves")
	var leaf := mm._menu_center.find_child("Leaf_saves", true, false)
	_check("Saved games is centred", leaf != null and _leaf_centre(leaf).distance_to(_mid()) < 1.5, _leaf_centre(leaf) if leaf != null else "")
	await _shot("saved_games_three_entries")


# #53: the resume lobby
func _resume_lobby() -> void:
	_wipe()
	_series("steam", "2026-12-10T10:00:00", [PlayerProfile.display_name(), "Mira"], [2, 1], 5, 12)
	var mm := await _menu()
	mm.continue_button.pressed.emit()
	await _wait(0.8)
	_check("Continue series opens the lobby", mm.page == "host" and mm.lobby_resume_id() != "")
	await _shot("resume_lobby_steam_off")
	# As it looks with Steam on: the saved opponent not joined yet, then joined and ready.
	var st := {"role": "host", "in_lobby": true, "best_of": 5, "deck_mode": "starter", "deck_modes": ["starter", "starter"],
		"host_name": PlayerProfile.display_name(), "guest_name": "", "guest_joined": false, "guest_ready": false,
		"can_start": false, "connected": true, "closed": false, "spectator": false, "resume": true, "scores": [2, 1]}
	mm.set_lobby(st)
	await _wait(0.3)
	await _shot("resume_lobby_host_waiting")
	st["guest_joined"] = true
	st["guest_ready"] = true
	st["guest_name"] = "Mira"
	st["can_start"] = true
	mm.set_lobby(st)
	await _wait(0.3)
	await _shot("resume_lobby_host_ready")
	# The saved opponent's own view (guest).
	mm = await _menu()
	mm.open_guest_lobby()
	await _wait(0.6)
	mm.set_lobby({"role": "guest", "in_lobby": true, "best_of": 5, "deck_mode": "starter", "deck_modes": ["starter", "starter"],
		"host_name": "Ana", "guest_name": PlayerProfile.display_name(), "guest_joined": true, "guest_ready": false,
		"can_start": false, "connected": true, "closed": false, "spectator": false, "resume": true, "scores": [1, 2]})
	await _wait(0.3)
	await _shot("resume_lobby_guest")
	# Someone else's saved series: they can watch.
	mm.set_lobby({"role": "guest", "in_lobby": true, "best_of": 5, "deck_mode": "starter", "deck_modes": ["starter", "starter"],
		"host_name": "Ana", "guest_name": "Mira", "guest_joined": false, "guest_ready": false,
		"can_start": false, "connected": true, "closed": false, "spectator": true, "resume": true, "scores": [1, 2]})
	await _wait(0.3)
	await _shot("resume_lobby_spectator")
	mm.open_page("online")
	await _wait(0.3)


# #21: Settings centred on every screen it opens from
func _settings_everywhere() -> void:
	_wipe()
	var mm := await _menu()
	mm.pick("settings")
	await _wait(0.6)
	var leaf := mm._menu_center.find_child("Leaf_settings", true, false)
	_check("main menu: Settings centred", _leaf_centre(leaf).distance_to(_mid()) < 1.5, _leaf_centre(leaf))
	await _shot("settings_centred_main_menu")
	mm.step_back()
	await _wait(0.3)
	mm.open_page("solo")
	await _wait(0.5)
	mm.toggle_cog_menu(mm.page_view.cog)
	mm.pick("settings")
	await _wait(0.6)
	leaf = mm._menu_center.find_child("Leaf_settings", true, false)
	_check("menu page: Settings centred", _leaf_centre(leaf).distance_to(_mid()) < 1.5, _leaf_centre(leaf))
	await _shot("settings_centred_menu_page")
	# The campaign map.
	main._go(func(): main._show_campaign_map(CampaignRun.create("WOODMAP1")))
	await _until(func(): return main.menu is CampaignMapScreen, 5.0)
	await _idle()
	var host: MenuCog.SectionHost = main.menu.open_settings()
	await _wait(0.6)
	_check("campaign map: Settings centred", _leaf_centre(host.panel).distance_to(_mid()) < 1.5, _leaf_centre(host.panel))
	await _shot("settings_centred_campaign_map")
	host.close()
	await _wait(0.3)
	main.campaign = null
	CampaignRun.delete_save()
	# The collection and the deck builder (their top bars' menu buttons).
	for which in ["collection", "deck_builder"]:
		if which == "collection":
			main._go(main._show_card_list, true)
		else:
			main._go(func(): main._open_deck_builder(), true)
		await _until(func(): return main.menu is CardListScreen if which == "collection" else main.menu is DeckBuilder, 5.0)
		await _idle()
		var cogs: Array = main.menu.find_children("*", "MenuCog", true, false)
		_check("%s has the burger" % which, not cogs.is_empty() and (cogs[0] as MenuCog).icon_name == "menu")
		var cog := cogs[0] as MenuCog
		cog.open_section("settings")
		await _wait(0.6)
		_check("%s: Settings centred" % which, _leaf_centre(cog.section.panel).distance_to(_mid()) < 1.5, _leaf_centre(cog.section.panel))
		await _shot("settings_centred_" + which)
		cog.section.close()
		await _wait(0.3)
	# A match against the bot: the in-game Settings.
	main._go(func(): main._start_bot({"seed": 5, "best_of": 3, "deck_mode": "starter"}))
	await _until(func(): return main.screen != null, 5.0)
	await _idle()
	await _wait(1.0)
	var gm: GameMenu = main.screen.menu
	gm._show_popup(gm.settings_popup)
	await _wait(0.8)
	var c: Vector2 = gm.settings_popup.get_global_rect().get_center()
	_check("match: Settings centred", c.distance_to(_mid()) < 2.0, c)
	await _shot("settings_centred_match")
	gm.close_settings()
