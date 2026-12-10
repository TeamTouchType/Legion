extends "res://src/dev/fb1210_match_driver.gd"
## Development-only driver behind src/dev/b1_1210b_shots.gd (group B1 of the owner's feedback of 10 Dec 2026 (b)).
## The 10 Dec match from seat 0, then (`only` picks one step):
##  "details": Mimic (Arcane) on my Field with Poison, Nimble and Runes: the details pane's MATERIAL tile and the
##             STATUSES list (names and amounts), then the status tooltip on a hovered row (#1, #30).
##  "inspect": the Card Details modal of Mimic (MATERIAL) and of Symbiote Spawn (the pink Transformations button) (#1, #4).
##  "graph":   Spawn's Transformation Graph fitted, zoomed until a card fills the well, zoomed on an arrow with the
##             graph's origin far off the well (the arrows stay), then a click on Larva opening its details (#3, #20).
##  "appendix": the appendix with its sections closed, a click on Buffs mid-reveal and open, all open (#2).

const MIMIC := 95
const SPAWN := 155
const LARVA := 156


func run(main_node: Node, dir: String) -> void:
	main = main_node
	out_dir = dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	await _frames(5)
	main._privacy = false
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
	_stage_b1()
	host.broadcast()
	await _wait(1.5)
	gs.skip_effects()
	await _wait(0.6)
	if only == "" or only == "details":
		await _b1_details()
	if only == "" or only == "inspect":
		await _b1_inspect()
	if only == "" or only == "graph":
		await _b1_graph()
	if only == "" or only == "appendix":
		await _b1_appendix()
	_finish()


func _stage_b1() -> void:
	var guard := 0
	while (m.turn < 3 or m.active != 0) and guard < 12:
		_drain()
		m.submit(m.active, {"t": "next_phase"})
		guard += 1
	_drain()
	a = 0
	o = 1
	uids["mimic"] = _put(a, MIMIC, 1, "atk")
	uids["spawn"] = _put(a, SPAWN, 2, "atk")
	m.cards[uids["mimic"]]["st"] = {"poison": 2, "nimble": 1}
	m.cards[uids["mimic"]]["runes"] = 2
	m.add_log("[dev] Board arranged for the 10 Dec (b) B1 run.")


func _b1_details() -> void:
	gs.selection.select(uids["mimic"])
	await _wait(0.4)
	gs.sidebar.tabs.show_tab(SideTabs.DETAILS)
	await _wait(0.8)
	var dv: CardDetailsPanel = gs.details.details_view
	var list := dv.find_child("StatusList", true, false) as Control
	if list != null:
		# Bring the statuses into view in the pane.
		var sc := dv.get_parent() as ScrollContainer
		if sc != null:
			sc.scroll_vertical = int(list.position.y)
			await _wait(0.3)
	await _save("b1_01_details_pane_material_statuses")
	await _zoom("b1_01z_details_pane_material_statuses", _srect(gs.details.details_frame, 6), 2)
	var row := dv.find_child("Status_poison", true, false) as Control
	if row != null:
		await _move(_grect(row).get_center())
		await _wait(0.6)
		await _save("b1_02_details_status_tooltip")
		var tip_r := _srect(row, 6)
		await _zoom("b1_02z_details_status_tooltip", Rect2(tip_r.position.x - 260, tip_r.position.y - 230, tip_r.size.x + 300, tip_r.size.y + 250), 2)
		await _move(Vector2(700, 500))
		await _wait(0.3)
	gs.selection.deselect()
	await _wait(0.3)


func _b1_inspect() -> void:
	gs.inspect.inspect_card(MatchView.card_view(m, uids["mimic"], a))
	await _wait(1.0)
	var ins := CardInspector.topmost()
	await _save("b1_03_inspect_material")
	if ins != null:
		var box := ins.details().find_child("CostBox", true, false) as Control
		if box != null:
			await _zoom("b1_03z_inspect_material_tile", _srect(box.get_parent() as Control, 10), 2)
	CardInspector.close_all()
	await _wait(0.6)
	gs.inspect.inspect_card(MatchView.card_view(m, uids["spawn"], a))
	await _wait(1.0)
	await _save("b1_04_inspect_transformations_pink")
	ins = CardInspector.topmost()
	if ins != null:
		var b := ins.transformations_button()
		await _zoom("b1_04z_transformations_button", _srect(b, 24), 3)
		await _move(_grect(b).get_center())
		await _wait(0.5)
		await _zoom("b1_04z_transformations_button_hover", _srect(b, 24), 3)
		await _move(Vector2(700, 300))
		await _wait(0.3)


func _b1_graph() -> void:
	var ins := CardInspector.topmost()
	if ins == null:
		gs.inspect.inspect_card(MatchView.card_view(m, uids["spawn"], a))
		await _wait(1.0)
		ins = CardInspector.topmost()
	await _move(Vector2(1590, 990))   # the pointer off the graph (no hover flip)
	var g := ins.open_transformations()
	await _wait(0.8)
	await _save("b1_05_graph_fit")
	# Zoom in about Larva's centre until it fills the well.
	var cid := LARVA
	var cc := Rect2(g.positions[cid], g.graph.card).get_center()
	for i in 40:
		g.zoom_at(g.world().position + cc * g.zoom(), TransformGraphView.ZOOM_STEP)
	g.world().position = (g.canvas().size / 2.0 - cc * g.zoom()).round()
	await _wait(0.4)
	print("ZOOM max ", g.zoom(), " fill ", g.fill_zoom())
	await _save("b1_06_graph_zoom_card_fills")
	# Zoomed on Larva's side with the graph's top-left far off the well: the arrows on each side stay drawn.
	g.world().position = (g.canvas().size / 2.0 - (cc + Vector2(g.graph.card.x * 0.62, 0.0)) * g.zoom()).round()
	await _wait(0.4)
	await _save("b1_07_graph_zoom_arrows_stay")
	# Back to the fit, then a click on Larva opens its details.
	g.fit()
	await _wait(0.3)
	var w := g.cards[LARVA] as Control
	await _click(_grect(w).get_center())
	await _wait(0.9)
	await _save("b1_08_graph_click_opens_larva")
	CardInspector.close_all()
	await _wait(0.6)


func _b1_appendix() -> void:
	await _click(gs.appendix.button.get_global_rect().get_center())
	await _wait(0.9)
	await _move(Vector2(1560, 960))
	await _wait(0.3)
	await _save("b1_09_appendix_closed")
	var f := gs.appendix.fold("Buffs")
	await _move(_grect(f.head).get_center())
	await _wait(0.4)
	await _save("b1_10_appendix_buffs_head_hover")
	await _click(_grect(f.head).get_center())
	await _wait(0.12)
	await _save("b1_11_appendix_buffs_opening")
	await _wait(0.6)
	await _move(Vector2(1560, 960))
	await _wait(0.3)
	await _save("b1_12_appendix_buffs_open")
	gs.appendix.toggle_all()
	await _wait(0.8)
	await _save("b1_13_appendix_all_open")
	gs.appendix.scroll.scroll_vertical = 100000
	await _wait(0.4)
	await _save("b1_14_appendix_all_open_bottom")
	gs.appendix.close_box()
	await _wait(0.5)


## The global (UI) rect of `c`: where pushed pointer events land.
func _grect(c: Control) -> Rect2:
	return c.get_global_rect()
