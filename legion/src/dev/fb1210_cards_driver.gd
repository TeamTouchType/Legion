extends "res://src/dev/fb1209_match_driver.gd"
## Development-only driver behind src/dev/fb1210_cards_shots.gd (owner's card notes of 10 Dec 2026). The 9 Dec match
## (fb1209_match_driver: both seats played through the real LocalHost, seen from seat 0) with the opponent's Bahatia
## (Physical) on the Field and a staged hand. Steps:
##  "blocked": a Physical Basic Mage Bahatia blocks (steady red border, greyed, gold cost) beside a normal Water Basic
##             Mage (blue can-act glow) and an unaffordable Kingpin (grey cost gem, no border).
##  "cost":    a card one AP cheaper and one dearer than printed: the saturated green / red cost on the card and in
##             the Card details pane.

const PHYS_MAGE := 115
const WATER_MAGE := 1
const KINGPIN := 218
const BAHATIA := 141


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
	uids["bahatia"] = _put(o, BAHATIA, 2, "atk")
	_stage_cards_hand()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if only == "" or only == "blocked":
		await _blocked_step()
	if only == "" or only == "cost":
		await _cost_step()
	print("FB1210 CARDS SHOTS DONE")
	get_tree().quit()


## My hand: the blocked Physical Mage, a normal Water Mage, an unaffordable Kingpin, Courageous one AP cheaper and the
## Fire Mage one AP dearer. 2 AP.
func _stage_cards_hand() -> void:
	var hand: Array = m.players[a]["hand"]
	while not hand.is_empty():
		var u: int = hand.pop_back()
		m.cards[u]["zone"] = "draw"
		m.players[a]["draw"].append(u)
	uids["h_phys"] = _new(a, PHYS_MAGE, "hand")
	uids["h_water"] = _new(a, WATER_MAGE, "hand")
	uids["h_kingpin"] = _new(a, KINGPIN, "hand")
	uids["h_courageous"] = _new(a, COURAGEOUS, "hand")
	uids["h_fire"] = _new(a, FIRE_MAGE, "hand")
	m.cards[uids["h_courageous"]]["cost_p"] = -1
	m.cards[uids["h_fire"]]["cost_p"] = 1
	m.players[a]["ap"] = 2


func _blocked_step() -> void:
	var r := Rect2()
	for k in ["h_phys", "h_water", "h_kingpin"]:
		var h: Control = gs.hand.items[uids[k]]["holder"]
		var w: CardWidget = gs.hand.items[uids[k]]["widget"]
		print("HAND %s blocked=%s ready=%s unaffordable=%s" % [k, w.blocked, w.is_ready_on(), w.unaffordable])
		r = _srect(h) if r.size.x == 0.0 else r.merge(_srect(h))
	await _save("hand_blocked_board")
	await _zoom("hand_blocked_red_border", r.grow(18), 2)


func _cost_step() -> void:
	var r := Rect2()
	for k in ["h_courageous", "h_fire"]:
		var h: Control = gs.hand.items[uids[k]]["holder"]
		r = _srect(h) if r.size.x == 0.0 else r.merge(_srect(h))
	await _zoom("cost_colours_hand", r.grow(10), 3)
	for k in ["h_courageous", "h_fire"]:
		gs.selection.select(uids[k])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.8)
		var st := gs.sidebar.side_panel.find_child("Stats", true, false) as Control
		if st != null:
			await _zoom("cost_colours_details_%s" % k, _srect(st, 10), 3)
		gs.selection.deselect()
		await _wait(0.4)
