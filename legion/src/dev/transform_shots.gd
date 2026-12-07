extends "res://src/dev/f02_driver.gd"
## Development-only windowed check of the Transform flows in the real match screen (owner report 7 Dec 2026:
## "transforms aren't working, it's not bringing up the prompt"). Launched with
##   godot --path legion -- --transform-shots=<absolute dir>
## 1) Edwin hit by its controller's Tyrant's Lantern: the Transform offer. 2) Symbiote Spawn at the start of its
## controller's turn: the Transform prompt. Writes PNGs and `transform_report.json`, then quits.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 1, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	await _frames(8)
	host = main.local_host
	host.handle(0, {"t": "pick_starter", "index": 7})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs = main.screen
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	a = m.active
	o = 1 - a
	var edwin := _put(a, 16, 1, "atk")
	var lantern := m._create_instance(179, a)
	m.cards[lantern]["zone"] = "hand"
	m.players[a]["hand"].append(lantern)
	var spawn := _put(o, 155, 4, "atk")
	m.players[a]["ap"] = 6
	host.broadcast()
	_view_seat(a)
	await _wait(3.0)
	_check("lantern castable", m.validate(a, {"t": "cast", "uid": lantern}) == "", m.validate(a, {"t": "cast", "uid": lantern}))
	host.handle(a, {"t": "cast", "uid": lantern})
	for i in 10:
		await _wait(0.6)
		if m.pending.is_empty():
			break
		var opts: Array = m.pending.get("options", [])
		var pick := -1
		for o2 in opts:
			if int(o2.get("v", -1)) == edwin:
				pick = edwin
		print("PENDING ", m.pending.get("kind"), " ", m.pending.get("prompt"), " ", opts.map(func(x): return x.get("label")))
		if pick != -1:
			host.handle(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "values": [pick]})
		else:
			host.handle(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [0]})
	await _wait(2.0)
	await _shot("01_after_lantern_on_edwin")
	var acts: Array = MatchView.actions_for(m, a).filter(func(x): return int(x.get("uid", -1)) == edwin)
	print("EDWIN ACTIONS ", acts.map(func(x): return "%s %s ok=%s %s" % [x["t"], x.get("label"), x["ok"], x.get("reason")]))
	_check("Edwin offers Transform", acts.any(func(x): return x["ok"] and String(x.get("label", "")).contains("Transform")), str(acts))
	gs.selection.select(edwin)
	await _wait(1.0)
	await _shot("02_edwin_selected")
	# Symbiote: end the turn; the opponent's start of turn asks.
	for i in 4:
		if m.active != a or not m.pending.is_empty():
			break
		m.submit(a, {"t": "next_phase"})
	host.broadcast()
	_view_seat(o)
	await _wait(3.0)
	print("PENDING AT O START ", m.pending.get("kind"), " ", m.pending.get("prompt"))
	_check("Symbiote prompt pending", String(m.pending.get("kind", "")) == "transform", str(m.pending))
	await _shot("03_symbiote_start_of_turn")
	var fails := checks.filter(func(c): return not c["ok"])
	var f := FileAccess.open(out_dir.path_join("transform_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks}, "  "))
	f.close()
	print("TRANSFORM DRIVER DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	get_tree().quit()
