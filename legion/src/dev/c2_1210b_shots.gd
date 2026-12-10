extends SceneTree
## Dev-only windowed evidence of the campaign map and campaign top bars, owner feedback of 10 Dec 2026 (batch b, group
## C2): rooms out of reach greyed (#27), the hover's routes (#22), the rest's orange hover and its chips (#10, #15), the
## boss's ring of fire (#15), the ? / rest flip and the done backs (#14), the bar's tooltips and burger (#17, #38), Quit to
## desktop (#32), the empty deck (#26), the peek's way back between gold and deck with the three-card draft icon (#11,
## #23), the floor track on the draft and rewards bars (#24) and the rewards' gold preview hold (#51). Built without
## Main (the screens on a themed host). Run NOT headless:
##   godot --path legion -s res://src/dev/c2_1210b_shots.gd -- <absolute output dir>
## Prints CHECK lines and a summary; development save folder only.

var out_dir := ""
var host_ui: Control
var checks := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 and not String(args[0]).begins_with("--") else "user://c2_1210b"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	OS.low_processor_usage_mode = false
	Engine.max_fps = 60
	SeriesStore.DIR = SeriesStore.DEV_DIR
	PlayerProgress.persist = false
	create_timer(300.0).timeout.connect(func(): quit())
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> Image:
	await _frames(2)
	RenderingServer.force_draw(false)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)
	return img


