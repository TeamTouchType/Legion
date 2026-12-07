extends "res://src/dev/f02_driver.gd"
## Development-only probe for O9 (7 Dec 2026): the effect buttons beside a card sometimes do not
## activate after a few quick actions. Plays quick real-pointer sequences (summon, then at once a field
## unit's effect) and records, for every press of an action button, what control the pointer was over,
## whether the button's `pressed` fired and whether a command was sent.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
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
	await _wait(2.0)
	await _probe()
	_finish()


func _stage() -> void:
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	a = m.active
	o = 1 - a
	uids["auric"] = _put(a, 207, 0, "atk")       # Once per turn: apply 4 Medic to this unit
	uids["sipho"] = _put(a, 157, 1, "atk")       # Once per turn: draw a card
	uids["larva"] = _put(a, 156, 2, "atk")       # Once per turn: draw, then discard
	uids["faerie"] = _put(a, 71, 4, "atk")       # Once per turn: apply 1 Nimble to a unit
	for i in 4:
		uids["h%d" % i] = _new(a, 1, "hand")
	uids["o1"] = _put(o, 1, 1, "atk")
	m.players[a]["ap"] = 10
	m.add_log("[dev] O9 probe board.")


var presses: Array = []


## Presses the action labelled `label` of the selected card with real pointer events and records it.
func _press(label: String, tag: String) -> void:
	var stack: Control = gs.action_row.stack
	if stack == null or not is_instance_valid(stack):
		presses.append({"tag": tag, "label": label, "row": false})
		print("PRESS %s: no row" % tag)
		return
	var btn: Button = null
	for b in stack.get_children():
		if (b as Button).text == label:
			btn = b
	if btn == null:
		presses.append({"tag": tag, "label": label, "row": true, "found": false, "labels": _row_labels()})
		print("PRESS %s: no button %s in %s" % [tag, label, str(_row_labels())])
		return
	var fired := [false]
	btn.pressed.connect(func(): fired[0] = true)
	var pos := btn.get_global_rect().get_center()
	var sent := gs.debug_sent
	await _move(pos)
	if tag.contains("notip"):
		btn.tooltip_text = ""
	if tag.begins_with("dwell"):
		_hold = Vector2(-1, -1)
		for i in 90:
			await get_tree().process_frame
		await _shot("o9_dwell_" + str(presses.size()))
		prints("EMBED", get_viewport().gui_embed_subwindows, "osw", DisplayServer.get_window_list(), "emb", get_viewport().get_embedded_subwindows())
		for w in get_viewport().get_embedded_subwindows():
			prints("TIPWIN", w.get_parent(), "popup", w.get_flag(Window.FLAG_POPUP), "pass", w.get_flag(Window.FLAG_MOUSE_PASSTHROUGH), "nofocus", w.get_flag(Window.FLAG_NO_FOCUS),
				"exclusive", w.exclusive, "transient", w.transient, "rect", Rect2(w.position, w.size), "popup_wm", (w as Popup).popup_window if w is Popup else "-")
		prints("VPCHILDREN", get_viewport().get_child_count(true), get_viewport().get_children(true).map(func(n): return n.get_class() + ":" + String(n.name)))
		for w in get_viewport().get_children(true):
			if w is Window:
				prints("WINDOW", w.get_class(), w.name, w.visible, "popup", w.get_flag(Window.FLAG_POPUP), "pass", w.get_flag(Window.FLAG_MOUSE_PASSTHROUGH),
					"nofocus", w.get_flag(Window.FLAG_NO_FOCUS), Rect2(w.position, w.size))
				for c in w.get_children(true):
					prints("  CHILD", c.get_class(), c.name, (c as Control).mouse_filter if c is Control else -1)
	var hov := get_viewport().gui_get_hovered_control()
	var ev := InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await _frames(1)
	var alive_down := is_instance_valid(btn)
	var ev2 := ev.duplicate()
	ev2.pressed = false
	get_viewport().push_input(ev2, true)
	await _frames(2)
	var rec := {"tag": tag, "label": label, "hovered": str(hov.get_path()) if hov != null else "", "is_btn": hov == btn,
		"alive_after_down": alive_down, "fired": fired[0], "sent": gs.debug_sent - sent, "locked": gs.locked(),
		"queued": gs.fx.views.size(), "gating": gs.fx.gating(), "held": not gs._held.is_empty()}
	presses.append(rec)
	print("PRESS ", JSON.stringify(rec))


