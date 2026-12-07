extends SceneTree
## Boots the main scene and runs the 7 Dec 2026 (second list) hud evidence driver (src/dev/fb1207b_hud_shots.gd).
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207b_hud_boot.gd -- <absolute dir> --fb1207b-hud-shots [--only=<step>] [--tag=x]
## The "...-shots" argument makes Main use the development save paths (as every *shots run).


func _initialize() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	_go.call_deferred()
	create_timer(200.0).timeout.connect(func(): quit())   # never hang a shell


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = String(args[0]) if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1207b_hud_shots"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var driver: Node = load("res://src/dev/fb1207b_hud_shots.gd").new()
	main.add_child(driver)
	driver.run(main, dir)
