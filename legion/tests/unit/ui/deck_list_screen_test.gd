extends GdUnitTestSuite
## The Decks page (Gilt redesign, owner 5 Dec 2026, deck-list.png; owner feedback 6 Dec 2026, D2 / D11 /
## D12 / C4): My decks / Structure segments, compact deck tiles led by the New Deck tile, selection and
## opening, Copy, rename and Delete, the "cannot be played" warning, the record from the player's
## statistics, the Selected Deck panel's description box and deck composition. Uses the test deck file only.


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	DeckStore.save_deck("Alpha", [1, 1, 2])
	DeckStore.save_deck("Bravo", [3])
	# Complete decks: their Basic Units owned (owner, 11 Dec 2026: the basics are bought like every other card).
	CollectionFx.begin()
	CollectionFx.own([1, 2, 3], 2)


func after_test() -> void:
	CollectionFx.end()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _screen() -> DeckListScreen:
	var s := DeckListScreen.new()
	s.size = Vector2(1600, 1000)
	add_child(s)
	auto_free(s)
	return s


func test_lists_saved_decks_with_the_new_deck_tile_and_selects_the_first() -> void:
	var s := _screen()
	assert_int(s.tiles().size()).is_equal(2)
	assert_object(s.new_tile()).is_not_null()
	assert_bool(s.selected.is_empty()).is_false()
	assert_str(s.seg_mine.text).is_equal("My decks · 2")


func test_structure_segment_lists_the_structure_decks_read_only() -> void:
	var s := _screen()
	s.set_tab("structure")
	assert_int(s.tiles().size()).is_equal(Series.load_starters().size())
	assert_object(s.new_tile()).is_null()
	assert_bool(s.panel.delete_button.visible).is_false()
	assert_str(s.panel.edit_button.text).is_equal("Copy deck")


func test_first_click_selects_second_click_opens_the_builder() -> void:
	var s := _screen()
	var got := []
	s.open_requested.connect(func(n: String, cards: Array, kind: String): got.append([n, cards, kind]))
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	var t := s.tile("Bravo")
	t.pressed.emit()
	assert_str(String(s.selected["name"])).is_equal("Bravo")
	assert_int(got.size()).is_equal(0)
	t.pressed.emit()
	assert_int(got.size()).is_equal(1)
	assert_array(got[0]).is_equal(["Bravo", [3], "saved"])


func test_new_deck_tile_asks_for_an_empty_deck() -> void:
	var s := _screen()
	var got := []
	s.open_requested.connect(func(n: String, _c: Array, kind: String): got.append([n, kind]))
	s.new_tile().pressed.emit()
	assert_array(got).is_equal([["", "new"]])


func test_structure_deck_opens_as_an_unsaved_copy() -> void:
	var s := _screen()
	var got := []
	s.open_requested.connect(func(n: String, _c: Array, kind: String): got.append([n, kind]))
	s.set_tab("structure")
	s.open_selected()
	assert_str(String(got[0][0])).ends_with(" (copy)")
	assert_str(String(got[0][1])).is_equal("copy")


func test_copy_saves_a_named_copy_and_selects_it() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	s.copy_selected()
	assert_str(String(s.selected["name"])).is_equal("Alpha (copy)")
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	s.copy_selected()
	var names := DeckStore.list().map(func(d): return String(d["name"]))
	assert_bool(names.has("Alpha (copy)")).is_true()
	assert_bool(names.has("Alpha (copy) 2")).is_true()
	assert_array(DeckStore.list().filter(func(d): return d["name"] == "Alpha (copy) 2")[0]["cards"]).is_equal([1, 1, 2])


func test_rename_keeps_the_cards_and_refuses_a_taken_name() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	assert_bool(s.rename_selected("Bravo")).is_false()
	assert_bool(s.rename_selected("Charlie")).is_true()
	var e: Array = DeckStore.list().filter(func(d): return d["name"] == "Charlie")
	assert_array(e[0]["cards"]).is_equal([1, 1, 2])
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Alpha")).is_false()


