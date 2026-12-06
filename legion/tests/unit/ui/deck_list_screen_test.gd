extends GdUnitTestSuite
## The Decks page (Gilt redesign, owner 5 Dec 2026, deck-list.png; owner feedback 6 Dec 2026, D2 / D11 /
## D12 / C4): My decks / Structure segments, compact deck tiles led by the New Deck tile, selection and
## opening, Copy, rename and Delete, the "cannot be played" warning, the record from the player's
## statistics, the Selected Deck panel's description box and deck composition. Uses the test deck file only.


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	DeckStore.save_deck("Alpha", [1, 1, 2])
	DeckStore.save_deck("Bravo", [3])


func after_test() -> void:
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
		{"deck": "Alpha", "won": true, "mode": "bot", "turns": 9, "t": 100},
		{"deck": "Alpha", "won": false, "mode": "lan", "turns": 7, "t": 300},
		{"deck": "Alpha", "won": null, "mode": "local", "turns": 5, "t": 200},
		{"deck": "Other", "won": true, "mode": "bot", "turns": 3, "t": 50}]}
	var st := DeckFacts.by_deck(data)
	assert_int(int(st["Alpha"]["w"])).is_equal(1)
	assert_int(int(st["Alpha"]["l"])).is_equal(1)
	assert_int(int(st["Alpha"]["last"])).is_equal(300)
	assert_array((st["Alpha"]["recent"] as Array).map(func(g): return int(g["t"]))).is_equal([300, 200, 100])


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


## D11: a tile is smaller than the 5 Dec 350 x 340 and shows the name and counts only: no Type tags, no
## race pennant, no "Played ..." line; the record and the disabled warning stay.
func test_tiles_are_compact_and_show_no_tags_or_last_played() -> void:
	var s := _screen()
	await get_tree().process_frame
	var t := s.tile("Alpha")
	assert_float(t.size.x * t.size.y).is_less(350.0 * 340.0 * 0.5)
	assert_array(t.find_children("*", "GiltTag", true, false)).is_empty()
	assert_bool(t.texts().any(func(x): return String(x).begins_with("Played"))).is_false()
	assert_array(t.texts()).is_equal(["ALPHA"])
	var meta: DeckListScreen.DeckCard.Meta = t.find_child("Meta", true, false)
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
	assert_array(st.curve).is_equal(DeckFacts.curve([1, 1, 2]))
	var avg := DeckFacts.avg_cost([1, 1, 2])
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


## D12: the description box under the title shows the saved description and saves what is typed.
func test_description_box_shows_and_saves_the_description() -> void:
	DeckStore.set_description("Bravo", "Aggro")
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Bravo")[0])
	var box := s.panel.description_box()
	assert_str(box.text).is_equal("Aggro")
	assert_bool(box.editable).is_true()
	box.text = "Aggro, then Hydra"
	box.text_changed.emit()
	box.commit()
	assert_str(DeckStore.description_of("Bravo")).is_equal("Aggro, then Hydra")
	assert_str(DeckStore.description_of("Alpha")).is_equal("")
	assert_array(DeckStore.list().filter(func(d): return d["name"] == "Bravo")[0]["cards"]).is_equal([3])


## Selecting another deck saves a description still being typed for the one shown before.
func test_switching_decks_saves_the_pending_description() -> void:
	var s := _screen()
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == "Alpha")[0])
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
