extends SceneTree
## Dev-only windowed evidence for group B1 of the owner's feedback of 10 Dec 2026 (b): the details pane's MATERIAL tile
## and status list with its tooltip, the Card Details modal's MATERIAL tile and pink Transformations button, the
## Transformation Graph's deeper zoom (arrows kept) and a click on a graph card opening its details, and the appendix's
## folding sections. Run NOT headless:
##   godot --path legion -s res://src/dev/b1_1210b_shots.gd -- <absolute output dir> [--only=<step>]
## Steps: details, inspect, graph, appendix (src/dev/b1_1210b_match_driver.gd).

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://b1_1210b"
	for a in args:
		var s := String(a)
		if s.begins_with("--only="):
			only = s.split("=")[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(200.0).timeout.connect(func(): quit())   # never hang a shell
	_go.call_deferred()


func _go() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var d: Node = load("res://src/dev/b1_1210b_match_driver.gd").new()
	d.only = only
	main.add_child(d)
	d.run(main, out_dir)
