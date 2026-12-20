extends "res://src/dev/f02_driver.gd"
## Development-only driver (booted by fb1210_match_shots.gd, which builds on it; owner's third list of 7 Dec 2026,
## design/ui-feedback-2026-12-07c.md). A series against a scripted "bot" seat (the bot view, no BotPlayer: this
## driver plays both seats through the real LocalHost), seen from seat 0. Steps (`only` picks one):
##  "board":   my turn at rest; my plate has no "You" tag (D10), the table art left of the panels (D15).
##  "inspect": the right-click Card Details modal of units with "+N ATK/DEF" / "-N HP Damage" / "Heal +N HP" text
##             and of a Spell (D6, D8, D9): bigger tags, smaller ATK / DEF boxes, the Cost box, highlights.
##  "details": the right-hand Card details pane on the same cards (D7, D8, D9).
##  "prompt":  a Spirit Summon's materials listed two wide in the left pane, then the big options modal (D3).
##  "piles":   the pile browser after clicks on two tabs in turn: only one tab reads selected (D12).
##  "opp":     the opponent's turn: "OPPONENT'S TURN" beside the clock (D11), my plate (D10), the table (D15).
##  "mbf":     the opponent's attack would destroy my Warrior guarded by Man's Best Friend: its Yes / No (D13).
## The real pointer is never moved: clicks are pushed into the viewport, hover is never needed.

const ZADUS := 203                 # God: "-10 HP Damage, then Heal +10 HP"
const COURAGEOUS := 20             # Warrior: "+4 ATK/DEF for each of your opponent's Units"
const AURIC := 23                  # God: "-8 HP Damage ... a Unit gains +8 ATK"
const MBF := 73                    # Man's Best Friend
const WARRIOR := 3                 # Basic Warrior
const SANDWORM := 171              # Spirit, cost 1
const PREMONITION := 235           # Spell

var only := ""
var tag := ""


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	GameOpening.coin_shown.clear()
	main.clear_screens()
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
	GameOpening.coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	print("VIEW mode ", gs.view.get("mode"), " me ", gs.me(), " active ", m.active, " phase ", m.phase, " turn ", m.turn)
	if only == "" or only == "board":
		await _board()
	if only == "" or only == "inspect":
		await _inspect()
	if only == "" or only == "details":
		await _details()
	if only == "" or only == "prompt":
		await _prompt()
	if only == "" or only == "piles":
		await _piles()
	if only == "" or only == "opp" or only == "mbf":
		await _opp()
	if only == "" or only == "mbf":
		await _mbf()
	_finish()


func _stage() -> void:
	# Play on until seat 0 is active (turn 3+).
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	uids["warrior"] = _put(a, WARRIOR, 0, "atk")
	uids["zadus"] = _put(a, ZADUS, 1, "atk")
	uids["courageous"] = _put(a, COURAGEOUS, 2, "atk")
	uids["mbf"] = _put(a, MBF, 3, "atk")
	uids["auric"] = _put(a, AURIC, 4, "atk")
	uids["o_att"] = _put(o, 110, 0, "atk", 30)
	uids["o1"] = _put(o, 1, 1, "def")
	uids["o2"] = _put(o, 72, 4, "atk")
	for id in [1, 110, 120, 33, 1, 3, 74, 12]:
		_new(a, id, "spent")
	_new(a, 1, "exhaust")
	uids["x_sand"] = _new(a, SANDWORM, "extra")
	uids["h_prem"] = _new(a, PREMONITION, "hand")
	m.players[a]["ap"] = 8
	m.add_log("[dev] Board arranged for the 7 Dec (third list) run.")


# ---------------------------------------------------------------- capture helpers

func _save(name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("  image size ", img.get_size())
	img.save_png(out_dir.path_join(name + tag + ".png"))
	print("SHOT ", name + tag)


## Saves `r` (global px) of the frame scaled `k` times.
func _zoom(name: String, r: Rect2, k: int = 2) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		print("ZOOM %s: empty rect %s" % [name, r])
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * k, rr.size.y * k, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(name + tag + ".png"))
	print("ZOOM ", name + tag)


## The on-screen rect (window px) of `c`, through any scale of the game screen (a window other than 1600x1000).
func _srect(c: Control, grow: float = 0.0) -> Rect2:
	var t := get_viewport().get_final_transform() * c.get_global_transform_with_canvas()
	return Rect2(t.origin, c.size * t.get_scale()).grow(grow)


