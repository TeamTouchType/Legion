extends SceneTree
## Dev-only windowed evidence of the owner's later feedback of 8 Dec 2026 on the draft and rewards pages. Run NOT headless:
##   godot --path legion -s res://src/dev/fb1208_series_shots.gd -- <absolute output dir> [draft|rewards] --fb1208-shots
## Drives real hot-seat series through the main scene (src/dev/fb1208_series_driver.gd); development save paths.

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1208_series"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	create_timer(150.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred(String(args[1]) if args.size() > 1 and not String(args[1]).begins_with("--") else "")


func run(only: String) -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 6:
		await process_frame
	var d: Node = load("res://src/dev/fb1208_series_driver.gd").new()
	d.only = only
	main.add_child(d)
	d.run(main, out_dir)
