extends SceneTree
## Dev-only windowed evidence of the main menu after the owner's feedback of 9 Dec 2026: Continue as an item
## above Play, the Play / Single player / Multiplayer pages (pennant texts, Campaign left of Versus Bot), the
## new-campaign panel and its Options dialog (with a seed typed, and the seed on the panel after), the
## panel with a saved run (the gem for gold), and the profile dialog (Steam avatar first while Steam is up)
## and the top bar after a new name and icon are saved. Run NOT headless:
##   godot --path legion -s res://src/dev/fb1209_menu_shots.gd -- <absolute output dir> [nosteam] [fb3]
## With "fb3" (the owner's second notes of 9 Dec 2026) it shoots instead: the profile dialog with an icon over
## the card fan hovered (no card above the dialog), the run-in-progress campaign panel (coins for gold, Abandon
## and Continue), the "Abandon campaign?" confirm, the new-run panel after abandoning, the host lobby (Start
## battle centred) and the guest's lobby (Ready up centred).
## Uses its own saves directory and profile file (never the player's).

const SAVES := "user://fb1209_menu_shots_saves"
const PROFILE := "user://fb1209_menu_shots_profile.cfg"
const STATS := "user://fb1209_menu_shots_stats.json"

var out_dir := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1209_menu"
	if not ("nosteam" in args):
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
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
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
	SteamBridge.fake_friends = load("res://src/dev/menus_feedback_shots.gd").design_friends()
	_clear_saves()
	if "fb3" in OS.get_cmdline_user_args():
		await run_fb3()
		return
	_save_series()
	# ---- the top level: Continue above Play.
	await _menu()
	await _move(Vector2(1590, 990))
	await _shot("01_main_menu_continue")
	await _move(mm.continue_button.get_global_rect().get_center())
	await _shot("01b_main_menu_continue_hover")
	await _move(Vector2(1590, 990))
	# ---- the pages.
	mm.pick("@play")
	await _shot("02_play_page")
	mm.pick("@solo")
	await _shot("03_single_player_page")
	mm.pick("@online")
	await _shot("04_multiplayer_page")
	mm.pick("@host")
	await _shot("04b_host_game_crumb")
	# ---- the new-campaign panel and its Options.
	mm.pick("@campaign")
	await _shot("05_new_campaign")
	var opts := mm.open_campaign_options()
	await _shot("06_campaign_options_empty")
	var seed := opts.find_child("Seed", true, false) as LineEdit
	seed.text = "WYRM-HAWK"
	seed.text_changed.emit(seed.text)
	await _shot("06b_campaign_options_seed")
	opts.close()
	await _shot("07_new_campaign_with_seed")
	# ---- a saved run: Current run, its figures (the gem for gold), Options, Start run, Continue.
	var cr := CampaignRun.create("WYRMHAWK")
	cr.gold = 145
	cr.hp = 41
	cr.save()
	mm.open_page("")
	await _menu()
	mm.pick("@campaign")
	await _shot("08_campaign_saved_run")
	CampaignRun.delete_save()
	# ---- the profile.
	await _menu()
	var prof := mm.top_bar.left_box.get_node("Profile") as Control
	await _move(prof.get_global_rect().get_center())
	await _shot("09_profile_block_hover")
	await _move(Vector2(1590, 990))
	var d := mm.open_profile()
	await _shot("10_profile_dialog")
	# Owner, 14 Dec 2026, #12: the picker lists the Steam avatar and the unlocked card icons only.
	if d.choices.size() > 1:
		d.pick(d.choices[1].icon_id)
	d.name_field.text = "Ser Wyn"
	d.name_field.text_changed.emit(d.name_field.text)
	if not d.choices.is_empty():
		await _move(d.choices[d.choices.size() - 1].get_global_rect().get_center())
	await _shot("10b_profile_dialog_picked")
	d.save()
	await _move(Vector2(1590, 990))
	await _shot("11_main_menu_after_profile_save")
	# ---- the lobby's "you" seat with the chosen name and icon.
	mm.pick("@bot")
	await _shot("12_versus_bot_you_seat")
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	_clear_saves()
	quit()


## The owner's second notes of 9 Dec 2026 (see the header).
func run_fb3() -> void:
	MenuCardFan.showcase_seed = 3
	# ---- the profile dialog, the pointer on an icon over the card fan.
	await _menu()
	await _move(Vector2(1590, 990))
	var d := mm.open_profile()
	await _wait(0.4)
	var over: Control = d.choices[d.choices.size() - 1]
	for c in d.choices:
		if c.get_global_rect().get_center().x > 1000.0 and c.get_global_rect().get_center().y > 420.0:
			over = c
			break
	await _move(over.get_global_rect().get_center())
	await _wait(0.5)
	await _move(over.get_global_rect().get_center() + Vector2(1, 0))
	print("fan splayed=", mm.card_fan.splayed, " hovered=", mm.card_fan.hovered, " name focus=", d.name_field.has_focus())
	await _shot("01_profile_dialog_icon_hovered")
	d.close()
	await _move(Vector2(1590, 990))
	# ---- a run in progress.
	var cr := CampaignRun.create("WYRMHAWK")
	cr.gold = 145
	cr.hp = 41
	cr.save()
	await _menu()
	mm.pick("@campaign")
	await _shot("02_campaign_run_in_progress")
	var ab := mm.page_view.find_child("Abandon", true, false) as Control
	await _move(ab.get_global_rect().get_center())
	await _shot("02b_campaign_run_in_progress_abandon_hover")
	await _move(Vector2(1590, 990))
	ab.emit_signal("pressed")
	await _shot("03_abandon_campaign_confirm")
	(mm.find_child("ConfirmDialog", true, false) as ConfirmDialog).press("Abandon")
	await _shot("04_new_campaign_after_abandon")
	# ---- the lobbies.
	mm.pick("@host")
	mm.set_lobby({"role": "host", "in_lobby": true, "best_of": 3, "deck_mode": "starter", "host_name": "Fergus",
		"guest_name": "Mira", "guest_joined": true, "guest_ready": true, "can_start": true, "connected": true,
		"closed": false, "spectator": false, "host_avatar": null, "guest_avatar": null})
	await _shot("05_host_lobby_start_battle")
	mm.open_guest_lobby()
	mm.set_lobby({"role": "guest", "in_lobby": true, "best_of": 3, "deck_mode": "starter", "host_name": "Mira",
		"guest_name": "Fergus", "guest_joined": true, "guest_ready": false, "can_start": false, "connected": true,
		"closed": false, "spectator": false, "host_avatar": null, "guest_avatar": null})
	await _shot("06_guest_lobby_ready_up")
	CampaignRun.delete_save()
	_clear_saves()
	quit()
