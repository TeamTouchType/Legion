extends SceneTree
## Dev-only windowed screenshots for the owner's second list of 7 Dec 2026, decks (B2, B4, B5, B6, B8, B32, B33):
## the deck list's tiles with their description line, the sort menu with Recently created and that sort, the
## title / description hover and click-to-edit, the cost chart with only the deck's costs, Save deck returning
## to the deck list on the saved deck, and the deck select screen before a game with the deck list's tiles
## (a Basic Mages only deck with its preview). Run NOT headless:
##   godot --path legion -s res://src/dev/fb1207_decks_b_shots.gd -- <absolute output dir> [only]
## `only` (optional): list, builder or select. Uses the test deck, settings and statistics files only.

var out_dir := ""
var only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://fb1207_decks_b"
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
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1600, 1000):
		img.resize(1600, 1000, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(file))
	print("SHOT ", file)


func _clear() -> void:
	CardInspector.close_all()
	for c in root.get_children():
		if c is Control or c is CanvasLayer or c is LocalHost:
			c.queue_free()
	await _frames(3)


## The first non-disabled card with AP cost `c`.
func _ap(c: int) -> int:
	for d in CardDB.all():
		if String(d["cost_kind"]) == "ap" and d["cost"] != null and int(d["cost"]) == c and not CardDB.is_disabled(int(d["id"])) \
				and String(d["category"]) != "basic_unit":
			return int(d["id"])
	return 1


## Sample decks, created in this order (Recently created shows them newest first): descriptions on most, a
## Basic Mages only deck (B32), a deck with only 0- and 3-cost cards (B5), records for two.
func _seed() -> void:
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	var st := Series.load_starters()
	DeckStore.save_deck("Embers of Drakmoor", st[8]["main"] + st[8]["extra"] + [12, 12],
		"Fire Warriors that burn the board, then Yamata to close.")
	DeckStore.save_deck("Paladin's Devotion", st[2]["main"] + st[2]["extra"])
	DeckStore.save_deck("Moving Ocean", st[0]["main"] + st[0]["extra"], "Tempo: bounce, freeze, Spirit finish.")
	var mages: Array = []
	for i in 8:
		mages.append(1)
	DeckStore.save_deck("Mage Circle", mages, "Eight Basic Mages and a prayer.")
	var gaps := [_ap(0), _ap(0), _ap(0), _ap(3), _ap(3)]
	DeckStore.save_deck("Long Game", gaps + gaps, "Cheap tricks early, then the big three-cost threats. Nothing in between, " \
		+ "so every turn is either a setup or a payoff.")
	DeckStore.save_deck("Hoard", st[5]["main"] + st[5]["extra"])
	PlayerStats.clear()
	for g in [["Embers of Drakmoor", true, "lan", 9], ["Embers of Drakmoor", false, "lan", 12], ["Paladin's Devotion", true, "steam", 10]]:
		PlayerStats.record_duel({"deck": g[0], "won": g[1], "mode": g[2], "turns": g[3]})


func run() -> void:
	DeckStore.PATH = DeckStore.TEST_PATH
	DeckStore.PREFS_PATH = "user://test_ui_settings.cfg"
	PlayerStats.PATH = PlayerStats.TEST_PATH
	CardDB.ensure_loaded()
	root.theme = UIStyle.make_theme()
	PlayerProgress.persist = false
	SeriesStore.DIR = "user://dev_saves"
	if not Sfx._loaded:
		Sfx.load_settings()
	Sfx._muted = true
	if only == "" or only == "list":
		await _list()
	if only == "" or only == "builder":
		await _builder()
	if only == "" or only == "select":
		await _select()
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	quit()


func _pick(s: DeckListScreen, n: String) -> void:
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == n)[0])


