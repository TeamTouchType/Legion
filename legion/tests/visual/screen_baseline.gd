extends SceneTree
## Every main screen of the game in a fixed state, as a PNG and a text list of what is on it (each visible text and button
## with its place and size). Two versions of the code that look alike give the same files: a refactor's proof for the UI.
##   tools/godot_bg.sh --path legion -s res://tests/visual/screen_baseline.gd -- <absolute output dir> --baseline-shots [--no-steam]
## Run it with HOME set to an empty folder, so the player's own files are neither read nor written.

var out_dir := ""
var main: Node
var gs: GameScreen
var host: LocalHost
var m: MatchEngine


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	seed(20261219)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	create_timer(280.0).timeout.connect(func(): print("BASELINE TIMEOUT"); quit(9))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		Engine.max_fps = 60
		await process_frame


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _until(c: Callable, secs: float = 12.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while not c.call():
		if Time.get_ticks_msec() > end:
			print("BASELINE wait timed out")
			return false
		await process_frame
	return true


func _shot(n: String) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(799, 998)
	ev.global_position = ev.position
	root.push_input(ev, true)
	await _wait(0.45)
	await _frames(3)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	var rows: PackedStringArray = []
	_list(root, rows)
	rows.sort()
	var f := FileAccess.open(out_dir.path_join(n + ".txt"), FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()
	print("SHOT ", n, " ", rows.size())


## Texts and buttons only: what a player sees, not how the nodes are nested.
func _list(node: Node, rows: PackedStringArray) -> void:
	for c in node.get_children():
		if c is CanvasItem and not (c as CanvasItem).is_visible_in_tree():
			continue
		var t := ""
		if c is Label or c is Button or c is LineEdit or c is TextEdit:
			t = String(c.get("text"))
		elif c is RichTextLabel:
			t = (c as RichTextLabel).get_parsed_text()
		if c is Control and (t != "" or c is BaseButton):
			var r := (c as Control).get_global_rect()
			rows.append("%s|%s|%d,%d %dx%d" % ["button" if c is BaseButton else "text", t.replace("\n", "\\n"), roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
		_list(c, rows)


func _settled() -> bool:
	return not main._fader.busy


func _go(fn: Callable, n: String, secs: float = 0.6) -> void:
	fn.call()
	await _frames(2)
	await _until(_settled)
	await _wait(secs)
	await _shot(n)


func _run() -> void:
	UIStyle.reduce_motion = true
	Sfx._muted = true
	MenuCardFan.showcase_seed = 5
	PlayerProgress.persist = false
	main = load("res://main.tscn").instantiate()
	main._auto_started = true
	root.add_child(main)
	current_scene = main
	await _frames(5)
	UIStyle.reduce_motion = true
	await _menus()
	await _campaign()
	await _match()
	print("BASELINE DONE")
	quit(0)


func _menus() -> void:
	await _go(main.show_menu, "01_front")
	var mm: MainMenu = main.menu
	for p in ["play", "solo", "bot", "campaign", "online", "tutorial"]:
		mm.open_page(p)
		await _wait(0.4)
		await _shot("02_page_" + p)
	await _go(main.show_menu, "03_front_again", 0.2)
	mm = main.menu
	mm.pick("settings")
	await _shot("04_settings")
	mm.step_back()
	for sec in ["customisation", "credits"]:
		mm.pick(sec)
		await _shot("05_section_" + sec)
		mm.step_back()
		await _wait(0.2)
	mm.open_profile_menu()
	await _shot("06_profile_menu")
	await _go(main._show_decks, "10_decks")
	await _go(main._open_deck_builder, "11_deck_builder")
	await _go(main._show_card_list, "12_card_list", 1.0)
	CustomiseCardScreen.open(main.menu, 38)
	await _wait(0.8)
	await _shot("13_customise_card")
	await _go(main._show_gem_shop, "14_gem_shop")
	await _go(main._show_history, "15_history")


func _page(c: Control, n: String) -> void:
	main.campaign_flow.run = null
	main.clear_screens()
	await _frames(3)
	main.add_child(c)
	await _wait(0.7)
	await _shot(n)
	c.queue_free()
	await _frames(3)


func _sample_run(code: String) -> CampaignRun:
	var r := CampaignRun.create(code)
	r.state = "map"
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.upgrades = [[], [], [], [], [], [], [], []]
	r.gold = 300
	return r


func _campaign() -> void:
	await _page(CampaignEventScreen.reward_unlocked(200), "20_event")
	var won := _sample_run("WIDEAAAA")
	won.state = "won"
	await _page(CampaignEventScreen.run_over(won), "21_run_over")
	main.show_menu()
	await _frames(3)
	main.campaign_flow.start_new("WOODMAP1")
	await _until(func(): return main.menu is CampaignMapScreen and _settled())
	await _wait(0.5)
	await _shot("22_map")
	(main.menu as CampaignMapScreen)._on_draft_pressed()
	await _until(func(): return main.screen != null and _settled())
	await _wait(1.2)
	await _shot("23_campaign_draft")
	for i in 2:
		main.local_host.handle(0, {"t": "draft_pick", "index": 0})
		await _wait(0.6)
	await _shot("24_campaign_draft_2_picks")
	var r := _sample_run("PENNANT2")
	main.campaign_flow.show_map(r)
	await _wait(0.4)
	main.campaign_flow.enter_room(r, r.reachable()[0])
	await _until(func(): return main.local_host != null and main.local_host.series.stage == Series.STAGE_GAME and _settled())
	await _wait(1.0)
	main.local_host.handle(1, {"t": "concede"})
	await _until(func(): return main.local_host.series.stage == Series.STAGE_REWARDS and main.screen.overlays.overlay.visible)
	await _wait(1.0)
	await _shot("25_campaign_rewards")
	(main.screen.find_child("ViewMapTool", true, false) as BaseButton).pressed.emit()
	await _wait(0.5)
	await _shot("26_map_from_rewards")
	main.find_child("CampaignMapPeek", false, false).peek_closed.emit()
	var rr := _sample_run("RESTSITE")
	for room in rr.map["rooms"]:
		if String(room["kind"]) == "rest":
			rr.current = int(room["id"])
			break
	main.campaign_flow.run = rr
	rr.hp = 30
	main.clear_screens()
	main.campaign_flow.play_room(rr, rr.current, "rest")
	await _wait(1.5)
	await _shot("27_rest_site")
	main.campaign_flow.run = null


func _open(cfg: Dictionary) -> void:
	main.clear_screens()
	await _frames(3)
	GameOpening.coin_shown.clear()
	main._sessions._start_local_host(cfg)
	await _frames(8)
	host = main.local_host
	gs = main.screen


func _unit(p: int, id: int, slot: int, stance: String, fresh: bool = false) -> int:
	var u := m._create_instance(id, p)
	m.cards[u]["zone"] = "limbo"
	m.place_unit(u, p, slot, stance)
	m.cards[u]["summoned_turn"] = m.turn if fresh else m.turn - 1
	return u


func _set_card(p: int, id: int, col: int) -> int:
	var u := m._create_instance(id, p)
	for kv in [["zone", "backrow"], ["slot", col], ["ctl", p], ["set_turn", m.turn - 1]]:
		m.cards[u][kv[0]] = kv[1]
	m.players[p]["backrow"][col] = u
	return u


func _show() -> void:
	host.broadcast()
	await _wait(0.4)
	gs.skip_effects()
	await _wait(0.8)
	gs.skip_effects()


func _match() -> void:
	# The draft of a series, then the deck choice.
	await _open({"seed": 777, "best_of": 3, "deck_mode": "draft", "names": ["Ana", "Ben"]})
	await _wait(1.0)
	await _shot("30_series_draft")
	await _open({"seed": 4242, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	await _wait(0.8)
	await _shot("31_deck_choice")
	host.handle(0, {"t": "pick_starter", "index": 1})
	host.handle(1, {"t": "pick_starter", "index": 3})
	GameOpening.coin_shown[String(gs.view.get("save_id", "local"))] = true
	await _frames(3)
	for n in gs.get_children():
		if n is CoinFlip:
			n.queue_free()
	m = host.series.game
	await _show()
	await _shot("32_opening")
	var me := 0
	var foe := 1
	m.active = me
	m.turn = 5
	m.players[me]["ap"] = 5
	for spec in [[me, 74, 0, "atk"], [me, 26, 1, "atk"], [me, 36, 4, "def"], [foe, 33, 0, "atk"], [foe, 24, 2, "def"], [foe, 189, 4, "atk"]]:
		_unit(spec[0], spec[1], spec[2], spec[3])
	_set_card(me, 46, 1)
	_set_card(foe, 103, 0)
	for u in [m.players[me]["units"][0], m.players[foe]["units"][0]]:
		m.apply_status(u, "burn", 2)
		m.apply_status(u, "shield", 1)
	await _show()
	await _shot("33_board")
	gs.selection.select(int(m.players[me]["units"][1]))
	await _shot("34_board_selected")
	gs.selection.deselect()
	gs.menu.toggle()
	await _shot("35_game_menu")
	gs.menu.toggle()
	gs.leave.ask(false)
	await _shot("36_leave_dialog")
	gs.leave.close_dialog()
	gs.appendix.open_box()
	await _shot("37_appendix")
	gs.appendix.close_box()
	CardInspector.close_all()
	gs.inspect.inspect_widget(gs.fx_slot_item(me, "unit", 1)["widget"])
	await _shot("38_inspector")
	CardInspector.close_all()
	gs.selection.open_pile("draw")
	await _shot("39_pile_open")
	gs.selection.cancel()
	# A target prompt: Assassinate aims at a unit.
	var s := m._create_instance(84, me)
	m.cards[s]["zone"] = "hand"
	m.players[me]["hand"].append(s)
	await _show()
	host.handle(me, {"t": "cast", "uid": s})
	await _show()
	await _shot("40_target_prompt")
	if not m.pending.is_empty():
		host.handle(me, {"t": "cancel", "id": m.pending["id"]})
	# A Trap prompt: the opponent attacks.
	m.active = foe
	m.phase = "battle"
	await _show()
	host.handle(foe, {"t": "attack", "uid": m.players[foe]["units"][0]})
	if String(m.pending.get("kind", "")) == "attack_target":
		host.handle(foe, {"t": "choose", "id": m.pending["id"], "indices": [0]})
	await _show()
	await _shot("41_trap_prompt")
	for i in 6:
		if m.pending.is_empty():
			break
		host.handle(int(m.pending["player"]), {"t": "choose", "id": m.pending["id"], "indices": [(m.pending["options"] as Array).size() - 1]})
	await _show()
	await _shot("42_after_attack")
	host.handle(1, {"t": "concede"})
	await _until(func(): return host.series.stage == Series.STAGE_REWARDS and gs.overlays.overlay.visible, 20.0)
	await _wait(1.0)
	await _shot("43_series_rewards")
	for p in 2:
		host.handle(p, {"t": "reward_finish"})
	await _wait(1.0)
	await _shot("44_who_goes_first")
	host.handle(1, {"t": "forfeit_series"})
	await _until(func(): return host.series.stage == Series.STAGE_OVER and gs.overlays.overlay.visible, 12.0)
	await _wait(1.0)
	await _shot("45_series_over")
