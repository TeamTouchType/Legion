extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/fb1208_match_shots.gd (owner's later list of 8 Dec 2026). The 7 Dec match
## (fb1207d_match_driver: a scripted bot seat played through the real LocalHost, seen from seat 0) with:
##  "board":       the table art under the right-hand panels too.
##  "details":     the Card details pane's Cost box: the number inside the gem (a unit, then a Spell in hand).
##  "inspect":     the Card Details modal of a unit, a Spirit, a Power and an Arcane unit: the cost number in its gem;
##                 Power frames dark blue, Arcane light blue.
##  "heretic":     Heretic of Divine Pantheon's choose-one with its long option, inside the prompt.
##  "premonition": An Auspicious Premonition's declared name offers the deck's own Fire Basic Mage.
##  "nimble":      the opponent's unit moving zone with Nimble, mid-slide and settled.

const HERETIC := 201
const ELEMENTAL := 88            # Power
const ARTHUR := 222              # Arcane unit
const KRAKESHIN := 70            # Nimble 3 on summon
const FIRE_MAGE := 110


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
	_stage()
	uids["h_power"] = _new(a, ELEMENTAL, "hand")
	uids["x_arthur"] = _new(a, ARTHUR, "extra")
	uids["d_fire_mage"] = _new(a, FIRE_MAGE, "draw")
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	if only == "" or only == "board":
		await _save("j01_board_art_under_panels")
		await _zoom("j01z_right_panels_zoom", Rect2(1180, 0, 420, 1000), 1)
	if only == "" or only == "details":
		await _details8()
	if only == "" or only == "inspect":
		await _inspect8()
	if only == "" or only == "heretic":
		await _heretic()
	if only == "" or only == "premonition":
		await _premonition()
	if only == "" or only == "nimble":
		await _nimble()
	_finish()


func _details8() -> void:
	gs.selection.select(uids["zadus"])
	await _wait(0.4)
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
	await _wait(0.8)
	var cb := gs.sidebar.side_panel.find_child("CostBox", true, false) as Control
	await _save("j02_details_pane_unit_cost_in_gem")
	if cb != null:
		await _zoom("j02z_details_cost_box_zoom", _srect(cb, 10), 3)
	gs.selection.deselect()
	await _wait(0.4)


func _inspect8() -> void:
	var targets := [["zadus", _w_slot(a, "unit", int(m.cards[uids["zadus"]]["slot"]))], ["premonition", _w_hand(uids["h_prem"])],
		["power", _w_hand(uids["h_power"])]]
	for t in targets:
		if t[1] == null:
			print("J03 no widget for ", t[0])
			continue
		gs.inspect.inspect_widget(t[1])
		await _wait(1.2)
		await _save("j03_inspect_%s" % t[0])
		var cb := gs.find_child("CostBox", true, false) as Control
		if cb != null:
			await _zoom("j03z_inspect_%s_cost_zoom" % t[0], _srect(cb, 10), 2)
		CardInspector.close_all()
		await _wait(0.6)
	for k in ["x_sand", "x_arthur"]:
		var ins := CardInspector.open(gs, MatchView.card_view(m, uids[k], a))
		await _wait(1.2)
		await _save("j03_inspect_%s" % k)
		var cb := gs.find_child("CostBox", true, false) as Control
		if cb != null:
			await _zoom("j03z_inspect_%s_cost_zoom" % k, _srect(cb, 10), 2)
		CardInspector.close_all()
		await _wait(0.6)


func _heretic() -> void:
	var src := MatchView.def_view(HERETIC)
	src["uid"] = 9300
	gs.mv["pending"] = {"id": 881, "mine": true, "player": 0, "kind": "mode", "prompt": "Choose one.", "src": 9300, "src_card": src,
		"options": [{"i": 0, "label": "Destroy a Power"}, {"i": 1, "label": "Apply 1 Retain to a card in Hand"}],
		"min": 1, "max": 1, "cancellable": false}
	gs.prompt.prompt_sig = 0
	gs.prompt.render()
	await _wait(1.0)
	await _save("j04_heretic_choice_inside_prompt")
	await _zoom("j04z_heretic_prompt_zoom", _srect(gs.prompt.ctx_banner, 12), 2)
	gs.mv["pending"] = {}
	host.broadcast()
	await _wait(0.6)


func _premonition() -> void:
	m.players[a]["ap"] = 8
	host.handle(a, {"t": "cast", "uid": uids["h_prem"]})
	_drain_not_mine()
	host.broadcast()
	await _wait_for(func(): return gs.prompt.ctx_banner.visible, 5.0)
	await _wait(1.2)
	gs.skip_effects()
	var opts: Array = m.pending.get("options", [])
	print("J05 pending kind %s options %s" % [m.pending.get("kind", ""), str(opts.map(func(o): return [o.get("label", ""), o.get("def_id", -1)]))])
	await _save("j05_premonition_declare_names_fire_mage")
	await _zoom("j05z_premonition_prompt_zoom", _srect(gs.prompt.ctx_banner, 12), 2)
	gs.selection.cancel()
	_drain()
	host.broadcast()
	await _wait(0.6)


## Answers pending choices that belong to the opponent (a Trap window) until seat 0 has to answer.
func _drain_not_mine() -> void:
	var guard := 0
	while not m.pending.is_empty() and int(m.pending.get("player", -1)) != a and guard < 10:
		var opts: Array = m.pending.get("options", [])
		var pick := 0
		for i in opts.size():
			if String(opts[i].get("label", "")) in ["Skip", "No", "Decline"]:
				pick = i
		host.handle(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [pick]})
		guard += 1


func _nimble() -> void:
	# The opponent's turn: its Krakeshin (Nimble on summon) in the back row moves to a free zone.
	var guard := 0
	while m.active == a and guard < 8:
		_drain()
		host.handle(a, {"t": "next_phase"})
		guard += 1
	_drain()
	guard = 0
	while m.active == o and m.phase != MatchEngine.PHASE_MAIN1 and guard < 4:
		_drain()
		host.handle(o, {"t": "next_phase"})
		guard += 1
	var k := _put(o, KRAKESHIN, 2, "atk")
	m.apply_status(k, "nimble", 3)
	host.broadcast()
	await _wait(1.6)
	gs.skip_effects()
	await _wait(0.4)
	await _save("j06a_opponent_unit_before_nimble")
	host.handle(o, {"t": "move", "uid": k})
	var pd: Dictionary = m.pending
	print("J06 move pending kind %s options %s" % [pd.get("kind", ""), str(pd.get("options", []).map(func(op): return op.get("label", "")))])
	if not pd.is_empty():
		host.handle(o, {"t": "choose", "id": pd["id"], "indices": [0]})
	host.broadcast()
	for i in 8:
		await _frames(3)
		var it: Dictionary = gs.fx_slot_item(o, "unit", int(m.cards[k]["slot"]))
		if not it.is_empty():
			print("J06 frame %d fx_offset %s" % [i * 3, (it["widget"] as CardWidget).fx_offset])
		if i == 1:
			await _save("j06b_opponent_nimble_mid_slide")
	await _wait(1.2)
	await _save("j06c_opponent_nimble_settled")
