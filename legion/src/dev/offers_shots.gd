extends SceneTree
## Dev-only windowed evidence of the offered cards and Change basic units (owner feedback 6 Dec 2026, P7, P8,
## P11-P14) on the pre-series draft and the between-game Rewards. Run NOT headless:
##   godot --path legion -s res://src/dev/offers_shots.gd -- <absolute output dir> [rewards|draft]
## Drives real series through the main scene (src/dev/offers_driver.gd), one PNG per state, prefix "offers-".

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://offers_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	run.call_deferred(args[1] if args.size() > 1 else "")


func run(only: String) -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	var d: Node = load("res://src/dev/offers_driver.gd").new()
	d.only = only
	main.add_child(d)
	d.run_offers(main, out_dir)
