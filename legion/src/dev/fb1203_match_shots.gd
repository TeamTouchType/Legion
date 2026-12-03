extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for owner feedback of 3 Dec 2026, batch 2 (match and rewards,
## design/owner-feedback-2026-12-03.md): FB-11 (the turn after Instant Gratification: Battle step
## struck out in red, red-rimmed phase button), FB-13 (Mumen's Bounty's card pick modal over the
## Field: no board hover or reticle behind it) and FB-12 (the rewards list order with its gap).
## Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1203_match_boot.gd -- <absolute dir> --fb1203-shots
## Plays a hot-seat game through the real main scene, writes PNGs and `fb1203_report.json`, quits.

const INSTANT_GRATIFICATION := 228
const MUMENS_BOUNTY := 150

var report := {}


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true   # in memory only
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
	await _wait(1.0)
	await _steps()
	_finish_report()


func _stage() -> void:
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})      # turn 2, Setup Phase, the other player active
	a = m.active
	o = 1 - a
	uids["w0"] = _put(a, 1, 0, "atk")
	uids["w1"] = _put(a, 110, 1, "atk", 10)
	uids["w4"] = _put(a, 120, 4, "atk")
	uids["o0"] = _put(o, 110, 0, "atk", 10)
	uids["o1"] = _put(o, 1, 1, "def")
	uids["o2"] = _put(o, 120, 2, "atk")
	uids["ig"] = _new(a, INSTANT_GRATIFICATION, "hand")
	for i in 3:
		uids["spent%d" % i] = _new(a, [1, 110, 120][i], "spent")
	m.players[a]["ap"] = 6
	m.add_log("[dev] Board arranged for the 3 Dec feedback run.")


## Answers whatever is pending with its first option (the opponent's turn passes quietly).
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


