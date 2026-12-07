extends SceneTree
## Boots the main scene and runs the 7 Dec 2026 board evidence driver of the second list (B16, B19, B25, B28, B29) (src/dev/fb1207b_board_shots.gd).
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207b_board_boot.gd -- <absolute dir> --fb1207b-board-shots [--size=WxH] [--tag=x]
## The "...-shots" argument makes Main use the development save paths (as every *shots run).


func _initialize() -> void:
	var win := Vector2i(1600, 1000)
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--size="):
			var p := String(arg).split("=")[1].split("x")
			win = Vector2i(int(p[0]), int(p[1]))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(win)
	root.size = win
	_go.call_deferred()
	create_timer(170.0).timeout.connect(func(): quit())   # never hang a shell


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = String(args[0]) if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1207b_board_shots"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var driver: Node = load("res://src/dev/fb1207b_board_shots.gd").new()
	main.add_child(driver)
	driver.run(main, dir)
