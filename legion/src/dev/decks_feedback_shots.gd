extends SceneTree
## Dev-only windowed screenshots of the Decks page and the deck builder after the owner feedback of
## 6 Dec 2026 (D2, D8-D12, C4) for the design review against ~/Pictures/legion/screens/png (deck-list,
## deck-builder) and the 5 Dec evidence. Run NOT headless:
##   godot --path legion -s res://src/dev/decks_feedback_shots.gd -- <absolute output dir> [only]
## `only` (optional) limits the run to one group: list, builder.
## Uses the test deck file and test statistics: the player's decks are never touched.

var out_dir := ""
var only := ""

const LONG := "Burn first, ask later. Open with Fledgling Drakes and Basic Mages to hold the line, then let " \
	+ "the Fire Mages stack Burn while Hydra waits in the Extra Deck. Keep Overextend for the turn the " \
	+ "opponent commits everything; Rune Stone buys the time. Never fuse before turn four."


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://decks_feedback_shots"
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


## Sample decks in the test deck file: several playable, one disabled card, one with a long name; some
## with a description, records for three.
func _seed_decks() -> void:
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	var starters := Series.load_starters()
	DeckStore.save_deck("Embers of Drakmoor", starters[8]["main"] + starters[8]["extra"] + [12, 12],
		"Fire Warriors that burn the board, then Yamata to close.")
	DeckStore.save_deck("Paladin's Devotion", starters[2]["main"] + starters[2]["extra"])
	DeckStore.save_deck("Moving Ocean", starters[0]["main"] + starters[0]["extra"], "Tempo: bounce, freeze, Spirit finish.")
	DeckStore.save_deck("Komodo Rampage", [35, 35, 35, 1])
	DeckStore.save_deck("Symbiote Bloom", [155, 155, 155, 44, 3, 3])
	DeckStore.save_deck("Dragons Domination Mk II", starters[3]["main"] + starters[3]["extra"])
	DeckStore.save_deck("Hoard", starters[5]["main"] + starters[5]["extra"])
	PlayerStats.clear()
	for g in [["Embers of Drakmoor", true, "bot", 9], ["Embers of Drakmoor", false, "lan", 12], ["Embers of Drakmoor", true, "steam", 7],
			["Paladin's Devotion", true, "bot", 10], ["Moving Ocean", false, "bot", 8]]:
		PlayerStats.record_duel({"deck": g[0], "won": g[1], "mode": g[2], "turns": g[3]})


func run() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	PlayerProgress.persist = false
	if only == "" or only == "list":
		await _list()
	if only == "" or only == "builder":
		await _builder()
	quit()


func _list() -> void:
	_seed_decks()
	var s := DeckListScreen.new()
	root.add_child(s)
	await _frames(6)
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Embers of Drakmoor")[0])
	await _wait(0.4)
	await _shot("decks-mine.png")
	# A deck without games or description (no Record box, the faint pencil in the empty description).
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Paladin's Devotion")[0])
	await _wait(0.3)
	await _shot("decks-selected-no-description.png")
	# The description being typed.
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Moving Ocean")[0])
	var box := s.panel.description_box()
	box.grab_focus()
	box.set_caret_line(box.get_line_count() - 1)
	box.set_caret_column(box.get_line(box.get_line_count() - 1).length())
	await _wait(0.3)
	await _shot("decks-selected-description-editing.png")
	box.release_focus()
	# A long description (the 280-character cap) scrolls inside its box.
	s.set_description("Moving Ocean", LONG)
	s.refresh()
	await _wait(0.3)
	await _shot("decks-selected-long-description.png")
	# A deck with a disabled card.
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Symbiote Bloom")[0])
	await _wait(0.3)
	await _shot("decks-disabled-selected.png")
	s.set_tab("structure")
	await _wait(0.4)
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
	await _wait(0.5)
	await _shot("builder-default.png")
	db.set_stats_shown(true)
	await _wait(0.3)
	await _shot("builder-stats-open.png")
	db.set_stats_shown(false)
	await _wait(0.2)
	# Hover a deck card: its rules back floats beside the panel.
	var tiles := db.deck_tiles()
	var t: Control = tiles[5]
	t.mouse_entered.emit()
	await _wait(0.5)
	await _shot("builder-hover-deck-card-back.png")
	t.mouse_exited.emit()
	# The Extra Deck section in view.
	db._deck_scroll.scroll_vertical = 100000
	await _wait(0.4)
	var ex: Control = db.deck_tiles_of(int(db.deck_tiles().back().card_id))[0]
	ex.mouse_entered.emit()
	await _wait(0.4)
	await _shot("builder-extra-section.png")
	ex.mouse_exited.emit()
	# A long description under the name.
	db.load_cards("Moving Ocean", DeckStore.list().filter(func(d): return d["name"] == "Moving Ocean")[0]["cards"], LONG)
	await _wait(0.4)
	await _shot("builder-long-description.png")
	# An empty new deck.
	db.new_deck()
	await _wait(0.4)
	await _shot("builder-new-empty.png")
	# A full deck: 99 cards (the cap), 15 of them Extra, with the composition open.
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
	db.set_stats_shown(true)
	await _wait(0.4)
	await _shot("builder-full-stats.png")
	await _clear()
