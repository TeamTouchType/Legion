extends SceneTree
## Dev-only windowed evidence of the series result's close button, its buttons and Try again, and the round menu buttons (owner
## feedback of 14 Dec 2026, group E). Run NOT headless (through the focus-safe wrapper):
##   godot --path legion -s res://src/dev/e1214_series_end_shots.gd -- <absolute output dir> --e1214-shots
## Uses its own profile file (never the player's) and the development saves (main.tscn: "shots" in the arguments).

const PROFILE := "user://e1214_shots_profile.cfg"

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://e1214_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	create_timer(200.0).timeout.connect(func(): print("SHOTS TIMEOUT"); quit())   # never hang a shell
	_go.call_deferred()


func _go() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var d: Node = load("res://src/dev/e1214_series_end_driver.gd").new()
	main.add_child(d)
	d.run(main, out_dir)
