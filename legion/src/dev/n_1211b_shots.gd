extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 11 Dec 2026, group N (the menu popover: Main menu in Credits'
## place; Credits at the foot of Settings), through the real Main scene with Steam off:
##   the card list's menu (Settings, Main menu, Quit to desktop) and the main menu's front page menu (no Main menu);
##   Settings with Credits at its foot (over the card list and on the main menu); Credits opened from it; Main menu
##   from the card list reaching the main menu's front page.
## Run NOT headless:
##   godot --path legion -s res://src/dev/n_1211b_shots.gd -- <absolute output dir> --no-steam
## Uses its own saves directory and profile (never the player's). Prints CHECK lines and a summary.

const SAVES := "user://n_1211b_shots_saves"
const PROFILE := "user://n_1211b_shots_profile.cfg"
const TAG := "_2026_12_11b"

var out_dir := ""
var main: Node
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://n_1211b"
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
	create_timer(120.0).timeout.connect(func(): quit())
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
	await _wait(0.4)


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])


func run() -> void:
	_wipe()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	await _idle()
	await _front_page()
	await _sub_screen()
	_wipe()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("N 1211b DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


func _front_page() -> void:
	var mm := main.menu as MainMenu
	mm.toggle_cog_menu()
	await _wait(0.4)
	_check("front page menu: Settings, Quit to desktop", mm.cog_menu.rows.map(func(r): return r.id) == ["settings", "quit"])
	var img := await _shot("menu_popover_front_page")
	_zoom(img, Rect2(1250, 20, 350, 200), 2.0, "menu_popover_front_page_zoom")
	mm.cog_menu.close()
	await _wait(0.3)
	mm.open_settings()
	await _wait(0.6)
	_check("main menu Settings has Credits", mm.find_child(MenuCog.CREDITS_BUTTON, true, false) != null)
	await _shot("settings_credits_button_main_menu")
	(mm.find_child(MenuCog.CREDITS_BUTTON, true, false) as GiltButton).pressed.emit()
	await _wait(0.6)
	_check("main menu: Credits from Settings", mm._menu_leaf == "credits")
	await _shot("credits_from_settings_main_menu")
	mm.step_back()
	await _wait(0.5)
	_check("main menu: Credits closes back to Settings", mm._menu_leaf == "settings")
	mm.step_back()
	await _wait(0.4)


func _sub_screen() -> void:
	main._go(main._show_card_list, true)
	await _until(func(): return main.menu is CardListScreen, 5.0)
	await _idle()
	var cog := main.menu.find_children("*", "MenuCog", true, false)[0] as MenuCog
	cog.toggle_menu()
	await _wait(0.4)
	_check("card list menu: Settings, Main menu, Quit to desktop",
		cog.dropdown.rows.map(func(r): return r.label) == ["Settings", "Main menu", "Quit to desktop"])
	var img := await _shot("menu_popover_sub_screen")
	_zoom(img, Rect2(1250, 20, 350, 220), 2.0, "menu_popover_sub_screen_zoom")
	cog.dropdown.rows[0].pressed.emit()
	await _wait(0.6)
	_check("card list: Settings open", cog.section_open())
	img = await _shot("settings_credits_button")
	_zoom(img, Rect2(500, 640, 600, 200), 2.0, "settings_credits_button_zoom")
	(cog.section.find_child(MenuCog.CREDITS_BUTTON, true, false) as GiltButton).pressed.emit()
	await _wait(0.7)
	_check("card list: Credits in Settings' place", cog.section.section_id == "credits")
	await _shot("credits_from_settings")
	cog.section.step_back()
	await _wait(0.6)
	_check("card list: back to Settings", cog.section.section_id == "settings")
	cog.section.close()
	await _wait(0.4)
	cog.toggle_menu()
	await _wait(0.3)
	cog.dropdown.rows[1].pressed.emit()
	await _until(func(): return main.menu is MainMenu, 5.0)
	await _idle()
	_check("Main menu reached the front page", main.menu is MainMenu and (main.menu as MainMenu).page == "")
	await _shot("menu_popover_main_menu_reached")
