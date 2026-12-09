extends SceneTree
## Dev-only windowed evidence of the owner's card-list and icon notes of 9 Dec 2026 (batch 4): the one-by-one reveal
## and index order of every pile / deck viewer, the Card Details modal's bigger ID, and the new Power, Arcane and God
## icons. Run NOT headless (development saves only):
##   godot --path legion -s res://src/dev/batch4_cards_shots.gd -- <absolute output dir> [--only=<step,step>] --batch4-shots
## Steps: browser, side, deck, inspect, filters, campaign (src/dev/batch4_cards_driver.gd).

var out_dir := ""
var only := ""
var win := Vector2i(1600, 1000)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://batch4_cards"
	for a in args:
		var s := String(a)
		if s.begins_with("--only="):
			only = s.split("=")[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	SeriesStore.DIR = SeriesStore.DEV_DIR
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(win)
	root.size = win
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(240.0).timeout.connect(func(): quit())   # never hang a shell
	_go.call_deferred()


func _go() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var d: Node = load("res://src/dev/batch4_cards_driver.gd").new()
	d.only = only
	main.add_child(d)
	d.run(main, out_dir)
