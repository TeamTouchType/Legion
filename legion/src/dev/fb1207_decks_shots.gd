extends SceneTree
## Dev-only windowed screenshots of the Decks page and the deck builder after the owner feedback of
## 7 Dec 2026 (DL2-DL6, DS1, DS2): square tiles, search first, the composition bar charts, the title and
## description edits (rest / editing), the fan splayed on hover. Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_decks_shots.gd -- <absolute output dir> [only]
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


func _pick(s: DeckListScreen, n: String) -> void:
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == n)[0])


func _list() -> void:
	_seed_decks()
	var s := DeckListScreen.new()
	root.add_child(s)
	await _frames(6)
	_pick(s, "Embers of Drakmoor")
	await _wait(0.5)
	await _shot("decks-selected.png")
	# The fan splayed (the pointer over it).
	s.panel.set_splayed(true)
	await _wait(0.45)
	await _shot("decks-fan-splayed.png")
	s.panel.set_splayed(false)
	await _wait(0.3)
	# A bar hovered in the charts.
	var ch := s.panel.stats()
	for h in ch._hits:
		if String(h[1]).begins_with("race:"):
			ch._hover_key = String(h[1])
			break
	ch.queue_redraw()
	await _wait(0.1)
	await _shot("decks-chart-bar-hovered.png")
	ch._hover_key = ""
	# The description being edited (confirm / cancel).
	s.panel.description_edit().begin_edit()
	await _wait(0.4)
	await _shot("decks-description-editing.png")
	s.panel.description_edit().cancel()
	# The title being edited.
	s.panel.title_edit().begin_edit()
	await _wait(0.4)
	await _shot("decks-title-editing.png")
	s.panel.title_edit().cancel()
	# A deck without games or description: the "Description" placeholder at rest.
	_pick(s, "Paladin's Devotion")
	await _wait(0.5)
	await _shot("decks-description-empty.png")
	# A long description at rest (3 lines, ellipsis) and in its editor.
	s.set_description("Moving Ocean", LONG)
	s.refresh()
	_pick(s, "Moving Ocean")
	await _wait(0.5)
	await _shot("decks-description-long.png")
	s.panel.description_edit().begin_edit()
	await _wait(0.4)
	await _shot("decks-description-long-editing.png")
	s.panel.description_edit().cancel()
	_pick(s, "Symbiote Bloom")
	await _wait(0.4)
	await _shot("decks-disabled-selected.png")
	s.set_query("dra")
	await _wait(0.4)
	await _shot("decks-search.png")
	s.set_query("")
	s.set_tab("structure")
	await _wait(0.5)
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
	await _wait(0.5)
	await _shot("builder-stats-open.png")
	db.set_stats_shown(false)
	db.title_edit().begin_edit()
	await _wait(0.4)
	await _shot("builder-title-editing.png")
	db.title_edit().cancel()
	db.description_edit().begin_edit()
	await _wait(0.4)
	await _shot("builder-description-editing.png")
	db.description_edit().cancel()
	# DS2: add a card and take it out again, then Back: no question (the screen leaves).
	var id := int(db.deck_tiles()[0].card_id)
	db.add_card(id)
	db.remove_card(id)
	print("DS2 dirty after add+remove: ", db.dirty)
	db.new_deck()
	await _wait(0.4)
	await _shot("builder-new-empty.png")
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
	await _wait(0.5)
	await _shot("builder-full-stats.png")
	await _clear()
