extends "res://src/dev/f02_driver.gd"
## Development-only driver behind src/dev/fb1207d_series_shots.gd (owner's third list of 7 Dec 2026,
## design/ui-feedback-2026-12-07c.md):
##  D2: a hot-seat draft series; seat 0 drafts its whole deck and locks in while the opponent has drafted only a
##      few cards: the wait plate shows the opponent's drafted-count gems.
##  D5: a hot-seat starter series; seat 0 concedes game 1, opens the Remove a card reward and picks a copy: the
##      picked card glows (CardBrowser.SelGlow), no pulsing corners.
## Buttons and cards are pressed in code; the real pointer is never moved.

var only := ""


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	if only == "" or only == "draft":
		await _draft()
	if only == "" or only == "rewards":
		await _rewards()
	print("FB1207D SERIES SHOTS DONE")
	get_tree().quit()


func _snap(name: String) -> void:
	await _wait(0.6)
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("  image size ", img.get_size())
	img.save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


## Saves `r` (global px) of the frame scaled 2x.
func _zoom(name: String, r: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var rr := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	var crop := img.get_region(rr)
	crop.resize(rr.size.x * 2, rr.size.y * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(out_dir.path_join(name + ".png"))
	print("ZOOM ", name)


func _find(n: String) -> Node:
	return gs.overlays.overlay.find_child(n, true, false)


# ---------------------------------------------------------------- D2

func _draft() -> void:
	main._clear_screens()
	await _wait(0.3)
	main._privacy = false
	GameScreen._coin_shown.clear()
	main._start_local({"seed": 4242, "best_of": 3, "deck_mode": "draft", "names": ["Ana", "The Ashen Court"]})
	await _frames(8)
	host = main.local_host
	gs = main.screen
	_view_seat(0)
	await _wait(1.0)
	# The opponent has drafted 5 cards; seat 0 drafts its whole deck.
	for i in 5:
		host.handle(1, {"t": "draft_pick", "index": 0})
	# Owner, 8 Dec 2026: the draft's category rows with the category icons, a few picks in.
	for i in 3:
		host.handle(0, {"t": "draft_pick", "index": 0})
	_view_seat(0)
	await _wait(1.0)
	await _snap("i01_draft_category_rows")
	await _zoom("i01b_draft_category_rows_zoom", Rect2(40, 90, 380, 520))
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.0)
	var conf := _find("ConfirmSelections") as BaseButton
	print("D2 confirm button: ", conf)
	if conf != null:
		conf.pressed.emit()
	await _wait(0.6)
	_view_seat(0)
	await _wait(1.0)
	var od: Dictionary = (gs.view.get("draft", {}) as Dictionary).get("opponent", {})
	print("D2 view draft.opponent: ", od, " deck_ready ", gs.view.get("deck_ready"))
	var pips := _find("OpponentDraftPips") as Control
	print("D2 OpponentDraftPips: ", pips, " rect ", pips.get_global_rect() if pips != null else Rect2())
	await _snap("d02_draft_wait_opponent_pips")
	if pips != null:
		var plate := pips.get_parent() as Control
		while plate != null and not (plate is WaitPlate) and plate.get_parent() is Control:
			plate = plate.get_parent() as Control
		var r: Rect2 = (plate if plate != null else pips).get_global_rect().grow(16)
		await _zoom("d02b_draft_wait_plate_zoom", r)


# ---------------------------------------------------------------- D5

func _rewards() -> void:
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
	host.handle(0, {"t": "concede"})
	await _wait(4.0)
	_view_seat(0)
	await _wait(0.8)
	var rw := gs.overlays.rewards
	# Owner, 8 Dec 2026: Draft a card's category banners with the category icons.
	rw.choose_mode("draft")
	await _wait(1.0)
	await _snap("i02_rewards_draft_category_banners")
	var ban := gs.overlays.overlay.find_child("Banner_unit", true, false) as Control
	if ban != null:
		await _zoom("i02b_draft_banners_zoom", Rect2(ban.get_global_rect().position - Vector2(20, 20), Vector2(760, 200)))
	rw.choose_mode("remove")
	await _wait(1.0)
	print("D5 reward mode: ", rw.mode, " cells ", rw._grid_cells.size())
	await _snap("d05a_rewards_remove_nothing_picked")
	var keys := rw._grid_cells.keys()
	if keys.size() > 1:
		var cell = rw._grid_cells[keys[1]]
		var cw: CardWidget = cell.card
		cw.pressed.emit(cw)
		await _wait(0.8)
		print("D5 picked: ", rw.remove_selection(), " glow selected ", cell.glow.selected)
		await _snap("d05_rewards_selected_card_glow")
		await _zoom("d05b_rewards_selected_card_glow_zoom", (cell as Control).get_global_rect().grow(40))
	# Owner, 8 Dec 2026: the series panel lists the chosen rewards two cards across, no Games list.
	host.handle(0, {"t": "reward_remove", "deck_index": 0})
	host.handle(0, {"t": "reward_remove", "deck_index": 2})
	_view_seat(0)
	await _wait(1.2)
	await _snap("i03_rewards_chosen_two_across")
	var sp := gs.overlays.overlay.find_child("SeriesPanel", true, false) as Control
	if sp != null:
		await _zoom("i03b_rewards_series_panel_zoom", sp.get_global_rect())
