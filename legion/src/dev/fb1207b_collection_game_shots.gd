extends SceneTree
## Dev-only windowed evidence of the collection area's in-game screen for the owner's second list of 7 Dec 2026
## (B1, B7 in the Add a card reward): the reward's Filters popup at rest (every option un-greyed), one Type lit
## (the other Types greyed), a second Type added, a cost gem on top, and the filtered list.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207b_collection_game_shots.gd -- <absolute output dir>
## Drives a real hot-seat starter series through the main scene (src/dev/fb1207b_collection_game_driver.gd).

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207b_collection_game"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	run.call_deferred()


func run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	var d: Node = load("res://src/dev/fb1207b_collection_game_driver.gd").new()
	main.add_child(d)
	d.run(main, out_dir)
