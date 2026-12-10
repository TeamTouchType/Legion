extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/card_cosmetics_board_shots.gd (P2, owner 10 Dec 2026: card finishes and
## borders). A real match (LocalHost, seat 0's view) whose cards carry copy cosmetics ("look" on each instance, as the
## collection's deck variants put them): a busy board with every finish and border on both sides, the hand, a Trap
## turned face up, the inspect modal of a Holographic Elemental card; then a frame-time probe of the same board
## with no cosmetics, the mixed board, and every card Holographic with an Elemental border.
## Steps (`only` picks one): "board", "inspect", "perf".

const LOOKS := [
	{"finish": "holo", "border": "elemental"}, {"finish": "gilded", "border": "gold"}, {"finish": "foil", "border": "silver"},
	{"border": "bronze"}, {"finish": "holo"}, {"border": "elemental"}, {"finish": "gilded"}, {"finish": "foil"}, {},
	{"finish": "holo", "border": "silver"}, {"alt_art": true, "alt_rarity": "ultra", "finish": "holo", "border": "elemental"},
]
## Perf probe frames per configuration (after a settle).
const PROBE_FRAMES := 600

var _looked: Array = []


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	GameScreen._coin_shown.clear()
	main._clear_screens()
	await _frames(2)
	main._sessions._start_local_host({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"],
		"mode": "bot", "bot_deck_pick": false})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage_board()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.8)
	if only == "" or only == "board":
		await _save("card_cosmetics_board")
	if only == "" or only == "inspect":
		await _inspect_step()
	if only == "" or only == "perf":
		await _perf_step()
	print("CARD COSMETICS BOARD DONE")
	get_tree().quit()


func _look(uid: int, i: int) -> int:
	var lk: Dictionary = LOOKS[i % LOOKS.size()]
	if not lk.is_empty():
		m.cards[uid]["look"] = lk.duplicate()
	_looked.append(uid)
	return uid


func _stage_board() -> void:
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	var mine := [197, 203, 72, 23, 8]
	var theirs := [22, 75, 189, 30, 12]
	var n := 0
	for s in 5:
		_look(_put(a, mine[s], s, "def" if s == 4 else "atk"), n)
		n += 1
		_look(_put(o, theirs[s], s, "def" if s == 3 else "atk"), n)
		n += 1
	# A face-up Trap and a Power on each side.
	for side in [a, o]:
		var t := m._create_instance(50, side)
		m.cards[t]["zone"] = "backrow"
		m.cards[t]["slot"] = 0
		m.cards[t]["ctl"] = side
		m.cards[t]["face_up"] = true
		m.players[side]["backrow"][0] = t
		_look(t, n)
		n += 1
	for id in [81, 90, 46, 221, 36, 3]:
		_look(_new(a, id, "hand"), n)
		n += 1
	for i in 4:
		_look(_new(o, 1, "hand"), n)
		n += 1
	m.add_log("[dev] Board arranged for the card cosmetics run.")


func _inspect_step() -> void:
	var w := _w_slot(a, "unit", 0)
	if w == null:
		print("INSPECT: no widget")
		return
	gs.inspect.inspect_widget(w)
	await _wait(1.4)
	await _save("card_cosmetics_inspect")
	CardInspector.close_all()
	await _wait(0.6)


func _set_all(look: Dictionary) -> void:
	for uid in _looked:
		if look.is_empty():
			m.cards[uid].erase("look")
		else:
			m.cards[uid]["look"] = look.duplicate()
	host.broadcast()
	await _wait(1.0)
	gs.skip_effects()
	await _wait(0.5)


func _probe(label: String) -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	# Uncapped: the wall time per frame then shows the GPU's cost too (the GPU timer reads 0 on Metal).
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _frames(30)
	var gpu := 0.0
	var cpu := 0.0
	var proc := 0.0
	var widgets := _find_all(gs, func(c): return c is CardWidget)
	var draws0 := 0
	for w in widgets:
		draws0 += (w as CardWidget).face_draws
	var t0 := Time.get_ticks_usec()
	for i in PROBE_FRAMES:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / float(PROBE_FRAMES)
	Engine.max_fps = 60
	var cards := _find_all(gs, func(c): return c is CardWidget and (c as CardWidget).is_visible_in_tree()).size()
	var draws1 := 0
	for w in widgets:
		if is_instance_valid(w):
			draws1 += (w as CardWidget).face_draws
	var r := {"label": label, "face_draws": draws1 - draws0, "gpu_ms": gpu / PROBE_FRAMES, "render_cpu_ms": cpu / PROBE_FRAMES, "process_ms": proc / PROBE_FRAMES,
		"wall_ms": wall, "cards": cards, "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
	print("PERF ", JSON.stringify(r))
	return r


func _find_all(n: Node, pred: Callable) -> Array:
	var out := []
	for c in n.get_children():
		if pred.call(c):
			out.append(c)
		out.append_array(_find_all(c, pred))
	return out


func _perf_step() -> void:
	var rows := []
	await _set_all({})
	rows.append(await _probe("plain"))
	for i in _looked.size():
		var lk: Dictionary = LOOKS[i % LOOKS.size()]
		if lk.is_empty():
			m.cards[_looked[i]].erase("look")
		else:
			m.cards[_looked[i]]["look"] = lk.duplicate()
	host.broadcast()
	await _wait(1.0)
	rows.append(await _probe("mixed"))
	await _set_all({"finish": "holo", "border": "elemental"})
	await _save("card_cosmetics_board_all_holo")
	rows.append(await _probe("all_holo_elemental"))
	UIStyle.reduce_motion = true
	CardCosmetics.apply_motion()
	rows.append(await _probe("all_holo_elemental_reduce_motion"))
	UIStyle.reduce_motion = false
	CardCosmetics.apply_motion()
	var f := FileAccess.open(out_dir.path_join("card_cosmetics_perf.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "  "))
	f.close()
