extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the card items of the owner's 7 Dec 2026 feedback in a real match
## (design/ui-feedback-2026-12-07.md): F1 (the bolder "can act" glow on hand and field cards), F9 (larger icons
## on the field tokens), G3 (greyed cost gems of hand cards that cannot be paid for: the driver applies
## CardWidget.cannot_pay itself, the hand's own call is the lead's hook-up), G9 (Fusion purple, Arcane blue),
## O10 (the right-click details modal of a unit with statuses), O13 (my face-down Traps show their names).
## Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207_card_match_boot.gd -- <absolute dir> --fb1207-card-shots


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	get_tree().root.size = Vector2i(1600, 1000)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true   # in memory only
	await _frames(5)
	main._privacy = false
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["The Ashen Court", "Fergus"]})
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
	await _wait(1.5)
	_grey_unpayable()
	await _move(Vector2(800, 40))
	await _wait(1.0)
	await _shot("match_board")
	# Hover one of my face-down Traps (its name stays on the back).
	var tr := _slot_rect(a, "backrow", 0)
	if tr.size.x > 2.0:
		await _move(tr.get_center())
		await _wait(0.8)
		await _shot("match_set_trap_hover")
	# O10: right-click my unit with statuses: the details modal.
	var w := _w_slot(a, "unit", 0)
	if w != null:
		gs.selection.on_widget_right(w)
		await _wait(1.2)
		await _shot("match_details_modal_statuses")
	get_tree().quit()


func _stage() -> void:
	m.submit(m.active, {"t": "next_phase"})
	m.submit(m.active, {"t": "next_phase"})      # turn 2, Setup Phase, the other player active
	a = m.active
	o = 1 - a
	uids["arthur"] = _put(a, 222, 0, "atk")         # Noble Arthur (Arcane)
	uids["abyss"] = _put(a, 59, 1, "atk")           # Abysslord (Fusion)
	uids["worm"] = _put(a, 171, 2, "atk")           # Flying Sandworm (Spirit)
	uids["warrior"] = _put(a, 3, 4, "def")          # Basic Warrior, defence
	m.cards[uids["arthur"]]["st"] = {"retain": 1, "pierce": 1, "burn": 2, "poison": 3, "blind": 1}
	m.cards[uids["arthur"]]["runes"] = 2
	uids["o0"] = _put(o, 181, 0, "atk")             # Solomon
	uids["o1"] = _put(o, 146, 1, "atk")             # Akiramari (Fusion)
	uids["o3"] = _put(o, 224, 3, "def")             # Leah (Arcane)
	for i in 2:
		var trap := m._create_instance([47, 50][i], a)
		m.cards[trap]["zone"] = "backrow"
		m.cards[trap]["slot"] = i
		m.cards[trap]["ctl"] = a
		m.cards[trap]["set_turn"] = m.turn - 1
		m.players[a]["backrow"][i] = trap
	var otrap := m._create_instance(85, o)
	m.cards[otrap]["zone"] = "backrow"
	m.cards[otrap]["slot"] = 1
	m.cards[otrap]["ctl"] = o
	m.cards[otrap]["set_turn"] = m.turn - 1
	m.players[o]["backrow"][1] = otrap
	for id in [181, 89, 81, 99, 21]:                # Solomon 3, Fusion Laboratory 2, Fog of War 0, Anduras 0, Shen 3
		_new(a, id, "hand")
	m.players[a]["ap"] = 2
	m.add_log("[dev] Board arranged for the 7 Dec card feedback run.")


## G3: what the hand's hook-up will do: grey the cost gem of every hand card dearer than my AP.
func _grey_unpayable() -> void:
	var ap := int(m.players[a]["ap"])
	for it in gs.hand.items.values():
		var w: CardWidget = it["widget"]
		w.set_unaffordable(CardWidget.cannot_pay(w.view, ap))