func _zoom(img: Image, r: Rect2, k: float, file: String) -> void:
	var d := float(img.get_width()) / float(root.get_visible_rect().size.x)
	var px := Rect2i(Vector2i((r.position * d).round()), Vector2i((r.size * d).round()))
	var sub := img.get_region(px)
	sub.resize(int(r.size.x * k), int(r.size.y * k), Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _check(what: String, ok: bool, detail = "") -> void:
	checks.append([what, ok])
	print("CHECK %s  %s  %s" % ["PASS" if ok else "FAIL", what, str(detail)])


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await _wait(0.05)
		t += 0.05
	return cond.call()


## Moves the (virtual) pointer to `at` (window pixels) so hovers and tooltips react.
func _point(at: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	root.push_input(mm)


func _clear() -> void:
	for c in host_ui.get_children():
		c.queue_free()
	await _frames(2)


func run() -> void:
	CampaignRun.delete_save()
	host_ui = Control.new()
	host_ui.name = "Host"
	host_ui.theme = UIStyle.make_theme()
	root.add_child(host_ui)
	await _frames(4)
	host_ui.position = Vector2.ZERO
	host_ui.size = root.get_visible_rect().size
	print("host ", host_ui.size, " visible ", root.get_visible_rect().size)
	await _map_mid_run()
	await _flip()
	await _empty_deck_and_peeks()
	await _rewards_and_draft_bars()
	CampaignRun.delete_save()
	var bad := checks.filter(func(c): return not c[1]).size()
	print("C2 1210B DONE: %d passed, %d failed" % [checks.size() - bad, bad])
	quit()


## A run part way along: a path from the start through a ? room and a rest where it can (greedy), standing on its last room.
func _mid_run(code: String, floors_done: int) -> CampaignRun:
	var r := CampaignRun.create(code)
	r.state = "map"
	r.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	r.upgrades = [[], [], [], [], [], [], [], []]
	r.hp = 41
	r.gold = 260
	# The path of `floors_done` rooms with the most ? and rest rooms on it (a small search over the links).
	var best := [[], -1]
	var walk := func(self_ref: Callable, at: Array, score: int) -> void:
		if at.size() == floors_done:
			if score > int(best[1]):
				best[0] = at.duplicate()
				best[1] = score
			return
		var nexts: Array = CampaignMap.floor_ids(r.map, 0) if at.is_empty() else (r.room(int(at[-1]))["links"] as Array)
		for o in nexts:
			var k := String(r.room(int(o))["kind"])
			self_ref.call(self_ref, at + [int(o)], score + (1 if k in ["unknown", "rest"] else 0))
	walk.call(walk, [], 0)
	var path: Array = best[0]
	r.visited = path
	r.position = path[-1]
	return r


func _map(r: CampaignRun, peek := false, back := "rewards") -> CampaignMapScreen:
	var m := CampaignMapScreen.new(r)
	m.peek = peek
	m.peek_back = back
	host_ui.add_child(m)
	await _wait(0.6)
	return m


func _map_mid_run() -> void:
	var r := _mid_run("LEGN2026", 6)
	var m := await _map(r)
	m.focus_on(m.marker.position.x + 200.0, false)
	await _wait(0.3)
	var kinds: Array = r.visited.map(func(i): return String(r.room(int(i))["kind"]))
	_check("the road taken holds a done ? or rest room", kinds.has("unknown") or kinds.has("rest"), kinds)
	var greyed := m.rooms.keys().filter(func(id): return m.out_of_reach(id) and int(r.room(id)["tier"]) > int(r.room(r.position)["tier"]))
	_check("rooms out of reach ahead are greyed", not greyed.is_empty(), greyed)
	var img := await _shot("c2b_map_out_of_reach_and_done_backs_2026_12_10b.png")
	_zoom(img, Rect2(0, 0, 1600, 90), 1.0, "c2b_map_bar_2026_12_10b.png")
	# #22: hover a room two floors ahead.
	var ahead := CampaignMap.floor_ids(r.map, int(r.room(r.position)["tier"]) + 2).filter(func(id): return not m.out_of_reach(id))
	var via: int = ahead[0]
	(m.rooms[via] as CampaignMapScreen.MapRoom).set_hover(true)
	await _wait(0.5)
	_check("the hover lights only its routes", m.focus_id == via)
	await _shot("c2b_map_hover_routes_2026_12_10b.png")
	(m.rooms[via] as CampaignMapScreen.MapRoom).set_hover(false)
	await _wait(0.4)
	# #10 / #15: a rest ahead hovered (orange) with its chips.
	var rest := -1
	for id in m.rooms:
		if String(r.room(id)["kind"]) == "rest" and not m.out_of_reach(id) and not (id in r.visited):
			rest = id
			break
	if rest != -1:
		m.focus_on(m.room_centre(rest).x, false)
		await _wait(0.2)
		(m.rooms[rest] as CampaignMapScreen.MapRoom).set_hover(true)
		await _wait(0.5)
		img = await _shot("c2b_map_rest_hover_orange_chips_2026_12_10b.png")
		var c := m.layer.position + m.room_centre(rest)
		_zoom(img, Rect2(c - Vector2(110, 130), Vector2(220, 260)).intersection(Rect2(0, 0, 1600, 1000)), 2.0, "c2b_map_rest_hover_zoom_2026_12_10b.png")
		_zoom(img, Rect2(1180, 700, 420, 300), 2.0, "c2b_map_rest_chips_zoom_2026_12_10b.png")
		(m.rooms[rest] as CampaignMapScreen.MapRoom).set_hover(false)
	# #15: the boss's ring of fire.
	var boss := int(r.map["boss"])
	m.focus_on(m.room_centre(boss).x - 500.0, false)
	await _wait(0.3)
	(m.rooms[boss] as CampaignMapScreen.MapRoom).set_hover(true)
	await _wait(0.6)
	img = await _shot("c2b_map_boss_fire_ring_2026_12_10b.png")
	var bc := m.layer.position + m.room_centre(boss)
	_zoom(img, Rect2(bc - Vector2(170, 210), Vector2(340, 420)).intersection(Rect2(0, 0, 1600, 1000)), 1.6, "c2b_map_boss_fire_ring_zoom_2026_12_10b.png")
	await _wait(0.25)
	img = await _shot("c2b_map_boss_fire_ring_frame2_2026_12_10b.png")
	_zoom(img, Rect2(bc - Vector2(170, 210), Vector2(340, 420)).intersection(Rect2(0, 0, 1600, 1000)), 1.6, "c2b_map_boss_fire_ring_zoom2_2026_12_10b.png")
	# Frame time with the fire up (a rough check: the window renders at the 60 fps cap).
	var t0 := Time.get_ticks_usec()
	await _frames(60)
	var ms := float(Time.get_ticks_usec() - t0) / 60000.0
	_check("frame time with the ring of fire", ms < 20.0, "%.2f ms/frame" % ms)
	(m.rooms[boss] as CampaignMapScreen.MapRoom).set_hover(false)
	m.focus_on(m.marker.position.x, false)
	await _wait(0.3)
	# #17 / #38 / #32: the bar's tooltip (HP) and the burger's menu.
	var hp := m.find_child("StatHP", true, false) as Control
	_point(hp.get_global_rect().get_center())
	await _wait(1.4)
	img = await _shot("c2b_map_bar_tooltip_hp_2026_12_10b.png")
	_zoom(img, Rect2(1100, 0, 500, 140), 2.0, "c2b_map_bar_tooltip_hp_zoom_2026_12_10b.png")
	var deck := m.find_child("DeckButton", true, false) as Control
	_point(deck.get_global_rect().get_center())
	await _wait(1.4)
	img = await _shot("c2b_map_bar_tooltip_deck_2026_12_10b.png")
	_zoom(img, Rect2(1100, 0, 500, 140), 2.0, "c2b_map_bar_tooltip_deck_zoom_2026_12_10b.png")
	_point(Vector2(800, 600))
	var dd := m._open_menu(m.menu_cog)
	await _wait(0.5)
	_check("the menu says Quit to desktop", dd.rows.map(func(x): return String(x.label)).has("Quit to desktop"))
	img = await _shot("c2b_map_menu_burger_quit_2026_12_10b.png")
	_zoom(img, Rect2(1200, 0, 400, 360), 2.0, "c2b_map_menu_burger_quit_zoom_2026_12_10b.png")
	dd.close()
	await _wait(0.3)
	await _clear()


## #14: a rest just done flips over (mid-turn, then done); and a ? room.
func _flip() -> void:
	for kind in ["rest", "unknown"]:
		var r := _mid_run("LEGN2026", 6)
		var id := -1
		for v in r.visited:
			if String(r.room(int(v))["kind"]) == kind:
				id = int(v)
		if id == -1:
			# None on the path: stand on the first room of that kind reachable along the links.
			for room in r.map["rooms"]:
				if String(room["kind"]) == kind:
					id = int(room["id"])
					break
			r.visited.append(id)
		r.position = id
		r.just_done = id
		var m := CampaignMapScreen.new(r)
		host_ui.add_child(m)
		await _frames(2)
		m.focus_on(m.room_centre(id).x, false)
		var node: CampaignMapScreen.MapRoom = m.rooms[id]
		await _until(func(): return node.flipping and node.tilt.scale.x < 0.6, 3.0)
		_check("%s: mid-flip" % kind, node.flipping, node.tilt.scale)
		var img := await _shot("c2b_flip_%s_mid_2026_12_10b.png" % kind)
		var c := m.layer.position + m.room_centre(id)
		_zoom(img, Rect2(c - Vector2(110, 140), Vector2(220, 260)).intersection(Rect2(0, 0, 1600, 1000)), 2.0,
			"c2b_flip_%s_mid_zoom_2026_12_10b.png" % kind)
		await _wait(CampaignMapScreen.FLIP_S + 0.4)
		_check("%s: flipped to its done back, no burn" % kind, node.visited and (node.card as TextureRect).texture == node.done_tex
			and node.find_child("Embers", true, false) == null)
		img = await _shot("c2b_flip_%s_done_2026_12_10b.png" % kind)
		_zoom(img, Rect2(c - Vector2(110, 140), Vector2(220, 260)).intersection(Rect2(0, 0, 1600, 1000)), 2.0,
			"c2b_flip_%s_done_zoom_2026_12_10b.png" % kind)
		await _clear()


## #26: the empty deck before the draft; #11 / #23: the peek bars; the Draft node's three cards.
func _empty_deck_and_peeks() -> void:
	var r := CampaignRun.create("WOODMAP1")
	var m := await _map(r)
	var btn := m.find_child("DeckButton", true, false) as BaseButton
	_check("the deck icon works before the draft", not btn.disabled)
	var img := await _shot("c2b_map_draft_start_2026_12_10b.png")
	var dc := m.layer.position + m.room_centre(CampaignMapScreen.DRAFT_ID)
	_zoom(img, Rect2(dc - Vector2(90, 110), Vector2(180, 220)), 2.5, "c2b_draft_node_three_cards_zoom_2026_12_10b.png")
	btn.pressed.emit()
	await _wait(0.8)
	await _shot("c2b_empty_deck_modal_2026_12_10b.png")
	await _clear()
	for back in ["rewards", "draft"]:
		var pr := _mid_run("LEGN2026", 2) if back == "rewards" else CampaignRun.create("WOODMAP1")
		var pm := await _map(pr, true, back)
		img = await _shot("c2b_peek_%s_2026_12_10b.png" % back)
		_zoom(img, Rect2(1100, 0, 500, 72), 3.0, "c2b_peek_%s_bar_zoom_2026_12_10b.png" % back)
		var b := pm.find_child("RewardsButton", true, false) as Control
		_point(b.get_global_rect().get_center())
		await _wait(1.4)
		img = await _shot("c2b_peek_%s_tooltip_2026_12_10b.png" % back)
		_zoom(img, Rect2(1100, 0, 500, 140), 2.0, "c2b_peek_%s_tooltip_zoom_2026_12_10b.png" % back)
		_point(Vector2(800, 600))
		await _clear()


## A GameScreen on a LocalHost for run `r`'s room `kind` (as the integration tests).
func _room_screen(r: CampaignRun, kind: String, room := -1) -> Array:
	var lh := LocalHost.new()
	host_ui.add_child(lh)
	lh.start(r.series_config(kind, room))
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	host_ui.add_child(gs)
	await gs.attach(lh.seats[0])
	await _wait(1.0)
	return [lh, gs]


## #24 / #17 / #38 on the draft and rewards bars; #51 the gold preview held between rows.
func _rewards_and_draft_bars() -> void:
	var r := CampaignRun.create("WOODMAP1")
	r.state = "draft"
	var pair := await _room_screen(r, "draft")
	var gs: GameScreen = pair[1]
	await _wait(1.5)
	var page: SeriesPage = gs.overlays.overlay
	_check("the draft bar has the floor track", page.top_bar.left_box.get_node_or_null("FloorTrack") != null)
	var img := await _shot("c2b_draft_bar_floor_track_2026_12_10b.png")
	_zoom(img, Rect2(0, 0, 1600, 80), 1.0, "c2b_draft_bar_zoom_2026_12_10b.png")
	await _clear()
	var rr := _mid_run("LEGN2026", 2)
	rr.gold = 300
	var room: int = rr.reachable()[0]
	rr.enter(room)
	pair = await _room_screen(rr, "combat", room)
	var lh: LocalHost = pair[0]
	gs = pair[1]
	lh.handle(1, {"t": "concede"})
	await _until(func(): return lh.series.stage == Series.STAGE_REWARDS, 5.0)
	await _wait(3.5)
	page = gs.overlays.overlay
	_check("the rewards bar has the floor track", page.top_bar.left_box.get_node_or_null("FloorTrack") != null)
	img = await _shot("c2b_rewards_bar_floor_track_2026_12_10b.png")
	_zoom(img, Rect2(0, 0, 1600, 80), 1.0, "c2b_rewards_bar_zoom_2026_12_10b.png")
	var track := page.top_bar.left_box.get_node("FloorTrack") as Control
	_point(track.get_global_rect().get_center())
	await _wait(1.4)
	img = await _shot("c2b_rewards_floor_tooltip_2026_12_10b.png")
	_zoom(img, Rect2(0, 0, 500, 140), 2.0, "c2b_rewards_floor_tooltip_zoom_2026_12_10b.png")
	_point(page.cog.get_global_rect().get_center())
	await _wait(1.4)
	img = await _shot("c2b_rewards_menu_tooltip_2026_12_10b.png")
	_zoom(img, Rect2(1100, 0, 500, 140), 2.0, "c2b_rewards_menu_tooltip_zoom_2026_12_10b.png")
	# #51: hover Draft a card (its cost previewed), leave it: the preview still shows within the hold.
	var rows := gs.find_children("Reward_*", "RewardRow", true, false)
	var draft_row: Control = null
	for row in rows:
		if String(row.name) == "Reward_draft":
			draft_row = row
	if draft_row != null:
		_point(draft_row.get_global_rect().get_center())
		await _wait(0.4)
		img = await _shot("c2b_rewards_gold_preview_hover_2026_12_10b.png")
		_zoom(img, Rect2(48, 840, 340, 110), 2.0, "c2b_rewards_gold_preview_hover_zoom_2026_12_10b.png")
		_point(Vector2(800, 900))
		await _wait(GoldPurse.HOLD_S * 0.4)
		var purse := gs.find_child("GoldPurse", true, false) as GoldPurse
		_check("the preview holds after the pointer leaves", purse != null and purse.spend > 0)
		img = await _shot("c2b_rewards_gold_preview_held_2026_12_10b.png")
		_zoom(img, Rect2(48, 840, 340, 110), 2.0, "c2b_rewards_gold_preview_held_zoom_2026_12_10b.png")
		await _wait(GoldPurse.HOLD_S + 0.2)
		_check("then clears", purse != null and purse.spend == 0)
	await _clear()
