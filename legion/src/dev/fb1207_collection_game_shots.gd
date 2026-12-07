extends SceneTree
## Dev-only windowed evidence of the collection area's in-game screens for the owner feedback of 7 Dec 2026
## (G4, G7, G8): the in-game pile browser holding many cards (a readable minimum card width; the list
## scrolls), a pile card hovered (its rules back), the Add a card reward with two filters lit (Fire +
## Warrior = Fire Warriors only) and a card of it right-clicked (Card Details outside a battle: base ATK).
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_collection_game_shots.gd -- <absolute output dir>
## Drives a real hot-seat starter series through the main scene (src/dev/fb1207_collection_game_driver.gd).

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_collection_game"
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
	var d: Node = load("res://src/dev/fb1207_collection_game_driver.gd").new()
	main.add_child(d)
	d.run(main, out_dir)
