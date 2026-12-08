extends SceneTree
## Dev-only windowed evidence of owner note D1 of 7 Dec 2026 (third list, design/ui-feedback-2026-12-07c.md): the
## Collection (CardListScreen) at its default lists no Basic Units, and its Filters popup shows the Basic toggle
## unlit (greyed) while the other categories are in full colour; then Basic lit (the Basic Units back).
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207d_collection_shots.gd -- <absolute output dir>
## Uses the test deck and statistics files: the player's files are never touched. Hover and toggles are driven in
## code; the real pointer is never moved.

var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://fb1207d_collection"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	# Keep drawing while the window is covered (macOS pauses a covered window's vsync).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	create_timer(90.0).timeout.connect(func(): quit())   # never hang a shell
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("  image size ", img.get_size())
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)


## Saves `r` (global px) of the frame scaled 2x.
func _zoom(file: String, r: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * 2, rr.size.y * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(file))
	print("ZOOM ", file)


func _basics_shown(b: CardBrowser) -> int:
	var n := 0
	for id in b.visible_ids():
		if String(CardDB.get_def(int(id)).get("category", "")) == CardBrowser.BASIC_CATEGORY:
			n += 1
	return n


func run() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	# The real pointer must not hover cards or toggles (everything here is driven in code).
	root.gui_disable_input = true
	PlayerProgress.persist = false
	Sfx._muted = true
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.6)
	var b := s.browser
	print("D1 default: %d shown, %d Basic Units shown, category filter %s" % [b.visible_count(), _basics_shown(b), str(b.filter_values("category"))])
	await _shot("d01_collection_default.png")
	b.set_filters_open(true)
	await _wait(0.6)
	var t := b.filter_menu.toggle_for("category", CardBrowser.BASIC_CATEGORY)
	print("D1 Basic toggle pressed: ", t.button_pressed if t != null else "no toggle")
	await _shot("d01b_collection_filters_basic_unlit.png")
	var pop := b.filter_menu.find_child("*Popup*", true, false) as Control
	if t != null:
		# The category section around the Basic toggle.
		var sec := (t.get_parent() as Control).get_global_rect().grow(16)
		await _zoom("d01c_filters_category_zoom.png", sec)
		t.button_pressed = true
		await _wait(0.6)
		print("D1 Basic lit: %d shown, %d Basic Units shown" % [b.visible_count(), _basics_shown(b)])
		await _shot("d01d_collection_filters_basic_lit.png")
		await _zoom("d01e_filters_category_basic_lit_zoom.png", sec)
	if pop != null:
		print("  popup rect ", pop.get_global_rect())
	quit()
