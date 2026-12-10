extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/b3_1210b_shots.gd (owner's notes of 10 Dec 2026 b, #33 and #34). Steps
## (`only` picks one):
##  "online":  my table (Coral Lagoon, Gilded Sun back) on the bottom half and an opponent's own choice (Storm Summit,
##             Arcane Starfield back, as an online guest's hello carries it) on the top half, with face-down set cards,
##             piles and the opponent's hand in their back; plus a zoom on the seam.
##  "bot":     a bot match with the default table and back against Rotmaw's Doom (its deck's pair from
##             data/deck_cosmetics.json).
##  "preview": Customisation's Preview Table: the empty field with the cards in the Draw zones.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
	if only == "" or only == "online":
		Customisation.set_table("lagoon")
		Customisation.set_card_back("sun")
		await _match({"cosmetics": [{}, {"table": "storm", "back": "stars"}]}, 3)
		await _save("b3_board_halves_online")
		var mid: float = gs.board.field_center().y
		await _zoom("b3z_board_seam", Rect2(250, mid - 170, 1000, 340), 2)
		await _zoom("b3z_opponent_backs", Rect2(gs.board.field_rect().position.x - 10, 0, gs.board.field_rect().size.x + 20, mid), 1)
	if only == "" or only == "bot":
		Customisation.set_table(Customisation.DEFAULT_TABLE)
		Customisation.set_card_back(Customisation.DEFAULT_CARD_BACK)
		await _match({}, 1)
		print("BOT PAIR ", gs.board.table_ids, " ", gs.board.side_backs)
		await _save("b3_board_halves_bot")
	if only == "" or only == "preview":
		Customisation.set_table("volcano")
		Customisation.set_card_back("wyrm")
		main._clear_screens()
		await _frames(4)
		var pv := TablePreview.new().open(main)
		await _wait(0.6)
		await _save("b3_preview_table")
		pv.close()
		await _frames(4)
		Customisation.set_table("ruins")
		Customisation.set_card_back("violet")
		pv = TablePreview.new().open(main)
		await _wait(0.6)
		await _save("b3_preview_table_ruins")
	Customisation.set_table(Customisation.DEFAULT_TABLE)
	Customisation.set_card_back(Customisation.DEFAULT_CARD_BACK)
	_finish()


## A bot series (the bot seat played by this driver) against Structure deck `bot_deck`, with face-down set cards on
## both sides and cards in hand, seen from seat 0.
func _match(extra: Dictionary, bot_deck: int) -> void:
	GameScreen._coin_shown.clear()
	main._clear_screens()
	await _frames(2)
	var cfg := {"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Player", "Bot"], "mode": "bot", "bot_deck_pick": false}
	cfg.merge(extra, true)
	main._sessions._start_local_host(cfg)
	await _frames(8)
	host = main.local_host
	gs = main.screen
	host.handle(0, {"t": "pick_starter", "index": 0})
	host.handle(1, {"t": "pick_starter", "index": bot_deck})
	await _frames(4)
	m = host.series.game
	gs._coin_shown[String(gs.view.get("save_id", "local"))] = true
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	_put(a, 3, 1, "atk")
	_put(o, 1, 1, "atk")
	_put(o, 110, 3, "def")
	for side in [a, o]:
		var t := m._create_instance(46, side)
		m.cards[t]["zone"] = "backrow"
		m.cards[t]["slot"] = 1 if side == a else 0
		m.cards[t]["ctl"] = side
		m.cards[t]["set_turn"] = m.turn - 1
		m.players[side]["backrow"][1 if side == a else 0] = t
	for i in 4:
		_new(o, 1, "hand")   # the opponent's hand tips along the top, in their back
	m.add_log("[dev] Board arranged for the B3 run.")
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)


func _finish() -> void:
	print("B3 1210B SHOTS DONE")
	get_tree().quit()
