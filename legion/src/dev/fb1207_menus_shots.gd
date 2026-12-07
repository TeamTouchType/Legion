extends SceneTree
## Dev-only windowed evidence of the menus after the owner's feedback of 7 Dec 2026
## (design/ui-feedback-2026-12-07.md: MM1-MM7, HG1, HG2, O30, G1's display side). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_menus_shots.gd -- <absolute output dir> [only]
## Writes one 1600x1000 PNG per screen and state: the main menu at rest and with its fan hovered, the cog
## dropdown with the cog held lit, Play / Online / Host Game / Versus Bot / Join / Tutorial with their cog,
## the Host Game lobby with Start battle at rest and hovered, the cards / decks / deck builder bars with
## their cog and a cog section opened over a sub-screen, and Gilt line buttons at rest and hovered (with
## zoomed crops). Uses its own saves and statistics files and fake Steam friends.

const SAVES := "user://fb1207_menus_shots_saves"
const STATS := "user://fb1207_menus_shots_stats.json"

var out_dir := ""
var only := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_menus"
	only = args[1] if args.size() > 1 and args[1] != "all" else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _want(n: String) -> bool:
	return only == "" or n.begins_with(only)


func _shot(n: String) -> void:
	await _wait(0.5)
	await _frames(3)
	await RenderingServer.frame_post_draw
	if _want(n):
		root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
		print("SHOT ", n)


## A 2x zoom of `rect` of the current frame, saved as `n`.
func _crop(n: String, rect: Rect2i, zoom: int = 2) -> void:
	await RenderingServer.frame_post_draw
	if not _want(n):
		return
	var img := root.get_texture().get_image().get_region(rect)
	img.resize(rect.size.x * zoom, rect.size.y * zoom, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e)
	await _frames(2)


func _hover(c: Control) -> void:
	await _move(c.get_global_rect().get_center())


func _unhover() -> void:
	await _move(Vector2(1590, 990))


func _clear_host() -> void:
	if host != null:
		host.queue_free()
		await _frames(2)
	host = Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)


func _menu() -> void:
	await _clear_host()
	mm = MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	await _frames(4)


func _clear_saves() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(fn))


func _save_series() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Fergus", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	s.scores = [2, 1]
	s.game_no = 3
	SeriesStore.save(s)


func _cog_shot(n: String, cog: Control) -> void:
	await _hover(cog)
	await _shot(n)
	await _unhover()


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	SeriesStore.DIR = SAVES
	PlayerStats.PATH = STATS
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	SteamBridge.fake_friends = load("res://src/dev/menus_feedback_shots.gd").design_friends()
	_clear_saves()
	_save_series()
	# The main menu: at rest, the line button hovered, the fan hovered (centre, then a side card).
	await _menu()
	await _unhover()
	await _shot("01_main_menu")
	await _crop("01z_title_rule", Rect2i(100, 170, 580, 200))
	await _crop("02z_line_button_rest", Rect2i(100, 390, 460, 110))
	await _hover(mm.continue_button)
	await _wait(0.4)
	await _shot("02_main_menu_line_button_hover")
	await _crop("02z_line_button_hover", Rect2i(100, 390, 460, 110))
	await _move(Vector2(1130, 420))
	await _wait(0.5)
	await _shot("03_main_menu_fan_hover_centre")
	await _move(Vector2(830, 560))
	await _wait(0.5)
	await _shot("04_main_menu_fan_hover_left")
	await _move(Vector2(1450, 560))
	await _wait(0.5)
	await _shot("05_main_menu_fan_hover_right")
	await _unhover()
	await _wait(0.5)
	# The cog dropdown: the pointer on a row, the cog stays lit (O30).
	mm.toggle_cog_menu()
	await _frames(3)
	await _hover(mm.cog_menu.rows[0])
	await _shot("06_cog_menu_open_cog_lit")
	await _crop("06z_cog_lit", Rect2i(1300, 0, 300, 260))
	await _hover(mm.cog)
	await _shot("07_cog_menu_pointer_on_cog")
	mm.cog_menu.close()
	await _unhover()
	mm.open_settings()
	await _shot("08_settings")
	mm.step_back()
	# Play and its cog.
	mm.pick("@play")
	await _wait(0.6)
	await _shot("10_play")
	await _cog_shot("11_play_cog_hover", mm.page_view.cog)
	mm.toggle_cog_menu()
	await _frames(3)
	await _hover(mm.cog_menu.rows[1])
	await _shot("12_play_cog_menu")
	mm.cog_menu.chosen.emit("customisation")
	mm.cog_menu.close()
	await _unhover()
	await _shot("13_play_customisation_over_page")
	mm.step_back()
	# Online.
	mm.pick("@online")
	await _wait(0.6)
	await _shot("20_online")
	# Host Game (HG1 no rule, HG2 Start battle).
	mm.pick("@host")
	await _shot("30_host_game")
	var ms := load("res://src/dev/menus_feedback_shots.gd")
	mm.set_lobby(ms.lobby_state("host", true, true))
	await _shot("31_host_guest_ready_start_rest")
	await _crop("31z_start_battle_rest", Rect2i(840, 760, 340, 110))
	var start := mm.page_view.find_child("Start", true, false) as Control
	await _hover(start)
	await _wait(0.4)
	await _shot("32_host_guest_ready_start_hover")
	await _crop("32z_start_battle_hover", Rect2i(840, 760, 340, 110))
	await _unhover()
	mm.set_lobby(ms.lobby_state("host", false, false))
	await _shot("33_host_waiting_disabled")
	mm.step_back()
	mm.pick("@join")
	await _shot("40_join_game")
	mm.pick("@bot")
	await _shot("50_versus_bot")
	mm.pick("@play")
	await _wait(0.6)
	await _shot("51_play_bot_footer")
	mm.pick("@tutorial")
	await _shot("60_tutorial")
	# The sub-screens: their bar's cog, a section over them.
	await _clear_host()
	var dl := DeckListScreen.new()
	host.add_child(dl)
	await _frames(6)
	await _shot("70_decks")
	await _cog_shot("71_decks_cog_hover", dl.header.cog)
	dl.header.cog.toggle_menu()
	await _frames(3)
	await _hover(dl.header.cog.dropdown.rows[0])
	await _shot("72_decks_cog_menu")
	dl.header.cog.dropdown.rows[0].pressed.emit()
	await _unhover()
	await _shot("73_decks_settings_over_screen")
	dl.header.cog.section.close()
	await _wait(0.3)
	dl.header.cog.open_section("stats")
	await _shot("74_decks_statistics_over_screen")
	dl.header.cog.section.close()
	await _clear_host()
	var cl := CardListScreen.new()
	host.add_child(cl)
	await _frames(6)
	await _shot("75_cards")
	await _clear_host()
	var db := DeckBuilder.new()
	host.add_child(db)
	db.new_deck()
	await _frames(6)
	await _shot("76_deck_builder")
	await _clear_host()
	# A confirm dialog's line button at rest and hovered.
	var d := ConfirmDialog.open(host, "Leave series?", "Leave this series?", "Leave and continue", func(): pass, "Stay", "Leave series", "primary")
	await _wait(0.4)
	await _shot("80_confirm_line_button_rest")
	var b: Control = d.button_for("Leave and continue")
	if b != null:
		await _hover(b)
		await _wait(0.4)
		await _shot("81_confirm_line_button_hover")
	await _unhover()
	SteamBridge.fake_friends = []
	print("DONE")
	quit()
