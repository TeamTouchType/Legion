extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the prompts area of the owner's second list of 7 Dec 2026
## (design/ui-feedback-2026-12-07b.md: B18, B21, B22, B23, B24). Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207_prompts_boot.gd -- <absolute dir> b --fb1207-shots
## Plays a hot-seat game through the real main scene, writes 1600x1000 PNGs and `prompts_b_report.json`.

const SANDWORM := 171          # Spirit, cost 1
const SORCERERS_FORCEFIELD := 46


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Bram"]})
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
	await _wait(2.5)
	await _steps()
	_finish()


func _stage() -> void:
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})
	a = m.active
	o = 1 - a
	uids["auric"] = _put(a, 207, 0, "atk")
	uids["w4"] = _put(a, 110, 4, "atk", 10)
	uids["w5"] = _put(a, 120, 5, "atk")
	for id in [1, 110, 120, 33, 1]:
		_new(a, id, "spent")
	uids["x_sand"] = _new(a, SANDWORM, "extra")
	uids["o0"] = _put(o, 110, 0, "atk", 10)
	uids["o1"] = _put(o, 1, 1, "def")
	m.players[a]["ap"] = 8
	m.add_log("[dev] Board arranged for the 7 Dec (b) prompts run.")


func _crop(name: String, r: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var rr := Rect2i(r.position.floor(), r.size.ceil()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(rr).save_png(out_dir.path_join(name + ".png"))


func _well_cards() -> Array:
	return gs.prompt.tray_box.find_children("*", "CardWidget", true, false)


func _drain() -> void:
	var guard := 0
	while not m.pending.is_empty() and guard < 20:
		var pd: Dictionary = m.pending
		var opts: Array = pd.get("options", [])
		var pick := 0
		for i in opts.size():
			if String(opts[i].get("label", "")) in ["Skip", "No"]:
				pick = i
		host.handle(int(pd["player"]), {"t": "choose", "id": pd["id"], "indices": [pick] if not opts.is_empty() else []})
		guard += 1


func _pane() -> Rect2:
	return gs.prompt.ctx_banner.get_global_rect().grow(16)


func _steps() -> void:
	# B22 / B21 / B18: Spirit materials from Spent, one card wide. A field unit is selected first, as the
	# acting card is in play: the hovered list card still takes the right pane.
	gs.selection.select(uids["w5"])
	await _wait(0.3)
	host.handle(a, {"t": "spirit", "uid": uids["x_sand"], "stance": "atk"})
	await _wait_for(func(): return gs.prompt.tray.visible, 4.0)
	await _move(Vector2(1000, 450))
	await _wait(0.8)
	var cards := _well_cards()
	var xs := cards.map(func(w): return roundi((w as Control).get_global_rect().position.x))
	_check("B22 one column", xs.all(func(x): return x == xs[0]), str(xs))
	await _shot("b22_list_one_column")
	await _crop("b22_list_one_column_pane_zoom", _pane())
	if not cards.is_empty():
		await _move((cards[0] as Control).get_global_rect().get_center())
		await _wait(0.7)
		_check("B18 hover shows details", int(gs.details.log_card.get("uid", -1)) == int((cards[0] as CardWidget).view["uid"]), str(gs.details.subject()))
		await _shot("b18_list_hover_details")
		await _click((cards[0] as Control).get_global_rect().get_center())
		await _wait(0.6)
		_check("B21 selected, no frame", (cards[0] as CardWidget).selected and not (cards[0] as CardWidget).highlighted, "")
		await _move(Vector2(1000, 450))
		await _wait(0.9)
		await _shot("b21_list_picked_corners")
		await _crop("b21_list_picked_corners_pane_zoom", _pane())
		await _crop("b21_list_picked_card_zoom", (cards[0] as Control).get_global_rect().grow(26))
	gs.selection.cancel()
	await _wait(0.6)
	_drain()
	gs.selection.deselect()
	# B22: an effect picking from several sources (Spent, Draw and the opponent's Spent): a header each.
	var opts := []
	for u in m.players[a]["spent"].slice(0, 2):
		opts.append({"label": m.name_of(u), "uid": u})
	for u in m.players[a]["draw"].slice(0, 2):
		opts.append({"label": m.name_of(u), "uid": u})
	var ou := _new(o, 110, "spent")
	opts.append({"label": m.name_of(ou), "uid": ou})
	m.pending = {"id": 99001, "player": a, "kind": "select", "prompt": "Choose a unit to return to your Hand.",
		"options": opts, "min": 1, "max": 1, "cancellable": true, "reveal_pile": true}
	host.broadcast()
	await _wait_for(func(): return gs.prompt.tray.visible, 4.0)
	await _move(Vector2(1000, 450))
	await _wait(0.8)
	var heads: Array = gs.prompt.tray_box.get_children().filter(func(n): return (n as Node).has_meta("source_head")).map(func(n): return String(n.get_meta("source_head")))
	_check("B22 headers", heads.size() >= 2, str(heads))
	await _shot("b22_list_headers")
	await _crop("b22_list_headers_pane_zoom", _pane())
	var hs: Array = gs.prompt.tray_box.get_children().filter(func(n): return (n as Node).has_meta("source_head"))
	if hs.size() >= 2:
		gs.prompt.choice_area.scroll.scroll_vertical = int((hs[1] as Control).position.y + gs.prompt.tray.position.y)
		await _wait(0.6)
		await _crop("b22_list_headers_draw_pane_zoom", _pane())
	gs.prompt.choice_area.scroll.scroll_vertical = 2000
	await _wait(0.6)
	await _crop("b22_list_headers_scrolled_pane_zoom", _pane())
	m.pending = {}
	host.broadcast()
	await _wait(0.5)
	# B23 / B24: my Trap answers the opponent's attack: the Trap prompt, seen from my seat.
	var t := m._create_instance(SORCERERS_FORCEFIELD, a)
	m.cards[t]["zone"] = "backrow"
	m.cards[t]["slot"] = 1
	m.cards[t]["ctl"] = a
	m.cards[t]["set_turn"] = m.turn - 1
	m.players[a]["backrow"][1] = t
	for step in 3:
		host.handle(a, {"t": "next_phase"})
		_drain()
	_view_seat(a)
	for i in 3:
		_put(o, 1, 3 + i, "def")
	var att := _put(o, 110, 2, "atk", 14)
	if m.active == o:
		m.phase = "battle"
		host.broadcast()
		host.handle(o, {"t": "attack", "uid": att})
		if String(m.pending.get("kind", "")) == "attack_target":
			_answer(o, m.name_of(m.players[a]["units"][0]) if m.players[a]["units"][0] != -1 else "")
	main._sessions.local_host = null     # hold the screen on my seat
	_view_seat(a)
	await _wait_for(func(): return gs.prompt.ctx_banner.visible, 6.0)
	await _move(Vector2(1000, 450))
	await _wait(1.0)
	_check("trap prompt", String(m.pending.get("kind", "")) == "trap_response", str(m.pending.get("kind", "")))
	await _shot("b23_trap_prompt")
	await _crop("b23_b24_trap_prompt_pane_zoom", _pane())
	var figs := gs.prompt.mention_row.get_children().filter(func(n): return n.has_meta("role"))
	if figs.size() >= 2:
		var tw: Array = (figs[figs.size() - 1] as Node).find_children("*", "CardWidget", true, false)
		if not tw.is_empty():
			await _move((tw[0] as Control).get_global_rect().get_center())
			await _wait(0.7)
			_check("B18 trap card hover shows details", int(gs.details.log_card.get("uid", -1)) == t, gs.details.subject())
			await _shot("b18_trap_card_hover_details")
	await _move(Vector2(1000, 450))
	await _wait(0.3)
	var act: Button = gs.prompt.decline_col.get_child(0) if gs.prompt.decline_col.get_child_count() > 0 else null
	if act != null:
		await _move(act.get_global_rect().get_center())
		await _wait(0.5)
		await _crop("b24_activate_hover_pane_zoom", _pane())
	main._sessions.local_host = host
	await _move(Vector2(1000, 450))
	_drain()


## Waits (up to `sec` s) until `cond` holds.
func _wait_for(cond: Callable, sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end and not bool(cond.call()):
		if _hold.x >= 0.0:
			_push_motion(_hold)
		await get_tree().process_frame


func _finish() -> void:
	var fails := checks.filter(func(c): return not c["ok"])
	var f := FileAccess.open(out_dir.path_join("prompts_b_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - fails.size(), "failed": fails.size()}, "  "))
	f.close()
	print("PROMPTS B SHOTS DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	get_tree().quit()