func test_delete_removes_the_saved_deck() -> void:
	var s := _screen()
	s.delete_deck("Bravo")
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Bravo")).is_false()
	assert_object(s.tile("Bravo")).is_null()


func test_search_filters_the_tiles() -> void:
	var s := _screen()
	s.set_query("alp")
	assert_int(s.tiles().size()).is_equal(1)
	s.set_query("zzzz")
	assert_int(s.tiles().size()).is_equal(0)


func test_problem_names_why_a_deck_cannot_be_played() -> void:
	assert_str(DeckFacts.problem([])).is_equal("Empty")
	var big := []
	big.resize(DeckStore.MAX_CARDS + 3)
	big.fill(1)
	assert_str(DeckFacts.problem(big)).is_equal("3 over")
	assert_str(DeckFacts.problem([1, 2])).is_equal("")


func test_record_and_games_come_from_the_duels_by_deck_name() -> void:
	var data := {"duels": [
		{"deck": "Alpha", "won": true, "mode": "steam", "turns": 9, "t": 100},
		{"deck": "Alpha", "won": false, "mode": "lan", "turns": 7, "t": 300},
		{"deck": "Alpha", "won": null, "mode": "local", "turns": 5, "t": 200},   # a hot-seat row of an older build: not counted
		{"deck": "Other", "won": true, "mode": "bot", "turns": 3, "t": 50}]}
	var st := DeckFacts.by_deck(data)
	assert_int(int(st["Alpha"]["w"])).is_equal(1)
	assert_int(int(st["Alpha"]["l"])).is_equal(1)
	assert_int(int(st["Alpha"]["last"])).is_equal(300)
	assert_array((st["Alpha"]["recent"] as Array).map(func(g): return int(g["t"]))).is_equal([300, 100])


# ---------------------------------------------------------------- owner feedback 6 Dec 2026

## D2: New Deck is the first tile of the grid; the decks follow it.
func test_new_deck_is_the_first_tile() -> void:
	var s := _screen()
	var all := s.grid_tiles()
	assert_object(all[0]).is_same(s.new_tile())
	assert_int(all.size()).is_equal(3)
	assert_object(all[1]).is_same(s.tiles()[0])
	s.set_query("alp")   # still first while searching
	assert_object(s.grid_tiles()[0]).is_same(s.new_tile())


## D11: a tile shows the name and counts only: no Type tags, no race pennant, no "Played ..." line; the
## record and the disabled warning stay. DL5 (7 Dec 2026): tiles are square, four to a row.
func test_tiles_are_square_and_show_no_tags_or_last_played() -> void:
	var s := _screen()
	await get_tree().process_frame
	var t := s.tile("Alpha")
	assert_float(t.size.y).is_equal(t.size.x)
	assert_float(t.size.x).is_less_equal(270.0)
	assert_array(t.find_children("*", "GiltTag", true, false)).is_empty()
	assert_bool(t.texts().any(func(x): return String(x).begins_with("Played"))).is_false()
	assert_array(t.texts()).is_equal(["ALPHA"])
	var meta: DeckListTile.Meta = t.find_child("Meta", true, false)
	assert_int(meta.main + meta.extra).is_equal(3)


## D12: the panel has no Types row, no Avg Cost box and no Recent Games; Main / Extra (and Record when
## games are recorded) stay, with the deck composition under them.
func test_panel_boxes_and_composition() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	assert_array(s.panel.box_captions()).is_equal(["Main deck", "Extra deck"])
	assert_object(s.panel.find_child("RecentGames", true, false)).is_null()
	assert_array(s.panel.find_children("*", "GiltTag", true, false)).is_empty()
	var st := s.panel.stats()
	assert_object(st).is_not_null()
	assert_bool(st.is_visible_in_tree()).is_true()
	var want := DeckFacts.composition([1, 1, 2])
	assert_array(st.costs).is_equal(want["cost"])
	var avg: float = want["avg"]
	assert_str(st.avg_text()).is_equal("%.1f" % avg if avg > 0.0 else "–")
	s.panel.show_deck(s.selected, {"w": 2, "l": 1}, false)
	assert_array(s.panel.box_captions()).is_equal(["Main", "Extra", "Record"])