func _select(uid: int) -> void:
	var it := gs.selection.item_for_uid(uid)
	if it.is_empty():
		print("SELECT: no item for %d" % uid)
		return
	await _click((it["holder"] as Control).get_global_rect().get_center())


## Watches the action row for `sec` seconds with the pointer resting at `pos`: how many times it was
## rebuilt (a new stack node) or removed, and the frames its buttons were not fully opaque.
func _watch(sec: float, tag: String) -> void:
	var last: Object = gs.action_row.stack
	var rebuilt := 0
	var removed := 0
	var faded := 0
	var frames := 0
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		frames += 1
		var cur: Object = gs.action_row.stack
		if cur != last:
			if cur == null:
				removed += 1
			else:
				rebuilt += 1
			last = cur
		if cur != null and is_instance_valid(cur):
			for b in (cur as Node).get_children():
				if (b as CanvasItem).modulate.a < 0.99:
					faded += 1
					break
	var rec := {"tag": tag, "frames": frames, "rebuilt": rebuilt, "removed": removed, "faded_frames": faded, "queued": gs.fx.views.size()}
	presses.append(rec)
	print("WATCH ", JSON.stringify(rec))


func _probe() -> void:
	# Dwell: rest on a button until its tooltip shows, then press.
	await _select(uids["h2"])
	await _press("Summon Attack", "dwell hand summon")
	_drain_mine()
	await _wait(2.0)
	await _select(uids["sipho"])
	await _press(_first_label(uids["sipho"]), "dwell sipho notip")
	_drain_mine()
	await _wait(2.0)
	# Watch: summon, then select a field unit at once and rest on its row for 2.5 s.
	await _select(uids["h1"])
	await _press("Summon Attack", "summon h1 (watch)")
	await _frames(2)
	if String(m.pending.get("kind", "")) == "slot":
		await _click(_zone_rect(a, "unit", 5).get_center())
	await _frames(2)
	await _select(uids["sipho"])
	await _watch(2.5, "row of sipho after a summon")
	# Quick: an ability, then at once another card's ability while the first one's effects play.
	await _select(uids["auric"])
	await _press(_first_label(uids["auric"]), "auric (first)")
	await _frames(2)
	await _select(uids["larva"])
	print("ROW after select larva: ", _row_labels(), " queued ", gs.fx.views.size(), " gating ", gs.fx.gating())
	await _watch(3.0, "row of larva while auric's effects play")
	await _select(uids["sipho"])
	await _wait(0.3)
	await _shot("o9_probe_start")
	# 1: summon a hand unit, then at once use Auric's Disciple's effect.
	await _select(uids["h0"])
	await _press("Summon Attack", "summon h0")
	await _frames(2)
	if String(m.pending.get("kind", "")) == "slot":
		await _click(_zone_rect(a, "unit", 3).get_center())
	await _frames(3)
	await _select(uids["auric"])
	await _press(_first_label(uids["auric"]), "auric right after summon")
	await _wait(0.4)
	_drain_mine()
	await _frames(3)
	await _select(uids["sipho"])
	await _press(_first_label(uids["sipho"]), "sipho quick")
	await _frames(4)
	_drain_mine()
	await _select(uids["larva"])
	await _press(_first_label(uids["larva"]), "larva quick")
	await _wait(0.3)
	await _shot("o9_probe_mid")
	_drain_mine()
	await _select(uids["faerie"])
	await _press(_first_label(uids["faerie"]), "faerie quick")
	await _wait(1.5)
	await _shot("o9_probe_end")
	var f := FileAccess.open(out_dir.path_join("o9_probe.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(presses, "  "))
	f.close()


func _first_label(uid: int) -> String:
	var acts: Array = gs.action_row.actions_for_card(uid)
	for x in acts:
		if String(x["t"]) == "ability":
			return String(x["label"])
	return "" if acts.is_empty() else String(acts[0]["label"])


## Answers my own pending choices with the first option (discard, target...).
func _drain_mine() -> void:
	var guard := 0
	while not m.pending.is_empty() and guard < 6:
		var pd: Dictionary = m.pending
		var opts: Array = pd.get("options", [])
		if opts.is_empty():
			break
		host.handle(int(pd["player"]), {"t": "choose", "id": pd["id"], "indices": [0] if int(pd.get("min", 1)) <= 1 else range(int(pd["min"]))})
		guard += 1
