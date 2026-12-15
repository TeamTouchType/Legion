extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/d1214_board_shots.gd (owner feedback of 14 Dec 2026, group D). A local match
## played through the real LocalHost (both seats scripted), seen from seat 0. Steps (`only` picks one):
##  "hp":     my attack aimed at a weaker, a stronger and an equal unit, then a direct attack: the HP result on the
##            attack indicator (#1).
##  "dispel": the opponent casts a Spell into my set Energy Dispel: the response prompt, then its "Choose one" (#16).
##  "phase":  the phase button in my Setup Phase with a Battle Phase ahead, then with it blocked (#22).
##  "kill":   a killing direct attack by a hovered unit in front of my set Trap: frames of the slow-motion wind-up (#28).
## The real pointer is never moved.

const ENERGY_DISPEL := 140
const INSTANT_GRAT := 228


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
	a = 0
	o = 1
	match only:
		"hp": await _hp_step()
		"dispel": await _dispel_step()
		"phase": await _phase_step()
		"kill": await _kill_step()
	_finish()


## Plays on to seat `who`'s turn (turn 3 or later), in its Setup Phase.
func _to_turn_of(who: int) -> void:
	var guard := 0
	while (m.turn < 3 or m.active != who) and guard < 16:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()


func _clear_units(p: int) -> void:
	for s in 6:
		var u := int(m.players[p]["units"][s])
		if u != -1:
			m.players[p]["units"][s] = -1
			m.cards[u]["zone"] = "spent"
			m.players[p]["spent"].append(u)


func _settle() -> void:
	host.broadcast()
	await _wait(0.8)
	gs.skip_effects()
	await _wait(0.5)


# ---------------------------------------------------------------- #1

func _hp_step() -> void:
	_to_turn_of(a)
	_clear_units(a)
	_clear_units(o)
	uids["mine"] = _put(a, 3, 1, "atk", 20)        # Basic Warrior
	uids["direct"] = _put(a, 3, 2, "atk", 20)
	uids["weak"] = _put(o, 1, 0, "atk", 16)
	uids["strong"] = _put(o, 1, 1, "atk", 24)
	uids["even"] = _put(o, 1, 2, "atk", 20)
	for k in ["mine", "direct"]:
		m.cards[uids[k]]["base_def"] = 10
	for k in ["weak", "strong", "even"]:
		m.cards[uids[k]]["base_def"] = 10
	m.submit(a, {"t": "next_phase"})
	await _settle()
	var err := m.submit(a, {"t": "attack", "uid": uids["mine"]})
	print("ATTACK ", err, " ", m.pending.get("kind", ""))
	host.broadcast()
	await _wait(0.8)
	var src := _w_slot(a, "unit", 1)
	for spec in [["weak", "win"], ["strong", "lose"], ["even", "tie"]]:
		var slot := int(m.cards[uids[spec[0]]]["slot"])
		gs.targeting.hover_opt = gs.selection.option_for_ref(o, "unit", slot)
		await _wait(0.6)
		print("HP %s %s verdict %s" % [spec[1], gs.arrow.hp, gs.arrow.verdict])
		await _save("combat_indicator_%s_2026_12_14" % spec[1])
		var tw := _w_slot(o, "unit", slot)
		await _zoom("combat_indicator_%s_zoom_2026_12_14" % spec[1], _srect(tw, 70).merge(_srect(src, 30)), 2)
	gs.targeting.hover_opt = -1
	gs.selection.cancel()
	await _wait(0.4)
	_drain()
	_clear_units(o)
	await _settle()
	gs.selection.select(uids["direct"])
	await _wait(0.6)
	var btn: Control = null
	if gs.action_row.stack != null:
		for c in gs.action_row.stack.get_children():
			if c is Button and String((c as Button).text) == "Attack Direct":
				btn = c
	print("ROW open ", gs.row_open, " button ", btn != null)
	if btn != null:
		btn.mouse_entered.emit()
	await _wait(0.6)
	print("HP direct %s verdict %s on %s" % [gs.arrow.hp, gs.arrow.verdict, gs.arrow.on])
	await _save("combat_indicator_direct_2026_12_14")
	var sw := _w_slot(a, "unit", 2)
	var top := _srect(gs.board.plate_of(o))
	var r := _srect(sw, 40).merge(Rect2(Vector2(_srect(sw).get_center().x - 200, top.end.y), Vector2(400, 10)))
	await _zoom("combat_indicator_direct_zoom_2026_12_14", r, 2)


# ---------------------------------------------------------------- #16

