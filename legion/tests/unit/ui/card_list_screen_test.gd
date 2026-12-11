extends GdUnitTestSuite
## Card list screen (F14) and the shared CardBrowser: search, filters, sort, inspection, no-results
## state, keyboard navigation and Esc = Back. Owner feedback 6 Dec 2026 (D5, Q4): no preview pane, six
## cards per row (B3, 7 Dec 2026) filling the page width, no selection glow. Owner, 11 Dec 2026: a left click (or
## Enter) buys a locked card / customises an owned one (collection_gating_2026_12_11_test), selecting nothing; I
## inspects from the keyboard.


const GEMS := "user://test_card_list_screen_gems.cfg"


func after_test() -> void:
	CardInspector.close_all()
	for d in get_tree().root.find_children("BuyCardDialog", "BuyCardDialog", true, false):
		d.free()
	CollectionFx.end()
	if PlayerProfile.path_override == GEMS:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GEMS))
		PlayerProfile.path_override = ""
		PlayerProfile.reset_cache()
		GemBank.reset_cache()


## Points the purse at a test file of its own holding `n` gems.
func _gems(n: int) -> void:
	PlayerProfile.path_override = GEMS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GEMS))
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	GemBank.set_total(n)


func _screen() -> CardListScreen:
	var s := CardListScreen.new()
	add_child(s)
	auto_free(s)
	return s


## A Collection laid out at the game's 1600 x 1000 layout.
func _laid_out() -> CardListScreen:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var s := CardListScreen.new()
	host.add_child(s)
	for i in 4:
		await get_tree().process_frame
	return s


## Cards the list shows by default: every card (the transformation-only forms too, playtest 2 Dec
## 2026) but the disabled ones (2026-12-03 batch 2 FB-5: Disabled unticked by default) and the Basic Units
## (D1, 7 Dec 2026: hidden until Basic is lit).
func _default_count() -> int:
	return CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"])) \
		and String(d["category"]) != "basic_unit").size()


func test_opens_with_every_card_and_nothing_selected() -> void:
	var s := _screen()
	assert_int(s.browser.visible_count()).is_equal(_default_count())
	assert_int(s.browser.selected_id).is_equal(-1)
	for id in s.browser.visible_ids():
		assert_bool(CardDB.is_disabled(int(id))).is_false()


## D5: no right preview pane; the browser takes the page.
func test_no_preview_pane() -> void:
	var s := await _laid_out()
	assert_object(s.find_child("SelectedPanel", true, false)).is_null()
	assert_object(s.find_child("PreviewCard", true, false)).is_null()
	var panels := s.find_children("*", "GiltPanel", true, false)
	for p in panels:
		assert_bool(s.browser.filter_menu.popover.is_ancestor_of(p)).is_true()   # only the Filters popup's
	# The grid runs to the page's right margin (the scroll bar sits beyond the cards' 48 px margin).
	var r := s.browser.get_global_rect()
	assert_float(r.end.x).is_equal(1600.0 - CardListScreen.RIGHT)


## D5 / owner B3 (7 Dec 2026): six cards per row, filling the page width at the card's proportions, full rows
## edge to edge.
func test_six_cards_per_row_fill_the_page() -> void:
	var s := await _laid_out()
	var b := s.browser
	assert_int(b.columns()).is_equal(6)
	var ids := b.visible_ids()
	var first := b.cell_widget(int(ids[0])).get_global_rect()
	var sixth := b.cell_widget(int(ids[5])).get_global_rect()
	var seventh := b.cell_widget(int(ids[6])).get_global_rect()
	assert_float(first.position.x).is_equal(CollectionUi.LEFT)
	assert_float(sixth.position.y).is_equal(first.position.y)
	assert_float(seventh.position.y).is_greater(first.end.y)
	assert_float(seventh.position.x).is_equal(first.position.x)
	# Bigger than the old 206 px cards, the Gilt card's aspect, the sixth card ending near the 48 px margin.
	var cs := b.card_size()
	assert_float(cs.x).is_greater(220.0)
	assert_float(absf(cs.x / cs.y - GiltCardFace.ASPECT)).is_less(0.01)
	assert_float(sixth.end.x).is_between(1600.0 - CollectionUi.LEFT - 12.0, 1600.0 - CollectionUi.LEFT + 1.0)