func _list() -> void:
	_seed()
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	var s := DeckListScreen.new()
	root.add_child(s)
	await _frames(6)
	_pick(s, "Embers of Drakmoor")
	await _wait(0.5)
	await _shot("b2-tiles-with-descriptions.png")
	# B8: the sort menu open, then Recently created chosen.
	s.sort_select._show_popup()
	await _wait(0.4)
	await _shot("b8-sort-menu.png")
	s.sort_select.popup.hide()
	s.sort_select._on_index(DeckStore.sort_keys().find(DeckStore.SORT_CREATED))
	await _wait(0.4)
	await _shot("b8-sorted-recently-created.png")
	# B6: the pointer over the title (warm text, lit pencil), then a click on the description opens its editor.
	_pick(s, "Long Game")
	await _wait(0.4)
	s.panel.title_edit().label.mouse_entered.emit()
	await _wait(0.3)
	await _shot("b5-b6-cost-chart-and-title-hover.png")
	s.panel.title_edit().label.mouse_exited.emit()
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	s.panel.description_edit().label.gui_input.emit(mb)
	await _wait(0.4)
	await _shot("b6-description-clicked-editing.png")
	s.panel.description_edit().cancel()
	# A tile hovered (eased line and art).
	var t := s.tile("Mage Circle")
	t._ease_hover(1.0)
	_pick(s, "Mage Circle")
	await _wait(0.4)
	await _shot("b2-b32-mage-deck-selected.png")
	t._ease_hover(0.0)
	s.set_tab("structure")
	await _wait(0.5)
	await _shot("b2-structure-tiles-themes.png")
	await _clear()
	# Restart: a new screen opens on the remembered sort.
	var again := DeckListScreen.new()
	root.add_child(again)
	await _frames(6)
	await _wait(0.3)
	print("B8 remembered sort on a new screen: ", again.sort_mode())
	await _shot("b8-new-screen-keeps-sort.png")
	await _clear()


func _builder() -> void:
	_seed()
	DeckStore.set_sort_mode(DeckStore.SORT_CREATED)
	var db := DeckBuilder.new()
	root.add_child(db)
	await _frames(4)
	db.open_saved("Long Game")
	await _wait(0.4)
	db.title_edit().label.mouse_entered.emit()
	await _wait(0.3)
	await _shot("b6-builder-title-hover.png")
	db.title_edit().label.mouse_exited.emit()
	db.set_stats_shown(true)
	await _wait(0.5)
	await _shot("b5-builder-cost-chart.png")
	db.set_stats_shown(false)
	# B4: change the deck and Save deck: the deck list opens on it, its tile pulsing.
	var leaving := [false]
	db.closed.connect(func(): leaving[0] = true)
	db.add_card(_ap(1), 2)
	db.save_button().pressed.emit()
	await _frames(2)
	print("B4 closed after save: ", leaving[0])
	await _clear()
	var s := DeckListScreen.new()
	root.add_child(s)
	await _frames(3)
	await _wait(0.12)
	await _shot("b4-after-save-deck-list-pulse.png")
	await _wait(1.0)
	await _shot("b4-after-save-deck-list-settled.png")
	await _clear()


func _select() -> void:
	_seed()
	DeckStore.set_sort_mode(DeckStore.SORT_CREATED)
	var host := LocalHost.new()
	root.add_child(host)
	host.start({"seed": 7, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	var gs := GameScreen.new()
	gs.size = Vector2(1600, 1000)
	root.add_child(gs)
	await gs.attach(host.seats[0])
	await _wait(1.2)
	await _shot("b33-deck-select-custom.png")
	var tiles := gs.overlays.overlay_box.find_children("Deck_*", "DeckTile", true, false)
	var mage: DeckTile = null
	for t in tiles:
		if (t as DeckTile).title == "Mage Circle":
			mage = t
	if mage != null:
		mage.pressed.emit()
		mage._ease_hover(1.0)
	await _wait(0.5)
	await _shot("b32-b33-deck-select-mages-selected.png")
	if mage != null:
		mage.list_button.pressed.emit()
		await _wait(0.6)
		await _shot("b33-view-full-list.png")
		(gs.overlays.pile_box as GiltModal).close()
		await _wait(0.4)
	gs.overlays.decks.tab_widget.tab("structured").pressed.emit()
	await _wait(0.6)
	await _shot("b33-deck-select-structure.png")
	# Locked in: the chosen deck lit, the others veiled.
	gs.overlays.decks.tab_widget.tab("custom").pressed.emit()
	await _wait(0.4)
	for t in gs.overlays.overlay_box.find_children("Deck_*", "DeckTile", true, false):
		if (t as DeckTile).title == "Mage Circle":
			(t as DeckTile).pressed.emit()
	var ready := gs.overlays.overlay_box.find_child("ReadyButton", true, false) as GiltButton
	if ready != null:
		ready.pressed.emit()
	await _wait(0.8)
	await _shot("b33-deck-select-locked-in.png")
	await _clear()