func _dispel_step() -> void:
	_to_turn_of(o)
	uids["dispel"] = _put_set(a, ENERGY_DISPEL, 1)
	await _settle()
	var ig := _new(o, INSTANT_GRAT, "hand")
	m.players[o]["ap"] = 10
	var err := m.submit(o, {"t": "cast", "uid": ig})
	print("CAST ", err, " pending ", m.pending.get("kind", ""), " for ", m.pending.get("player", -1))
	await _settle()
	await _wait(0.6)
	print("BANNER top ", gs.prompt._in_top_strip, " at ", gs.prompt.ctx_banner.position, " size ", gs.prompt.ctx_banner.size, " vis ", gs.prompt.ctx_banner.visible)
	await _save("energy_dispel_response_prompt_2026_12_14")
	var pd: Dictionary = m.pending
	var act := -1
	for i in pd.get("options", []).size():
		if String(pd["options"][i]["label"]).begins_with("Activate"):
			act = i
	if act == -1:
		print("NO ACTIVATE ", pd)
		return
	host.handle(a, {"t": "choose", "id": pd["id"], "indices": [act]})
	await _settle()
	await _wait(0.8)
	print("MODE pending ", m.pending.get("kind", ""), " top ", gs.prompt._in_top_strip, " at ", gs.prompt.ctx_banner.position, " size ", gs.prompt.ctx_banner.size, " vis ", gs.prompt.ctx_banner.visible)
	await _save("energy_dispel_choose_one_prompt_2026_12_14")


func _put_set(p: int, id: int, col: int) -> int:
	var uid := m._create_instance(id, p)
	m.cards[uid]["zone"] = "backrow"
	m.cards[uid]["slot"] = col
	m.cards[uid]["ctl"] = p
	m.cards[uid]["set_turn"] = m.turn - 1
	m.players[p]["backrow"][col] = uid
	return uid


# ---------------------------------------------------------------- #22

func _phase_step() -> void:
	_to_turn_of(a)
	await _settle()
	var panel: Control = gs.sidebar.turn_panel
	print("PHASE warn ", FieldButton.warning(gs.sidebar.phase_btn), " label ", gs.sidebar.phase_btn.text)
	await _zoom("phase_button_battle_ahead_no_glow_2026_12_14", _srect(panel, 10), 2)
	m.players[a]["no_battle_turn"] = m.turn
	await _settle()
	await _wait(1.0)
	print("PHASE warn ", FieldButton.warning(gs.sidebar.phase_btn), " label ", gs.sidebar.phase_btn.text)
	await _save("phase_button_skip_to_recovery_red_full_2026_12_14")
	await _zoom("phase_button_skip_to_recovery_red_2026_12_14", _srect(panel, 10), 2)
	m.submit(a, {"t": "next_phase"})
	await _settle()
	print("PHASE warn ", FieldButton.warning(gs.sidebar.phase_btn), " label ", gs.sidebar.phase_btn.text, " phase ", m.phase)
	await _zoom("phase_button_recovery_no_glow_2026_12_14", _srect(panel, 10), 2)


# ---------------------------------------------------------------- #28

func _kill_step() -> void:
	_to_turn_of(a)
	_clear_units(a)
	_clear_units(o)
	uids["att"] = _put(a, 3, 4, "atk", 30)   # back row, right above the set Trap
	uids["trap"] = _put_set(a, ENERGY_DISPEL, 1)
	_put_set(a, ENERGY_DISPEL, 0)
	m.players[o]["hp"] = 6
	m.submit(a, {"t": "next_phase"})
	await _settle()
	var it := gs.selection.item_for_uid(uids["att"])
	var holder: Control = it["holder"]
	var centre := holder.get_global_rect().get_center()
	gs.hover.forced = true
	gs.hover.set_hover(it)
	await _wait(0.3)
	var err := m.submit(a, {"t": "attack", "uid": uids["att"]})
	if m.pending.get("kind", "") == "attack_target":
		for i in m.pending["options"].size():
			if int(m.pending["options"][i].get("uid", -1)) == -1:
				err = m.submit(a, {"t": "choose", "id": m.pending["id"], "indices": [i]})
				break
	_drain()
	print("KILL ", err, " winner ", m.winner)
	host.broadcast()
	var trap_slot := _w_slot(a, "backrow", 1)
	var region := _srect(trap_slot, 160).merge(_srect(holder, 160))
	var t0 := Time.get_ticks_msec()
	var marks := [0.35, 0.6, 0.85, 1.05]
	var k := 0
	while k < marks.size():
		gs.hover.update(centre)
		await get_tree().process_frame
		var el := float(Time.get_ticks_msec() - t0) / 1000.0
		if el >= float(marks[k]) * FxStrike.lethal_impact_at():
			print("KILL frame %d z %d trap z %d" % [k, holder.z_index, (gs.board.slot_item(a, "backrow", 1)["holder"] as Control).z_index])
			await _zoom("killing_blow_above_trap_%d_2026_12_14" % k, region, 2)
			if k == 1:
				await _save("killing_blow_above_trap_full_2026_12_14")
			k += 1

