extends SceneTree
## Dev-only windowed evidence of the draft area's owner feedback of 7 Dec 2026 (design/ui-feedback-2026-12-07.md:
## RW1, RW2, O2, O12, O24, O25, O27, O28, DR1). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_draft_shots.gd -- <absolute output dir> [starter|draft]
## Drives real hot-seat series through the main scene (src/dev/fb1207_draft_driver.gd) and writes one PNG per
## screen and state.

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_draft"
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
	var d: Node = load("res://src/dev/fb1207_draft_driver.gd").new()
	d.only = only
	main.add_child(d)
	d.run(main, out_dir)
