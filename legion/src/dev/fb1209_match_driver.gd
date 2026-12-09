extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/fb1209_match_shots.gd (owner's in-match notes of 9 Dec 2026). The 7 Dec
## match (fb1207d_match_driver: a scripted bot seat played through the real LocalHost, seen from seat 0) with a
## long player name and a staged hand of six cards (one cheaper, one dearer than printed). Steps:
##  "coin":    the game-1 coin flip, landed: the coin and its title centred on the window, not the field.
##  "hand":    six resting hand cards: they overlap only slightly, each card's DEF shield in sight.
##  "name":    my plate with a long name: shrunk to fit its box, no ellipsis.
##  "atk":     Courageous (ATK / DEF raised) beside an unchanged Warrior on the board, and the Card details pane
##             of each: the Base line only on the changed one, a little bigger.
##  "cost":    the hand's cheaper and dearer costs in the bright stat green / red, on the cards and in the pane.
##  "inspect": the Card Details modal of Courageous, the Warrior, a Spell and the dearer card: the category icon
##             in its tag, "ID: n" at the bottom left, the Base line only on changed stats.

const LONG_NAME := "Bartholomew Wolfenstein"
const FIRE_MAGE := 110
const ELEMENTAL := 88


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
	main._sessions._start_local_host({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": [LONG_NAME, "Bot"],
		"mode": "bot", "bot_deck_pick": false})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	await _frames(4)
	m = host.series.game
	if only == "" or only == "coin":
		await _coin()
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	_stage()
	_stage_hand()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if only == "" or only == "hand":
		await _hand_step()
	if only == "" or only == "name":
		await _name_step()
	if only == "" or only == "atk":
		await _atk_step()
	if only == "" or only == "cost":
		await _cost_step()
	if only == "" or only == "inspect":
		await _inspect_step()
	_finish()


## Six cards in my hand: two units, Courageous one AP cheaper, the Fire Mage one AP dearer, a Spell and a Power.
func _stage_hand() -> void:
	var hand: Array = m.players[a]["hand"]
	while not hand.is_empty():
		var u: int = hand.pop_back()
		m.cards[u]["zone"] = "draw"
		m.players[a]["draw"].append(u)
	uids["h_warrior"] = _new(a, WARRIOR, "hand")
	uids["h_courageous"] = _new(a, COURAGEOUS, "hand")
	uids["h_fire"] = _new(a, FIRE_MAGE, "hand")
	uids["h_prem"] = _new(a, PREMONITION, "hand")
	uids["h_power"] = _new(a, ELEMENTAL, "hand")
	uids["h_zadus"] = _new(a, ZADUS, "hand")
	m.cards[uids["h_courageous"]]["cost_p"] = -1
	m.cards[uids["h_fire"]]["cost_p"] = 1


func _coin() -> void:
	await _wait_for(func(): return gs.coin_playing(), 3.0)
	if not gs.coin_playing():
		print("COIN not playing")
		return
	var coin: CoinFlip = gs._coin
	print("COIN area %s window %s field %s" % [coin.coin_area(), get_viewport().get_visible_rect().size, gs.play_area])
	await _wait_for(func(): return is_instance_valid(coin) and coin.result_a >= 0.99, 4.0)
	await _save("01_coin_flip_centred_on_screen")


func _hand_step() -> void:
	var r := Rect2()
	for u in gs.hand.order:
		var h: Control = gs.hand.items[u]["holder"]
		print("HAND %d x %.1f w %.1f" % [u, h.position.x, h.size.x])
		r = _srect(h) if r.size.x == 0.0 else r.merge(_srect(h))
	await _save("02_hand_six_cards")
	await _zoom("02z_hand_six_cards_zoom", r.grow(16), 2)


func _name_step() -> void:
	for p in gs.board.plates:
		var pl := p as PlayerPlate
		print("PLATE '%s' px %d w %.1f" % [pl.name_label.text, pl.name_label.get_theme_font_size("font_size"), pl.name_label.size.x])
	for p in gs.board.plates:
		if (p as PlayerPlate).name_label.text.begins_with("BARTHOLOMEW"):
			await _zoom("03z_my_plate_long_name", _srect(p, 12), 3)
	await _save("03_board_long_name")


func _atk_step() -> void:
	var wa := _w_slot(a, "unit", int(m.cards[uids["warrior"]]["slot"]))
	var wc := _w_slot(a, "unit", int(m.cards[uids["courageous"]]["slot"]))
	await _save("04_board_modified_atk")
	await _zoom("04z_board_warrior_and_courageous", _srect(wa, 10).merge(_srect(wc, 10)), 2)
	for k in ["courageous", "warrior"]:
		gs.selection.select(uids[k])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.8)
		var st := gs.sidebar.side_panel.find_child("Stats", true, false) as Control
		if st != null:
			await _zoom("04z_details_stats_%s" % k, _srect(st, 10), 3)
		gs.selection.deselect()
		await _wait(0.4)


func _cost_step() -> void:
	var r := Rect2()
	for k in ["h_courageous", "h_fire"]:
		var h: Control = gs.hand.items[uids[k]]["holder"]
		r = _srect(h) if r.size.x == 0.0 else r.merge(_srect(h))
	await _zoom("05z_hand_changed_costs", r.grow(10), 3)
	for k in ["h_courageous", "h_fire"]:
		gs.selection.select(uids[k])
		await _wait(0.4)
		gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
		await _wait(0.8)
		var st := gs.sidebar.side_panel.find_child("Stats", true, false) as Control
		if st != null:
			await _zoom("05z_details_cost_%s" % k, _srect(st, 10), 3)
		gs.selection.deselect()
		await _wait(0.4)


func _inspect_step() -> void:
	var targets := [["courageous", _w_slot(a, "unit", int(m.cards[uids["courageous"]]["slot"]))],
		["warrior", _w_slot(a, "unit", int(m.cards[uids["warrior"]]["slot"]))],
		["spell", _w_hand(uids["h_prem"])], ["fire_dearer", _w_hand(uids["h_fire"])]]
	for t in targets:
		gs.inspect.inspect_widget(t[1])
		await _wait(1.2)
		await _save("06_inspect_%s" % t[0])
		var ins := CardInspector.topmost()
		if ins != null:
			await _zoom("06z_inspect_%s_info" % t[0], _srect(ins.details(), 14), 2)
			await _zoom("06z_inspect_%s_bottom_left" % t[0], Rect2(_srect(ins.modal().panel).position + Vector2(0, _srect(ins.modal().panel).size.y - 90), Vector2(420, 100)), 2)
		CardInspector.close_all()
		await _wait(0.6)
