extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list (design/ui-feedback-2026-12-07b.md), decks:
##   B2  a deck's description shows on its tile in the deck list (a one-line excerpt)
##   B4  Save deck returns to the deck list, which opens on the saved deck
##   B5  the composition's cost chart shows only the costs the deck has
##   B6  a click on the deck's title or description opens its editor (deck list and builder)
##   B8  a "Recently created" sort; decks carry a created time (old ones dated from the file); the sort is
##       remembered across screens and restarts
## Uses the test deck file and the test settings file only.


func before_test() -> void:
	assert_str(DeckStore.PATH).is_equal(DeckStore.TEST_PATH)   # never the player's decks
	assert_str(DeckStore.PREFS_PATH).is_equal(UserSettings.TEST_PATH)   # never the player's settings
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string("[]")
	f = null
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	DeckListScreen._focus_next = ""


func after_test() -> void:
	CardInspector.close_all()
	DeckListScreen._focus_next = ""
	DeckStore.set_sort_mode(DeckStore.SORT_PLAYED)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _screen() -> DeckListScreen:
	var s := DeckListScreen.new()
	s.size = Vector2(1600, 1000)
	add_child(s)
	auto_free(s)
	return s


func _builder() -> DeckBuilder:
	var db := DeckBuilder.new()
	add_child(db)
	auto_free(db)
	return db


func _names(s: DeckListScreen) -> Array:
	return s.tiles().map(func(t): return (t as DeckListTile).deck_name())


func _pick(s: DeckListScreen, n: String) -> void:
	s.select_deck(s.shown_decks().filter(func(d): return d["name"] == n)[0])


## The first collectible card (not disabled) with AP cost `c`.
func _ap_card(c: int) -> int:
	for d in CardDB.all():
		if String(d["cost_kind"]) == "ap" and d["cost"] != null and int(d["cost"]) == c and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


func _click() -> InputEventMouseButton:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	return mb


# ---------------------------------------------------------------- B2

func test_b2_tile_shows_a_one_line_excerpt_of_the_description() -> void:
	DeckStore.save_deck("Alpha", [1, 2], "Burn first,\n\nask   later.")
	DeckStore.save_deck("Bravo", [3])
	var s := _screen()
	await await_idle_frame()
	assert_str(s.tile("Alpha").description_text()).is_equal("Burn first, ask later.")
	assert_bool(s.tile("Alpha").texts().has("Burn first, ask later.")).is_true()
	assert_str(s.tile("Bravo").description_text()).is_equal("")
	assert_array(s.tile("Bravo").texts()).is_equal(["BRAVO"])


func test_b2_excerpt_is_capped_and_trimmed_with_an_ellipsis_when_long() -> void:
	var long := "word ".repeat(80)
	var ex := DeckListTile.excerpt(long)
	assert_int(ex.length()).is_less_equal(DeckListTile.DESC_CHARS)
	assert_bool(ex.contains("\n")).is_false()
	DeckStore.save_deck("Long", [1], long)
	var s := _screen()
	await await_idle_frame()
	var lbl := s.tile("Long").find_child("Description", true, false) as Label
	assert_int(lbl.text_overrun_behavior).is_equal(TextServer.OVERRUN_TRIM_ELLIPSIS)
	assert_bool(lbl.clip_text).is_true()
	# One line: the label is no taller than one line of its font, inside the tile.
	assert_float(lbl.size.y).is_less(DeckListTile.DESC_SIZE * 2.0)
	assert_float(lbl.get_global_rect().end.x).is_less_equal(s.tile("Long").get_global_rect().end.x)


func test_b2_tile_follows_a_description_saved_in_the_panel() -> void:
	DeckStore.save_deck("Alpha", [1, 2])
	var s := _screen()
	_pick(s, "Alpha")
	var ed := s.panel.description_edit()
	ed.begin_edit()
	s.panel.description_box().text = "Tempo"
	ed.confirm()
	assert_str(s.tile("Alpha").description_text()).is_equal("Tempo")


func test_b2_structure_tiles_show_their_theme() -> void:
	var s := _screen()
	s.set_tab("structure")
	var st: Dictionary = Series.load_starters()[0]
	var t := s.tile(String(st["name"]))
	assert_str(t.description_text()).is_equal(DeckListTile.excerpt(String(st.get("theme", ""))))


