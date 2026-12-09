extends SceneTree
## Dev-only windowed evidence (owner, 9 Dec 2026, batch 4): on the game's first turn the Battle capsule of the turn
## panel is crossed out, as for Instant Gratification, and the phase button wears the rim. A bot duel through the
## real Main scene; dev saves only. Run NOT headless:
##   godot --path legion -s res://src/dev/first_turn_pips_shots.gd -- <absolute output dir>

var out_dir := ""
var main: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://first_turn_pips"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(90.0).timeout.connect(func(): quit(1))
	run.call_deferred()


func _wait(sec: float) -> void:
	Engine.max_fps = 60
	await create_timer(sec).timeout


func _image() -> Image:
	for i in 2:
		await process_frame
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 8:
		await process_frame
	main._go(func(): main._start_bot({"seed": 77, "best_of": 1, "deck_mode": "starter"}))
	var t := 0.0
	while t < 8.0 and not (is_instance_valid(main.local_host) and main.local_host.series.stage == Series.STAGE_DECKS):
		await _wait(0.1)
		t += 0.1
	main.local_host.handle(0, {"t": "pick_starter", "index": 0})
	await _wait(6.0)   # past the coin flip and the opening deal
	var gs: GameScreen = main.screen
	var img := await _image()
	img.save_png(out_dir.path_join("first_turn_board.png"))
	var r := Rect2(gs.sidebar.pips.get_global_rect()).merge(gs.sidebar.phase_btn.get_global_rect()).grow(28.0)
	var crop := img.get_region(Rect2i(r.position * Vector2(img.get_size()) / Vector2(root.get_visible_rect().size),
		r.size * Vector2(img.get_size()) / Vector2(root.get_visible_rect().size)))
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join("first_turn_pips_zoom.png"))
	var ok: bool = bool(gs.mv.get("first_turn", false)) and gs.sidebar.pips.battle_blocked
	print("CHECK %s  first turn: Battle crossed out (active %d, me %d)" % ["PASS" if ok else "FAIL", int(gs.mv["active"]), gs.me()])
	# Batch 4: every unit zone taken: a Hand unit shows one disabled "No free zone" button instead of nothing.
	var m: MatchEngine = main.local_host.series.game
	var me := gs.me()
	for s in 6:
		if m.players[me]["units"][s] == -1:
			TB.unit(m, me, 1, s, "atk")
	main.local_host.broadcast()
	await _wait(2.5)
	var hand_unit := -1
	for u in m.players[me]["hand"]:
		if m.is_unit(u):
			hand_unit = u
			break
	if hand_unit == -1:
		hand_unit = TB.card(m, me, 1, "hand")
		main.local_host.broadcast()
		await _wait(1.5)
	gs.selection.select(hand_unit)
	await _wait(0.8)
	var img2 := await _image()
	img2.save_png(out_dir.path_join("no_free_zone_hand.png"))
	var acts := gs.action_row.actions_for_card(hand_unit)
	var ok2 := acts.size() == 1 and String(acts[0]["label"]) == GameActionRow.NO_ZONE_LABEL and not bool(acts[0]["ok"])
	print("CHECK %s  full board: one disabled No free zone button %s" % ["PASS" if ok2 else "FAIL", acts.map(func(a): return a["label"])])
	# Batch 4: the combat preview with type advantage: a vivid changed value and a larger "+N" tag.
	gs.selection.deselect()
	await _wait(0.4)
	var w0: CardWidget = gs.fx_slot_item(me, "unit", 0)["widget"]
	var w1: CardWidget = gs.fx_slot_item(me, "unit", 1)["widget"]
	var w2: CardWidget = gs.fx_slot_item(me, "unit", 2)["widget"]
	w0.set_preview("atk", 14, 6)
	w1.set_preview("atk", 8, 0)
	w2.set_preview("def", 4, -4)
	await _wait(0.4)
	var img3 := await _image()
	var r3 := w0.get_global_rect().merge(w2.get_global_rect()).grow(24.0)
	var k := Vector2(img3.get_size()) / Vector2(root.get_visible_rect().size)
	var crop3 := img3.get_region(Rect2i(r3.position * k, r3.size * k))
	crop3.save_png(out_dir.path_join("type_advantage_preview.png"))
	quit(0 if ok and ok2 else 1)
