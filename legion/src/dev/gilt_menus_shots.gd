extends SceneTree
## Dev-only windowed evidence of the Gilt menu screens (UI redesign, owner 5 Dec 2026), for design
## reviews against ~/Pictures/legion/screens/png. Run NOT headless:
##   godot --path legion -s res://src/dev/gilt_menus_shots.gd -- <absolute output dir> [only]
## Writes one 1600x1000 PNG per screen and state: the main menu with and without a saved series, each
## sub-level, every content panel (settings, customisation, statistics with data and empty, host game,
## join game, bot, hot-seat, LAN host / join, tutorial, credits, saved series), the table preview and
## a confirm dialog. Uses its own saves / statistics files (never the player's).

const SAVES := "user://gilt_menus_shots_saves"
const STATS := "user://gilt_menus_shots_stats.json"

var out_dir := ""
var only := ""
var host: Control
var mm: MainMenu


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://gilt_menus"
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String) -> void:
	await _wait(0.45)
	await _frames(3)
	await RenderingServer.frame_post_draw
	if only == "" or n.begins_with(only):
		root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
		print("SHOT ", n)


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


func _stats_data() -> void:
	PlayerStats.PATH = STATS
	PlayerStats.clear()
	CardDB.ensure_loaded()
	var ids := [216, 13, 97, 72, 20, 33]
	for i in 34:
		var won = [true, false, true, true, false, true, false][i % 7]
		var mode: String = ["steam", "bot", "steam", "lan"][i % 4]
		var plays := {str(ids[i % 3]): 3 + i % 4, str(ids[3]): 1}
		var cards := {}
		for c in ids:
			cards[str(c)] = 2
		PlayerStats.record_duel({"mode": mode, "won": won, "turns": 5 + (i * 7) % 18, "ms": 420000 + i * 23000,
			"tms": 160000 + i * 9000, "tn": 4 + i % 9, "deck": ["Embers of Drakmoor", "Wyrm Court"][i % 2], "cards": cards,
			"plays": plays, "summons": 6, "spells": 4, "damage": 120, "best_hit": 30 + i})
	for i in 9:
		PlayerStats.record_series(["steam", "bot"][i % 2], i % 3 != 0, [2, 1])
	PlayerStats.record_draft_pick(97)
	PlayerStats.record_draft_pick(97)
	PlayerStats.record_draft_done()


func run() -> void:
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	UIStyle.reduce_motion = false
	SeriesStore.DIR = SAVES
	TutorialProgress.persist = false
	TutorialProgress.reset_cache()
	TutorialProgress.mark_done(String(TutorialLessons.get_lesson(0)["id"]))
	TutorialProgress.mark_done(String(TutorialLessons.get_lesson(1)["id"]))
	_clear_saves()
	# Top level without and with a saved series.
	await _menu()
	await _shot("01_main_menu")
	_save_series()
	await _menu()
	await _shot("02_main_menu_saved")
	mm.pick("saves")
	await _shot("03_saved_series")
	mm.step_back()
	# Play.
	mm.pick("@play")
	await _shot("10_play")
	for t in ["host_online", "bot", "hotseat", "host_lan", "join_lan", "tutorial"]:
		mm.pick(t)
		await _shot("1%d_%s" % [["host_online", "bot", "hotseat", "host_lan", "join_lan", "tutorial"].find(t) + 1, t])
	mm.step_back()
	var lp := LobbyListPanel.new()
	host.add_child(lp)
	await _shot("17_join_searching")
	lp.show_lobbies([{"id": 1, "host": "Aldric", "members": 1}, {"id": 2, "host": "Morwen", "members": 2},
		{"id": 3, "host": "Thessaly", "members": 5}])
	await _shot("18_join_game")
	lp.queue_free()
	mm.back_out()
	# Decks.
	mm.pick("@decks")
	await _shot("20_decks")
	PlayerStats.PATH = STATS
	PlayerStats.clear()
	mm.pick("stats")
	await _shot("22_statistics_empty")
	mm.step_back()
	_stats_data()
	mm.pick("stats")
	await _wait(1.6)
	await _shot("21_statistics")
	mm.back_out()
	# Options.
	mm.pick("@options")
	await _shot("30_options")
	mm.pick("settings")
	await _shot("31_settings")
	mm.pick("customisation")
	await _shot("32_customisation")
	var pv := TablePreview.new().open(mm)
	await _shot("33_table_preview")
	pv.close()
	mm.pick("credits")
	await _shot("34_credits")
	mm.back_out()
	# A confirm dialog over the menu.
	var d := ConfirmDialog.open(host, "Delete save?", "Delete this saved series?", "Delete", func(): pass, "Cancel", "Leave series", "danger")
	await _shot("40_confirm")
	d.close(false)
	var d3 := ConfirmDialog.open_choices(host, "Leave the series?", "You can save the series and resume it later from the main menu.",
		[ConfirmDialog.choice("Save and quit", func(): pass, "primary"), ConfirmDialog.choice("Forfeit and quit", func(): pass, "danger"),
		ConfirmDialog.choice("Keep playing")], "Leave game")
	await _shot("41_confirm_choices")
	d3.close(false)
	_clear_saves()
	PlayerStats.clear()
	quit()