# ---------------------------------------------------------------- B4

func test_b4_save_deck_returns_to_the_deck_list_on_the_saved_deck() -> void:
	var db := _builder()
	db.new_deck()
	db.add_card(1, 2)
	db.title_edit().begin_edit()
	db.deck_name_edit.text = "Fresh"
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	db.save_button().pressed.emit()
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Fresh")).is_true()
	await await_idle_frame()
	assert_int(closed[0]).is_equal(1)
	assert_bool(db.is_leaving()).is_true()
	# The next deck list opens on it.
	DeckStore.save_deck("Aardvark", [3])
	var s := _screen()
	assert_str(String(s.selected["name"])).is_equal("Fresh")
	assert_str(DeckListScreen._focus_next).is_equal("")


func test_b4_a_save_that_fails_stays_in_the_builder() -> void:
	var db := _builder()
	db.new_deck()
	db.add_card(1)
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	db.save_button().pressed.emit()   # no name
	await await_idle_frame()
	assert_int(closed[0]).is_equal(0)
	assert_bool(db.is_leaving()).is_false()
	assert_str(db.name_error()).is_not_empty()


func test_b4_a_rename_on_save_also_returns() -> void:
	DeckStore.save_deck("Old", [1, 2])
	var db := _builder()
	db.open_saved("Old")
	db.title_edit().begin_edit()
	db.deck_name_edit.text = "New"
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	db.save_button().pressed.emit()
	await await_idle_frame()
	assert_int(closed[0]).is_equal(1)
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "New")).is_true()
	assert_bool(DeckStore.list().any(func(d): return d["name"] == "Old")).is_false()


# ---------------------------------------------------------------- B5

func test_b5_cost_chart_has_only_the_costs_the_deck_has() -> void:
	var one := _ap_card(1)
	var three := _ap_card(3)
	assert_int(one).is_greater(0)
	assert_int(three).is_greater(0)
	var ch: DeckCompositionCharts = auto_free(DeckCompositionCharts.new())
	ch.set_cards([one, one, three])
	assert_array(ch.entries("cost")).is_equal([["1", 2], ["3", 1]])
	assert_array(ch.bar_names()["costs"]).is_equal(["1", "3"])
	assert_array(DeckFacts.composition([three, one, one])["cost"]).is_equal([[1, 2], [3, 1]])


func test_b5_cost_chart_leaves_out_cards_without_an_ap_cost() -> void:
	var fusion := -1
	for d in CardDB.all():
		if String(d["cost_kind"]) == "fusion":
			fusion = int(d["id"])
			break
	var ch: DeckCompositionCharts = auto_free(DeckCompositionCharts.new())
	ch.set_cards([fusion, _ap_card(0)])
	assert_array(ch.entries("cost")).is_equal([["0", 1]])


# ---------------------------------------------------------------- B6

func test_b6_clicking_the_title_or_description_opens_the_editor_in_the_deck_list() -> void:
	DeckStore.save_deck("Alpha", [1, 2], "Aggro")
	var s := _screen()
	_pick(s, "Alpha")
	var title := s.panel.title_edit()
	title.label.gui_input.emit(_click())
	assert_bool(title.is_editing()).is_true()
	title.cancel()
	var desc := s.panel.description_edit()
	desc.label.gui_input.emit(_click())
	assert_bool(desc.is_editing()).is_true()
	assert_str(s.panel.description_box().text).is_equal("Aggro")


func test_b6_clicking_the_text_opens_the_editor_in_the_builder() -> void:
	var db := _builder()
	db.new_deck()
	db.title_edit().label.gui_input.emit(_click())
	assert_bool(db.title_edit().is_editing()).is_true()
	db.title_edit().cancel()
	# The empty description reads "Description": a click on it opens the editor too.
	assert_str(db.description_edit().label.text).is_equal("Description")
	db.description_edit().label.gui_input.emit(_click())
	assert_bool(db.description_edit().is_editing()).is_true()


## A left press at global `p` (as the viewport delivers it to _input).
func _press_at(p: Vector2) -> InputEventMouseButton:
	var mb := _click()
	mb.position = p
	mb.global_position = p
	return mb


