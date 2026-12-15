extends "res://src/dev/fb1210_match_driver.gd"
## Development-only driver behind src/dev/details_sources_1214_shots.gd (owner, 14 Dec 2026, #25): the Card details
## pane's change list merged by source and effect ("Krakeshin ×2 +12/+0") and the effect text on hover; then the same
## line in the Card Details modal; then a merged cost line ("Tyde, Councillor of The Order ×2 -2 AP (this turn)").

const KRAKESHIN := 70
const TYDE := 172
const KINGPIN := 218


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
	_stage10()
	var k := _put(a, KRAKESHIN, 4, "atk")
	uids["krak"] = k
	for i in 2:
		m.call("_op_stat", m.make_frame(k, a, [], "Krakeshin (moved)", {"name": "moved", "self": k}), {"target": "self", "atk": 6})
	var kp := _new(a, KINGPIN, "hand")
	uids["kingpin"] = kp
	for i in 2:
		m.call("_op_cost_turn", {"src": _new(a, TYDE, "extra"), "vars": {"c": [kp]}, "ctl": a}, {"target": "$c", "n": -1})
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	await _sources_step()
	print("DETAILS SOURCES SHOTS DONE")
	get_tree().quit()


func _row_in(n: Node) -> Control:
	var rows := n.find_children("Source", "PanelContainer", true, false)
	return rows[0] if not rows.is_empty() else null


func _sources_step() -> void:
	gs.selection.select(uids["krak"])
	await _wait(0.4)
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
	await _wait(0.8)
	var row := _row_in(gs.details.details_view)
	print("PANE ROW ", row != null, " ", ChangeSources.lines(gs.view_of(uids["krak"])) if gs.has_method("view_of") else "")
	if row != null:
		await _hover_at(row.get_global_rect().get_center())
		await _wait(0.8)
		await _save("details_sources_pane_hover")
		var r := _srect(gs.details.details_view, 0)
		await _zoom("details_sources_pane_hover_zoom", Rect2(r.position.x - 160, row.get_global_rect().position.y - 170, r.size.x + 170, 300), 2)
		await _hover_at(Vector2(700, 500))
		await _wait(0.3)
	gs.selection.deselect()
	await _wait(0.3)
	gs.selection.select(uids["kingpin"])
	await _wait(0.4)
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
	await _wait(0.8)
	row = _row_in(gs.details.details_view)
	if row != null:
		await _hover_at(row.get_global_rect().get_center())
		await _wait(0.8)
		var r2 := _srect(gs.details.details_view, 0)
		await _zoom("details_sources_cost_hover_zoom", Rect2(r2.position.x - 160, row.get_global_rect().position.y - 170, r2.size.x + 170, 300), 2)
		await _hover_at(Vector2(700, 500))
		await _wait(0.3)
	gs.selection.deselect()
	await _wait(0.3)
