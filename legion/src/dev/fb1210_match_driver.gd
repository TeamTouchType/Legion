extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/fb1210_match_shots.gd (owner's in-match notes of 10 Dec 2026). The 7 Dec
## match (a scripted bot seat played through the real LocalHost, seen from seat 0). Steps (`only` picks one):
##  "effects": persistent-effect icons right of both plates (Owlbear Druid, Demented Apparition, Instant / Delayed
##             Gratification, Dante on mine; Succubus Harpie on the opponent's), with the Owlbear icon's tooltip.
##  "details": the Card details pane's tags of a unit and a Spell: the category icon in the category tag.
##  "atk":     Courageous in the Card details pane: "+4 ATK/DEF" in bold, not red / blue.
##  "pile":    my Spent list after a row is clicked: selected, not expanded.
##  "spot":    a Spell activation and a Trap activation spotlight: no coloured border, centred on the window.
##  "shield":  my Earth Warrior aiming at Parasitic Carnivore Plant: the arrow's mark is the Shield badge.

const OWLBEAR := 189
const DEMENTED := 147
const SUCCUBUS := 221
const DANTE := 36
const IG := 228
const DG := 41
const PLANT := 220
const EARTH_WARRIOR := 122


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
	_stage10()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if only == "" or only == "effects":
		await _effects_step()
	if only == "" or only == "details":
		await _details_step()
	if only == "" or only == "atk":
		await _atk10_step()
	if only == "" or only == "pile":
		await _pile_step()
	if only == "" or only == "spot":
		await _spot_step()
	if only == "" or only == "shield":
		await _shield_step()
	_finish()


func _stage10() -> void:
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	# Mine: an Earth Warrior (to attack the Plant), Courageous, Succubus Harpie.
	uids["earth"] = _put(a, EARTH_WARRIOR, 0, "atk", 40)
	uids["courageous"] = _put(a, COURAGEOUS, 1, "atk")
	uids["succubus"] = _put(a, SUCCUBUS, 2, "atk")
	# Theirs: the Plant in Defense, Owlbear Druid in front of Demented Apparition (so the Apparition, Protected,
	# does not draw my attack away from the Plant).
	uids["plant"] = _put(o, PLANT, 0, "def")
	uids["owlbear"] = _put(o, OWLBEAR, 2, "atk")
	uids["demented"] = _put(o, DEMENTED, 5, "atk")
	# Waiting effects of mine: Instant Gratification's next turn, Delayed Gratification's +1 AP, Dante's return.
	var ig := _new(a, IG, "spent")
	var dg := _new(a, DG, "spent")
	var dante := _new(a, DANTE, "spent")
	m.players[a]["delayed_ops"] = [{"src": ig, "ops": [{"op": "ap", "n": -2}, {"op": "no_battle"}], "label": "Instant Gratification (start of turn)"}]
	m.players[a]["ap_next"].append({"n": 1, "src": "Delayed Gratification", "uid": dg})
	m.players[a]["ap_next"].append({"n": -1, "src": "Dante", "uid": dante})
	m.players[a]["delayed"].append({"uid": dante})
	for id in [1, 110, 120, 33]:
		_new(a, id, "spent")
	uids["h_prem"] = _new(a, PREMONITION, "hand")
	m.players[a]["ap"] = 8
	m.add_log("[dev] Board arranged for the 10 Dec run.")


func _plate(p: int) -> PlayerPlate:
	return gs.board.plate_of(p)


## Pushes a pointer move to `pos` into the viewport (the OS pointer is not moved).
func _hover_at(pos: Vector2) -> void:
	for i in 3:
		var ev := InputEventMouseMotion.new()
		ev.position = pos + Vector2(i, 0)
		ev.global_position = ev.position
		ev.relative = Vector2(1, 0)
		get_viewport().push_input(ev, true)
		await _frames(1)


func _effects_step() -> void:
	var mine := _plate(a)
	print("EFFECTS mine %s theirs %s" % [mine.effects.entries.map(func(e): return e["name"]), _plate(o).effects.entries.map(func(e): return e["name"])])
	await _save("01_effect_icons_board")
	var icons: Array = mine.effects.icons()
	var owl: Control = null
	for ic in icons:
		if (ic as Control).name.ends_with("owlbear"):
			owl = ic
	if owl != null:
		await _hover_at(owl.get_global_rect().get_center())
		await _wait(1.4)
		await _save("01b_effect_icon_tooltip")
		var r := _srect(mine, 10).merge(_srect(owl, 10))
		r = r.merge(Rect2(r.position, Vector2(r.size.x + 340, r.size.y)))
		await _zoom("01z_effect_icons_tooltip_zoom", Rect2(r.position.x, r.position.y - 120, r.size.x, r.size.y + 130), 2)
		await _hover_at(Vector2(800, 500))
		await _wait(0.4)
	await _zoom("01z_opp_plate_effect_icon", _srect(_plate(o), 10).merge(_srect(_plate(o).effects, 10)), 2)
	if owl != null:
		owl.gui_input.emit(_click_ev())
		await _wait(0.8)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.5)
		await _save("01c_effect_icon_click_opens_card")
		gs.selection.deselect()
		await _wait(0.3)