func test_click_off_saves_the_description_being_edited_in_the_deck_list() -> void:
	# Owner (7 Dec 2026): a click anywhere off the open name / description editor saves it.
	DeckStore.save_deck("Alpha", [1, 2], "Aggro")
	var s := _screen()
	_pick(s, "Alpha")
	await get_tree().process_frame
	var ed := s.panel.description_edit()
	ed.begin_edit()
	s.panel.description_box().text = "Tempo"
	await get_tree().process_frame
	# A press on the editor itself keeps it open.
	ed._input(_press_at(ed.get_global_rect().get_center()))
	assert_bool(ed.is_editing()).is_true()
	# A press off it saves.
	ed._input(_press_at(Vector2(4, 4)))
	assert_bool(ed.is_editing()).is_false()
	assert_str(ed.value).is_equal("Tempo")
	assert_str(DeckStore.description_of("Alpha")).is_equal("Tempo")


func test_click_off_takes_the_name_being_edited_in_the_builder() -> void:
	var db := _builder()
	db.new_deck()
	await get_tree().process_frame
	var ed := db.title_edit()
	ed.begin_edit()
	db.deck_name_edit.text = "Night Raid"
	await get_tree().process_frame
	ed._input(_press_at(ed.get_global_rect().end + Vector2(40, 200)))
	assert_bool(ed.is_editing()).is_false()
	assert_str(ed.value).is_equal("Night Raid")


func test_click_off_a_taken_name_keeps_the_editor_open() -> void:
	DeckStore.save_deck("Alpha", [1, 2])
	DeckStore.save_deck("Beta", [1, 2])
	var s := _screen()
	_pick(s, "Alpha")
	await get_tree().process_frame
	var ed := s.panel.title_edit()
	ed.begin_edit()
	(ed.input as LineEdit).text = "Beta"
	await get_tree().process_frame
	ed._input(_press_at(Vector2(4, 4)))
	assert_bool(ed.is_editing()).is_true()


