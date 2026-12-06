extends GdUnitTestSuite
## Card list screen (F14) and the shared CardBrowser: search, filters, sort, selection
## preview, inspection, no-results state, keyboard navigation and Esc = Back.


func after_test() -> void:
	CardInspector.close_all()


func _screen() -> CardListScreen:
	var s := CardListScreen.new()
	add_child(s)
	auto_free(s)
	return s


## Cards the list shows by default: every card (the transformation-only forms too, playtest 2 Dec
## 2026) but the disabled ones (2026-12-03 batch 2 FB-5: Disabled unticked by default).
func _default_count() -> int:
	return CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"]))).size()


func test_opens_with_every_card_and_first_selected() -> void:
	var s := _screen()
	assert_int(s.browser.visible_count()).is_equal(_default_count())
	assert_int(s.shown_id()).is_equal(int(s.browser.visible_ids()[0]))
	assert_bool(CardDB.is_disabled(s.shown_id())).is_false()
	assert_bool(s.preview_is_empty()).is_false()


func test_tab_reads_collection_and_sort_reads_sort() -> void:
	# 2026-12-03 batch 2 (owner FB-3); Gilt redesign 5 Dec 2026 (owner answer 6): the card list is the
	# COLLECTION tab of the top bar.
	var s := _screen()
	assert_str(CollectionUi.tab_text(s.header, CollectionUi.TAB_COLLECTION)).is_equal("COLLECTION")
	assert_bool(s.header.tabs[CollectionUi.TAB_COLLECTION].active).is_true()
	assert_str(s.browser.sort_opt.get_item_text(0)).is_equal("Sort")
	assert_str(String(s.browser.sort_opt.get_item_metadata(0))).is_equal("index")
	assert_str(s.browser.sort_opt.get_item_text(s.browser.sort_opt.selected)).is_equal("Sort")


func test_go_to_a_disabled_card_ticks_disabled() -> void:
	var s := _screen()
	var dis: Array = CardDB.all().filter(func(d): return CardDB.is_disabled(int(d["id"])))
	assert_int(dis.size()).is_greater(0)
	var id := int(dis[0]["id"])
	assert_bool(s.browser.is_shown(id)).is_false()
	await s.go_to_card(id)
	assert_bool(s.browser.is_shown(id)).is_true()
	assert_bool(s.browser.shows_disabled()).is_true()
	assert_int(s.shown_id()).is_equal(id)


func test_click_selects_into_preview_and_right_click_inspects() -> void:
	var s := _screen()
	var id := int(CardDB.all()[5]["id"])
	var w := s.browser.cell_widget(id)
	w.pressed.emit(w)
	assert_int(s.shown_id()).is_equal(id)
	assert_bool(s.browser.is_selected_cell(id)).is_true()
	assert_bool(s.browser.is_selected_cell(int(CardDB.all()[0]["id"]))).is_false()
	assert_int(CardInspector.open_count()).is_equal(0)   # the first click only selects
	w.right_pressed.emit(w)
	assert_int(CardInspector.open_count()).is_equal(1)


func test_second_click_on_the_shown_card_opens_its_details() -> void:
	var s := _screen()
	var id := int(CardDB.all()[5]["id"])
	var w := s.browser.cell_widget(id)
	w.pressed.emit(w)
	assert_int(CardInspector.open_count()).is_equal(0)
	w.pressed.emit(w)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(CardInspector.topmost().card()["id"])).is_equal(id)


func test_decks_tab_asks_for_the_deck_list_once() -> void:
	var s := _screen()
	var n := [0]
	s.decks_requested.connect(func(): n[0] += 1)
	s.header.tab_selected.emit(CollectionUi.TAB_DECKS)
	s.header.tab_selected.emit(CollectionUi.TAB_DECKS)
	assert_int(n[0]).is_equal(1)


func test_foot_counts_the_collectable_cards() -> void:
	var s := _screen()
	assert_str(s.collected_label.text).is_equal("%d of %d cards collected" % [PlayerProfile.COLLECTED, CardDB.collectible().size()])
	var id := int(s.browser.visible_ids()[0])
	assert_str(s.browser.pips(id).text).is_equal("%d owned" % PlayerProfile.owned_count(id))


func test_search_and_no_results_state() -> void:
	var s := _screen()
	s.browser.set_query("dragon")
	var n := s.browser.visible_count()
	assert_int(n).is_greater(0)
	assert_int(n).is_less(CardDB.all().size())
	assert_bool(s.browser.visible_ids().has(s.shown_id())).is_true()
	s.browser.set_query("zzzz-no-such-card")
	assert_int(s.browser.visible_count()).is_equal(0)
	assert_bool(s.browser._no_match.visible).is_true()
	assert_bool(s.preview_is_empty()).is_true()
	s.browser.clear_filters()
	assert_int(s.browser.visible_count()).is_equal(_default_count())
	assert_bool(s.browser._no_match.visible).is_false()
	assert_bool(s.preview_is_empty()).is_false()


func test_category_filter_and_sort_by_name() -> void:
	var s := _screen()
	var b := s.browser
	b.set_filter("category", ["fusion"])
	for id in b.visible_ids():
		assert_str(CardDB.get_def(int(id))["category"]).is_equal("fusion")
	b.reset_filter("category")
	b.sort_opt.select(1)   # Name
	b.refresh()
	var names: Array = b.visible_ids().map(func(id): return String(CardDB.get_def(int(id))["name"]).to_lower())
	var sorted := names.duplicate()
	sorted.sort()
	assert_array(names).is_equal(sorted)


func test_search_matches_race_and_type_words() -> void:
	for d in CardDB.all():
		if d["type"] != null and String(d["type"]) != "":
			assert_bool(CardBrowser.matches(d, String(d["type"]), [], [], [], [])).is_true()
			break


func test_keyboard_moves_selection() -> void:
	var s := _screen()
	var ids := s.browser.visible_ids()
	s.browser.move_selection(1)
	assert_int(s.shown_id()).is_equal(int(ids[1]))
	s.browser.move_selection(-5)
	assert_int(s.shown_id()).is_equal(int(ids[0]))


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func test_escape_closes_inspector_first_then_backs_out_once() -> void:
	var s := _screen()
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	s.inspect_card(s.shown_id())
	s._input(_esc())
	assert_int(closed[0]).is_equal(0)
	CardInspector.close_all()
	s._input(_esc())
	s._input(_esc())
	assert_int(closed[0]).is_equal(1)
