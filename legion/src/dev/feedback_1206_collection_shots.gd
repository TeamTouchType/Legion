extends SceneTree
## Dev-only windowed screenshots of the collection area for the owner feedback of 6 Dec 2026 (D1, D3-D8,
## C4, C5): the collection grid (default, scrolled half a row, filtered), the Filters popup, the Card
## Details modal (unit with transform, spell, image hover) and the deck builder's grid.
## Run NOT headless:
##   godot --path legion -s res://src/dev/feedback_1206_collection_shots.gd -- <absolute output dir> [only]
## `only` (optional): collection, details, builder.
## Uses the test deck file (DeckStore.TEST_PATH): the player's decks are never touched.

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://feedback_1206_collection"
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String) -> void:
	# The real pointer (a windowed run) must not hover a card: park it in the page's empty corner.
	root.warp_mouse(Vector2(1596, 996))
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file))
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
	PlayerProgress.persist = false
	if only == "" or only == "collection":
		await _collection()
	if only == "" or only == "details":
		await _details()
	if only == "" or only == "builder":
		await _builder()
	quit()


func _collection() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.3)
	var b := s.browser
	print("CARD ", b.card_size(), " CELL0 ", b.cell(int(b.visible_ids()[0])).get_global_rect(), " AREA ", b.area.get_global_rect())
	await _shot("collection-default.png")
	# D6: scrolled so the top row is half out of the scroll area (its lower half still in view).
	var cell_h := b.cell(int(b.visible_ids()[0])).size.y
	b.scroll.scroll_vertical = int(cell_h * 0.5)
	await _frames(3)
	await _shot("collection-scrolled-half-row.png")
	b.scroll.scroll_vertical = int(cell_h * 0.8)
	await _frames(3)
	await _shot("collection-scrolled-most-of-row.png")
	b.scroll.scroll_vertical = 0
	await _frames(3)
	# D4: the Filters popup with some filters lit.
	b.filter_menu.toggle_for("type", "Fire").button_pressed = true
	b.filter_menu.toggle_for("race", "Dragon").button_pressed = true
	b.filter_menu.toggle_for("category", "unit").button_pressed = true
	b.filter_menu.toggle_for("category", "fusion").button_pressed = true
	b.set_filters_open(true)
	await _wait(0.4)
	await _shot("filters-popup-open.png")
	b.set_filters_open(false)
	await _wait(0.3)
	await _shot("collection-filtered.png")
	b.clear_filters()
	b.set_filters_open(true)
	await _wait(0.4)
	await _shot("filters-popup-clear.png")
	b.set_filters_open(false)
	await _wait(0.3)
	# Hover flips a card to its rules.
	var w := b.cell_widget(int(b.visible_ids()[2]))
	w.mouse_entered.emit()
	await _wait(0.6)
	await _shot("collection-hover-flip.png")
	w.mouse_exited.emit()
	await _clear()


func _details() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	s.inspect_card(155)   # Symbiote Spawn: a unit that transforms
	await _wait(0.7)
	await _shot("details-unit-transform.png")
	var ins := CardInspector.topmost()
	ins.card_widget().mouse_entered.emit()
	await _wait(0.3)
	await _shot("details-image-hover.png")
	ins.card_widget().pressed.emit(ins.card_widget())
	await _wait(0.4)
	await _shot("details-art-open.png")
	if ins.art_viewer != null:
		ins.art_viewer.close()
	CardInspector.close_all()
	await _wait(0.4)
	var spell := -1
	for d in CardDB.collectible():
		if d["category"] == "spell" and String(MatchView._rules_text(d)).length() > 90:
			spell = int(d["id"])
			break
	s.inspect_card(spell)
	await _wait(0.7)
	await _shot("details-spell.png")
	CardInspector.close_all()
	await _wait(0.4)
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
	print("BUILDER CARD ", b.card_size(), " GRID ", b.grid.get_global_rect(), " PAGE ", b.grid.page_size())
	await _shot("builder-grid.png")
	var w := b.cell_widget(int(b.visible_ids()[1]))
	w.mouse_entered.emit()
	await _wait(0.6)
	await _shot("builder-grid-hover.png")
	w.mouse_exited.emit()
	await _clear()
