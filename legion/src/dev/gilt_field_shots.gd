extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the Gilt game field (UI redesign, owner 5 Dec 2026; design
## ~/Pictures/legion/screens/png/field.png and draw-pile.png). Launched through its boot script:
##   godot --path legion -s res://src/dev/gilt_field_boot.gd -- <absolute dir> --gilt-field-shots
## Stages the design's board through the real engine and LocalHost, writes 1600x1000 PNGs, quits.

var only := ""


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--only="):
			only = String(arg).split("=")[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["The Ashen Court", "Fergus"]})
	await _frames(8)
	host = main.local_host
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	gs = main.screen
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage()
	host.broadcast()
	_view_seat(a)
	await _wait(1.5)
	gs.skip_effects()
	await _steps()
	_finish()


func _stage() -> void:
	# Play on until the seat named Fergus is active in its Setup Phase (turn 3+).
	var guard := 0
	while (m.turn < 3 or m.players[m.active]["name"] != "Fergus") and guard < 10:
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	a = m.active
	o = 1 - a
	uids["disciple"] = _put(a, 207, 0, "atk")
	uids["sparky"] = _put(a, 74, 1, "atk")
	uids["tagx"] = _put(a, 12, 4, "atk")
	uids["witch"] = _put(o, 13, 3, "atk")
	uids["narzyl"] = _put(o, 18, 5, "atk")
	uids["komodo"] = _put(o, 35, 0, "def")
	uids["wukong"] = _put(o, 72, 1, "atk")
	m.apply_status(uids["wukong"], "burn", 2)
	m.apply_status(uids["witch"], "pierce", 1)
	m.apply_status(uids["sparky"], "nimble", 1)
	for i in 2:
		var trap := m._create_instance(192, o)
		m.cards[trap]["zone"] = "backrow"
		m.cards[trap]["slot"] = i
		m.cards[trap]["ctl"] = o
		m.cards[trap]["set_turn"] = m.turn - 1
		m.players[o]["backrow"][i] = trap
	var mine := m._create_instance(192, a)
	m.cards[mine]["zone"] = "backrow"
	m.cards[mine]["slot"] = 0
	m.cards[mine]["ctl"] = a
	m.cards[mine]["set_turn"] = m.turn - 1
	m.players[a]["backrow"][0] = mine
	var pw := m._create_instance(90, o)
	m.cards[pw]["zone"] = "power"
	m.cards[pw]["ctl"] = o
	m.cards[pw]["face_up"] = true
	m.players[o]["powers"][0] = pw
	# The design's hand: exactly these five cards (the dealt hand goes back under the Draw pile).
	for u in m.players[a]["hand"].duplicate():
		m.players[a]["hand"].erase(u)
		m.cards[u]["zone"] = "draw"
		m.players[a]["draw"].append(u)
	for i in 4:
		_new(o, [1, 74, 81, 33][i], "hand")
	for id in [33, 12, 81, 192, 216]:
		uids["h%d" % id] = _new(a, id, "hand")
	for i in 2:
		_new(o, 1, "spent")
	_new(a, 110, "spent")
	m.players[a]["ap"] = 2
	m.add_log("[dev] Board arranged for the Gilt field run.")


func _steps() -> void:
	if only == "" or only == "field":
		await _move(Vector2(1420, 520))
		await _wait(0.8)
		await _save("01_field_your_turn_setup")
		# A hovered hand card: raised 26 px with the warm glow, its details in the side panel.
		var r := _hand_rect(uids["h12"])
		await _move(r.get_center() + Vector2(0, 40))
		await _wait(0.6)
		await _save("02_hover_hand_card_details")
		await _move(_slot_rect(o, "unit", 1).get_center())
		await _wait(0.5)
		await _save("03_hover_field_unit_statuses")
		await _move(Vector2(1300, 990))
		await _wait(0.3)
	if only == "" or only == "prompt":
		await _prompt_steps()
	if only == "" or only == "piles":
		gs.inspect.open_pile("draw")
		await _wait(1.2)
		await _save("10_pile_browser_draw")
		gs.inspect.browser.show_zone("spent")
		await _wait(0.9)
		await _save("11_pile_browser_spent")
		gs.inspect.close_all()
		await _wait(0.3)
	if only == "" or only == "menu":
		gs.menu.toggle()
		await _wait(0.6)
		await _save("20_in_game_menu")
		gs.menu.toggle()
		await _wait(0.4)
		# F7 (7 Dec 2026): the log has no Hide any more; the Card details tab of the same panel instead.
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.6)
		await _save("21_card_details_tab")
		gs.sidebar.tabs.show_tab(SideTabs.LOG)
		await _wait(0.4)
	if only == "" or only == "battle":
		await _battle_steps()
	if only == "" or only == "opp":
		await _opp_steps()