func _steps() -> void:
	# Turn 2: Ana casts Instant Gratification, then the turn and Ben's turn pass.
	var err := m.validate(a, {"t": "cast", "uid": uids["ig"]})
	host.handle(a, {"t": "cast", "uid": uids["ig"]})
	_check("Instant Gratification cast", err == "", err)
	_drain()
	var guard := 0
	while not (m.turn == 4 and m.phase == MatchEngine.PHASE_MAIN1 and m.pending.is_empty()) and guard < 40:
		_drain()
		host.handle(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	_check("turn 4, Ana's Setup Phase", m.turn == 4 and m.active == a and m.phase == MatchEngine.PHASE_MAIN1, "turn %d active %d phase %s" % [m.turn, m.active, m.phase])
	_check("engine: Ana cannot enter the Battle Phase", m.battle_blocked(a))
	host.broadcast()
	_view_seat(a)
	await _move(Vector2(1000, 620))
	await _wait(4.0)
	var sb: GameSidebar = gs.sidebar
	_check("FB-11 Battle capsule struck out", sb.pips.battle_blocked)
	_check("FB-11 phase button red rim", sb.blocked_rim.visible and sb.phase_btn.visible, sb.phase_btn.text)
	report["fb11_button_text"] = sb.phase_btn.text
	await _shot("fb11_turn_after_instant_gratification")
	var pr := _sr(sb.pips).merge(_sr(sb.phase_btn)).grow(24.0)
	await _crop("fb11_turn_after_instant_gratification_zoom", pr, 3)
	# Recovery Phase of the same turn: the Battle capsule stays struck out, no rim on End turn.
	host.handle(a, {"t": "next_phase"})
	_drain()
	report["fb11_phase_after"] = m.phase
	await _wait(3.0)
	_check("FB-11 Recovery: Battle still struck out", sb.pips.battle_blocked)
	_check("FB-11 Recovery: no rim on End turn", not sb.blocked_rim.visible, sb.phase_btn.text)
	await _crop("fb11_recovery_phase_zoom", _sr(sb.pips).merge(_sr(sb.phase_btn)).grow(24.0), 3)
	# FB-13: Mumen's Bounty's On Summon card pick, opened over the Field.
	uids["mumen"] = _new(a, MUMENS_BOUNTY, "hand")
	m.players[a]["ap"] = 6
	host.broadcast()
	await _wait(0.6)
	err = m.validate(a, {"t": "summon", "uid": uids["mumen"]})
	host.handle(a, {"t": "summon", "uid": uids["mumen"]})
	_check("Mumen's Bounty summon", err == "", err)
	if m.pending.get("kind", "") == "slot":
		_answer(a, "Back row, column 3")
	if m.pending.get("kind", "") == "stance":
		_answer(a, "Attack")
	await _wait(1.2)
	var tray: Control = gs.prompt.tray
	_check("FB-13 card pick modal open", tray.visible, str(m.pending.get("kind", "")))
	var tr := tray.get_global_rect()
	# A point inside the modal (not on one of its cards) over a Field card behind it.
	var spot := _spot_over_field(tr)
	report["fb13_spot"] = [spot.x, spot.y]
	await _move(spot)
	await _wait(0.6)
	var hv: Dictionary = gs.hover.hv
	var mode: StringName = gs.cursor.want_mode()
	var hovered := get_viewport().gui_get_hovered_control()
	report["fb13_cursor_mode"] = String(mode)
	report["fb13_hovered_control"] = str(hovered.get_path()) if hovered != null else ""
	report["fb13_hover_item"] = str(hv.get("key", ""))
	_check("FB-13 no board hover behind the modal", hv.is_empty(), str(hv.get("key", "")))
	_check("FB-13 no reticle over the modal", not (mode in [&"target", &"target_no"]), String(mode))
	_check("FB-13 the modal takes the pointer", hovered != null and (hovered == tray or tray.is_ancestor_of(hovered) or hovered.name == "ModalShield"),
		report["fb13_hovered_control"])
	await _shot("fb13_mumens_bounty_modal")
	# Over one of the offered cards the modal's own card hovers (normal).
	var cards := tray.find_children("*", "CardWidget", true, false)
	if not cards.is_empty():
		await _move((cards[0] as Control).get_global_rect().get_center())
		await _wait(0.5)
		report["fb13_cursor_over_card"] = String(gs.cursor.want_mode())
		await _shot("fb13_mumens_bounty_modal_card_hover")
		# Take that card.
		(cards[0] as CardWidget).pressed.emit(cards[0])
		await _wait(0.6)
		_drain()
	# FB-12: Ben concedes; the rewards list.
	host.handle(o, {"t": "concede"})
	_drain()
	await _wait(0.4)
	_view_seat(a)
	await _move(Vector2(20, 880))
	await _wait(2.0)
	var rows := gs.overlays.overlay_box.find_children("Reward_*", "RewardRow", true, false)
	report["fb12_order"] = rows.map(func(r): return (r as RewardRow).key)
	_check("FB-12 reward order", report["fb12_order"] == ["draft", "remove", "duplicate", "upgrade", "add", "basic", "extra_basic"], str(report["fb12_order"]))
	var gap := gs.overlays.overlay_box.find_child("BasicGap", true, false) as Control
	_check("FB-12 gap before the basic-unit rewards", gap != null and gap.size.y >= 16.0, str(gap.size.y if gap != null else -1))
	await _shot("fb12_rewards_list")
	var list := gs.overlays.overlay_box.find_child("RewardList", true, false) as Control
	if list != null:
		await _crop("fb12_rewards_list_zoom", _sr(list).grow(12.0), 2)


## A point in rect `tr` (the modal) that is on no card of the modal and over a Field card when one
## lies behind it, else the modal's top padding.
func _spot_over_field(tr: Rect2) -> Vector2:
	var tray_cards := gs.prompt.tray.find_children("*", "CardWidget", true, false).map(func(w): return (w as Control).get_global_rect())
	for k in gs.board.slots.keys():
		var sl: Dictionary = gs.board.slots[k]
		var w: CardWidget = sl["widget"]
		if not w.visible or w.view.is_empty():
			continue
		var r: Rect2 = (sl["holder"] as Control).get_global_rect().intersection(tr.grow(-6.0))
		if r.size.x < 4.0 or r.size.y < 4.0:
			continue
		for yy in range(int(r.position.y) + 2, int(r.end.y) - 2, 6):
			for xx in range(int(r.position.x) + 2, int(r.end.x) - 2, 6):
				var pnt := Vector2(xx, yy)
				if not tray_cards.any(func(cr): return (cr as Rect2).grow(4.0).has_point(pnt)):
					report["fb13_behind"] = k
					return pnt
	return Vector2(tr.get_center().x, tr.position.y + 10.0)


## Control `c`'s rect in viewport pixels (canvas transform applied).
func _sr(c: Control) -> Rect2:
	var t := c.get_global_transform_with_canvas()
	return Rect2(t.origin, c.size * t.get_scale())


## Saves region `r` (viewport pixels) of the screen scaled up by `k` as `name`.png.
func _crop(name: String, r: Rect2, k: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var f := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	r = Rect2(r.position * f, r.size * f)
	report["crop_" + name] = [r.position.x, r.position.y, r.size.x, r.size.y, img.get_width(), img.get_height()]
	var ri := Rect2i(r.position.floor(), r.size.ceil()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var sub := img.get_region(ri)
	sub.resize(sub.get_width() * k, sub.get_height() * k, Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(name + ".png"))


func _finish_report() -> void:
	var fails := checks.filter(func(c): return not c["ok"])
	report["checks"] = checks
	report["passed"] = checks.size() - fails.size()
	report["failed"] = fails.size()
	var f := FileAccess.open(out_dir.path_join("fb1203_report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("FB1203 DRIVER DONE: %d passed, %d failed" % [checks.size() - fails.size(), fails.size()])
	get_tree().quit()
