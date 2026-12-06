extends SceneTree
## Dev-only windowed evidence of the pre-series draft after the owner's feedback of 6 Dec 2026 (P1-P19,
## design/ui-feedback-2026-12-06.md): the offer (claim by click), a hover, the progress with Your draft as
## small cards (and a tile's floating rules back), Your Deck (Main / Extra deck), the bonus offer and
## Change basic units opened from it, the cog's in-game menu, the locked-in wait, and a rewards page's top
## bar. Run NOT headless:
##   godot --path legion -s res://src/dev/draft_feedback_shots.gd -- <absolute output dir>
## Drives a real hot-seat draft series through the main scene (src/dev/draft_feedback_driver.gd).

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://draft_feedback"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	run.call_deferred()


func run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	var d: Node = load("res://src/dev/draft_feedback_driver.gd").new()
	main.add_child(d)
	d.run(main, out_dir)
