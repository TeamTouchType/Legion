extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the prompts area of owner feedback 7 Dec 2026
## (design/ui-feedback-2026-12-07.md: F5, F8, F11, O5, O6, O9, O16, O17, O19, MM7 for the in-game primary
## buttons). Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207_prompts_boot.gd -- <absolute dir> shots --fb1207-shots
## Plays a hot-seat game through the real main scene, writes 1600x1000 PNGs and `prompts_report.json`.

const PREMONITION := 235
const NOBLE_ARTHUR := 222      # Arcane, 1 Rune
const SANDWORM := 171          # Spirit, cost 1
const SORCERERS_FORCEFIELD := 46


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court of the Long Night"]})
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
	uids["rune"] = _put(a, 1, 1, "atk")
	m.apply_status(uids["rune"], "rune", 2)
	uids["w4"] = _put(a, 110, 4, "atk", 10)
	uids["w5"] = _put(a, 120, 5, "atk")
	uids["h_mage"] = _new(a, 1, "hand")
	uids["h_prem"] = _new(a, PREMONITION, "hand")
	uids["h_sparky"] = _new(a, 74, "hand")
	for id in [1, 110, 120, 33, 1]:
		_new(a, id, "spent")
	uids["x_sand"] = _new(a, SANDWORM, "extra")
	uids["x_arthur"] = _new(a, NOBLE_ARTHUR, "extra")
	uids["o0"] = _put(o, 110, 0, "atk", 10)
	uids["o1"] = _put(o, 1, 1, "def")
	m.players[a]["ap"] = 8
	m.add_log("[dev] Board arranged for the 7 Dec prompts run.")