func test_b6_read_only_text_does_not_open_and_hover_lights_the_pencil() -> void:
	var s := _screen()
	s.set_tab("structure")
	var title := s.panel.title_edit()
	title.label.gui_input.emit(_click())
	assert_bool(title.is_editing()).is_false()
	assert_int(title.label.mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)
	s.set_tab("mine")
	DeckStore.save_deck("Alpha", [1])
	s.refresh()
	_pick(s, "Alpha")
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	title = s.panel.title_edit()
	assert_int(title.label.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	title.label.mouse_entered.emit()
	assert_float(title.text_hover()).is_equal(1.0)
	assert_bool(title.edit_button().is_lit()).is_true()
	title.label.mouse_exited.emit()
	assert_float(title.text_hover()).is_equal(0.0)
	assert_bool(title.edit_button().is_lit()).is_false()
	UIStyle.reduce_motion = was


# ---------------------------------------------------------------- B8

func test_b8_sort_menu_offers_recently_created() -> void:
	var s := _screen()
	var labels: Array = []
	for i in s.sort_select.item_count:
		labels.append(s.sort_select.get_item_text(i))
	assert_array(labels).is_equal(["Last played", "Recently created", "Name", "Cards"])


func test_b8_recently_created_puts_the_newest_first_and_edits_do_not_move_a_deck() -> void:
	DeckStore.save_deck("A", [1])
	DeckStore.save_deck("B", [2])
	DeckStore.save_deck("C", [3])
	DeckStore.save_deck("A", [1, 1], "edited")   # saved again: still the oldest
	var s := _screen()
	s.set_sort(DeckStore.SORT_CREATED)
	assert_array(_names(s)).is_equal(["C", "B", "A"])
	# A rename keeps the deck's time; a copy is a new deck.
	_pick(s, "B")
	assert_bool(s.rename_selected("Bee")).is_true()
	assert_array(_names(s)).is_equal(["C", "Bee", "A"])
	_pick(s, "A")
	s.copy_selected()
	assert_array(_names(s)).is_equal(["A (copy)", "C", "Bee", "A"])


func test_b8_created_times_are_kept_and_never_repeat() -> void:
	DeckStore.save_deck("A", [1])
	DeckStore.save_deck("B", [1])
	var a := _created_of("A")
	var b := _created_of("B")
	assert_int(a).is_greater(0)
	assert_int(b).is_greater(a)
	DeckStore.set_description("A", "x")
	DeckStore.save_deck("A", [1, 2])
	assert_int(_created_of("A")).is_equal(a)
	assert_bool(DeckStore.rename_deck("A", "Z")).is_true()
	assert_int(_created_of("Z")).is_equal(a)
	assert_bool(DeckStore.rename_deck("Z", "B")).is_false()   # taken
	assert_bool(DeckStore.rename_deck("Nope", "Q")).is_false()


func test_b8_old_decks_without_a_created_time_are_dated_from_the_file_in_list_order() -> void:
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string('[{"name": "First", "cards": [1]}, {"name": "Second", "cards": [2]}, {"name": "Third", "cards": [3]}]')
	f = null
	var mtime := int(FileAccess.get_modified_time(DeckStore.PATH)) * 1000
	var list := DeckStore.list()
	var t: Array = list.map(func(d): return int(d["created"]))
	assert_int(int(t[0])).is_less(int(t[1]))
	assert_int(int(t[1])).is_less(int(t[2]))
	assert_int(int(t[2])).is_less_equal(mtime)
	assert_int(int(t[0])).is_greater(mtime - 1000)
	# Written back once: the file now holds the times.
	var raw = JSON.parse_string(FileAccess.get_file_as_string(DeckStore.PATH))
	assert_int(int(raw[0]["created"])).is_equal(int(t[0]))
	# A deck made now is newer than all of them.
	DeckStore.save_deck("New", [4])
	var s := _screen()
	s.set_sort(DeckStore.SORT_CREATED)
	assert_array(_names(s)).is_equal(["New", "Third", "Second", "First"])


func test_b8_the_chosen_sort_is_remembered_across_screens_and_restarts() -> void:
	DeckStore.save_deck("A", [1])
	DeckStore.save_deck("B", [1, 1, 1])
	var s := _screen()
	assert_str(s.sort_mode()).is_equal(DeckStore.SORT_PLAYED)
	var i_cards := DeckStore.sort_keys().find(DeckStore.SORT_CARDS)
	s.sort_select.select(i_cards)   # as a click in the menu (OptionButton: select, then item_selected)
	s.sort_select.item_selected.emit(i_cards)
	assert_str(DeckStore.sort_mode()).is_equal(DeckStore.SORT_CARDS)
	# Kept in the settings file (a restart reads it back).
	var cf := ConfigFile.new()
	assert_int(cf.load(DeckStore.PREFS_PATH)).is_equal(OK)
	assert_str(String(cf.get_value(DeckStore.PREFS_SECTION, DeckStore.PREFS_SORT_KEY, ""))).is_equal(DeckStore.SORT_CARDS)
	# Another screen opens on it.
	var again := _screen()
	assert_str(again.sort_mode()).is_equal(DeckStore.SORT_CARDS)
	assert_str(again.sort_select.get_item_text(again.sort_select.selected)).is_equal("Cards")
	assert_array(_names(again)).is_equal(["B", "A"])


func test_b8_an_unknown_saved_sort_falls_back_to_last_played() -> void:
	var cf := ConfigFile.new()
	cf.load(DeckStore.PREFS_PATH)
	cf.set_value(DeckStore.PREFS_SECTION, DeckStore.PREFS_SORT_KEY, "nonsense")
	cf.save(DeckStore.PREFS_PATH)
	assert_str(DeckStore.sort_mode()).is_equal(DeckStore.SORT_PLAYED)


func test_b8_structure_decks_keep_their_catalogue_order_when_sorted_by_created() -> void:
	var s := _screen()
	s.set_tab("structure")
	s.set_sort(DeckStore.SORT_CREATED)
	var want: Array = Series.load_starters().map(func(st): return String(st["name"]))
	assert_array(_names(s)).is_equal(want)


func test_b8_last_played_puts_played_decks_first_then_the_newest() -> void:
	var decks := [{"name": "Old", "cards": [], "created": 1, "index": 0}, {"name": "Played", "cards": [], "created": 2, "index": 1},
		{"name": "Newest", "cards": [], "created": 3, "index": 2}]
	var stats := {"Played": {"last": 500}}
	var out := DeckListScreen.sort_decks(decks, DeckStore.SORT_PLAYED, stats)
	assert_array(out.map(func(d): return d["name"])).is_equal(["Played", "Newest", "Old"])


func _created_of(deck_name: String) -> int:
	return int(DeckStore.list().filter(func(d): return d["name"] == deck_name)[0]["created"])