## A left click pushed into the viewport at `pos` (the OS pointer is not moved).
func _tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.global_position = pos
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		get_viewport().push_input(ev, true)
		await _frames(1)
	await _frames(3)


func _my_plate() -> Control:
	for p in gs.board.plates:
		if p is PlayerPlate and (p as PlayerPlate).name_label.text.to_lower().contains("player"):
			return p
	return gs.board.plates[1] if gs.board.plates.size() > 1 else null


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


func _wait_for(cond: Callable, sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end and not bool(cond.call()):
		await get_tree().process_frame


# ---------------------------------------------------------------- steps

func _board() -> void:
	await _wait(0.6)
	await _save("d10_board_my_turn")
	var pl := _my_plate()
	if pl != null:
		print("D10 my plate tag '%s' visible %s" % [pl.next_label.text, pl.next_label.visible])
		await _zoom("d10b_my_plate_zoom", _srect(pl, 12), 3)


func _inspect() -> void:
	for k in ["zadus", "courageous"]:
		var w := _w_slot(a, "unit", int(m.cards[uids[k]]["slot"]))
		var ok := gs.inspect.inspect_widget(w)
		await _wait(1.2)
		print("D6 inspect %s: %s" % [k, ok])
		await _save("d06_inspect_%s" % k)
		var infos := gs.find_children("*", "CardInfo", true, false)
		if not infos.is_empty():
			await _zoom("d06z_inspect_%s_info_zoom" % k, _srect(infos[0] as Control, 14), 2)
		CardInspector.close_all()
		await _wait(0.6)
	# A Spell: the Cost box alone.
	var hw := _w_hand(uids["h_prem"])
	if hw != null:
		gs.inspect.inspect_widget(hw)
		await _wait(1.2)
		await _save("d06c_inspect_spell_cost_only")
		CardInspector.close_all()
		await _wait(0.6)


func _details() -> void:
	for k in ["zadus", "courageous", "auric"]:
		gs.selection.select(uids[k])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.8)
		print("D7 details uid %d (want %d) subject %s" % [gs.details.details_uid(), uids[k], gs.details.subject()])
		await _save("d07_details_pane_%s" % k)
		var side: Control = gs.sidebar.side_panel
		await _zoom("d07z_details_pane_%s_zoom" % k, _srect(side, 6), 2)
		gs.selection.deselect()
		await _wait(0.4)


func _prompt() -> void:
	host.handle(a, {"t": "spirit", "uid": uids["x_sand"], "stance": "atk"})
	await _wait_for(func(): return gs.prompt.well.tray.visible, 5.0)
	await _wait(0.8)
	gs.skip_effects()
	var cards := gs.prompt.well.tray.find_children("*", "CardWidget", true, false)
	print("D3 tray visible %s cards %d pending %s max %s" % [gs.prompt.well.tray.visible, cards.size(), m.pending.get("kind", ""), m.pending.get("max", "")])
	if cards.size() > 1:
		print("D3 card0 %s card1 %s" % [(cards[0] as Control).get_global_rect(), (cards[1] as Control).get_global_rect()])
	print("D3 expand button visible: ", (gs.prompt.ctx_banner as PromptPlate).expand_button.visible)
	await _save("d03_prompt_cards_two_wide")
	await _zoom("d03z_prompt_pane_zoom", _srect(gs.prompt.ctx_banner, 12), 2)
	# Pick one card in the list so the marks show in both views.
	if not cards.is_empty():
		gs.selection.pick_option(int((cards[0] as CardWidget).get_meta("option", 0)) if (cards[0] as Node).has_meta("option") else 0)
		await _wait(0.5)
	gs.prompt.well.open_options()
	await _wait(1.0)
	print("D3 modal open: ", gs.prompt.well.options_open(), " layout ", gs.prompt.well.options_modal.current_layout() if gs.prompt.well.options_open() else {})
	if gs.prompt.well.options_open():
		var om = gs.prompt.well.options_modal
		var pnl: Control = om._panel
		print("D3 modal rect %s  panel rect %s  panel min %s  scroll rect %s" % [om.get_global_rect(), pnl.get_global_rect(),
			pnl.get_combined_minimum_size(), (om._scroll as Control).get_global_rect()])
		var cb: Control = om.confirm_button()
		if cb != null:
			print("D3 modal confirm rect %s visible %s disabled %s" % [cb.get_global_rect(), cb.is_visible_in_tree(), (cb as BaseButton).disabled])
	await _save("d03b_options_modal")
	gs.prompt.well.close_options()
	await _wait(0.4)
	gs.selection.cancel()
	await _wait(0.4)
	_drain()
	host.broadcast()
	await _wait(0.6)