func test_tabs_read_cards_and_decks_and_sort_reads_default() -> void:
	# 2026-12-03 batch 2 (owner FB-3); Gilt redesign 5 Dec 2026 (owner answer 6); owner DL1 (7 Dec 2026): the
	# card list is the CARDS tab of the top bar, beside DECKS.
	var s := _screen()
	assert_str(CollectionUi.tab_text(s.header, CollectionUi.TAB_COLLECTION)).is_equal("CARDS")
	assert_str(CollectionUi.tab_text(s.header, CollectionUi.TAB_DECKS)).is_equal("DECKS")
	assert_bool(s.header.tabs[CollectionUi.TAB_COLLECTION].active).is_true()
	assert_str(s.browser.sort_opt.get_item_text(0)).is_equal("Default")   # #43 (10 Dec 2026 b): was "Sort"
	assert_str(String(s.browser.sort_opt.get_item_metadata(0))).is_equal("index")
	assert_str(s.browser.sort_opt.get_item_text(s.browser.sort_opt.selected)).is_equal("Default")


func test_go_to_a_disabled_card_ticks_disabled() -> void:
	var s := _screen()
	var dis: Array = CardDB.all().filter(func(d): return CardDB.is_disabled(int(d["id"])))
	assert_int(dis.size()).is_greater(0)
	var id := int(dis[0]["id"])
	assert_bool(s.browser.is_shown(id)).is_false()
	await s.go_to_card(id)
	assert_bool(s.browser.is_shown(id)).is_true()
	assert_bool(s.browser.shows_disabled()).is_true()
	assert_int(s.browser.selected_id).is_equal(id)


## Owner Q4 (6 Dec 2026): a left click selects nothing (no selection glow, no details); owner, 11 Dec 2026: it now
## acts (a locked card is bought in one click, so it takes the pointing hand). Right-click opens the Card Details modal.
func test_left_click_selects_nothing_and_right_click_inspects() -> void:
	CollectionFx.begin()
	_gems(0)
	var s := _screen()
	var id := -1
	for d in CardDB.collectible():
		if String(d["category"]) != "basic_unit" and not CardDB.is_disabled(int(d["id"])):
			id = int(d["id"])
			break
	var w := s.browser.cell_widget(id)
	var clicks := [0]
	s.browser.card_clicked.connect(func(_id): clicks[0] += 1)
	w.pressed.emit(w)
	assert_int(clicks[0]).is_equal(1)
	assert_object(s.find_child("BuyCardDialog", true, false)).is_null()   # a locked card: no confirmation
	assert_int(s.browser.selected_id).is_equal(-1)
	assert_bool(s.browser.is_selected_cell(id)).is_false()
	assert_int(CardInspector.open_count()).is_equal(0)
	assert_int(w.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	w.right_pressed.emit(w)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(CardInspector.topmost().card()["id"])).is_equal(id)


## D5: the Collection draws no selection glow, even for a card selected in code or by the keys.
func test_no_selection_glow() -> void:
	var s := _screen()
	var id := int(s.browser.visible_ids()[3])
	s.browser.select(id)
	assert_int(s.browser.selected_id).is_equal(id)
	assert_bool(s.browser.show_selection()).is_false()
	assert_bool(s.browser.is_selected_cell(id)).is_false()
	assert_bool((s.browser._cells[id]["glow"] as Control).visible).is_false()