## The left decision prompt: a confirm with the source card, a choice with several answers, the card tray.
func _prompt_steps() -> void:
	m.players[a]["ap"] = 6
	host.broadcast()
	await _wait(0.4)
	host.handle(a, {"t": "summon", "uid": uids["h12"]})
	if m.pending.get("kind", "") == "slot":
		_answer(a, "Front row, column 2")
	await _wait(1.4)
	gs.skip_effects()
	await _move(Vector2(1300, 990))
	await _wait(0.6)
	await _save("04_decision_prompt_confirm")
	_drain()
	await _wait(0.6)
	# Several answers: Chaos Witch's Type choice (its ability), on my side for the run.
	var cw := _put(a, 13, 5, "atk")
	m.players[a]["ap"] = 6
	host.broadcast()
	await _wait(0.4)
	var acts: Array = gs.view["match"].get("actions", [])
	for act in acts:
		if int(act.get("uid", -1)) == cw and String(act["t"]) == "ability" and act["ok"]:
			var cmd := {"t": "ability", "uid": cw}
			if act.has("idx"):
				cmd["idx"] = act["idx"]
			host.handle(a, cmd)
			break
	await _wait(1.0)
	gs.skip_effects()
	await _wait(0.4)
	await _save("05_decision_prompt_choices")
	_drain()
	await _wait(0.5)
	# The choose-a-card tray: Mumen's Bounty's On Summon pick from Spent.
	for i in 3:
		_new(a, [1, 110, 120][i], "spent")
	var mb := _new(a, 150, "hand")
	m.players[a]["ap"] = 6
	host.broadcast()
	await _wait(0.4)
	host.handle(a, {"t": "summon", "uid": mb})
	if m.pending.get("kind", "") == "slot":
		_answer(a, "Back row, column 1")
	await _wait(1.2)
	gs.skip_effects()
	await _wait(0.5)
	var tw: Array = _tray_widgets()
	if not tw.is_empty():
		await _move((tw[0] as Control).get_global_rect().get_center())
		await _wait(0.6)
	await _save("06_choose_a_card_tray")
	await _move(Vector2(1300, 990))
	_drain()
	await _wait(0.6)


## The Battle Phase with an attack being aimed.
func _battle_steps() -> void:
	host.handle(a, {"t": "next_phase"})
	_drain()
	await _wait(1.6)
	gs.skip_effects()
	await _save("30_battle_phase")
	var su: int = uids["disciple"]
	gs.selection.select(su)
	await _wait(0.4)
	if "Attack" in _row_labels():
		await _click_row("Attack")
		await _wait(0.5)
		await _move(_slot_rect(o, "unit", 1).get_center())
		await _wait(0.8)
	await _save("31_battle_targeting")
	gs.selection.cancel()
	gs.selection.cancel()
	await _wait(0.4)


## The opponent's turn (seen from my seat) and the hot-seat privacy screen.
func _opp_steps() -> void:
	var guard := 0
	while m.active == a and guard < 6:
		_drain()
		host.handle(a, {"t": "next_phase"})
		guard += 1
	_drain()
	host.broadcast()
	await _wait(1.2)
	# Keep my seat on screen during the opponent's turn (as a bot game would): the hot-seat hand-over
	# believes the acting seat is already shown.
	main._sessions.shown_seat = o
	main.screen.attach(host.seats[a])
	await _wait(0.8)
	gs.skip_effects()
	await _move(Vector2(1420, 520))
	await _wait(0.4)
	await _save("40_opponent_turn")
	# A spectator's view of the same board (the view marked as watched: no hand, no buttons).
	var sv: Dictionary = host.seats[a].last_view.duplicate(true)
	sv["spectator"] = true
	sv["match"]["players"][a].erase("hand")
	gs._apply_view(sv, true)
	await _wait(0.8)
	await _save("50_spectator_view")
	_view_seat(a)
	await _wait(0.5)
	main._sessions.show_privacy(o)
	await _wait(1.0)
	await _save("41_hotseat_privacy_screen")


func _save(name: String) -> void:
	await _shot(name)
	print("SHOT ", name)


## Answers whatever is pending with its first option, or a declining one (Skip, No) when offered.
func _drain(guard_max: int = 30) -> void:
	var guard := 0
	while not m.pending.is_empty() and guard < guard_max:
		var pd: Dictionary = m.pending
		var opts: Array = pd.get("options", [])
		var pick := 0
		for i in opts.size():
			if String(opts[i].get("label", "")) in ["Skip", "No", "Decline", "Don't activate"]:
				pick = i
		host.handle(int(pd["player"]), {"t": "choose", "id": pd["id"], "indices": [pick] if not opts.is_empty() else []})
		guard += 1
