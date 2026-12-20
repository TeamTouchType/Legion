extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list, the deck select screen before a game:
##   B32 a custom deck of 8 Basic Mages and nothing else shows its preview (bug)
##   B33 the deck options look exactly like the Decks page's tiles (DeckListTile), plus View full list; the
##       custom decks follow the Decks page's remembered sort (B8)
## Uses the test deck file and the test settings file only.

const DIR := "user://test_saves_1207b_decks"


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	var mages: Array = []
	for i in 8:
		mages.append(1)   # Basic Mage
	DeckStore.save_deck("Mages", mages)
	DeckStore.save_deck("Aardvark", [36, 36, 1, 1], "Two of a kind.")
	DeckStore.set_sort_mode(DeckStore.SORT_NAME)
	# Complete decks (owner, 11 Dec 2026: the basics are bought like every other card).
	CollectionFx.begin()
	CollectionFx.own([1], 8)
	CollectionFx.own([36], 2)


func after_test() -> void:
	CollectionFx.end()
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _screen() -> GameScreen:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 7, "best_of": 3, "deck_mode": "starter", "names": ["Ana", "Ben"]})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await await_idle_frame()
	await await_idle_frame()
	return gs


func _tiles(gs: GameScreen) -> Array:
	return gs.overlays.overlay_box.find_children("Deck_*", "DeckTile", true, false)


func test_b33_custom_decks_are_deck_list_tiles_in_the_remembered_sort() -> void:
	var gs := await _screen()
	assert_str(gs.overlays.decks.tab).is_equal("custom")
	var tiles := _tiles(gs)
	assert_int(tiles.size()).is_equal(2)
	for t in tiles:
		assert_object(t).is_instanceof(DeckListTile)
		assert_float((t as Control).size.x).is_equal(DeckListTile.TILE.x)
		assert_object((t as DeckTile).list_button).is_not_null()
	# Name sort (remembered from the Decks page): Aardvark, then Mages.
	assert_array(tiles.map(func(t): return (t as DeckTile).title)).is_equal(["Aardvark", "Mages"])
	assert_str((tiles[0] as DeckTile).description_text()).is_equal("Two of a kind.")
	var grid := gs.overlays.overlay_box.find_child("Tiles", true, false) as GridContainer
	assert_int(grid.columns).is_equal(4)


func test_b32_a_basic_mages_only_deck_has_its_preview() -> void:
	var gs := await _screen()
	var mages: Array = _tiles(gs).filter(func(t): return (t as DeckTile).title == "Mages")
	assert_int(mages.size()).is_equal(1)
	assert_int((mages[0] as DeckTile).cover_id()).is_equal(1)
	assert_object((mages[0] as DeckTile).cover_art()).is_not_null()


func test_b33_a_click_selects_and_ready_locks_the_deck_in() -> void:
	var gs := await _screen()
	var t: DeckTile = _tiles(gs).filter(func(x): return (x as DeckTile).title == "Mages")[0]
	var ready := gs.overlays.overlay_box.find_child("ReadyButton", true, false) as GiltButton
	assert_bool(ready.disabled).is_true()
	t.pressed.emit()
	assert_bool(t.selected).is_true()
	assert_bool(ready.disabled).is_false()
	ready.pressed.emit()
	await await_idle_frame()
	assert_bool(bool(gs.view["deck_ready"][gs.me()])).is_true()
	assert_str(String(gs.view.get("deck_name", ""))).is_equal("Mages")


func test_b33_view_full_list_opens_the_deck_modal() -> void:
	var gs := await _screen()
	var t: DeckTile = _tiles(gs)[0]
	t.list_button.pressed.emit()
	await await_idle_frame()
	assert_object(gs.overlays.deck_modal.modal).is_not_null()
	assert_bool(gs.overlays.deck_modal.host.visible).is_true()


func test_b33_structure_tab_shows_the_structure_decks_as_tiles_with_their_theme() -> void:
	var gs := await _screen()
	gs.overlays.decks.tab_widget.tab("structured").pressed.emit()
	await await_idle_frame()
	var tiles := _tiles(gs)
	var starters := Series.load_starters()
	assert_int(tiles.size()).is_equal(starters.size())
	assert_str((tiles[0] as DeckTile).title).is_equal(String(starters[0]["name"]))
	assert_str((tiles[0] as DeckTile).description_text()).is_equal(DeckListTile.excerpt(String(starters[0].get("theme", ""))))
