extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 17 Dec 2026 (#2, design/owner-feedback-2026-12-16.md): effects
## reacting to an event use the Trap choice layout. Through the real Main scene, per window size, scripted two-seat games
## seen from my seat: Faerie Flight and Travelwarden reacting to my Nimble unit's move (an order of two), five triggered
## effects reacting to one move (the stress case), Man's Best Friend's optional guard of a Warrior about to be destroyed
## (its tile is the Yes, No below) and its optional On Summon pick (a tile to read, Skip). Run NOT headless:
##   godot --path legion -s res://src/dev/reaction_choice_1217_shots.gd -- <absolute output dir> [WxH ...] --reaction-shots
## Without sizes it runs 1600x1000 and 1280x800. Writes reaction_choice_<case>_<WxH>.png (and a 2x crop of the pane),
## prints CHECK lines, quits with the failures.

const FAERIE := 71
const TRAVELWARDEN := 75
const MBF := 73
const WARRIOR := 3
const SET_SPELL := 47
const SIZES := [Vector2i(1600, 1000), Vector2i(1280, 800)]

var out_dir := ""
var sizes: Array = []
var sz := Vector2i(1600, 1000)
var main: Node
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://reaction_choice_1217"
	for a in args.slice(1):
		var s := String(a)
		if not s.begins_with("--") and s.contains("x") and s.split("x")[0].is_valid_int():
			sizes.append(Vector2i(int(s.split("x")[0]), int(s.split("x")[1])))
	if sizes.is_empty():
		sizes = SIZES.duplicate()
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(60.0 * sizes.size() + 30.0).timeout.connect(func(): print("CHECK FAIL watchdog"); quit(99))
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		Engine.max_fps = 60
		await process_frame


func _wait(sec: float) -> void:
	Engine.max_fps = 60
	await create_timer(sec).timeout


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return cond.call()


func _shot(file: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var name := "%s_%dx%d.png" % [file, sz.x, sz.y]
	img.save_png(out_dir.path_join(name))
	print("SHOT ", name, " ", img.get_size())


## A 2x crop of canvas rect `r` (canvas px; scaled to the window), for judging the panel's spacing.
func _zoom(file: String, r: Rect2) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var k := float(sz.y) / root.get_visible_rect().size.y
	var rr := Rect2i((r.position * k).floor(), (r.size * k).ceil()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var crop := img.get_region(rr)
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join("%s_%dx%d.png" % [file, sz.x, sz.y]))


func _check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		fails += 1
	print("CHECK %s  [%dx%d] %s  %s" % ["PASS" if ok else "FAIL", sz.x, sz.y, what, str(detail)])


## Moves the pointer to `pos` (canvas px; the window shows the canvas at `k`) and keeps it there for a moment.
func _point(pos: Vector2) -> void:
	var k := float(sz.y) / root.get_visible_rect().size.y
	var wp := pos * k
	root.warp_mouse(wp)
	for i in 3:
		var ev := InputEventMouseMotion.new()
		ev.position = wp
		ev.global_position = wp
		ev.relative = Vector2(2, 0)
		root.push_input(ev, true)
		await _frames(1)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(8)
	for s in sizes:
		sz = s
		DisplayServer.window_set_size(sz)
		await _wait(0.5)
		print("WINDOW ", DisplayServer.window_get_size(), " CANVAS ", root.get_visible_rect().size)
		for c in ["order", "order_5", "optional", "optional_pick"]:
			await _pass(c)
	print("REACTION CHOICE SHOTS DONE sizes=%d fails=%d" % [sizes.size(), fails])
	quit(fails)


## A new scripted game on turn 2 in the active player's Main phase, both sides cleared; returns [host, m, gs, me].
func _game(seed: int) -> Array:
	var prev: int = main.local_host.get_instance_id() if is_instance_valid(main.local_host) else 0
	main._go(func(): main._start_scripted({"seed": seed, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bram"]}))
	await _until(func(): return is_instance_valid(main.local_host) and main.local_host.get_instance_id() != prev, 8.0)
	var host: LocalHost = main.local_host
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(6)
	var m: MatchEngine = host.series.game
	var gs: GameScreen = main.screen
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for c in gs.get_children():
		if c is CoinFlip:
			c.queue_free()
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	for p in 2:
		for s in 6:
			if int(m.players[p]["units"][s]) != -1:
				m.cards[m.players[p]["units"][s]]["zone"] = "spent"
				m.players[p]["spent"].append(m.players[p]["units"][s])
				m.players[p]["units"][s] = -1
		for s in 3:
			if int(m.players[p]["backrow"][s]) != -1:
				m.cards[m.players[p]["backrow"][s]]["zone"] = "spent"
				m.players[p]["spent"].append(m.players[p]["backrow"][s])
				m.players[p]["backrow"][s] = -1
	return [host, m, gs, m.active]


## One case at the current size.
func _pass(c: String) -> void:
	var g := await _game(5100 + c.length())
	var host: LocalHost = g[0]
	var m: MatchEngine = g[1]
	var gs: GameScreen = g[2]
	var me: int = g[3]
	var want := 0
	match c:
		"order":
			TB.unit(m, me, FAERIE, 0, "atk")
			TB.unit(m, me, TRAVELWARDEN, 1, "atk")
			var mover := TB.unit(m, me, WARRIOR, 3, "atk")
			m.cards[mover]["st"]["nimble"] = 1
			m.submit(me, {"t": "move", "uid": mover})
			if String(m.pending.get("kind", "")) == "slot":
				m.submit(me, {"t": "choose", "id": m.pending["id"], "indices": [0]})
			want = 2
		"order_5":
			for s in [0, 1, 3, 4]:
				TB.unit(m, me, FAERIE if s % 2 == 0 else TRAVELWARDEN, s, "atk")
			var mover5 := TB.unit(m, me, FAERIE, 2, "atk")
			m.cards[mover5]["st"]["nimble"] = 1
			m.submit(me, {"t": "move", "uid": mover5})
			if String(m.pending.get("kind", "")) == "slot":
				m.submit(me, {"t": "choose", "id": m.pending["id"], "indices": [0]})
			want = 5
		"optional":
			var war := TB.unit(m, me, WARRIOR, 0, "atk")
			TB.unit(m, me, MBF, 3, "atk")
			TB.unit(m, 1 - me, TB.FIRE, 1, "atk")
			var f := m.make_frame(-1, 1 - me, [{"op": "destroy", "target": "$v"}], "Bram's effect")
			f["vars"]["v"] = [war]
			m.push_frame(f)
			m.run()
			want = 1
		"optional_pick":
			TB.set_card(m, 1 - me, SET_SPELL, 0)
			m.players[me]["ap"] = 10
			TB.summon(m, me, MBF, 0)
			want = 1
	m.add_log("[dev] Board arranged for the 17 Dec reaction choice shots.")
	_check("%s: a reaction prompt is pending" % c, bool(m.pending.get("reaction", false)), m.pending.get("kind", ""))
	main._sessions.local_host = null     # hold the screen on my seat
	host.broadcast()
	main.screen.attach(host.seats[me])
	await _until(func(): return gs.prompt.ctx_banner.visible and bool(gs.pending().get("reaction", false)), 6.0)
	await _point(Vector2(1000, 460))
	await _wait(1.6)
	var pb := gs.prompt
	var bottom := pb.ctx_banner.position.y + pb.ctx_banner.size.y
	var col_bottom := (gs.board.plates[1] as Control).position.y - GamePromptBanner.BANNER_GAP
	_check("%s: a tile each" % c, pb.trap_tiles.get_child_count() == want, pb.trap_tiles.get_child_count())
	_check("%s: in the left column" % c, not pb._in_top_strip and bottom <= col_bottom + 0.5, "bottom %.0f, column %.0f" % [bottom, col_bottom])
	print("FIT %s: tile room %.0f, tiles %s, panel %s" % [c, pb._tile_room,
		pb.trap_tiles.get_children().map(func(t): return (t as Control).size.y), pb.ctx_banner.get_rect()])
	await _shot("reaction_choice_%s" % c)
	await _zoom("reaction_choice_%s_pane" % c, pb.ctx_banner.get_global_rect().grow(14))
	if c == "order" and sz == SIZES[0]:
		var tile := pb.trap_tiles.get_child(1) as Control
		await _point(tile.get_global_rect().get_center())
		await _wait(0.8)
		await _shot("reaction_choice_order_hover")
		await _point(Vector2(1000, 460))
	main._sessions.local_host = host
	m.pending = {}
	m.stack.clear()
	host.broadcast()
	await _wait(0.3)