func _crop(name: String, r: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var rr := Rect2i(r.position.floor(), r.size.ceil()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(rr).save_png(out_dir.path_join(name + ".png"))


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


func _steps() -> void:
	var sb: GameSidebar = gs.sidebar
	# F5 / MM7: the duel controls and Go to Battle at rest.
	await _move(Vector2(1000, 450))
	await _wait(0.6)
	await _shot("00_field_rest")
	var dc := (gs.board.plates[1] as Control).get_global_rect().merge(Rect2(gs.board.controls.global_position, gs.board.controls.size)).grow(10)
	await _crop("00_duel_controls_rest_zoom", dc)
	await _crop("00_go_to_battle_rest_zoom", sb.phase_btn.get_global_rect().grow(16))
	await _move(sb.phase_btn.get_global_rect().get_center())
	await _wait(0.5)
	await _crop("00_go_to_battle_hover_zoom", sb.phase_btn.get_global_rect().grow(16))
	await _move(gs.board.controls.sacrifice_btn.get_global_rect().get_center())
	await _wait(0.4)
	await _crop("00_duel_controls_hover_zoom", dc)
	# F5: sacrifice mode on.
	gs.sacrifice.start()
	await _move(Vector2(1000, 450))
	await _wait(0.8)
	await _shot("01_sacrifice_mode")
	await _crop("01_sacrifice_mode_controls_zoom", dc)
	gs.sacrifice.stop()
	await _wait(0.4)
	# F8: a hand unit's Summon Attack / Summon Defense.
	await _click(_hand_rect(uids["h_mage"]).get_center())
	await _wait(0.5)
	_check("F8 row", _row_labels() == ["Summon Attack", "Summon Defense"], str(_row_labels()))
	await _shot("02_summon_stance_row")
	await _crop("02_summon_stance_row_zoom", gs.action_row.stack_rect().merge(_hand_rect(uids["h_mage"])).grow(20))
	# O9 follow-up: rest on Summon Attack until its tooltip shows: the tooltip sits clear of the pointer.
	var sa: Control = null
	for bb in gs.action_row.stack.get_children():
		if (bb as Button).text == "Summon Attack":
			sa = bb
	if sa != null:
		_hold = Vector2(-1, -1)
		get_viewport().warp_mouse(sa.get_global_rect().get_center())
		_push_motion(sa.get_global_rect().get_center())
		for i in 80:
			await get_tree().process_frame
		await _crop("02b_tooltip_clear_of_pointer_zoom", sa.get_global_rect().grow(70).merge(Rect2(sa.get_global_rect().get_center(), Vector2(260, 110))))
	gs.selection.deselect()
	# F8: the same from the Extra Deck pile view.
	gs.details.show_pile("extra", uids["x_sand"])
	await _wait(0.6)
	await _shot("03_extra_pile_summon_stance")
	await _crop("03_extra_pile_summon_stance_zoom", Rect2(1244, 80, 336, 680))
	gs.details.close_pile()
	await _wait(0.3)
	# O19 / O16: Spirit materials from Spent in the pane's card well, with the Confirm.
	host.handle(a, {"t": "spirit", "uid": uids["x_sand"], "stance": "atk"})
	await _wait_for(func(): return gs.prompt.tray.visible, 4.0)
	_check("O19 well in the pane", gs.prompt.tray.visible and gs.prompt.ctx_banner.is_ancestor_of(gs.prompt.tray), str(m.pending.get("kind", "")))
	await _shot("04_summon_material_list")
	var cards := gs.prompt.tray.find_children("*", "CardWidget", true, false)
	if not cards.is_empty():
		await _click((cards[0] as Control).get_global_rect().get_center())
		await _wait(0.5)
		await _move(Vector2(1000, 450))
		await _wait(0.4)
		await _shot("04b_summon_material_picked_confirm")
		await _crop("04b_pane_zoom", gs.prompt.ctx_banner.get_global_rect().grow(16))
	gs.selection.cancel()
	await _wait(0.6)
	_drain()
	# J14 Arcane Summon: the Arcane unit pick in the well.
	host.handle(a, {"t": "arcane_tribute", "uid": uids["rune"]})
	await _wait(1.0)
	await _shot("05_arcane_pick")
	await _crop("05_arcane_pick_pane_zoom", gs.prompt.ctx_banner.get_global_rect().grow(16))
	gs.selection.cancel()
	await _wait(0.5)
	_drain()
	# O19: declaring a card name (An Auspicious Premonition) in the well, scrolling.
	host.handle(a, {"t": "cast", "uid": uids["h_prem"]})
	await _wait_for(func(): return gs.prompt.tray.visible, 6.0)
	await _wait(0.5)
	_check("O19 declare cards", gs.prompt.tray.visible, str(m.pending.get("prompt", "")))
	await _shot("06_declare_card_list")
	await _crop("06_declare_pane_zoom", gs.prompt.ctx_banner.get_global_rect().grow(16))
	var sc: ScrollContainer = gs.prompt.choice_area.scroll
	sc.scroll_vertical = 400
	await _wait(0.5)
	await _shot("06b_declare_card_list_scrolled")
	_drain()
	await _wait(1.0)
	# Decision prompt (optional effect): Yes / No.
	var t := m._create_instance(SORCERERS_FORCEFIELD, a)
	m.cards[t]["zone"] = "backrow"
	m.cards[t]["slot"] = 1
	m.cards[t]["ctl"] = a
	m.cards[t]["set_turn"] = m.turn - 1
	m.players[a]["backrow"][1] = t
	host.handle(a, {"t": "next_phase"})       # to the Battle Phase
	_drain()
	host.handle(a, {"t": "next_phase"})       # Recovery
	_drain()
	host.handle(a, {"t": "next_phase"})       # the opponent's turn
	_drain()
	_view_seat(a)
	await _wait(0.6)
	# O17: the opponent is choosing (centred, then docked), a long name.
	var opp_uid := m._create_instance(PREMONITION, o)
	m.cards[opp_uid]["zone"] = "hand"
	m.players[o]["hand"].append(opp_uid)
	m.players[o]["ap"] = 6
	if m.active == o and m.phase in [MatchEngine.PHASE_MAIN1, MatchEngine.PHASE_MAIN2]:
		host.handle(o, {"t": "cast", "uid": opp_uid})
	await _wait(1.5)
	# Hot-seat hands the screen to the deciding player; hold it on the waiting seat for this shot.
	main._sessions.local_host = null
	_view_seat(a)
	await _wait(0.3)
	gs.prompt.show_wait("Opponent is choosing…")
	await _wait_for(func(): return (gs.prompt.wait_chip as WaitNotice).phase == WaitNotice.Phase.CENTRED, 6.0)
	await _wait(0.4)
	await _shot("07_opponent_choosing_centred")
	await _wait(2.8)
	await _shot("07b_opponent_choosing_docked")
	await _crop("07b_opponent_choosing_docked_zoom", Rect2(0, 0, 560, 360))
	# O17: a long name docks inside the column (it overflowed the screen's left edge).
	gs.prompt.show_wait("")
	await _wait(0.4)
	gs.prompt.show_wait("The Ashen Court of the Long Night is choosing…")
	await _wait(3.4)
	await _crop("07c_long_name_docked_zoom", Rect2(0, 0, 560, 360))
	gs.prompt.show_wait("")
	main._sessions.local_host = host
	_drain()
	await _wait(0.5)
	# O5 / O6 / F11: my Trap answers the opponent's attack: the trap prompt, seen from my seat.
	for i in 3:
		_put(o, 1, 3 + i, "def")
	var att := _put(o, 110, 0 if m.players[o]["units"][0] == -1 else 2, "atk", 14)
	if m.active == o:
		m.phase = "battle"
		host.broadcast()
		host.handle(o, {"t": "attack", "uid": att})
		if String(m.pending.get("kind", "")) == "attack_target":
			_answer(o, m.name_of(m.players[a]["units"][0]) if m.players[a]["units"][0] != -1 else "")
	_view_seat(a)
	await _wait_for(func(): return gs.prompt.ctx_banner.visible, 6.0)
	await _wait(0.6)
	_check("trap prompt", String(m.pending.get("kind", "")) == "trap_response", str(m.pending.get("kind", "")))
	await _move(Vector2(1000, 450))
	await _wait(0.6)
	await _shot("08_trap_prompt")
	await _crop("08_trap_prompt_pane_zoom", gs.prompt.ctx_banner.get_global_rect().grow(16))
	# F11: Esc skips it.
	var pid := int(m.pending.get("id", -1))
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check("F11 Esc skipped the trap prompt", m.pending.is_empty() or int(m.pending.get("id", -1)) != pid, str(m.pending.get("kind", "")))
	await _shot("08b_after_escape")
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
	var f := FileAccess.open(out_dir.path_join("prompts_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "passed": checks.size() - fails.size(), "failed": fails.size()}, "  "))
	f.close()
	print("PROMPTS SHOTS DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	get_tree().quit()
