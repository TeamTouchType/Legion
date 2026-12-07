extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the cards / board items of the owner's second list of 7 Dec 2026
## (design/ui-feedback-2026-12-07b.md: B16 the hand spreading round a bigger hovered card, B19 set card backs
## turned along the Trap / Spell zone, B25 the lighter grey of an unpayable cost gem, B28 / B29 no border change
## on select / hover). Launched through its boot script, NOT headless:
##   godot --path legion -s res://src/dev/fb1207b_board_boot.gd -- <absolute dir> --fb1207b-board-shots [--size=WxH] [--tag=x]
## Stages the busy board of fb1207_board_shots.gd in a hot-seat game through the real main scene, writes PNGs
## named <tag>_<step>.png (and zoomed crops) and a JSON report of the hand geometry, quits.

var tag := "after"
var win := Vector2i(1600, 1000)
var report := {}


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	for arg in OS.get_cmdline_user_args():
		var s := String(arg)
		if s.begins_with("--tag="):
			tag = s.split("=")[1]
		elif s.begins_with("--size="):
			var p := s.split("=")[1].split("x")
			win = Vector2i(int(p[0]), int(p[1]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_size(win)
	get_tree().root.size = win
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
	gs.skip_effects()
	await _steps()
	_done()


func _stage() -> void:
	var guard := 0
	while (m.turn < 3 or m.players[m.active]["name"] != "Fergus") and guard < 10:
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	a = m.active
	o = 1 - a
	uids["disciple"] = _put(a, 207, 0, "atk")
	uids["sparky"] = _put(a, 74, 1, "atk")
	uids["tagx"] = _put(a, 12, 4, "def")
	uids["witch"] = _put(o, 13, 3, "atk")
	uids["narzyl"] = _put(o, 18, 5, "atk")
	uids["komodo"] = _put(o, 35, 0, "def")
	uids["wukong"] = _put(o, 72, 1, "atk")
	for i in 2:
		_set_trap(o, i)
	_set_trap(a, 0)
	_set_trap(a, 2)
	for s in [0, 1]:
		var pw := m._create_instance(90, o)
		m.cards[pw]["zone"] = "power"
		m.cards[pw]["ctl"] = o
		m.cards[pw]["face_up"] = true
		m.players[o]["powers"][s] = pw
	var mp := m._create_instance(90, a)
	m.cards[mp]["zone"] = "power"
	m.cards[mp]["ctl"] = a
	m.cards[mp]["face_up"] = true
	m.players[a]["powers"][0] = mp
	for u in m.players[a]["hand"].duplicate():
		m.players[a]["hand"].erase(u)
		m.cards[u]["zone"] = "draw"
		m.players[a]["draw"].append(u)
	for i in 6:
		_new(o, [1, 74, 81, 33, 12, 1][i], "hand")
	for id in [33, 12, 81, 192, 216, 1, 74]:
		uids["h%d" % id] = _new(a, id, "hand")
	for i in 14:
		_new(a, [1, 110, 120, 74][i % 4], "spent")
	for i in 5:
		_new(o, 1, "spent")
	for i in 3:
		_new(a, 12, "exhaust")
	m.players[a]["ap"] = 1   # Tag Team - X (3 AP) and Draconic Outcast cannot be paid for: B25's grey gem
	m.add_log("[dev] Board arranged for the 7 Dec second-list board run.")


func _set_trap(p: int, slot: int) -> void:
	var trap := m._create_instance(192, p)
	m.cards[trap]["zone"] = "backrow"
	m.cards[trap]["slot"] = slot
	m.cards[trap]["ctl"] = p
	m.cards[trap]["set_turn"] = m.turn - 1
	m.players[p]["backrow"][slot] = trap


func _steps() -> void:
	var vs := get_viewport().get_visible_rect().size
	# Bare table left of the board: nothing hovers there.
	var away := Vector2(gs.board.field_rect().position.x - 10.0, gs.board.field_rect().get_center().y)
	report["viewport"] = [vs.x, vs.y]
	await _move(away)
	await _wait(0.8)
	report["rest"] = _hand_numbers()
	await _save("01_board_rest")
	# B19: both players' set cards, the back lying along the zone.
	await _crop("%s_01_zoom_opp_set_cards" % tag, _zone_band(0, "backrow"), 3)
	await _crop("%s_01_zoom_my_set_cards" % tag, _zone_band(1, "backrow"), 3)
	# B25: the unpayable cost gem (Tag Team - X, 3 AP with 1 AP) next to payable ones.
	await _crop("%s_01_zoom_hand_rest" % tag, _hand_band(), 2)
	var tr := _hand_rect(uids["h12"])
	await _crop("%s_01_zoom_unpaid_gem" % tag, Rect2(tr.position - Vector2(6, 6), Vector2(70, 70)), 5)
	# B16: hover a card: mid-spread, then settled. Its neighbours slide away; it grows 30% over the old size.
	var mid_i := 3
	var mid_uid: int = gs.hand.order[mid_i]
	await _move(_hand_rect(mid_uid).get_center() + Vector2(0, 30))
	await _save("02_hover_mid_spread")
	report["mid_spread"] = _hand_numbers()
	await _wait(0.6)
	await _save("03_hover_settled")
	report["hovered"] = _hand_numbers()
	await _crop("%s_03_zoom_hover_settled" % tag, _hand_band(300.0), 1)
	# The hover ends: the slower, gentler return (caught on its way back).
	await _move(away)
	await _wait(GameHoverController.CLOSE_DELAY + 0.1)
	await _save("04_hover_return_mid")
	report["return_mid"] = _hand_numbers()
	await _wait(0.8)
	# B16: the end cards stay whole on screen (the right one would reach past the field room).
	await _move(_hand_rect(gs.hand.order[-1]).get_center() + Vector2(10, 30))
	await _wait(0.7)
	await _save("05_hover_right_end")
	report["hover_right_end"] = _hand_numbers()
	await _move(_hand_rect(gs.hand.order[0]).get_center() + Vector2(-10, 30))
	await _wait(0.7)
	await _save("06_hover_left_end")
	report["hover_left_end"] = _hand_numbers()
	# B25: the unpayable gem on the grown card.
	await _move(_hand_rect(uids["h12"]).get_center() + Vector2(0, 30))
	await _wait(0.7)
	await _save("06b_hover_unpaid_card")
	var tw: CardWidget = gs.hand.items[uids["h12"]]["widget"]
	await _crop("%s_06b_zoom_unpaid_gem_hovered" % tag, Rect2(tw.get_global_rect().position, Vector2(90, 90)), 4)
	await _move(away)
	await _wait(0.8)
	# B28: a selected hand card (its action row open): the pulsing corners only, no border change.
	var sel_uid: int = uids["h1"]
	await _click(_hand_rect(sel_uid).get_center() + Vector2(0, 30))
	await _move(away)
	await _wait(0.9)
	await _save("07_selected_hand_card")
	await _crop("%s_07_zoom_selected_hand_card" % tag, _hand_band(300.0), 1)
	gs.selection.deselect()
	await _wait(0.6)
	# B28: a selected field card; B29: a hovered field card grows, no border (its can-act blue stays).
	gs.selection.select(uids["sparky"])
	await _wait(0.6)
	await _save("08_selected_field_card")
	var fr: Rect2 = _slot_rect(a, "unit", 1).grow(30.0)
	await _crop("%s_08_zoom_selected_field_card" % tag, fr, 3)
	gs.selection.deselect()
	await _wait(0.4)
	var dr: Rect2 = _slot_rect(a, "unit", 0)
	await _move(dr.get_center())
	await _wait(0.6)
	await _save("09_hover_field_card")
	await _crop("%s_09_zoom_hover_field_card" % tag, dr.grow(30.0), 3)
	await _move(away)
	await _wait(0.4)


## The band of player p's Trap / Spell zones (window px), with a margin.
func _zone_band(p: int, zone: String) -> Rect2:
	var r := Rect2()
	for s in 3:
		var zr := _zone_rect(p, zone, s)
		r = zr if s == 0 else r.merge(zr)
	return r.grow(10.0)


## The hand's band along the bottom (window px), `up` px tall.
func _hand_band(up: float = 200.0) -> Rect2:
	var r := Rect2()
	var first := true
	for uid in gs.hand.order:
		var hr := _hand_rect(uid)
		r = hr if first else r.merge(hr)
		first = false
	var vs := get_viewport().get_visible_rect().size
	return Rect2(r.position.x - 70.0, vs.y - up, r.size.x + 140.0, up)


## Each hand card's holder x and its widget's on-screen rect, and the lifted card.
func _hand_numbers() -> Dictionary:
	var cards := []
	for uid in gs.hand.order:
		var it: Dictionary = gs.hand.items[uid]
		var w: CardWidget = it["widget"]
		cards.append({"uid": uid, "holder_x": snappedf((it["holder"] as Control).position.x, 0.1),
			"card": _r(w.get_global_rect()), "lift_k": snappedf(w.lift_k, 0.001)})
	return {"lifted": gs.hand.lifted_uid(), "cards": cards}


## Saves region `r` (viewport px) of the screen scaled up by `k` as `name`.png.
func _crop(name: String, r: Rect2, k: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var f := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	r = Rect2(r.position * f, r.size * f)
	var ri := Rect2i(r.position.floor(), r.size.ceil()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var sub := img.get_region(ri)
	sub.resize(sub.get_width() * k, sub.get_height() * k, Image.INTERPOLATE_LANCZOS)
	sub.save_png(out_dir.path_join(name + ".png"))


func _r(r: Rect2) -> Array:
	return [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]


func _save(name: String) -> void:
	await _shot("%s_%s" % [tag, name])
	print("SHOT ", tag, "_", name)


func _done() -> void:
	var f := FileAccess.open(out_dir.path_join("%s_report.json" % tag), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("FB1207B BOARD DONE")
	get_tree().quit()
