extends SceneTree
## Dev-only windowed evidence for owner feedback 14 Dec 2026: #11 (the main menu's front page without the menu
## button, Settings in its list above Quit, Settings opened from it) and #12 (the player icon picker: the Steam
## avatar first, then the card icons, one list, no header, no default portraits). Run NOT headless:
##   godot --path legion -s res://src/dev/b1214_menu_shots.gd -- <absolute output dir> [nosteam]
## Uses its own saves, profile and collection files (never the player's).

const SAVES := "user://b1214_menu_shots_saves"
const PROFILE := "user://b1214_menu_shots_profile.cfg"
const STATS := "user://b1214_menu_shots_stats.json"
const COLLECTION := "user://b1214_menu_shots_collection.json"
const TAG := "_2026_12_14"

var out_dir := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://b1214_menu"
	if not ("nosteam" in args):
		SteamBridge.init()
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	create_timer(90.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String) -> void:
	await _wait(0.7)
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(n + TAG + ".png"))
	print("SHOT ", n)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e)
	await _frames(2)


func _menu() -> void:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	mm = MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	await _frames(4)


func _clear(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(fn))
	SeriesStore.DIR = SAVES
	PlayerStats.PATH = STATS
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	PlayerProfile.path_override = PROFILE
	_clear(PROFILE)
	PlayerProfile.reset_cache()
	CardCollection.PATH = COLLECTION
	_clear(COLLECTION)
	CardCollection.reset_cache()
	# A played profile (no Tutorial item) with a saved series (Continue shows).
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Player", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	s.scores = [1, 0]
	s.game_no = 2
	SeriesStore.save(s)
	# ---- #11: the front page, Settings hovered, Settings open.
	await _menu()
	await _move(Vector2(1590, 990))
	await _shot("main_menu_front_page")
	var item: MenuItem = null
	for it in mm.menu_items():
		if it.label_text == "Settings":
			item = it
	if item != null:
		await _move(item.get_global_rect().get_center())
		await _shot("main_menu_settings_hover")
		item.pressed.emit()
		await _move(Vector2(1590, 990))
		await _shot("main_menu_settings_open")
		mm.step_back()
	# ---- #12: the icon picker, a profile with eleven card icons unlocked and an old default portrait saved.
	var ids := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if CardArt.has_art(id) and not CardCollection.is_free(id):
			ids.append(id)
		if ids.size() == 11:
			break
	var st := CardCollection.snapshot()
	for id in ids:
		st["mastery"][str(id)] = {"plays": 3, "wins": 0}
	var f := FileAccess.open(COLLECTION, FileAccess.WRITE)
	f.store_string(JSON.stringify(st))
	f.close()
	CardCollection.reset_cache()
	var cf := ConfigFile.new()
	cf.set_value(PlayerProfile.SECTION, PlayerProfile.KEY_ICON, "card:16")   # a removed default portrait
	cf.save(PROFILE)
	PlayerProfile.reset_cache()
	await _menu()
	await _move(Vector2(1590, 990))
	await _shot("profile_fallback_top_bar")
	var dlg := mm.open_profile()
	await _shot("profile_icon_picker")
	print("icon choices: ", PlayerProfile.icon_choices(), " in use: ", PlayerProfile.icon_id(), " steam: ", SteamBridge.available())
	dlg.close()
	# With Steam up (stood in for, so no persona or avatar of the machine's account is shot: the Steam slot shows its
	# loading glyph): the Steam avatar first, then the card icons.
	if not SteamBridge.available() and Engine.has_singleton("Steam"):
		SteamBridge._ok = true
		PlayerProfile.reset_cache()
		await _menu()
		await _move(Vector2(1590, 990))
		dlg = mm.open_profile()
		await _shot("profile_icon_picker_steam_first")
	print("icon choices: ", PlayerProfile.icon_choices(), " in use: ", PlayerProfile.icon_id(), " steam: ", SteamBridge.available())
	dlg.close()
	_clear(PROFILE)
	_clear(COLLECTION)
	_clear(STATS)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(fn))
	print("b1214 menu shots done")
	quit()