## C4: the panel's fanned cards do not turn over on hover.
func test_fan_cards_do_not_flip_on_hover() -> void:
	var s := _screen()
	var cards := s.panel.key_cards()
	assert_int(cards.size()).is_greater(0)
	for w in cards:
		assert_bool((w as CardWidget).flip_on_hover).is_false()
		(w as CardWidget).mouse_entered.emit()
		assert_float((w as CardWidget).flip_t).is_equal(0.0)


## D12 / DL3: the description under the title shows the saved description; its edit button opens the box,
## confirm saves what was typed.
func test_description_box_shows_and_saves_the_description() -> void:
	DeckStore.set_description("Bravo", "Aggro")
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Bravo")[0])
	var ed := s.panel.description_edit()
	var box := s.panel.description_box()
	assert_str(ed.label.text).is_equal("Aggro")
	assert_bool(ed.edit_button().visible).is_true()
	ed.edit_button().pressed.emit()
	assert_bool(ed.is_editing()).is_true()
	assert_bool(box.is_visible_in_tree()).is_true()
	assert_bool(box.editable).is_true()
	assert_str(box.text).is_equal("Aggro")
	box.text = "Aggro, then Hydra"
	box.text_changed.emit()
	assert_str(DeckStore.description_of("Bravo")).is_equal("Aggro")   # nothing saved while typing
	ed.confirm_button().pressed.emit()
	assert_bool(ed.is_editing()).is_false()
	assert_str(ed.label.text).is_equal("Aggro, then Hydra")
	assert_str(DeckStore.description_of("Bravo")).is_equal("Aggro, then Hydra")
	assert_str(DeckStore.description_of("Alpha")).is_equal("")
	assert_array(DeckStore.list().filter(func(d): return d["name"] == "Bravo")[0]["cards"]).is_equal([3])


## Selecting another deck saves a description still being typed for the one shown before.
func test_switching_decks_saves_the_pending_description() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	s.panel.description_edit().begin_edit()
	var box := s.panel.description_box()
	box.text = "Half typed"
	box.text_changed.emit()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Bravo")[0])
	assert_str(DeckStore.description_of("Alpha")).is_equal("Half typed")
	assert_str(box.text).is_equal("")


## Rename and Copy carry the description along.
func test_rename_and_copy_keep_the_description() -> void:
	DeckStore.set_description("Alpha", "Burn")
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	assert_bool(s.rename_selected("Charlie")).is_true()
	assert_str(DeckStore.description_of("Charlie")).is_equal("Burn")
	s.copy_selected()
	assert_str(DeckStore.description_of("Charlie (copy)")).is_equal("Burn")


## A structure deck has no description of its own: the box shows its theme, read only.
func test_structure_deck_shows_its_theme_read_only() -> void:
	var s := _screen()
	s.set_tab("structure")
	var box := s.panel.description_box()
	assert_str(box.text).is_equal(String(Series.load_starters()[int(s.selected["index"])].get("theme", "")))
	assert_bool(box.editable).is_false()
	assert_bool(s.panel.description_edit().edit_button().visible).is_false()
	assert_bool(s.panel.title_edit().edit_button().visible).is_false()


## DL3: an empty description reads "Description" at rest; cancel drops what was typed; Esc cancels too.
func test_description_placeholder_and_cancel() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	var ed := s.panel.description_edit()
	assert_str(ed.label.text).is_equal("Description")
	assert_str(s.panel.description_box().placeholder_text).is_equal("Description")
	ed.begin_edit()
	assert_bool(ed.confirm_button().visible).is_true()
	assert_bool(ed.cancel_button().visible).is_true()
	assert_bool(ed.edit_button().visible).is_false()
	s.panel.description_box().text = "Never mind"
	ed.cancel_button().pressed.emit()
	assert_bool(ed.is_editing()).is_false()
	assert_str(DeckStore.description_of("Alpha")).is_equal("")
	assert_str(ed.label.text).is_equal("Description")
	ed.begin_edit()
	s.panel.description_box().text = "Also never mind"
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	s._input(esc)
	assert_bool(ed.is_editing()).is_false()
	assert_str(DeckStore.description_of("Alpha")).is_equal("")


