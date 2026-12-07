extends SceneTree
## Dev-only windowed screenshots of the collection area for the owner feedback of 7 Dec 2026 (CO1, G4, G7,
## DL1, DL2's filter half): the Collection with a top-row card hovered (not clipped), the Filters popup
## (race glyphs without the pennant, Type glyphs without the ring, category icons), two filters combined
## (AND), the Card Details modal opened outside a game (base ATK / DEF) and the deck builder's grid hover.
## Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_collection_shots.gd -- <absolute output dir> [only]
## `only` (optional): collection, details, builder.
## Uses the test deck file (DeckStore.TEST_PATH): the player's decks are never touched.

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_collection"
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1600, 1000)
	run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(file: String, park := true) -> void:
	# The real pointer (a windowed run) must not hover a card: park it in the page's empty corner.
	if park:
		root.warp_mouse(Vector2(1596, 996))
	await _frames(4)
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
	PlayerProgress.persist = false
	if only == "" or only == "collection":
		await _collection()
	if only == "" or only == "details":
		await _details()
	if only == "" or only == "builder":
		await _builder()
	quit()


## Hovers the card widget `w` the way the pointer does (its cell's hover lift and flip).
func _hover(w: CardWidget, on: bool) -> void:
	if on:
		w.mouse_entered.emit()
	else:
		w.mouse_exited.emit()


func _collection() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.3)
	var b := s.browser
	await _shot("collection-default.png")
	# CO1: a top-row card hovered (lift, flip and halo, nothing clipped by the scroll view).
	for i in [0, 2]:
		var w := b.cell_widget(int(b.visible_ids()[i]))
		_hover(w, true)
		await _wait(0.6)
		await _shot("collection-top-row-hover-%d.png" % i)
		_hover(w, false)
		await _wait(0.3)
	# Hover while scrolled a little: the clip stays at the top of the grid area.
	b.scroll.scroll_vertical = 120
	await _frames(3)
	var w2 := b.cell_widget(int(b.visible_ids()[6]))
	_hover(w2, true)
	await _wait(0.6)
	await _shot("collection-scrolled-hover.png")
	_hover(w2, false)
	b.scroll.scroll_vertical = 0
	await _wait(0.3)
	# DL2 / G4: the Filters popup, clear, then Fire + Warrior lit (AND: Fire Warriors only).
	b.set_filters_open(true)
	await _wait(0.4)
	await _shot("filters-popup-clear.png")
	b.filter_menu.toggle_for("type", "Fire").button_pressed = true
	b.filter_menu.toggle_for("race", "Warrior").button_pressed = true
	await _wait(0.3)
	await _shot("filters-popup-fire-warrior.png")
	b.set_filters_open(false)
	await _wait(0.3)
	print("FIRE+WARRIOR shown: ", b.visible_count())
	await _shot("collection-fire-warrior.png")
	# Two values of one group (Fire + Water) and a race: either Type, and the race.
	b.filter_menu.toggle_for("type", "Water").button_pressed = true
	b.filter_menu.toggle_for("category", "unit").button_pressed = true
	b.set_filters_open(true)
	await _wait(0.4)
	await _shot("filters-popup-fire-water-warrior-unit.png")
	b.set_filters_open(false)
	await _wait(0.3)
	await _shot("collection-fire-water-warrior-unit.png")
	b.clear_filters()
	await _clear()


func _details() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	# G7: a unit with a real ATK outside a game.
	var unit := -1
	for d in CardDB.collectible():
		if d["category"] == "unit" and d["atk"] != null and int(d["atk"]) >= 10:
			unit = int(d["id"])
			break
	s.inspect_card(unit)
	await _wait(0.8)
	await _shot("details-unit-outside-game.png")
	CardInspector.close_all()
	await _wait(0.4)
	s.inspect_card(155)   # Symbiote Spawn: 0 / 0, transforms
	await _wait(0.8)
	await _shot("details-unit-transform.png")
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
	var ids := b.visible_ids()
	var first := b.cell_widget(int(ids[0])).get_global_rect()
	var last := b.cell_widget(int(ids[b.columns() - 1])).get_global_rect()
	var br := b.get_global_rect()
	print("BUILDER browser x %.1f..%.1f  cards x %.1f..%.1f  gaps %.1f / %.1f" % [br.position.x, br.end.x,
		first.position.x, last.end.x, first.position.x - br.position.x, br.end.x - last.end.x])
	var w := b.cell_widget(int(b.visible_ids()[1]))
	_hover(w, true)
	await _wait(0.6)
	await _shot("builder-grid-top-row-hover.png")
	_hover(w, false)
	db.inspect_card(int(b.visible_ids()[3]))
	await _wait(0.8)
	await _shot("details-from-deck-builder.png")
	CardInspector.close_all()
	await _clear()