func _piles() -> void:
	gs.inspect.open_pile("draw")
	await _wait(1.2)
	var br: PileBrowser = gs.inspect.browser
	for z in ["spent", "exhaust"]:
		var b: Control = br._tab_buttons[z]
		await _tap(b.get_global_rect().get_center())
		await _wait(0.6)
	var states := {}
	for z in br._tab_buttons:
		states[z] = (br._tab_buttons[z] as BaseButton).button_pressed
	print("D12 tabs pressed after clicking Spent then Exhaust: ", states, " shown zone ", br.zone() if br.has_method("zone") else "")
	await _save("d12_pile_browser_after_two_tab_clicks")
	var tabs: Control = br._tabs
	await _zoom("d12z_pile_tabs_zoom", _srect(tabs, 10), 2)
	gs.inspect.close_all()
	await _wait(0.5)


func _opp() -> void:
	var guard := 0
	while m.active == a and guard < 8:
		_drain()
		host.handle(a, {"t": "next_phase"})
		guard += 1
	_drain()
	# The opponent's Main Phase (past its Setup).
	guard = 0
	while m.active == o and m.phase != MatchEngine.PHASE_MAIN1 and guard < 4:
		_drain()
		host.handle(o, {"t": "next_phase"})
		guard += 1
	host.broadcast()
	await _wait(1.6)
	gs.skip_effects()
	await _wait(0.6)
	print("D11 active %d phase %s eyebrow '%s' room %.1f font %s" % [m.active, m.phase, gs.sidebar.turn_eyebrow.text,
		gs.sidebar.eyebrow_room(), str(gs.sidebar.turn_eyebrow.get_theme_font_size("font_size"))])
	await _save("d11_opponent_turn")
	await _zoom("d11z_turn_panel_zoom", _srect(gs.sidebar.turn_panel, 8), 3)
	var pl := _my_plate()
	if pl != null:
		await _zoom("d10z_my_plate_opp_turn_zoom", _srect(pl, 12), 3)


func _mbf() -> void:
	# The opponent's unit attacks my Warrior (front, column 1); Man's Best Friend stands behind it.
	var guard := 0
	while m.active == o and m.phase != "battle" and guard < 4:
		_drain()
		host.handle(o, {"t": "next_phase"})
		guard += 1
	_drain()
	print("D13 phase ", m.phase, " active ", m.active)
	host.handle(o, {"t": "attack", "uid": uids["o_att"]})
	if String(m.pending.get("kind", "")) == "attack_target":
		host.handle(o, {"t": "choose", "id": m.pending["id"], "values": [uids["warrior"]]})
	print("D13 pending kind %s player %s guard %s options %s" % [m.pending.get("kind", ""), m.pending.get("player", ""),
		m.pending.get("guard", ""), str(m.pending.get("options", []).map(func(op): return op.get("label", "")))])
	if not m.pending.has("guard"):
		# Fallback: an effect of the opponent's destroys the Warrior.
		_drain()
		var f := m.make_frame(-1, o, [{"op": "destroy", "target": "$v"}], "dev effect")
		f["vars"]["v"] = [uids["warrior"]]
		m.push_frame(f)
		m.run()
		host.broadcast()
		print("D13 (effect) pending kind %s guard %s" % [m.pending.get("kind", ""), m.pending.get("guard", "")])
	await _wait_for(func(): return gs.prompt.ctx_banner.visible, 5.0)
	await _wait(1.2)
	gs.skip_effects()
	await _wait(0.4)
	await _save("d13_mans_best_friend_yes_no")
	await _zoom("d13z_prompt_pane_zoom", _srect(gs.prompt.ctx_banner, 12), 2)


func _finish() -> void:
	print("FB1207D MATCH SHOTS DONE")
	get_tree().quit()
