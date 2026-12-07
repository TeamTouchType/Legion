extends "res://src/dev/f02_driver.gd"
## Development-only driver behind src/dev/fb1207_collection_game_shots.gd (owner feedback 7 Dec 2026, G4,
## G7, G8): a hot-seat starter series through the real main scene; game 1 stages big piles and opens the
## pile browser, then the rewards' Add a card list is filtered by two groups and a card is inspected.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	await _frames(5)
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 515, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "The Ashen Court"]})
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
	if OS.get_environment("FB_ONLY") == "rewards":
		host.handle(0, {"t": "concede"})
		await _wait(4.0)
		await _rewards()
		return
	# G8: a big Spent pile (22 cards) beside the Draw pile.
	var ids := CardDB.collectible().filter(func(d): return d["category"] in ["unit", "spell", "trap", "power"]).slice(0, 22)
	for d in ids:
		_new(a, int(d["id"]), "spent")
	host.broadcast()
	_view_seat(a)
	await _wait(1.2)
	await _move(Vector2(800, 990))
	gs.inspect.open_pile("spent")
	await _wait(1.4)
	var pb: PileBrowser = gs.inspect.browser
	_check("pile browser open", pb != null)
	if pb != null:
		print("PILE LAYOUT ", pb.current_layout(), " cards ", pb.cards().size())
	await _shot_named("g8_pile_browser_spent_many")
	if pb != null and pb.card_widgets().size() > 5:
		var w: CardWidget = pb.card_widgets()[5]
		await _move(w.get_global_rect().get_center())
		await _wait(0.7)
		await _shot_named("g8_pile_browser_hover_back")
		await _move(Vector2(800, 990))
		pb.show_zone("draw")
		await _wait(1.2)
		await _shot_named("g8_pile_browser_draw")
		# Scrolled to the end of the list.
		pb.show_zone("spent")
		await _wait(1.0)
		var sc := pb.find_child("*", true, false)
		for c in pb.find_children("*", "ScrollContainer", true, false):
			(c as ScrollContainer).scroll_vertical = 100000
		await _wait(0.5)
		await _shot_named("g8_pile_browser_spent_scrolled")
		pb.close()
	await _wait(0.4)
	# Game 1: Ana concedes; the rewards.
	host.handle(0, {"t": "concede"})
	await _wait(4.0)
	await _rewards()


func _rewards() -> void:
	await _move(Vector2(800, 990))
	var rw := gs.overlays.rewards
	rw.choose_mode("add")
	await _wait(0.8)
	var br: CardBrowser = rw._browser
	_check("add a card browser", br != null)
	if br != null:
		var ids := br.visible_ids()
		var c0 := br.cell_widget(int(ids[0])).get_global_rect()
		var c1 := br.cell_widget(int(ids[br.columns() - 1])).get_global_rect()
		var r := br.get_global_rect()
		var sr := br.scroll.get_global_rect()
		print("ADDCARD browser x %.1f..%.1f scroll %.1f..%.1f cards %.1f..%.1f gaps %.1f / %.1f (to scroll end %.1f)" % [r.position.x, r.end.x,
			sr.position.x, sr.end.x, c0.position.x, c1.end.x, c0.position.x - r.position.x, r.end.x - c1.end.x, sr.end.x - c1.end.x])
		await _shot_named("g4_add_card_default")
		# Real clicks: the Filters button, the Fire glyph, the Warrior glyph.
		await _click(br.filter_menu.get_global_rect().get_center())
		await _wait(0.5)
		_check("filters popup opened by a click", br.filters_open())
		await _click(br.filter_menu.toggle_for("type", "Fire").get_global_rect().get_center())
		await _wait(0.2)
		print("after Fire: ", br.visible_count(), " type=", br.filter_values("type").size(), " race=", br.filter_values("race").size())
		await _click(br.filter_menu.toggle_for("race", "Warrior").get_global_rect().get_center())
		await _wait(0.4)
		print("after Warrior: ", br.visible_count(), " type=", br.filter_values("type"), " race=", br.filter_values("race"))
		await _move(Vector2(1590, 990))
		await _shot_named("g4_add_card_filters_fire_warrior_open")
		br.set_filters_open(false)
		await _wait(0.4)
		var bad := []
		for id in br.visible_ids():
			var d := CardDB.get_def(int(id))
			if String(d["type"]) != "Fire" or String(d["race"]) != "Warrior":
				bad.append(d["name"])
		print("ADD A CARD Fire+Warrior: ", br.visible_count(), " shown, not both: ", bad)
		_check("G4 Fire + Warrior = Fire Warriors only", bad.is_empty(), str(bad))
		await _shot_named("g4_add_card_fire_warrior")
		# G7: right-click a card: Card Details outside a battle.
		if br.visible_count() > 0:
			var w := br.cell_widget(int(br.visible_ids()[0]))
			gs.inspect.inspect_widget(w)
			await _wait(0.9)
			await _shot_named("g7_inspect_outside_battle_add_card")
			CardInspector.close_all()
			await _wait(0.4)
		br.clear_filters()
	print("FB1207 COLLECTION GAME SHOTS DONE: ", checks.filter(func(c): return not c["ok"]).size(), " failed checks")
	get_tree().quit()


func _shot_named(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("  viewport ", get_viewport().get_visible_rect().size, " image ", img.get_size())
	if img.get_size() != Vector2i(1600, 1000):
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)
