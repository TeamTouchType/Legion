extends SceneTree
## Dev-only windowed evidence for the card database update of 7 Dec 2026
## (design/card-database-update-2026-12-07.md): the "big" card face of every renamed or changed card.
## Run NOT headless:
##   godot --path legion -s res://src/dev/card_db_1207_shots.gd -- <absolute output dir>

const BG := Color("17130f")
const PAGES := [[21, 135, 169, 168, 24, 34], [72, 100, 149, 212, 213, 233], [234, 62, 160, 40, 15, 164]]
var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://card_db_1207"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func run() -> void:
	await process_frame
	var n := 0
	for ids in PAGES:
		n += 1
		var bg := ColorRect.new()
		bg.color = BG
		bg.size = Vector2(1600, 1000)
		root.add_child(bg)
		var x := 16.0
		for id in ids:
			var v := MatchView.summary_view(Series.card_summary(int(id)))
			v["uid"] = 5000 + int(id)
			v["zone"] = "hand"
			var w := CardWidget.new().setup(v, "big", "", false)
			w.auto_hover = false
			bg.add_child(w)
			w.position = Vector2(x, 40)
			x += 262.0
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("carddb1207_%d.png" % n))
		bg.queue_free()
		await process_frame
	quit()
