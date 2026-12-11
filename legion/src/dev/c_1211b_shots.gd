extends SceneTree
## Dev-only windowed evidence for group C of the owner's feedback of 11 Dec 2026 (design/owner-feedback-2026-12-11.md):
##   #1  the gem shop opened from the Decks page's and the game history's gems (over them), #17 its round close;
##   #4  a menu screen's menu with Quit to desktop; #15 Saved games' Abandon and its "Abandon series?" question;
##   #6  the deck stage's New Deck tile, the builder over the series, and the saved deck chosen back on the stage.
## Run NOT headless (through the focus-safe wrapper):
##   godot --path legion -s res://src/dev/c_1211b_shots.gd -- <absolute output dir> [--only=<step>]
## Steps: shop, menu, saves, lobby. Uses its own profile and saves; decks and the collection are the test files.

const SAVES := "user://c_1211b_shots_saves"
const PROFILE := "user://c_1211b_shots_profile.cfg"
const DECK := "Ember Vanguard"

var out_dir := ""
var only := ""
var main: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://c_1211b"
	for a in args:
		if String(a).begins_with("--only="):
			only = String(a).split("=")[1]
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
	create_timer(200.0).timeout.connect(func(): quit())   # never hang a shell
	_go.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String, settle: int = 40) -> void:
	await _frames(settle)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _go() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	if only in ["", "shop"]:
		await _shop()
	if only in ["", "menu"]:
		await _menu()
	if only in ["", "saves"]:
		await _saves()
	if only in ["", "lobby"]:
		await _lobby()
	quit()


func _screen_gems() -> GiltTopBar.GemCount:
	return main.menu.header.find_child("Gems", true, false) as GiltTopBar.GemCount


func _shop() -> void:
	main._show_decks()
	await _frames(20)
	var shop: GemShopScreen = _screen_gems().activate()
	await _shot("gem_shop_over_decks_2026_12_11b", 70)
	shop._on_back()
	await _frames(20)
	await _shot("gem_shop_closed_back_on_decks_2026_12_11b", 10)
	main._show_history()
	await _frames(20)
	shop = _screen_gems().activate()
	# The round close lit as the pointer is over it (#17).
	shop.close_button._hover = true
	shop.close_button.queue_redraw()
	await _shot("gem_shop_over_history_close_2026_12_11b", 70)
	shop._on_back()
	await _frames(20)


func _menu() -> void:
	main._show_card_list()
	await _frames(30)
	main.menu.header.cog.toggle_menu()
	var dd: GiltDropdown = main.menu.header.cog.dropdown
	dd.rows[2].grab_focus()   # lit as under the pointer
	await _shot("menu_quit_to_desktop_card_list_2026_12_11b", 30)
	dd.close()
	await _frames(10)


func _saves() -> void:
	var s := Series.new()
	s.setup({"seed": 1211, "best_of": 3, "deck_mode": "starter", "mode": "bot", "names": [PlayerProfile.display_name(), "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)
	CampaignRun.create("WOODMAP1").save()
	main._show_menu()
	await _frames(20)
	var mm: MainMenu = main.menu
	mm.pick("saves")
	await _shot("saved_games_abandon_rows_2026_12_11b", 40)
	var row := mm._menu_center.find_child("SavedSeries", true, false)
	(row.find_child("Abandon", true, false) as GiltButton).pressed.emit()
	await _shot("saved_games_abandon_series_confirm_2026_12_11b", 40)
	mm._abandon_confirm.press("Abandon")
	await _shot("saved_games_after_abandon_2026_12_11b", 30)
	CampaignRun.delete_save()


func _lobby() -> void:
	# Two of the player's decks on the Custom tab (the test decks file), a two-player series on its deck stage.
	CardDB.ensure_loaded()
	DeckStore.delete_deck(DECK)
	for id in [7, 9, 12, 36]:
		while CardCollection.owned_count(id) < 2:
			CardCollection.grant(id)
	DeckStore.save_deck("Stormcallers", [9, 9, 12, 12, 7])
	DeckStore.save_deck("Ashen Court", [36, 36, 7, 12])
	main._start_scripted({"seed": 1211, "best_of": 3, "deck_mode": "starter", "mode": "steam",
		"names": [PlayerProfile.display_name(), "Mira"]})
	await _frames(30)
	var gs: GameScreen = main.screen
	var decks := gs.overlays.decks
	decks.tab = "custom"
	gs.overlays.refresh()
	await _shot("lobby_deck_select_new_deck_tile_2026_12_11b", 40)
	var lb := decks.open_new_deck()
	await _frames(20)
	for id in [7, 7, 9, 12, 36]:
		lb.builder.add_card(id)
	lb.builder.title_edit().set_value(DECK)
	await _shot("lobby_new_deck_builder_2026_12_11b", 40)
	lb.builder._on_save_pressed()
	await _shot("lobby_new_deck_chosen_2026_12_11b", 50)
	for n in [DECK, "Stormcallers", "Ashen Court"]:
		DeckStore.delete_deck(n)
