extends SceneTree
## Dev-only windowed evidence of owner notes D3, D6-D13 and D15 of 7 Dec 2026 (third list,
## design/ui-feedback-2026-12-07c.md) on the match screen. Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207d_match_shots.gd -- <absolute output dir> [--only=<step>] [--size=WxH] --fb1207d-shots
## Steps: board, inspect, details, prompt, piles, opp, mbf (src/dev/fb1207d_match_driver.gd). A --size other than
## 1600x1000 suffixes every file name with "_<W>x<H>".

var out_dir := ""
var only := ""
var win := Vector2i(1600, 1000)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1207d_match"
	for a in args:
		var s := String(a)
		if s.begins_with("--only="):
			only = s.split("=")[1]
		elif s.begins_with("--size="):
			var p := s.split("=")[1].split("x")
			win = Vector2i(int(p[0]), int(p[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(win)
	root.size = win
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync).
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
	var d: Node = load("res://src/dev/fb1207d_match_driver.gd").new()
	d.only = only
	if win != Vector2i(1600, 1000):
		d.tag = "_%dx%d" % [win.x, win.y]
	main.add_child(d)
	d.run(main, out_dir)
