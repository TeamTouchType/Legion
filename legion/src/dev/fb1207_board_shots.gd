extends "res://src/dev/f02_driver.gd"
## Development-only windowed evidence for the board items of the owner's 7 Dec 2026 feedback
## (design/ui-feedback-2026-12-07.md: F2, F3, F6, F12, O1, O14, O32, O33). Launched through its boot script,
## NOT headless:
##   godot --path legion -s res://src/dev/fb1207_board_boot.gd -- <absolute dir> --fb1207-board-shots [--size=WxH] [--tag=x]
## Stages a busy board (units, set cards, Powers, tall Draw / Spent / Exhaust piles, a full hand both sides) in a
## hot-seat game through the real main scene, writes PNGs named <tag>_<step>.png and a JSON report, quits.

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
	m.players[a]["ap"] = 1   # G3: Tag Team - X (3 AP) cannot be paid for
	m.add_log("[dev] Board arranged for the 7 Dec board run.")


func _set_trap(p: int, slot: int) -> void:
	var trap := m._create_instance(192, p)
	m.cards[trap]["zone"] = "backrow"
	m.cards[trap]["slot"] = slot
	m.cards[trap]["ctl"] = p
	m.cards[trap]["set_turn"] = m.turn - 1
	m.players[p]["backrow"][slot] = trap


func _steps() -> void:
	var vs := get_viewport().get_visible_rect().size
	report["viewport"] = [vs.x, vs.y]
	report["play_area"] = _r(gs.play_area)
	await _move(Vector2(vs.x * 0.5, vs.y * 0.45))
	await _wait(0.8)
	report["layout"] = _layout_numbers()
	await _save("01_board")
	var pr: Rect2 = (gs.board.piles[1]["draw"] as Control).get_global_rect().merge((gs.board.piles[1]["exhaust"] as Control).get_global_rect()).grow(16.0)
	await _crop("%s_01_zoom_my_piles" % tag, pr, 3)
	var opr: Rect2 = (gs.board.piles[0]["draw"] as Control).get_global_rect().merge((gs.board.piles[0]["exhaust"] as Control).get_global_rect()).grow(16.0)
	await _crop("%s_01_zoom_opp_piles" % tag, opr, 3)
	var top := gs.board.field_rect()
	await _crop("%s_01_zoom_opp_hand" % tag, Rect2(top.position.x, 0, top.size.x, top.position.y + 110.0), 2)
	# O32: a hovered hand card grows to the old size.
	var hr := _hand_rect(uids["h12"])
	await _move(hr.get_center() + Vector2(0, 30))
	await _wait(0.6)
	await _save("02_hover_hand_card")
	# O14: the pile count on hover.
	var sp: PileStack = gs.board.piles[1]["spent"]
	await _move(sp.get_global_rect().get_center())
	await _wait(0.6)
	await _save("03_hover_spent_pile")
	await _move(Vector2(vs.x * 0.5, vs.y * 0.45))
	await _wait(0.3)
	# F1 hook-up: a selected pile (its list open in the side panel) with the can-act line.
	gs.selection.open_pile("extra")
	await _wait(0.8)
	await _save("04_extra_pile_selected")
	var er: Rect2 = (gs.board.piles[1]["extra"] as Control).get_global_rect().grow(24.0)
	await _crop("%s_04_zoom_extra_pile_selected" % tag, er, 3)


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


func _layout_numbers() -> Dictionary:
	var out := {}
	if gs.board.has_method("field_rect"):
		out["field_rect"] = _r(gs.board.call("field_rect"))
	out["sidebar_x"] = gs.size.x - gs.sidebar_w
	out["sidebar_w"] = gs.sidebar_w
	out["plate_top"] = _r((gs.board.plates[0] as Control).get_global_rect())
	out["plate_me"] = _r((gs.board.plates[1] as Control).get_global_rect())
	out["opp_hand"] = _r(gs.board.opp_hand_box.get_global_rect())
	out["pile_draw_me"] = _r((gs.board.piles[1]["draw"] as Control).get_global_rect())
	out["unit_me_0"] = _r((gs.board.slots[GameBoardView.key(1, "unit", 0)]["zone_node"] as Control).get_global_rect())
	out["trap_me_0"] = _r((gs.board.slots[GameBoardView.key(1, "backrow", 0)]["zone_node"] as Control).get_global_rect())
	out["power_me_0"] = _r((gs.board.slots[GameBoardView.key(1, "power", 0)]["zone_node"] as Control).get_global_rect())
	if not gs.hand.order.is_empty():
		out["hand_card_0"] = _r((gs.hand.items[gs.hand.order[0]]["holder"] as Control).get_global_rect())
	out["table"] = _r(gs.board.table.get_global_rect())
	return out


func _save(name: String) -> void:
	await _shot("%s_%s" % [tag, name])
	print("SHOT ", tag, "_", name)


func _done() -> void:
	report["checks"] = checks
	var f := FileAccess.open(out_dir.path_join("%s_report.json" % tag), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("FB1207 BOARD DONE")
	get_tree().quit()
