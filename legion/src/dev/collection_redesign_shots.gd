extends SceneTree
## Dev-only windowed screenshots of the Gilt collection screens (UI redesign, owner 5 Dec 2026) for the
## design reviews against ~/Pictures/legion/screens/png (card-list, card-details, deck-list, deck-builder).
## Run NOT headless:
##   godot --path legion -s res://src/dev/collection_redesign_shots.gd -- <absolute output dir> [only]
## `only` (optional) limits the run to one group: collection, details, decks, builder.
## Uses the test deck file (DeckStore.TEST_PATH): the player's decks are never touched.

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://collection_shots"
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


func _hover(w: Control) -> void:
	w.mouse_entered.emit()
	await _wait(0.5)


## Sample decks in the test deck file (several, one short of cards, one empty-ish).
func _seed_decks() -> void:
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	var starters := Series.load_starters()
	DeckStore.save_deck("Embers of Drakmoor", starters[8]["main"] + starters[8]["extra"] + [12, 12])
	DeckStore.save_deck("Paladin's Devotion", starters[2]["main"] + starters[2]["extra"])
	DeckStore.save_deck("Moving Ocean", starters[0]["main"] + starters[0]["extra"])
	DeckStore.save_deck("Komodo Rampage", [35, 35, 35, 1])
	DeckStore.save_deck("Symbiote Bloom", [155, 155, 155, 44, 3, 3])
	PlayerStats.clear()
	for g in [["Embers of Drakmoor", true, "bot", 9], ["Embers of Drakmoor", false, "lan", 12], ["Embers of Drakmoor", true, "steam", 7],
			["Paladin's Devotion", true, "bot", 10], ["Moving Ocean", false, "bot", 8]]:
		PlayerStats.record_duel({"deck": g[0], "won": g[1], "mode": g[2], "turns": g[3]})


func run() -> void:
	# Never the player's own decks or statistics.
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	PlayerProgress.persist = false
	if only == "" or only == "collection":
		await _collection()
	if only == "" or only == "details":
		await _details()
	if only == "" or only == "decks":
		await _decks()
	if only == "" or only == "builder":
		await _builder()
	quit()


func _collection() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	# The design selects Zorath (God) in the panel.
	s.browser.select(23)
	await _wait(0.4)
	print("GRID ", s.browser.grid.get_global_rect(), " SCROLL ", s.browser.scroll.get_global_rect(), " CELL0 ", s.browser.cell(int(s.browser.visible_ids()[0])).get_global_rect())
	await _shot("collection-default.png")
	s.browser.set_filter("type", ["Fire"])
	s.browser.set_filter("cost", ["ap:1"])
	await _wait(0.3)
	await _shot("collection-filtered.png")
	s.browser.clear_filters()
	await _wait(0.3)
	var ids := s.browser.visible_ids()
	await _hover(s.browser.cell_widget(int(ids[3])))
	await _shot("collection-hover-flip.png")
	s.browser.cell_widget(int(ids[3])).mouse_exited.emit()
	s.browser.set_query("zzzz no such card")
	await _wait(0.3)
	await _shot("collection-no-results.png")
	await _clear()


func _details() -> void:
	var s := CardListScreen.new()
	root.add_child(s)
	await _frames(6)
	s.browser.select(23)
	await _wait(0.3)
	s.inspect_card(155)
	await _wait(0.6)
	await _shot("details-unit-transform.png")
	CardInspector.close_all()
	await _wait(0.4)
	var spell := -1
	var fusion := -1
	for d in CardDB.collectible():
		if spell < 0 and d["category"] == "spell" and String(MatchView._rules_text(d)).length() > 90:
			spell = int(d["id"])
		if fusion < 0 and d["category"] == "fusion":
			fusion = int(d["id"])
	s.inspect_card(spell)
	await _wait(0.6)
	await _shot("details-spell.png")
	CardInspector.close_all()
	await _wait(0.4)
	s.inspect_card(fusion)
	await _wait(0.6)
	await _shot("details-fusion.png")
	CardInspector.close_all()
	await _wait(0.4)
	await _clear()


func _decks() -> void:
	_seed_decks()
	var s := DeckListScreen.new()
	root.add_child(s)
	await _frames(6)
	await _wait(0.3)
	await _shot("decks-mine.png")
	var t := s.tile("Komodo Rampage")
	if t != null:
		t.pressed.emit()
	await _wait(0.3)
	await _shot("decks-incomplete-selected.png")
	s.set_tab("structure")
	await _wait(0.3)
	await _shot("decks-structure.png")
	await _clear()
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	var e := DeckListScreen.new()
	root.add_child(e)
	await _frames(6)
	await _wait(0.3)
	await _shot("decks-empty.png")
	await _clear()


func _builder() -> void:
	_seed_decks()
	var db := DeckBuilder.new()
	root.add_child(db)
	await _frames(4)
	db.open_saved("Embers of Drakmoor")
	await _wait(0.4)
	await _shot("builder-main.png")
	var ids := db.browser.visible_ids()
	await _hover(db.browser.cell_widget(int(ids[2])))
	await _shot("builder-hover-flip.png")
	db.browser.cell_widget(int(ids[2])).mouse_exited.emit()
	# Scroll the deck list to the Extra Deck section.
	db._deck_scroll.scroll_vertical = 100000
	await _wait(0.3)
	await _shot("builder-extra.png")
	# A full deck: 99 cards (the cap), 15 of them Extra.
	var full := []
	var extra := []
	for d in CardDB.collectible():
		if CardDB.is_disabled(int(d["id"])):
			continue
		if CardDB.is_extra_category(d["category"]):
			if extra.size() < 15:
				extra.append(int(d["id"]))
		elif full.size() < 84:
			full.append(int(d["id"]))
	db.load_cards("Full Deck", full + extra)
	db.browser.set_page(3)
	await _wait(0.4)
	await _shot("builder-full.png")
	db.inspect_card(155)
	await _wait(0.6)
	await _shot("builder-details-add.png")
	await _clear()
