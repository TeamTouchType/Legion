extends SceneTree
## Boots the main scene and runs the 3 Dec 2026 feedback evidence driver (src/dev/fb1203_match_shots.gd).
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1203_match_boot.gd -- <absolute dir> --fb1203-shots
## The "--fb1203-shots" argument makes Main use the development save paths (as every *shots run).


func _initialize() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	root.size = Vector2i(1600, 900)
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = String(args[0]) if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1203_shots"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var driver: Node = load("res://src/dev/fb1203_match_shots.gd").new()
	main.add_child(driver)
	driver.run(main, dir)