func _click_ev() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func _details_step() -> void:
	for k in ["earth", "h_prem"]:
		gs.selection.select(uids[k])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.8)
		var tag := gs.details.details_view.find_child("CategoryTag", true, false) as Control
		if tag != null:
			await _zoom("02z_details_category_tag_%s" % k, _srect(tag.get_parent() as Control, 12), 3)
		if k == "earth":
			await _save("02_details_pane_unit")
		gs.selection.deselect()
		await _wait(0.4)


func _atk10_step() -> void:
	gs.selection.select(uids["courageous"])
	await _wait(0.4)
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
	await _wait(0.8)
	await _zoom("03z_details_atk_def_bold", _srect(gs.details.details_view, 8), 2)
	gs.selection.deselect()
	await _wait(0.4)


func _pile_step() -> void:
	gs.selection.open_pile("spent")
	await _wait(1.2)
	var rows: Array = gs.details.pile_rows()
	if not rows.is_empty():
		(rows[0] as Control).gui_input.emit(_click_ev())
		await _wait(0.8)
	await _zoom("04z_spent_list_row_clicked", _srect(gs.details.pile_scroll, 8), 2)
	gs.details.close_pile()
	await _wait(0.4)


func _spot_step() -> void:
	for spec in [["activate", DG, "05_spell_activated_centred"], ["trap", 46, "05b_trap_activated_centred"]]:
		gs.fx.play([{"k": "spotlight", "p": 1, "id": spec[1], "how": spec[0]}], {})
		await _wait((FxSpotlight.FLY_IN + FxSpotlight.ARRIVE) * UIStyle.dur(1.0) + 0.35)
		await _save(spec[2])
		gs.fx.finish_all()
		await _wait(0.5)


func _shield_step() -> void:
	# Into my Battle Phase, then attack with the Earth Warrior and aim at the Plant.
	host.handle(a, {"t": "next_phase"})
	await _wait(0.6)
	_drain()
	host.broadcast()
	await _wait(0.6)
	var err := m.submit(a, {"t": "attack", "uid": uids["earth"]})
	print("ATTACK ", err, " pending ", m.pending.get("kind", ""))
	host.broadcast()
	await _wait(0.8)
	var plant_slot := int(m.cards[uids["plant"]]["slot"])
	var opt := gs.selection.option_for_ref(o, "unit", plant_slot)
	print("PLANT option ", opt, " preview ", m.battle_preview(uids["earth"], uids["plant"]))
	gs.targeting.hover_opt = opt
	await _wait(0.8)
	await _save("06_attack_arrow_shield_plant")
	var tw := _w_slot(o, "unit", plant_slot)
	var sw := _w_slot(a, "unit", int(m.cards[uids["earth"]]["slot"]))
	if tw != null and sw != null:
		await _zoom("06z_attack_arrow_shield_plant_zoom", _srect(tw, 30).merge(_srect(sw, 30)), 2)
	print("ARROW eternal ", gs.arrow.eternal, " verdict ", gs.arrow.verdict, " shows ", gs.arrow.shows_eternal())
