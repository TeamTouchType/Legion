extends "res://src/dev/f02_driver.gd"
## Development-only driver behind src/dev/fb1207b_collection_game_shots.gd (owner's second list of 7 Dec 2026,
## B1 and B7 in the Add a card reward): a hot-seat starter series through the real main scene; Ana concedes
## game 1 and the rewards' Add a card list's Filters popup is shot at rest, with one and two Types lit and a
## cost gem added. The toggles are pressed in code (the shared Mac's real pointer must not hover anything).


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
	host.handle(0, {"t": "concede"})
	await _wait(4.0)
	get_viewport().gui_disable_input = true
	var rw := gs.overlays.rewards
	rw.choose_mode("add")
	await _wait(0.8)
	var br: CardBrowser = rw._browser
	_check("add a card browser", br != null)
	if br != null:
		br.set_filters_open(true)
		await _wait(0.5)
		await _shot_named("b7_add_card_popup_rest")
		_press(br, "type", "Fire")
		await _wait(0.5)
		await _shot_named("b7_add_card_popup_fire")
		_press(br, "type", "Water")
		await _wait(0.5)
		await _shot_named("b7_add_card_popup_fire_water")
		_press(br, "cost", "ap:2")
		await _wait(0.5)
		await _shot_named("b1_add_card_popup_fire_water_cost_2")
		var bad := []
		for id in br.visible_ids():
			var d := CardDB.get_def(int(id))
			if not String(d["type"]) in ["Fire", "Water"] or d["cost"] == null or int(d["cost"]) != 2:
				bad.append(d["name"])
		print("ADD A CARD Fire|Water + cost 2: ", br.visible_count(), " shown, wrong: ", bad)
		_check("B7 Fire or Water, and cost 2", bad.is_empty(), str(bad))
		br.set_filters_open(false)
		await _wait(0.4)
		await _shot_named("b1_add_card_fire_water_cost_2")
		br.clear_filters()
	print("FB1207B COLLECTION GAME SHOTS DONE: ", checks.filter(func(c): return not c["ok"]).size(), " failed checks")
	get_tree().quit()


func _press(b: CardBrowser, key: String, value: String) -> void:
	var t := b.filter_menu.toggle_for(key, value)
	t.button_pressed = not t.button_pressed


func _shot_named(n: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(1600, 1000):
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(n + ".png"))
	print("SHOT ", n)
