extends SceneTree
## Dev-only (P6, 11 Dec 2026): renders card rules backs (the flipped side, CardRulesBack) side by side at one
## width, for the ribbon-header redesign evidence. Run NOT headless, through the focus-safe wrapper:
##   godot_bg.sh --path legion -s res://src/dev/rules_back_ribbons_shots.gd -- <out.png> <width> <name;name;...> [cols] [front]
## `front` = 1 draws each card's front to the left of its back (comparison).

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_run.call_deferred(a[0], float(a[1]), String(a[2]).split(";"), int(a[3]) if a.size() > 3 else 4,
		a.size() > 4 and a[4] == "1")


func _run(out: String, w: float, names: PackedStringArray, cols: int, front: bool) -> void:
	CardDB.ensure_loaded()
	var h := roundf(w / GiltCardFace.ASPECT)
	var gap := maxf(12.0, w * 0.08)
	var per := 2 if front else 1
	var n := names.size() * per
	cols = mini(cols * per, n)
	var rows := int(ceil(float(n) / float(cols)))
	var page_sz := Vector2i(int(gap + cols * (w + gap)), int(gap + rows * (h + gap)))
	root.content_scale_size = page_sz
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(page_sz)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	root.size = page_sz
	create_timer(60.0).timeout.connect(func(): quit())
	var page := ColorRect.new()
	page.color = Color("1b1816")
	page.size = Vector2(page_sz)
	root.add_child(page)
	var i := 0
	for nm in names:
		var id := -1
		for c in CardDB.all():
			if String(c["name"]) == nm:
				id = int(c["id"])
		if id < 0:
			push_error("no card " + nm)
			continue
		for f in per:
			var cw := CardWidget.new()
			cw.auto_hover = false
			page.add_child(cw)
			cw.setup(MatchView.def_view(id), "big")
			cw.custom_minimum_size = Vector2(w, h)
			cw.size = cw.custom_minimum_size
			cw.position = Vector2(gap + (i % cols) * (w + gap), gap + (i / cols) * (h + gap))
			cw.flip_t = 0.0 if (front and f == 0) else 1.0
			i += 1
	for _f in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	root.get_texture().get_image().save_png(out)
	quit()
