extends GdUnitTestSuite
## The game history page (owner, 10 Dec 2026 b, #13): History above Statistics in the profile chooser, the page built
## from records (rows, filters, selection, the detail, the lifetime box) and its empty state.


func _screen(list: Array) -> HistoryScreen:
	var hs: HistoryScreen = auto_free(HistoryScreen.new(list))
	hs.size = Vector2(1600, 1000)
	add_child(hs)
	return hs


func test_profile_chooser_lists_history_right_above_statistics() -> void:
	var ids: Array = ProfileMenu.ITEMS.map(func(it): return String(it[1]))
	assert_int(ids.find("history")).is_equal(ids.find("stats") - 1)
	var m: ProfileMenu = auto_free(ProfileMenu.new())
	assert_object(m.row_for("history")).is_not_null()


func test_page_lists_every_record_and_selects_the_newest() -> void:
	var hs := _screen(HistoryFixtures.sample())
	await get_tree().process_frame
	assert_int(hs.rows.size()).is_equal(7)
	assert_int(hs.selected).is_equal(0)
	assert_bool(hs.rows[0].selected).is_true()
	assert_object(hs.detail).is_not_null()
	assert_str(String(hs.detail.record["kind"])).is_equal("campaign")
	assert_object(hs.detail.find_child("PathTaken", true, false)).is_not_null()
	assert_bool(hs.empty_state.visible).is_false()


func test_selecting_a_duel_series_shows_its_games() -> void:
	var hs := _screen(HistoryFixtures.sample())
	hs.select(1, true)
	assert_bool(hs.rows[1].selected).is_true()
	assert_bool(hs.rows[0].selected).is_false()
	assert_str(String(hs.detail.record["kind"])).is_equal("series")
	var games := hs.detail.find_child("Games", true, false)
	assert_int(games.get_child_count()).is_equal(3)
	var tiles: Array = HistoryDetail.stat_tiles(hs.detail.record)
	assert_array(tiles.map(func(t): return String(t[2]))).is_equal(
		["Series score", "Games won", "Turns played", "Cards in deck", "Gems earned"])


func test_filters_narrow_the_list() -> void:
	var hs := _screen(HistoryFixtures.sample())
	hs.set_filter("series")
	assert_int(hs.rows.size()).is_equal(3)
	assert_bool(hs.tabs[2].active).is_true()
	assert_bool(hs.tabs[0].active).is_false()
	hs.set_filter("campaign")
	assert_int(hs.rows.size()).is_equal(4)
	for r in hs.rows:
		assert_str(String(r.record["kind"])).is_equal("campaign")


func test_lifetime_box_shows_every_record() -> void:
	var hs := _screen(HistoryFixtures.sample())
	var lt := RunHistory.lifetime(HistoryFixtures.sample())
	var want: Array = HistoryScreen.lifetime_figures(lt).map(func(f): return String(f[0]))
	assert_array(want.slice(0, 3)).is_equal(["7", "4", "57%"])
	assert_bool(hs.lifetime_box.visible).is_true()


func test_campaign_tiles_and_final_deck_preview() -> void:
	var r := HistoryFixtures.campaign("victory", 0)
	var tiles: Array = HistoryDetail.stat_tiles(r)
	assert_str(String(tiles[0][1])).is_equal("12 / 12")
	assert_str(String(tiles[1][1])).is_equal("31 / 60")
	assert_str(String(tiles[3][1])).is_equal("28")
	var d: HistoryDetail = auto_free(HistoryDetail.new(r))
	assert_int(d.cards.size()).is_equal(HistoryDetail.PREVIEW)
	var more := d.find_child("More", true, false) as HistoryParts.MoreTile
	assert_int(more.count).is_equal(28 - HistoryDetail.PREVIEW)


func test_empty_history_shows_the_empty_state() -> void:
	var old := RunHistory.PATH
	RunHistory.PATH = "user://test_run_history_ui_empty.json"
	RunHistory.clear()
	var hs := _screen([])
	assert_int(hs.rows.size()).is_equal(0)
	assert_object(hs.detail).is_null()
	assert_bool(hs.empty_state.visible).is_true()
	assert_bool(hs.lifetime_box.visible).is_false()
	assert_str((hs.empty_state.get_node("Text") as Label).text).is_equal("No games yet")
	RunHistory.PATH = old
	RunHistory.forget()


func test_main_menu_history_choice_asks_for_the_page() -> void:
	var m: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	add_child(m)
	var asked := [false]
	m.history_requested.connect(func(): asked[0] = true)
	m.profile_choice("history")
	assert_bool(asked[0]).is_true()


func test_records_merged_in_from_the_cloud_appear_while_the_page_is_open() -> void:
	# HistorySync may merge another computer's records in while the page is open: the list and the lifetime box follow
	# the stored history, and the record the player was looking at stays selected.
	var old := RunHistory.PATH
	RunHistory.PATH = "user://test_run_history_ui_live.json"
	RunHistory.clear()
	var sample: Array = HistoryFixtures.sample()
	RunHistory.add(sample[0])
	var hs := _screen([])
	assert_int(hs.rows.size()).is_equal(1)
	var cloud := RunHistory.empty()
	cloud["runs"] = sample.slice(1)
	RunHistory.replace(RunHistory.merge(RunHistory.load_data(), RunHistory.sanitize(cloud)))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(hs.rows.size()).is_equal(sample.size())
	assert_str(String(hs.rows[hs.selected].record["id"])).is_equal(String(sample[0]["id"]))
	assert_str(hs.lifetime_values[0].text).is_equal(str(sample.size()))
	assert_bool(hs.lifetime_box.visible).is_true()
	RunHistory.clear()
	RunHistory.PATH = old
	RunHistory.forget()
