extends SceneTree
## Dev-only windowed evidence of a tutorial step in the Gilt UI (UI redesign, 5 Dec 2026). Run NOT headless:
##   godot --path legion -s res://src/dev/gilt_tutorial_shot.gd -- <absolute output dir> -- tutorialshots
## Starts lesson 1 from the main scene and saves 60_tutorial_step.png once its first plate shows.

func _initialize() -> void:
	root.size = Vector2i(1600, 1000)
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(out: String) -> void:
	SeriesStore.DIR = "user://dev_saves"
	PlayerProgress.persist = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main._start_tutorial(0)
	await create_timer(6.0).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join("60_tutorial_step.png"))
	print("SHOT tutorial")
	quit()
