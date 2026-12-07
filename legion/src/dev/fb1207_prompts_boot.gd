extends SceneTree
## Boots the main scene and runs a prompts-area evidence driver of the 7 Dec 2026 feedback.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_prompts_boot.gd -- <absolute dir> <driver name> --fb1207-shots
## <driver name>: "shots" (src/dev/fb1207_prompts_shots.gd) or "o9" (src/dev/fb1207_prompts_o9.gd).


func _initialize() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = String(args[0]) if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1207_prompts"
	var which: String = String(args[1]) if args.size() > 1 and not String(args[1]).begins_with("--") else "shots"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var driver: Node = load("res://src/dev/fb1207_prompts_%s.gd" % which).new()
	main.add_child(driver)
	driver.run(main, dir)
