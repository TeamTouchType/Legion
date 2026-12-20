extends SceneTree
## Dev-only windowed evidence of Versus Bot's Difficulty row (19 Dec 2026): the panel at rest, with Expert chosen, the
## Expert tooltip, the smallest window and the Saved games list. Uses its own saves and settings. Run NOT headless:
##   GODOT_BG_HOME=<empty dir> tools/godot_bg.sh --path legion -s res://src/dev/bot_levels_1219_shots.gd -- <absolute output dir>

const SAVES := "user://dev_saves_bot_levels"

var out_dir := ""
var main: Node


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.gui_embed_subwindows = true   # the tooltip is drawn inside the window, so the picture has it
	SeriesStore.DIR = SAVES
	PlayerProgress.persist = false
	SteamBridge._ok = false
	_resize(Vector2i(1600, 1000))
	run.call_deferred()
	create_timer(60.0).timeout.connect(func() -> void: quit(1))


func _resize(sz: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(sz)
	root.size = sz


func _shot(n: String) -> void:
	await create_timer(0.8).timeout
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)


func _point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func _save_series() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Aldric", "Bot"], "bot_level": "expert"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	while not (main.menu is MainMenu):
		await process_frame
	var mm := main.menu as MainMenu
	mm.open_page("bot")
	await _shot("1_panel_at_rest")
	mm.rows.decks.buttons[0].pressed.emit()
	var row := mm.page_view.find_child("BotLevel", true, false) as GiltSegments
	row.select(3)
	row.chosen.emit(3)
	await _shot("2_expert_chosen")
	var expert := row.buttons[3]
	_point(expert.get_global_rect().get_center())
	await create_timer(1.0).timeout
	await _shot("3_expert_tooltip")
	_point(Vector2(20, 980))
	_resize(Vector2i(1280, 800))
	await _shot("4_smallest_window_1280x800")
	var leaf := mm.page_view.find_child("Leaf_bot", true, false) as MenuLeaf
	print("PANEL ", leaf.panel.get_global_rect(), " of ", root.get_visible_rect().size)
	_resize(Vector2i(1600, 1000))
	_save_series()
	mm.open_page("play")
	mm.pick("saves")
	await _shot("5_saved_series")
	print("DONE")
	quit()
