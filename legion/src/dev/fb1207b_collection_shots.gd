extends SceneTree
## Dev-only windowed screenshots of the collection area for the owner's second list of 7 Dec 2026 (B1, B3, B7):
## the Cards screen in six columns (first and last top-row card hovered, nothing clipped), the Filters popup at
## rest (every option un-greyed, no underline), one Type lit (the other Types greyed), a second Type added, the
## mid-ease frame, the last lit option unlit (back to rest), the cost gems 0-4 and Fusion: cost 2 (Arcane and
## Spirit cards of cost 2 listed) and Fusion, and the deck builder's popup (the same menu).
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207b_collection_shots.gd -- <absolute output dir> [only]
## `only` (optional): grid, filters, builder.
## Uses the test deck file (DeckStore.TEST_PATH): the player's decks are never touched.

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207b_collection"
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 1000))
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String, park := true) -> void:
	# The real pointer (a windowed run) must not hover anything: park it in the page's empty corner.
	if park:
		root.warp_mouse(Vector2(1596, 996))
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1600, 1000):
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _clear() -> void:
	CardInspector.close_all()
	for c in root.get_children():
		if c is Control or c is CanvasLayer:
			c.queue_free()
	await _frames(3)


func run() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	# Eight agents share this Mac: the real pointer must not hover cards (hover is driven by signals here).
	root.gui_disable_input = true
	PlayerProgress.persist = false
	Sfx._muted = true
	if only == "" or only == "grid":
		await _grid()
	if only == "" or only == "filters":
		await _filters()
	if only == "" or only == "builder":
		await _builder()
	quit()


func _hover(w: CardWidget, on: bool) -> void:
	if on:
		w.mouse_entered.emit()
	else:
		w.mouse_exited.emit()


## A click on a filter toggle (toggle mode: flips and emits toggled, as the pointer does).
func _click(b: CardBrowser, key: String, value: String) -> void:
	var t := b.filter_menu.toggle_for(key, value)
	t.button_pressed = not t.button_pressed


func _report(b: CardBrowser, label: String) -> void:
	var kinds := {}
	for id in b.visible_ids():
		var d := CardDB.get_def(int(id))
		var k := String(d["cost_kind"])
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("%s: %d shown %s" % [label, b.visible_count(), kinds])


func _grid() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.3)
	var b := s.browser
	var ids := b.visible_ids()
	var c0 := b.cell_widget(int(ids[0])).get_global_rect()
	var c5 := b.cell_widget(int(ids[5])).get_global_rect()
	print("GRID cols %d card %s  left margin %.1f right margin %.1f" % [b.columns(), b.card_size(), c0.position.x, 1600.0 - c5.end.x])
	await _shot("b3-cards-six-per-row.png")
	# B3: the first and the last top-row card hovered: lift and flip inside the scroll clip (no halo: B29).
	for i in [0, 5]:
		var w := b.cell_widget(int(ids[i]))
		_hover(w, true)
		await _wait(0.6)
		await _shot("b3-top-row-hover-%d.png" % i)
		_hover(w, false)
		await _wait(0.3)
	b.scroll.scroll_vertical = 1400
	await _wait(0.3)
	await _shot("b3-cards-scrolled.png")
	await _clear()


func _filters() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.3)
	var b := s.browser
	b.set_filters_open(true)
	await _wait(0.5)
	await _shot("b7-popup-rest.png")
	# B7: one Type lit: the other Types grey (the mid-ease frame first), the other sections stay at rest.
	_click(b, "type", "Fire")
	await _shot("b7-popup-fire-mid-ease.png")
	await _wait(0.5)
	await _shot("b7-popup-fire.png")
	_click(b, "type", "Water")
	await _wait(0.5)
	await _shot("b7-popup-fire-water.png")
	_report(b, "Fire + Water")
	b.set_filters_open(false)
	await _wait(0.4)
	await _shot("b7-cards-fire-water.png")
	b.set_filters_open(true)
	await _wait(0.4)
	_click(b, "type", "Fire")
	await _wait(0.5)
	await _shot("b7-popup-water-only.png")
	_click(b, "type", "Water")
	await _wait(0.5)
	await _shot("b7-popup-last-off-back-to-rest.png")
	# B1: the cost gems 0-4 and Fusion. Cost 2 lists the Arcane and Spirit cards of cost 2 too.
	_click(b, "cost", "ap:2")
	await _wait(0.5)
	await _shot("b1-popup-cost-2.png")
	_report(b, "Cost 2")
	b.set_filters_open(false)
	await _wait(0.4)
	b.scroll.scroll_vertical = 0
	# Scroll the row of the first Arcane / Spirit card to the top so the shot shows them.
	for id in b.visible_ids():
		if String(CardDB.get_def(int(id))["cost_kind"]) in ["arcane", "spirit"]:
			b.scroll.scroll_vertical = int(b.grid.position.y + b.cell(int(id)).position.y - CardBrowser.HOVER_ROOM)
			break
	await _wait(0.5)
	await _shot("b1-cards-cost-2-arcane-spirit.png")
	b.scroll.scroll_vertical = 0
	b.set_filters_open(true)
	await _wait(0.4)
	_click(b, "cost", "ap:2")
	_click(b, "cost", "kind:fusion")
	await _wait(0.5)
	await _shot("b1-popup-fusion.png")
	_report(b, "Fusion")
	b.set_filters_open(false)
	await _wait(0.4)
	await _shot("b1-cards-fusion.png")
	await _clear()


func _builder() -> void:
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	var starters := Series.load_starters()
	DeckStore.save_deck("Embers of Drakmoor", starters[8]["main"] + starters[8]["extra"])
	var db := DeckBuilder.new()
	root.add_child(db)
	await _frames(6)
	db.load_cards("Embers of Drakmoor", starters[8]["main"] + starters[8]["extra"])
	await _wait(0.5)
	var b := db.browser
	b.set_filters_open(true)
	await _wait(0.5)
	await _shot("b7-builder-popup-rest.png")
	_click(b, "race", "Dragon")
	_click(b, "cost", "ap:1")
	await _wait(0.5)
	await _shot("b7-builder-popup-dragon-cost-1.png")
	b.set_filters_open(false)
	await _clear()
