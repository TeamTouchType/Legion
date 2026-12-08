extends "res://src/dev/fb1207d_series_driver.gd"
## Development-only driver behind src/dev/fb1208_series_shots.gd (owner's later list of 8 Dec 2026):
##  draft:   while drafting, the smaller series header and the bigger hover card of Your draft; once every card is
##           drafted, the basic unit and the bonus card large in the centre, Your draft at the right, then its charts
##           behind the chart button.
##  rewards: three rewards chosen: the chosen cards two to a row, the spent picks as empty gems; the leave dialog.


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	if only == "" or only == "draft":
		await _draft8()
	if only == "" or only == "rewards":
		await _rewards8()
	print("FB1208 SERIES SHOTS DONE")
	get_tree().quit()


func _draft8() -> void:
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
	for i in 5:
		host.handle(1, {"t": "draft_pick", "index": 0})
	for i in 6:
		host.handle(0, {"t": "draft_pick", "index": 0})
	_view_seat(0)
	await _wait(1.0)
	await _snap("k01_drafting_compact_series_header")
	var grid := _find("YourDraft") as DeckCardGrid
	if grid != null and not grid.tiles_by_id.is_empty():
		var t = (grid.tiles_by_id[grid.tiles_by_id.keys()[0]] as Array)[0]
		grid.show_preview(t)
		await _wait(0.4)
		await _snap("k02_draft_list_hover_card_bigger")
		grid.hide_preview(t) if grid.has_method("hide_preview") else null
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	_view_seat(0)
	await _wait(1.2)
	await _snap("k03_finished_draft_basic_and_bonus_in_the_centre")
	var btn := _find("DraftChartsButton") as BaseButton
	if btn != null:
		btn.button_pressed = true
		await _wait(0.8)
		await _snap("k04_finished_draft_charts_behind_the_button")
		btn.button_pressed = false
		await _wait(0.3)


func _rewards8() -> void:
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
	for di in [0, 2, 4]:
		host.handle(0, {"t": "reward_remove", "deck_index": di})
	_view_seat(0)
	await _wait(1.4)
	await _snap("k05_rewards_three_chosen_two_to_a_row")
	var sp := gs.overlays.overlay.find_child("SeriesPanel", true, false) as Control
	if sp != null:
		await _zoom("k05z_rewards_series_panel_zoom", sp.get_global_rect())
	var pips := gs.overlays.overlay.find_child("*PickPips*", true, false) as Control
	if pips == null:
		var all := gs.overlays.overlay.find_children("*", "PickPips", true, false)
		pips = all[0] if not all.is_empty() else null
	if pips != null:
		await _zoom("k06z_picks_left_empty_gems_zoom", pips.get_global_rect().grow(18))
	# Owner (8 Dec 2026): the leave dialog on the rewards screen is its title and buttons alone.
	gs.menu.confirm_forfeit(false)
	await _wait(0.8)
	await _snap("k07_rewards_leave_dialog_title_and_buttons")
	gs.menu.close_dialog()
