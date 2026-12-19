extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 18 Dec 2026, #17: the front page and the menu pages centred in a
## wide window. Run through the focus-safe launcher:
##   tools/godot_bg.sh --path legion -s res://src/dev/menu_width_1218_shots.gd -- <absolute output dir> --width-shots

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(60.0).timeout.connect(func(): print("CHECK FAIL watchdog"); quit(99))
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1500, 628))   # 3440 x 1440's shape
	var host := Control.new()
	host.theme = UIStyle.make_theme()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mm := MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	for p in ["", "play", "solo", "campaign", "bot", "online", "join"]:
		if p != "":
			mm.pick("@" + p)
		for i in 60:
			await process_frame
		RenderingServer.force_draw(false)
		var n: String = "menu_width_%s_3440x1440_2026_12_18.png" % (p if p != "" else "front")
		root.get_texture().get_image().save_png(out_dir.path_join(n))
		print("SHOT ", n)
		if p != "":
			while mm.page_view != null and p != "play" and p != "solo" and p != "online":
				mm.step_back()
				await process_frame
	quit(0)
