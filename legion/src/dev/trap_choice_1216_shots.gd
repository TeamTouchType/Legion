extends SceneTree
## Dev-only windowed evidence of the owner's feedback of 16 Dec 2026 (#1, design/owner-feedback-2026-12-16.md): the
## Trap-response choice layout in the left column with 1, 2 and 3 responding Traps. Through the real Main scene: per
## window size and Trap count a scripted two-seat game, the opponent's Tag Team - C attacking my Sparky in column 3
## with three units on their side, my Traps set (Sorcerer's Forcefield; then Defensive Rally; then Dimensional
## Redirect), the prompt seen from my seat. Run NOT headless (focus-safe wrapper):
##   godot --path legion -s res://src/dev/trap_choice_1216_shots.gd -- <absolute output dir> [WxH ...] --trap-shots
## (an argument with "shots" in it keeps Main from applying the saved display mode over the window size). Without
## sizes it runs 1600x1000 (the design size) and 1280x800 (the smallest: the 1600 x 1000 layout at 0.8). Writes
## trap_choice_<n>_traps_<WxH>.png (and a hover shot at the design size), prints CHECK lines, quits with the failures.

const TAG_TEAM_C := 26
const SPARKY := 74
const FORCEFIELD := 46
const RALLY := 51
const REDIRECT := 45
## The Traps of each count, and the column each is set in (attacker in column 1, its target in column 3).
const SETS := {1: [FORCEFIELD], 2: [FORCEFIELD, RALLY], 3: [FORCEFIELD, RALLY, REDIRECT]}
const COLUMN := {REDIRECT: 0, FORCEFIELD: 1, RALLY: 2}
const SIZES := [Vector2i(1600, 1000), Vector2i(1280, 800)]
## #16's case: Energy Dispel (a long effect) answering a Spell cast from the Hand.
const ENERGY_DISPEL := 140
const INSTANT_GRAT := 228

var out_dir := ""
var sizes: Array = []
var sz := Vector2i(1600, 1000)
var main: Node
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://trap_choice_1216"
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
		for n in [1, 2, 3]:
			await _pass(n)
		if sz == SIZES[0]:
			await _dispel_pass()
	print("TRAP CHOICE SHOTS DONE sizes=%d fails=%d" % [sizes.size(), fails])
	quit(fails)


## One Trap count `n` at the current size.
func _pass(n: int) -> void:
	var prev: int = main.local_host.get_instance_id() if is_instance_valid(main.local_host) else 0
	main._go(func(): main._start_scripted({"seed": 4242 + n, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bram"]}))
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
	# The opponent's Battle Phase on turn 2, both sides cleared.
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	var a := m.active
	var me := 1 - a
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
	m.submit(a, {"t": "next_phase"})   # Battle Phase
	var traps := []
	for id in SETS[n]:
		traps.append(TB.set_card(m, me, id, COLUMN[id]))
	var att := TB.unit(m, a, TAG_TEAM_C, 0, "atk")
	TB.unit(m, a, TB.WATER, 4)
	TB.unit(m, a, TB.FIRE, 5)
	var tgt := TB.unit(m, me, SPARKY, 2, "atk")
	TB.unit(m, me, TB.WATER, 3, "def")
	m.add_log("[dev] Board arranged for the 16 Dec Trap choice shots.")
	host.broadcast()
	main.screen.attach(host.seats[me])
	await _wait(0.6)
	var err := TB.attack(m, att, tgt)
	_check("%d Trap(s): the attack opens my Trap window" % n, err == "" and String(m.pending.get("kind", "")) == "trap_response",
		"%s %s" % [err, m.pending.get("kind", "")])
	main._sessions.local_host = null     # hold the screen on my seat
	host.broadcast()
	main.screen.attach(host.seats[me])
	await _until(func(): return gs.prompt.ctx_banner.visible and String(gs.pending().get("kind", "")) == "trap_response", 6.0)
	await _point(Vector2(1000, 460))
	await _wait(1.6)                     # the entrance and the side-fit settle
	var pb := gs.prompt
	var my_plate := gs.board.plates[1] as Control
	var bottom := pb.ctx_banner.position.y + pb.ctx_banner.size.y
	_check("%d Trap(s): a tile each" % n, pb.trap_tiles.get_child_count() == n, pb.trap_tiles.get_child_count())
	_check("%d Trap(s): in the left column, not the top strip" % n, not pb._in_top_strip and absf(pb.ctx_banner.position.x - FieldGeo.PLATE_X) < 1.0,
		pb.ctx_banner.get_rect())
	_check("%d Trap(s): ends above my plate" % n, bottom <= my_plate.position.y + 0.5, "bottom %.0f, plate %.0f" % [bottom, my_plate.position.y])
	print("FIT %d Trap(s): tile room %.0f, tiles %s, panel %s" % [n, pb._tile_room,
		pb.trap_tiles.get_children().map(func(t): return (t as Control).size.y), pb.ctx_banner.get_rect()])
	await _shot("trap_choice_%d_traps" % n)
	await _zoom("trap_choice_%d_traps_pane" % n, pb.ctx_banner.get_global_rect().grow(14))
	if n == 2 and sz == SIZES[0]:
		var tile := pb.trap_tiles.get_child(1) as Control
		await _point(tile.get_global_rect().get_center())
		await _wait(0.8)
		_check("hovered tile shows its Trap in Card details", int(gs.details.log_card.get("uid", -1)) == traps[1], gs.details.log_card.get("uid", -1))
		await _shot("trap_choice_2_traps_hover")
		await _zoom("trap_choice_2_traps_hover_pane", pb.ctx_banner.get_global_rect().grow(14))
		var lit := gs.fx_slot_item(gs.me(), "backrow", COLUMN[RALLY])["widget"] as Control
		await _zoom("trap_choice_2_traps_hover_field", lit.get_global_rect().grow(40))
		await _point(Vector2(1000, 460))
	main._sessions.local_host = host
	m.pending = {}
	host.broadcast()
	await _wait(0.3)


## A lone Trap with a long effect answering a Spell (the trigger is no Field card): Energy Dispel against Instant
## Gratification, at the design size.
func _dispel_pass() -> void:
	var prev: int = main.local_host.get_instance_id() if is_instance_valid(main.local_host) else 0
	main._go(func(): main._start_scripted({"seed": 4300, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Bram"]}))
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
	var a := m.active
	var me := 1 - a
	TB.set_card(m, me, ENERGY_DISPEL, 0)
	host.broadcast()
	main.screen.attach(host.seats[me])
	await _wait(0.6)
	TB.cast(m, a, INSTANT_GRAT)
	_check("Energy Dispel: the Spell opens my Trap window", String(m.pending.get("kind", "")) == "trap_response", m.pending.get("kind", ""))
	main._sessions.local_host = null
	host.broadcast()
	main.screen.attach(host.seats[me])
	await _until(func(): return gs.prompt.ctx_banner.visible and String(gs.pending().get("kind", "")) == "trap_response", 6.0)
	await _point(Vector2(1000, 460))
	await _wait(1.6)
	var pb := gs.prompt
	var bottom := pb.ctx_banner.position.y + pb.ctx_banner.size.y
	_check("Energy Dispel: in the left column, above my plate", not pb._in_top_strip and bottom <= (gs.board.plates[1] as Control).position.y - 11.5,
		pb.ctx_banner.get_rect())
	await _shot("trap_choice_energy_dispel")
	await _zoom("trap_choice_energy_dispel_pane", pb.ctx_banner.get_global_rect().grow(14))
	main._sessions.local_host = host
	m.pending = {}
	host.broadcast()
	await _wait(0.3)
