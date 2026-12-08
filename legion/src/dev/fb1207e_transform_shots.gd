extends SceneTree
## Dev-only windowed evidence of owner note E1 of 7 Dec 2026 (design/ui-feedback-2026-12-07c.md): the card details
## (CardInspector) of Symbiote Spawn, then its NEXT stage clicked: the same details now show Symbiote Larva (one
## inspector, not a second one on top), then one close leaves none open.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207e_transform_shots.gd -- <absolute output dir>

const SPAWN := 155

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1207e_transform"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(60.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(file: String) -> void:
	print("  shot ", file, " frames")
	await _frames(2)
	print("  shot ", file, " post draw")
	await RenderingServer.frame_post_draw
	print("  shot ", file, " save")
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	print("SHOT ", file)


func run() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	root.gui_disable_input = true
	PlayerProgress.persist = false
	Sfx._muted = true
	var bg := ColorRect.new()
	bg.color = Color("17120e")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var ins := CardInspector.open(bg, MatchView.def_view(SPAWN))
	await create_timer(1.2).timeout
	await _shot("e01_spawn_details.png")
	ins.transform_preview()._open()
	await create_timer(1.0).timeout
	print("open inspectors after NEXT: ", CardInspector.open_count(), "  showing id ", ins._card.get("id"))
	await _shot("e02_next_stage_replaces.png")
	CardInspector.close_topmost()
	await create_timer(1.0).timeout
	print("open inspectors after one close: ", CardInspector.open_count())
	await _shot("e03_one_close_closes_fully.png")
	quit()
