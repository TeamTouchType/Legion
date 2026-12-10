extends "res://src/dev/fb1210_cards_driver.gd"
## Development-only driver behind src/dev/a1210b_tesseract_shots.gd (owner's 10 Dec 2026 (b) sheet, #55): Domain
## Tesseract - Type (236) and - Race (244) with their multi-line Ongoing text ("\n" in the sheet = a new line, "●" lines)
## on the Field (seat 0's Power zones, two Fire Mages so the FIRE line is active), on the hover card, in the Card details
## pane and in the Card Details modal.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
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
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	_put(a, 110, 0, "atk")
	_put(a, 111, 1, "atk")
	for id_slot in [[236, 0], [244, 1]]:
		var uid := m._create_instance(int(id_slot[0]), a)
		m.cards[uid]["zone"] = "power"
		m.cards[uid]["slot"] = int(id_slot[1])
		m.cards[uid]["face_up"] = true
		m.players[a]["powers"][int(id_slot[1])] = uid
		uids["p%d" % int(id_slot[0])] = uid
	var hand: Array = m.players[a]["hand"]
	while not hand.is_empty():
		var hu: int = hand.pop_back()
		m.cards[hu]["zone"] = "draw"
		m.players[a]["draw"].append(hu)
	uids["h236"] = _new(a, 236, "hand")
	uids["h244"] = _new(a, 244, "hand")
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	await _save("tesseract_board_2026_12_10b")
	var hr := Rect2()
	for k in ["h236", "h244"]:
		var h: Control = gs.hand.items[uids[k]]["holder"]
		hr = _srect(h) if hr.size.x == 0.0 else hr.merge(_srect(h))
	await _zoom("tesseract_card_faces_hand_2026_12_10b", hr.grow(12), 3)
	for id in [236, 244]:
		var w: CardWidget = _w_slot(a, "power", int(m.cards[uids["p%d" % id]]["slot"]))
		await _zoom("tesseract_%d_field_card_2026_12_10b" % id, _srect(w, 24), 3)
		gs.selection.select(uids["p%d" % id])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.9)
		await _zoom("tesseract_%d_details_pane_2026_12_10b" % id, _srect(gs.sidebar.side_panel, 0), 2)
		gs.selection.deselect()
		await _wait(0.3)
		gs.inspect.inspect_widget(w)
		await _wait(1.2)
		await _save("tesseract_%d_inspect_2026_12_10b" % id)
		CardInspector.close_all()
		await _wait(0.5)
	print("A1210B TESSERACT SHOTS DONE")
	get_tree().quit()
