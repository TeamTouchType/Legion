extends SceneTree
## Dev-only windowed evidence of the main menu after the owner's notes of 9 Dec 2026, batch 4: the top level and
## its gem count (live: a claim bumps it), the cog dropdown (Settings, Credits, Quit), the profile chooser and
## each panel it opens (profile dialog with its centred Save, Customisation, Statistics), the Play / Single player
## / Multiplayer pages (Practice over Versus Bot; Join left of Host) and each pennant's art crop, the bigger back
## crumbs (a page's and a sub-screen top bar's), the New campaign and Current campaign panels (centred header,
## no close, no seed, centred buttons), the campaign Options (one button, centred) and other one-button modals.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1209_menu_b4_shots.gd -- <absolute output dir> [steam] [pages]
## "pages" starts at the pages (10_play_page onwards), "chooser" shoots the top level and the profile chooser only.
## Uses its own saves directory and profile file (never the player's).

const SAVES := "user://fb1209_b4_shots_saves"
const PROFILE := "user://fb1209_b4_shots_profile.cfg"
const STATS := "user://fb1209_b4_shots_stats.json"

var out_dir := ""
var host: Control
var mm: MainMenu
var _img: Image


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1209_b4"
	if "steam" in args:
		SteamBridge.init()
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String) -> void:
	await _wait(0.6)
	await _frames(3)
	# Draw now rather than await frame_post_draw: an occluded window (the run is kept in the background so the
	# owner keeps focus) is not drawn by the main loop, and frame_post_draw would never come.
	RenderingServer.force_draw(false)
	_img = root.get_texture().get_image()
	_img.save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


## Saves region `r` of the last shot, scaled by `k`.
func _crop(n: String, r: Rect2, k: float = 2.0) -> void:
	var ri := Rect2i(r.position.floor(), r.size.ceil()).intersection(Rect2i(Vector2i.ZERO, _img.get_size()))
	var c := _img.get_region(ri)
	if k != 1.0:
		c.resize(int(c.get_width() * k), int(c.get_height() * k), Image.INTERPOLATE_LANCZOS)
	c.save_png(out_dir.path_join(n + ".png"))
	print("CROP ", n)


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e)
	await _frames(2)


func _away() -> void:
	await _move(Vector2(1590, 990))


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


func _save_series() -> void:
	var sr := Series.new()
	sr.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Player", "Bot"]})
	sr.submit(0, {"t": "pick_starter", "index": 0})
	sr.submit(1, {"t": "pick_starter", "index": 1})
	sr.submit(1, {"t": "concede"})
	sr.scores = [2, 1]
	sr.game_no = 3
	SeriesStore.save(sr)


func _clear_saves() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(fn))


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	SeriesStore.DIR = SAVES
	PlayerStats.PATH = STATS
	PlayerProgress.persist = false
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	PlayerProfile.path_override = PROFILE
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	GemBank.set_total(1240)
	MenuCardFan.showcase_seed = 3
	SteamBridge.fake_friends = []   # Steam is off in these shots: no friends either (design review m12)
	_clear_saves()
	var args := OS.get_cmdline_user_args()
	if "pages" in args:
		await _menu()
		await run_pages()
		return
	# ---- the top level, the gem count (live), the back-less bar.
	await _menu()
	await _away()
	await _shot("01_main_menu")
	_crop("01b_top_bar_gems", Rect2(1240, 0, 360, 72))
	GemBank.add(35)
	await _shot("01c_main_menu_gems_after_claim")
	_crop("01d_top_bar_gems_after_claim", Rect2(1240, 0, 360, 72))
	# ---- the cog dropdown: Settings, Credits, Quit.
	mm.toggle_cog_menu()
	await _shot("02_cog_dropdown")
	_crop("02b_cog_dropdown_crop", Rect2(1240, 0, 360, 260), 1.5)
	mm.toggle_cog_menu()
	await _frames(4)
	# ---- the profile chooser and each panel it opens.
	var prof := mm.top_bar.left_box.get_node("Profile") as Control
	await _move(prof.get_global_rect().get_center())
	await _shot("03_profile_block_hover")
	await _away()
	var pm := mm.open_profile_menu()
	await _shot("04_profile_chooser")
	await _move(pm.row_for("customisation").get_global_rect().get_center())
	await _shot("04b_profile_chooser_row_hover")
	_crop("04c_profile_chooser_crop", pm.panel.get_global_rect().grow(24.0), 1.5)
	# The fan holds still under the dim with the pointer on it (batch 4).
	await _move(Vector2(1380, 420))
	await _wait(0.4)
	await _move(Vector2(1381, 421))
	print("fan under chooser: splayed=", mm.card_fan.splayed, " paused=", mm.card_fan.is_paused())
	await _shot("04d_profile_chooser_pointer_on_fan")
	await _away()
	pm.pick("profile")
	await _shot("05_profile_dialog_from_chooser")
	_crop("05b_profile_dialog_footer_centred", mm._dialog.panel.get_global_rect().grow(12.0), 1.0)
	mm.step_back()
	await _wait(0.3)
	pm = mm.open_profile_menu()
	await _wait(0.3)
	pm.pick("customisation")
	await _shot("06_customisation_from_chooser")
	mm.step_back()
	await _wait(0.3)
	pm = mm.open_profile_menu()
	await _wait(0.3)
	pm.pick("stats")
	await _shot("07_statistics_from_chooser")
	mm.step_back()
	await _wait(0.3)
	await _shot("07b_back_to_menu_after_statistics")
	# ---- other one-button modals: Credits (Close), a one-choice confirm.
	mm.pick("credits")
	await _shot("08_credits_one_button")
	mm.step_back()
	await _wait(0.3)
	ConfirmDialog.open_choices(mm, "Lobby closed", "Your friend left the lobby.", [ConfirmDialog.choice("OK")], "Online")
	await _shot("09_confirm_one_choice")
	(mm.find_child("ConfirmDialog", true, false) as ConfirmDialog).close()
	await _wait(0.3)
	mm.pick("settings")
	await _shot("09b_settings_two_buttons")
	mm.step_back()
	await _wait(0.3)
	# ---- the saved series list (no bottom Close).
	_save_series()
	await _menu()
	await _away()
	mm.pick("saves")
	await _shot("09c_saved_series")
	mm.step_back()
	_clear_saves()
	await _menu()
	if "chooser" in args:
		_finish()
		return
	await run_pages()


