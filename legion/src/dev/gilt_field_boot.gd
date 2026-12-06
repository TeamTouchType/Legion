extends SceneTree
## Boots the main scene and runs the Gilt field evidence driver (src/dev/gilt_field_shots.gd).
## Run NOT headless, from the repo root:
##   godot --path legion -s res://src/dev/gilt_field_boot.gd -- <absolute dir> --gilt-field-shots [--only=<step>]
## The "--gilt-field-shots" argument makes Main use the development save paths (as every *shots run).


func _initialize() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	_go.call_deferred()
	# Safety net: never hang a shell.
	create_timer(170.0).timeout.connect(func(): quit())


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = String(args[0]) if args.size() > 0 and not String(args[0]).begins_with("--") else "user://gilt_field_shots"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await process_frame
	var driver: Node = load("res://src/dev/gilt_field_shots.gd").new()
	main.add_child(driver)
	driver.run(main, dir)
