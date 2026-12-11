extends "res://src/dev/fb1207d_match_driver.gd"
## Development-only driver behind src/dev/d_1211b_shots.gd (owner feedback of 11 Dec 2026, group D). The 7 Dec match
## (a scripted bot seat played through the real LocalHost), seen from seat 0. Steps (`only` picks one):
##  "strip": the top strip: Chat, the rules book and the burger Menu button (#8), then the menu open.
##  "hand":  a selected hand card, large with its action row, while another card is hovered (#18 / #26 taken back).
##  "fast":  #27: the hover jumps straight from a hand card onto a field card: the hand back at rest.
##  "wait":  the stopwatch cursor (composited at the pointer: the OS cursor is not in a frame grab) while the
##           "Opponent is choosing" notice is up, and the plain arrow on the opponent's turn with nothing asked (#7).


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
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
	for id in [1, 110, 3]:
		uids["h_%d" % id] = _new(a, id, "hand")
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if only == "" or only == "strip":
		await _strip()
	if only == "" or only == "hand":
		await _hand()
	if only == "" or only == "fast":
		await _fast_exit()
	if only == "" or only == "wait":
		await _wait_cursor()
	print("D1211B SHOTS DONE")
	get_tree().quit()


func _strip() -> void:
	gs.chat.button.visible = true      # online only; shown here to see the strip's full set
	await _wait(0.4)
	var r := _srect(gs.chat.button, 0).merge(_srect(gs.menu.menu_button, 0)).grow(14)
	await _zoom("strip_burger_chat_zoom", r, 3)
	await _zoom("topbar_round_icons_game", Rect2(r.position - Vector2(420, 20), r.size + Vector2(440, 80)), 2)
	await _save("strip_board")
	# A message from the opponent: the unread badge on Chat and the new-message bubble.
	gs.chat.unread = 1
	gs.chat.badge.set_count(1)
	gs.chat._place_peek()
	gs.chat.peek.show_entry({"from": "Bot", "text": "Good luck, have fun!", "role": "player"}, "p1", 1, Gilt.GOLD_L)
	await _wait(0.9)
	var pr := _srect(gs.chat.peek, 12).merge(r)
	await _zoom("strip_chat_unread_peek_zoom", pr, 2)
	gs.chat.badge.set_count(3)
	await _wait(0.7)
	await _zoom("strip_chat_unread_3_zoom", r, 3)
	gs.chat.peek.dismiss(true)
	gs.chat.badge.set_count(0)
	gs.menu.toggle()
	await _wait(0.6)
	var mr := _srect(gs.menu.game_menu, 10).merge(r)
	await _zoom("strip_menu_open_zoom", mr, 2)
	gs.menu.close_menu()
	await _wait(0.5)


func _hand() -> void:
	var order: Array = gs.hand.order
	print("HAND ", order)
	var sel: int = order[1]
	var hov: int = order[3] if order.size() > 3 else order[0]
	gs.hover.debug_hover_hand(order.find(sel))   # as a click would: the pointer on it
	gs.selection.select(sel)
	await _wait(0.6)
	await _save("hand_selected_and_hovered")
	gs.hover.debug_hover_hand(order.find(hov))
	await _wait(0.8)
	await _save("hand_selected_rests_other_hovered")
	var r := Rect2(Vector2(300, 520), Vector2(980, 480))
	await _zoom("hand_selected_rests_other_hovered_zoom", r, 2)
	var sh: Control = gs.hand.items[sel]["holder"]
	await _zoom("hand_selected_card_corners_zoom", _srect(gs.hand.items[sel]["widget"], 30).merge(_srect(gs.action_row.stack, 8)), 2)
	gs.hover.debug_clear()
	gs.hover.forced = true   # the real pointer may sit over the window: keep it out of this shot
	await _wait(0.8)
	print("NOTHING hv ", gs.hover.hv.get("uid", -1), " lifted ", gs.hand.lifted_uid())
	await _save("hand_selected_nothing_hovered")
	gs.hover.forced = false
	gs.selection.deselect()
	await _wait(0.4)


func _fast_exit() -> void:
	var order: Array = gs.hand.order
	gs.hover.debug_hover_hand(order.size() / 2)
	await _wait(0.6)
	await _save("hand_hovered_before_fast_exit")
	var unit := -1
	for slot in 6:
		var it: Dictionary = gs.board.slot_item(a, "unit", slot)
		if not it.is_empty() and not (it["widget"] as CardWidget).view.is_empty():
			unit = slot
			break
	print("FAST field slot ", unit)
	gs.hover.debug_hover_slot(a, "unit", unit)   # in one step: no frame with nothing hovered
	await _wait(0.9)
	print("FAST lifted ", gs.hand.lifted_uid(), " spread ", gs.hand.spread_uid)
	await _save("hand_rest_after_fast_exit")
	gs.hover.debug_clear()
	await _wait(0.5)


## Saves the frame with cursor art `key` drawn at window point `at` (its hotspot there).
func _save_with_cursor(name: String, key: StringName, at: Vector2) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var n := 32
	var tex := CursorSkin.texture(key, n)
	if tex != null:
		var ci := tex.get_image()
		ci.convert(Image.FORMAT_RGBA8)
		var hot := CursorSkin.hotspot_px(CursorSkin.hotspot_units(key), n)
		img.blend_rect(ci, Rect2i(Vector2i.ZERO, ci.get_size()), Vector2i(at) - hot)
	img.save_png(out_dir.path_join(name + tag + ".png"))
	print("SHOT ", name, " cursor ", key)
	var z := img.get_region(Rect2i(Vector2i(at) - Vector2i(260, 170), Vector2i(560, 320)))
	z.resize(z.get_width() * 2, z.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	z.save_png(out_dir.path_join(name + "_zoom" + tag + ".png"))


func _wait_cursor() -> void:
	# The opponent's turn with nothing asked of them: the plain arrow.
	host.handle(a, {"t": "next_phase"})
	_drain()
	var guard := 0
	while m.active == a and guard < 6:
		host.handle(a, {"t": "next_phase"})
		_drain()
		guard += 1
	host.broadcast()
	await _wait(1.2)
	gs.skip_effects()
	await _wait(3.0)
	gs.skip_effects()
	await _wait(1.0)
	var at := Vector2(700, 560)
	print("OPP TURN active ", m.active, " me ", gs.me(), " pending ", gs.pending(), " deciding ", gs.cursor.opponent_deciding(), " mode ", gs.cursor.want_mode())
	await _save_with_cursor("cursor_opponent_turn_plain_arrow", CursorSkin.art_for(Input.CURSOR_ARROW, gs.cursor.want_mode()), at)
	# A choice of theirs: the notice shows, and the stopwatch with it.
	gs.mv["pending"] = {"id": 999, "mine": false, "player": o, "kind": "choose", "prompt": ""}
	gs.prompt.show_wait("Opponent is choosing…")
	await _wait(0.8)
	print("CHOOSING deciding ", gs.cursor.opponent_deciding(), " mode ", gs.cursor.want_mode())
	await _save_with_cursor("cursor_opponent_choosing_stopwatch", CursorSkin.frame_art(&"wait", 3) if gs.cursor.want_mode() == &"wait" else &"normal", at)