func _finish() -> void:
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	_clear_saves()
	quit()


## The pages onwards (see the header).
func run_pages() -> void:
	# ---- the pages, the pennants and their crops, the crumbs.
	mm.pick("@play")
	await _shot("10_play_page")
	_crop("10b_page_crumb", Rect2(40, 90, 360, 60))
	for n in ["tutorial", "solo", "online"]:
		_crop("10c_pennant_" + n, (mm.banners[n] as Control).get_global_rect(), 1.0)
	mm.pick("@solo")
	await _shot("11_single_player_page")
	for n in ["campaign", "bot"]:
		_crop("11b_pennant_" + n, (mm.banners[n] as Control).get_global_rect(), 1.0)
	await _move((mm.banners["bot"] as Control).get_global_rect().get_center())
	await _shot("11c_single_player_bot_hover")
	await _away()
	mm.pick("@bot")
	await _shot("11d_versus_bot_panel")
	mm._rows_decks.buttons[1].pressed.emit()   # the player clicks the Draft tile
	await _shot("11e_versus_bot_panel_draft")
	mm._rows_decks.buttons[0].pressed.emit()
	mm.open_page("online")
	await _shot("12_multiplayer_page")
	for n in ["join", "host"]:
		_crop("12b_pennant_" + n, (mm.banners[n] as Control).get_global_rect(), 1.0)
	mm.open_page("host")
	await _shot("12c_host_lobby")
	mm.open_page("join")
	await _shot("12d_join_no_friends")
	# ---- campaign: new, its Options (one button, centred), a saved run.
	mm.open_page("campaign")
	await _shot("13_new_campaign")
	_crop("13b_new_campaign_crop", Rect2(420, 260, 760, 300), 1.5)
	var opts := mm.open_campaign_options()
	var seed := opts.find_child("Seed", true, false) as LineEdit
	seed.text = "WYRM-HAWK"
	seed.text_changed.emit(seed.text)
	await _shot("14_campaign_options_seed")
	opts.close()
	await _shot("15_new_campaign_seed_set_not_shown")
	var cr := CampaignRun.create("WYRMHAWK")
	cr.gold = 145
	cr.hp = 41
	cr.save()
	mm.open_page("")
	await _menu()
	mm.pick("@campaign")
	await _away()
	await _shot("16_current_campaign")
	_crop("16b_current_campaign_crop", Rect2(420, 260, 760, 340), 1.5)
	CampaignRun.delete_save()
	# ---- a sub-screen's top bar (the collection's): the bigger back crumb and the gem count.
	host.queue_free()
	host = null
	await _frames(2)
	var sub := Control.new()
	sub.size = Vector2(1600, 1000)
	root.add_child(sub)
	sub.add_child(GiltBackdrop.new("menu_page"))
	var bar := GiltTopBar.new("Main menu", "Collection")
	sub.add_child(bar)
	bar.size = Vector2(1600, GiltTopBar.H)
	await _shot("17_sub_screen_top_bar")
	_crop("17b_sub_screen_back_crumb", Rect2(0, 0, 420, 72))
	sub.queue_free()
	_finish()