func test_decks_tab_asks_for_the_deck_list_once() -> void:
	var s := _screen()
	var n := [0]
	s.decks_requested.connect(func(): n[0] += 1)
	s.header.tab_selected.emit(CollectionUi.TAB_DECKS)
	s.header.tab_selected.emit(CollectionUi.TAB_DECKS)
	assert_int(n[0]).is_equal(1)


func test_foot_counts_the_collectable_cards() -> void:
	var s := _screen()
	# Card collection (10 Dec 2026): the cards the player has (a copy owned, or free) of the collectable cards.
	assert_str(s.collected_label.text).is_equal("%d of %d cards collected" % [CardListScreen.collected_count(), CardDB.collectible().size()])
	var id := int(s.browser.visible_ids()[0])
	var n := CardCollection.owned_count(id)
	assert_str(s.browser.pips(id).text).is_equal("×%d" % n if n > 0 else "")
	assert_bool(s.browser.pips(id).dots).is_false()   # D1: the text alone


func test_search_and_no_results_state() -> void:
	var s := _screen()
	s.browser.set_query("dragon")
	var n := s.browser.visible_count()
	assert_int(n).is_greater(0)
	assert_int(n).is_less(CardDB.all().size())
	s.browser.set_query("zzzz-no-such-card")
	assert_int(s.browser.visible_count()).is_equal(0)
	assert_bool(s.browser._no_match.visible).is_true()
	s.browser.clear_filters()
	assert_int(s.browser.visible_count()).is_equal(_default_count())
	assert_bool(s.browser._no_match.visible).is_false()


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


## The arrow keys still walk the cards (the card moved to wears the hover look, no selection glow); Enter does what
## a click does (owner, 11 Dec 2026) and I opens its details.
func test_keyboard_moves_selection_and_i_inspects() -> void:
	CollectionFx.begin()
	_gems(1000)
	var s := _screen()
	var ids := s.browser.visible_ids()
	s.browser.move_selection(1)
	assert_int(s.browser.selected_id).is_equal(int(ids[0]))   # the first press lands on the first card
	s.browser.move_selection(1)
	assert_int(s.browser.selected_id).is_equal(int(ids[1]))
	assert_int(s.browser.keyboard_focus()).is_equal(int(ids[1]))
	assert_bool(s.browser.cell_widget(int(ids[1])).hovered).is_true()
	assert_bool(s.browser.cell_widget(int(ids[0])).hovered).is_false()
	s.browser.move_selection(-5)
	assert_int(s.browser.selected_id).is_equal(int(ids[0]))
	var key := InputEventKey.new()
	key.keycode = KEY_I
	key.pressed = true
	s.browser._unhandled_key_input(key)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(CardInspector.topmost().card()["id"])).is_equal(int(ids[0]))
	CardInspector.close_all()
	var was_locked := OwnershipUi.is_locked(int(ids[0]))
	s.browser.card_activated.emit(int(ids[0]))
	if was_locked:
		assert_int(CardCollection.owned_count(int(ids[0]))).is_equal(1)   # Enter unlocks it at once, like a click
	else:
		assert_object(s.customise).is_not_null()


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


func test_escape_closes_inspector_first_then_backs_out_once() -> void:
	var s := _screen()
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	s.inspect_card(int(s.browser.visible_ids()[0]))
	s._input(_esc())
	assert_int(closed[0]).is_equal(0)
	CardInspector.close_all()
	s._input(_esc())
	s._input(_esc())
	assert_int(closed[0]).is_equal(1)


## D4: Esc closes the Filters popup and does not leave the screen.
func test_escape_closes_the_filters_popup_first() -> void:
	var s := await _laid_out()
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	s.browser.set_filters_open(true)
	assert_bool(s.browser.filters_open()).is_true()
	s._input(_esc())
	assert_int(closed[0]).is_equal(0)
	s.browser.filter_menu.popover._input(_esc())
	assert_bool(s.browser.filters_open()).is_false()
	s._input(_esc())
	assert_int(closed[0]).is_equal(1)