## DL3: the title behaves the same: edit button, confirm renames, cancel keeps the name, a taken name keeps
## the editor open with the reason.
func test_title_edit_confirm_cancel_and_taken_name() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	var ed := s.panel.title_edit()
	assert_str(ed.label.text).is_equal("ALPHA")
	ed.edit_button().pressed.emit()
	assert_bool(s.panel.renaming()).is_true()
	s.panel.rename_field().text = "Zulu"
	ed.cancel_button().pressed.emit()
	assert_bool(s.panel.renaming()).is_false()
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Alpha")).is_true()
	ed.begin_edit()
	s.panel.rename_field().text = "Bravo"
	ed.confirm_button().pressed.emit()
	assert_bool(s.panel.renaming()).is_true()   # taken: still editing
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Alpha")).is_true()
	s.panel.rename_field().text = "Zulu"
	ed.confirm_button().pressed.emit()
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Zulu")).is_true()
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Alpha")).is_false()
	assert_str(s.panel.title_edit().label.text).is_equal("ZULU")
	assert_bool(s.panel.renaming()).is_false()


## DL4: the fanned cards splay out on hover and gather back when the pointer leaves (at once under Reduce
## motion, eased otherwise).
func test_fan_splays_on_hover() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
	await get_tree().process_frame
	var cards := s.panel.key_cards()
	assert_int(cards.size()).is_greater(1)
	var x0: Array = cards.map(func(w): return (w as Control).position.x)
	var r0: Array = cards.map(func(w): return (w as Control).rotation)
	s.panel.find_child("KeyCards", true, false).mouse_entered.emit()
	assert_float(s.panel.splay_amount()).is_equal(1.0)
	var spread_before := absf(float(x0[0]) - float(x0[1]))
	var spread_after := absf((cards[0] as Control).position.x - (cards[1] as Control).position.x)
	assert_float(spread_after).is_greater(spread_before)
	assert_float(absf((cards[0] as Control).rotation)).is_greater(absf(float(r0[0])))
	s.panel.find_child("KeyCards", true, false).mouse_exited.emit()
	assert_float(s.panel.splay_amount()).is_equal(0.0)
	assert_float((cards[0] as Control).position.x).is_equal_approx(float(x0[0]), 0.01)
	UIStyle.reduce_motion = false
	s.panel.set_splayed(true)
	assert_float(s.panel.splay_amount()).is_less(1.0)
	await get_tree().create_timer(DeckListScreen.DeckPanel.SPLAY_TIME + 0.15).timeout
	assert_float(s.panel.splay_amount()).is_equal(1.0)
	UIStyle.reduce_motion = was


## DL6: the deck search sits left of the My decks / Structure segments.
func test_search_leads_the_filter_row() -> void:
	var s := _screen()
	var row := s.search.get_parent()
	assert_int(s.search.get_index()).is_less(s.seg_mine.get_index())
	assert_int(s.seg_mine.get_index()).is_less(s.seg_structure.get_index())
	assert_object(s.seg_mine.get_parent()).is_same(row)


## DL2: the panel shows the composition as the shared bar charts.
func test_panel_uses_the_composition_charts() -> void:
	var s := _screen()
	await get_tree().process_frame
	assert_object(s.panel.stats()).is_instanceof(DeckCompositionCharts)
	assert_int(DeckCompositionCharts.columns_for(s.panel.stats().size.x)).is_equal(2)


## G1 (7 Dec 2026): bot games count in no deck record.
func test_bot_games_count_in_no_deck_record() -> void:
	var data := {"duels": [{"deck": "Alpha", "won": true, "mode": "bot", "t": 5}, {"deck": "Alpha", "won": false, "mode": "lan", "t": 6},
		{"deck": "Bravo", "won": true, "mode": "bot", "t": 7}]}
	var by := DeckFacts.by_deck(data)
	assert_int(int(by["Alpha"]["w"])).is_equal(0)
	assert_int(int(by["Alpha"]["l"])).is_equal(1)
	assert_bool(by.has("Bravo")).is_false()
