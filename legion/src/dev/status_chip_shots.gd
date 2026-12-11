extends SceneTree
## Dev-only (owner, 11 Dec 2026): a card carrying several statuses at hand and big sizes, for the status-chip
## change (no round pill, slightly larger badge). Run NOT headless, through the focus-safe wrapper:
##   godot_bg.sh --path legion -s res://src/dev/status_chip_shots.gd -- <out.png>

func _initialize() -> void:
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(out: String) -> void:
	CardDB.ensure_loaded()
	root.size = Vector2i(1100, 620)
	var bg := ColorRect.new()
	bg.color = Color("1b1712")
	bg.size = Vector2(root.size)
	root.add_child(bg)
	var id := -1
	for c in CardDB.all():
		if String(c.get("name", "")) == "Noble Arthur":
			id = int(c["id"])
	var v := MatchView.def_view(id)
	v["zone"] = "unit"
	v["statuses"] = {"retain": 1, "burn": 2, "poison": 3, "eternal": 1, "blind": 1}
	v["runes"] = 2
	var x := 30.0
	for kind in ["hand", "big"]:
		var w := CardWidget.new()
		w.auto_hover = false
		root.add_child(w)
		w.setup(v, kind)
		w.position = Vector2(x, 30)
		x += 360.0 if kind == "hand" else 0.0
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
