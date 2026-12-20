extends "res://src/dev/dev_driver.gd"
## Dev-only windowed evidence of the Gilt series flow screens (UI redesign, owner 5 Dec 2026): deck choice,
## the pre-series draft, the rewards between games, the next game, the series result, the coin flip and the
## game end. Run NOT headless:
##   godot --path legion -s res://src/dev/series_gilt_shots.gd -- <absolute output dir> [only]
## `only` (optional): "starter" or "draft" runs one of the two series. Drives real series through the main
## scene (src/dev/series_gilt_driver.gd) and writes one PNG per screen and state.

var _only := ""


func _configure(args: PackedStringArray) -> void:
	out_dir = args[0] if args.size() > 0 else "user://series_gilt"
	_only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)


func _prepare() -> void:
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	run.call_deferred(_only)


func run(only: String) -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	var d: Node = load("res://src/dev/series_gilt_driver.gd").new()
	d.only = only
	main.add_child(d)
	d.run(main, out_dir)
