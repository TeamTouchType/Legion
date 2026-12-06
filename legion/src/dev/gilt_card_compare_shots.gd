extends SceneTree
## Dev-only: renders one Gilt card large (front and rules back) for comparison with the owner's reference
## cards (~/Pictures/legion/card-reference). Run NOT headless:
##   godot --path legion -s res://src/dev/gilt_card_compare_shots.gd -- <out dir> <card name> [width]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 1000)
	_run.call_deferred(a[0], a[1] if a.size() > 1 else "Draconic Outcast", float(a[2]) if a.size() > 2 else 527.0)


func _run(out: String, nm: String, w: float) -> void:
	CardDB.ensure_loaded()
	DirAccess.make_dir_recursive_absolute(out)
	var page := ColorRect.new()
	page.color = Color("555555")
	page.size = Vector2(1600, 1000)
	root.add_child(page)
	var id := 1
	for c in CardDB.all():
		if String(c["name"]) == nm:
			id = int(c["id"])
	for i in 2:
		var cw := CardWidget.new()
		page.add_child(cw)
		cw.setup(MatchView.def_view(id), "big")
		cw.custom_minimum_size = Vector2(w, w / GiltCardFace.ASPECT)
		cw.size = cw.custom_minimum_size
		cw.position = Vector2(20 + i * (w + 30), 20)
		cw.flip_t = float(i)
	for f in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(nm.replace(" ", "_") + ".png"))
	quit()
