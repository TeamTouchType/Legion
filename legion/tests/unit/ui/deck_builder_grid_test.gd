extends GdUnitTestSuite
## DeckBuilder (F03-24 grid, F15-F24 production pass; Gilt redesign 5 Dec 2026, deck-builder.png; owner
## feedback 6 Dec 2026, D8-D10, D12): one cell per card, a catalogue click selects and adds a copy, a deck
## card click selects and removes one, + / - on the shown card, caps, canonical order, the deck as one small
## card per copy, the hover back preview, the composition behind its button (count / curve / Types / races /
## categories / average), the description, Esc.
## Backs up and restores the player's saved decks.

var _backup: String = ""
var _had_file: bool = false


func before_test() -> void:
	_had_file = FileAccess.file_exists(DeckStore.PATH)
	_backup = FileAccess.get_file_as_string(DeckStore.PATH) if _had_file else ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))
	# Card collection (10 Dec 2026): a custom deck holds only copies owned; these tests own three of every card.
	CollectionFx.begin()
	CollectionFx.own_every(3)


func after_test() -> void:
	CardInspector.close_all()
	CollectionFx.end()
	if _had_file:
		var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
		f.store_string(_backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DeckStore.PATH))


func _builder() -> DeckBuilder:
	var db := DeckBuilder.new()
	add_child(db)
	auto_free(db)
	return db


## Two catalogue cards with the same name stem (e.g. Basic Mage Water / Light) but different Types.
func _variants() -> Array:
	var seen := {}
	for d in CardDB.all():
		if d["category"] != "basic_unit":
			continue
		var stem := String(d["name"]).split(" (")[0]
		if seen.has(stem):
			return [seen[stem], int(d["id"])]
		seen[stem] = int(d["id"])
	return []


## 2026-11-24: CardDB.all() is in sheet index order and Draw Virus (44, disabled: shown but never addable) is
## index 1, so the fixtures take the first card that is not disabled.
func _first(extra: bool) -> int:
	for d in CardDB.all():
		if CardDB.is_extra_category(d["category"]) == extra and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


func _fill(id: int, n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(id)
	return a


func _contains_text(n: Node, needle: String) -> bool:
	if (n is Label and (n as Label).text.contains(needle)) or (n is Button and (n as Button).text.contains(needle)):
		return n.is_visible_in_tree()
	for c in n.get_children():
		if _contains_text(c, needle):
			return true
	return false


func test_grid_has_one_cell_per_catalogue_card() -> void:
	var db := _builder()
	# 2026-12-03: the grid also holds the transformation-only forms; batch 2 (FB-5) lists them by
	# default (Transformed ticked) and hides the disabled cards (Disabled unticked).
	assert_int(db.browser.grid.get_child_count()).is_equal(CardDB.all().size())
	# D1 (7 Dec 2026): the Basic Units are hidden until Basic is lit.
	assert_int(db.visible_cell_count()).is_equal(CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"])) \
		and String(d["category"]) != "basic_unit").size())
	db.set_filters("zzzz-no-such-card")
	assert_int(db.visible_cell_count()).is_equal(0)


func test_left_click_selects_exact_variant_and_adds_one() -> void:
	var db := _builder()
	var v := _variants()
	assert_int(v.size()).is_equal(2)
	var w := db.cell_widget(v[1])
	w.pressed.emit(w)
	assert_int(db.preview_id()).is_equal(v[1])
	assert_int(int(db.counts.get(v[1], 0))).is_equal(1)
	assert_int(int(db.counts.get(v[0], 0))).is_equal(0)
	w.pressed.emit(w)
	assert_int(int(db.counts.get(v[1], 0))).is_equal(2)
	assert_bool(db.dirty).is_true()


func test_selecting_without_click_does_not_edit() -> void:
	var db := _builder()
	var v := _variants()
	db.show_preview(v[0])
	db.browser.select(v[1])
	assert_int(db.preview_id()).is_equal(v[1])
	assert_bool(db.counts.is_empty()).is_true()
	assert_bool(db.dirty).is_false()


func test_keys_add_and_remove_edit_the_shown_card() -> void:
	var db := _builder()
	var v := _variants()
	db.show_preview(v[1])
	db.ui_add()
	db.ui_add()
	assert_int(int(db.counts.get(v[1], 0))).is_equal(2)
	assert_int(int(db.counts.get(v[0], 0))).is_equal(0)
	assert_str(db.cell_count_text(v[1])).is_equal("2/3 in deck")   # Basic Units are owned copy by copy (11 Dec 2026)
	db.ui_remove()
	assert_int(int(db.counts.get(v[1], 0))).is_equal(1)
	db.ui_remove()
	assert_bool(db.ui_remove()).is_false()   # already zero: no negative count
	assert_bool(db.counts.has(v[1])).is_false()
	assert_str(db.cell_count_text(v[1])).is_equal("")


## F2 (2026-10-20): no Add / Remove buttons on the builder (a click adds, a row click removes; Add To Deck
## lives only in the Card Details).
func test_builder_has_no_add_or_remove_buttons() -> void:
	var db := _builder()
	for b in db.find_children("*", "BaseButton", true, false):
		var t := String(b.get("text")) if b.get("text") != null else ""
		assert_bool(t.to_lower() in ["add to deck", "remove one", "add one"]).is_false()


## Gilt redesign: the deck panel's AP CURVE counts the deck's AP cards per cost (0-3, 4+) and TYPES its
## copies per Type, most common first.
func test_curve_and_types_follow_the_deck() -> void:
	# Arrange: a 1 AP card and the dearest AP card of another Type.
	var db := _builder()
	var a := -1
	var b := -1
	for d in CardDB.collectible():
		if not CardDB.is_disabled(int(d["id"])) and d["cost_kind"] == "ap" and d["cost"] != null and d["type"] != null and int(d["cost"]) == 1:
			a = int(d["id"])
			break
	for d in CardDB.collectible():
		if CardDB.is_disabled(int(d["id"])) or d["cost_kind"] != "ap" or d["cost"] == null or d["type"] == null:
			continue
		if d["type"] != CardDB.get_def(a)["type"] and (b < 0 or int(d["cost"]) > int(CardDB.get_def(b)["cost"])):
			b = int(d["id"])
	# Act
	db.add_card(a, 3)
	db.add_card(b, 1)
	# Assert
	var want := [0, 3, 0, 0, 0]
	want[mini(int(CardDB.get_def(b)["cost"]), 4)] += 1
	assert_array(db.curve_values()).is_equal(want)
	var types := db.type_values()
	assert_array(types[0]).is_equal([String(CardDB.get_def(a)["type"]), 3])
	assert_array(types[1]).is_equal([String(CardDB.get_def(b)["type"]), 1])
	assert_str(db.count_text()).is_equal("4")


## H26 (21 Oct): no "In your deck" text tag; the pips under the card show the copies (lit diamonds).
func test_copies_show_as_pips_not_a_text_tag() -> void:
	var db := _builder()
	var id := _first(false)
	db.show_preview(id)
	assert_bool(_contains_text(db, "in your deck")).is_false()
	assert_bool(_contains_text(db, "In your deck")).is_false()
	db.ui_add()
	assert_bool(_contains_text(db, "In your deck")).is_false()
	assert_int(db.browser.pips(id).lit).is_equal(1)
	assert_bool(db.browser.pips(id).dim).is_false()


## F2: hovering a catalogue card shows it in the details pane without selecting or editing.
func test_hovering_a_catalogue_card_shows_its_details() -> void:
	var db := _builder()
	var v := _variants()
	db.show_preview(v[0])
	db.browser.card_hovered.emit(v[1])
	await get_tree().create_timer(0.15).timeout
	assert_int(db.preview_id()).is_equal(v[1])
	assert_int(db.browser.selected_id).is_equal(v[0])   # hovering does not select
	assert_bool(db.counts.is_empty()).is_true()
	assert_bool(db.dirty).is_false()


## F2 decision: when the pointer leaves, the pane keeps the last hovered card.
func test_pointer_leaving_keeps_the_last_hovered_card() -> void:
	var db := _builder()
	var v := _variants()
	db.hover_card(v[1])
	db.browser.cell_widget(v[1]).mouse_exited.emit()
	assert_int(db.preview_id()).is_equal(v[1])


## F2: a click or arrow selection takes the pane back from an earlier hover, and + acts on what is shown.
func test_selection_overrides_hover_and_plus_edits_the_shown_card() -> void:
	var db := _builder()
	var v := _variants()
	db.hover_card(v[0])
	db.browser.select(v[1])
	assert_int(db.preview_id()).is_equal(v[1])
	db.hover_card(v[0])
	db.ui_add()
	assert_int(int(db.counts.get(v[0], 0))).is_equal(1)
	assert_int(int(db.counts.get(v[1], 0))).is_equal(0)


func test_no_plus_minus_buttons_on_entries() -> void:
	var db := _builder()
	var id := _first(false)
	db.add_card(id, 2)
	for n in [db.browser.cell(id), db.deck_widget(id).get_parent()]:
		for c in n.find_children("*", "Button", true, false):
			assert_bool((c as Control).is_visible_in_tree()).is_false()


## D9 (owner, 6 Dec 2026): copies are not stacked; the quantity reads as one deck card per copy.
func test_quantity_reads_as_deck_cards_and_pips_sit_below_the_card() -> void:
	var db := _builder()
	var id := _first(false)
	db.add_card(id, 3)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(db.deck_tiles_of(id).size()).is_equal(3)
	var pips: Control = db.browser.pips(id)
	assert_float(pips.get_global_rect().position.y).is_greater_equal(db.cell_widget(id).get_global_rect().end.y)
	assert_str(db.cell_count_text(id)).is_equal("3/3 in deck")


func test_right_click_inspects_without_changing_deck() -> void:
	var db := _builder()
	var id := int(CardDB.all()[0]["id"])
	var w := db.cell_widget(id)
	w.right_pressed.emit(w)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_bool(db.counts.is_empty()).is_true()
	assert_bool(db.dirty).is_false()


func test_save_load_rename_round_trip() -> void:
	var db := _builder()
	var v := _variants()
	db.add_card(v[0], 2)
	db.add_card(v[1])
	db.deck_name_edit.text = "Grid Deck"
	assert_bool(db.save()).is_true()
	db.new_deck()
	assert_bool(db.counts.is_empty()).is_true()
	var saved: Dictionary = DeckStore.list()[0]
	db.load_cards(saved["name"], saved["cards"])
	assert_int(int(db.counts.get(v[0], 0))).is_equal(2)
	assert_int(int(db.counts.get(v[1], 0))).is_equal(1)
	db.deck_name_edit.text = "Renamed Deck"
	assert_bool(db.rename_loaded()).is_true()
	assert_int(DeckStore.list().size()).is_equal(1)
	assert_str(DeckStore.list()[0]["name"]).is_equal("Renamed Deck")
	assert_int(DeckStore.list()[0]["cards"].size()).is_equal(3)


func test_unnamed_save_shows_inline_error_by_name_field() -> void:
	var db := _builder()
	db.add_card(_first(false))
	assert_bool(db.save()).is_false()
	assert_str(db.name_error()).contains("name")
	assert_bool(db._name_err.is_visible_in_tree()).is_true()
	assert_bool(db._status_panel.visible).is_false()
	db.deck_name_edit.text_changed.emit("x")
	assert_str(db.name_error()).is_equal("")


func test_deck_tile_click_selects_and_removes_one() -> void:
	var db := _builder()
	var id := _first(false)
	var other := _first(true)
	db.show_preview(other)
	db.add_card(id, 3)
	var w := db.deck_widget(id)
	w.pressed.emit(w)
	assert_int(db.preview_id()).is_equal(id)
	assert_int(int(db.counts[id])).is_equal(2)
	w.pressed.emit(w)
	assert_int(int(db.counts[id])).is_equal(1)
	db.ui_remove()
	assert_object(db.deck_widget(id)).is_null()
	assert_int(db.preview_id()).is_equal(id)


func test_main_and_extra_sections_and_catalogue_mark() -> void:
	var db := _builder()
	var main := _first(false)
	var extra := _first(true)
	db.add_card(main)
	db.add_card(extra, 3)
	assert_bool(db._sections["main"]["box"].visible).is_true()
	assert_bool(db._sections["extra"]["box"].visible).is_true()
	assert_str((db._sections["extra"]["value"] as Label).text).is_equal("3")
	assert_int(db.browser.pips(extra).lit).is_equal(3)
	# Card collection (10 Dec 2026): copies in the deck of the copies owned (three each here).
	assert_str(db.cell_count_text(extra)).is_equal("3/3 in deck")
	assert_object(db.deck_widget(extra).get_parent()).is_equal(db._sections["extra"]["list"])


## F17: deck tiles follow canonical catalogue order, not insertion order, across edits and loads.
func test_deck_order_is_catalogue_order_regardless_of_insertion() -> void:
	var db := _builder()
	var mains := []
	for d in CardDB.all():
		if not CardDB.is_extra_category(d["category"]) and not CardDB.is_disabled(int(d["id"])):
			mains.append(int(d["id"]))
		if mains.size() == 5:
			break
	for id in [mains[4], mains[1], mains[3], mains[0], mains[2]]:
		db.add_card(id)
	var flow: GridContainer = db._sections["main"]["list"]
	var order := flow.get_children().map(func(t): return int(t.card_id))
	assert_array(order).is_equal(mains)
	db.remove_card(mains[2])
	db.add_card(mains[2])
	order = flow.get_children().map(func(t): return int(t.card_id))
	assert_array(order).is_equal(mains)
	db.set_filters("zzzz")   # filtering the catalogue never reorders the deck
	order = flow.get_children().map(func(t): return int(t.card_id))
	assert_array(order).is_equal(mains)


func test_catalogue_sorted_uses_index_not_id() -> void:
	assert_array(DeckBuilder.catalogue_sorted([5, 9, 2], {9: 0, 2: 1, 5: 2})).is_equal([9, 2, 5])
	assert_array(DeckBuilder.catalogue_sorted([7, 1], {1: 0})).is_equal([1, 7])


## F16: Add becomes unavailable at 99 combined or 15 Extra; nothing goes past the caps.
func test_caps_block_add_through_availability() -> void:
	var main := _first(false)
	var extra := _first(true)
	CollectionFx.own([extra], 20)   # enough copies that the caps, not the copies owned, stop the adds
	CollectionFx.own([main], 100)
	var db := _builder()
	assert_int(db.add_card(extra, 20)).is_equal(15)
	db.show_preview(extra)
	assert_bool(db.can_add_shown()).is_false()
	assert_bool(db.ui_add()).is_false()
	assert_int(int(db.counts[extra])).is_equal(15)
	assert_int(db.add_card(main, 100)).is_equal(84)
	db.show_preview(main)
	assert_bool(db.can_add_shown()).is_false()
	assert_int(DeckBuilder.counts_to_cards(db.counts).size()).is_equal(99)
	db.ui_remove()
	assert_bool(db.can_add_shown()).is_true()


## Existing oversized saves open intact, can shrink, and cannot be saved until legal.
func test_oversized_save_loads_intact_and_save_waits_until_legal() -> void:
	var db := _builder()
	var main := _first(false)
	DeckStore.save_deck("Legacy", _fill(main, 101))
	db.load_cards("Legacy", DeckStore.list()[0]["cards"])
	assert_int(int(db.counts[main])).is_equal(101)
	assert_bool(db.save()).is_false()
	assert_str(db.name_error()).contains("99")
	assert_int(DeckStore.list()[0]["cards"].size()).is_equal(101)
	db.remove_card(main)
	db.remove_card(main)
	assert_bool(db.save()).is_true()
	assert_int(DeckStore.list()[0]["cards"].size()).is_equal(99)


## F16: a growing count never moves the deck's name (the count sits at the panel's right end).
func test_count_growth_never_moves_the_name() -> void:
	CollectionFx.own([_first(false)], 60)   # a Basic Unit: owned copy by copy since 11 Dec 2026
	var db := _builder()
	db.title_edit().set_value("Stable")
	await get_tree().process_frame
	await get_tree().process_frame
	var x0 := db.title_edit().label.get_global_rect().position.x
	db.add_card(_first(false), 9)
	await get_tree().process_frame
	var x1 := db.title_edit().label.get_global_rect().position.x
	db.add_card(_first(false), 50)
	await get_tree().process_frame
	var x2 := db.title_edit().label.get_global_rect().position.x
	assert_str(db.count_text()).is_equal("59")
	assert_float(x1).is_equal(x0)
	assert_float(x2).is_equal(x0)


## F15: no catalogue count and no "Click to..." instructions.
func test_no_count_or_instruction_clutter() -> void:
	var db := _builder()
	assert_bool(_contains_text(db, "of %d cards" % CardDB.all().size())).is_false()
	assert_bool(_contains_text(db, "click a card")).is_false()
	assert_bool(_contains_text(db, "Click to")).is_false()


## F23 (Gilt redesign): the saved / structure lists, Delete and Copy live on the Decks page
## (deck_list_screen_test); the builder edits one deck: a saved one, a copy, or a new one.
func test_open_saved_copy_and_new_set_what_is_loaded() -> void:
	var db := _builder()
	db.add_card(_first(false))
	db.deck_name_edit.text = "Mine"
	assert_bool(db.save()).is_true()
	db.new_deck()
	assert_bool(db.has_saved_deck_loaded()).is_false()
	assert_bool(db.open_saved("Mine")).is_true()
	assert_bool(db.has_saved_deck_loaded()).is_true()
	assert_bool(db.save_button().disabled).is_true()      # nothing to save
	db.start_copy("Starter (copy)", [1, 2])
	assert_bool(db.has_saved_deck_loaded()).is_false()
	assert_bool(db.dirty).is_false()   # DS2: an untouched copy has nothing to ask about...
	assert_bool(db.save_button().disabled).is_false()   # ...but it is not saved yet
	assert_bool(db.open_saved("No such deck")).is_false()


func _esc() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	return e


## F21: Esc = Back (with the unsaved question); with an inspector open it only closes that.
func test_escape_runs_back_flow_and_respects_inspector() -> void:
	var db := _builder()
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	var id := _first(false)
	db.inspect_card(id)
	db._input(_esc())
	assert_int(closed[0]).is_equal(0)
	CardInspector.close_all()
	db.add_card(id)   # unsaved edits: Esc asks first
	db._input(_esc())
	assert_int(closed[0]).is_equal(0)
	assert_bool(db._modal_open()).is_true()
	db._input(_esc())   # Esc again cancels the question
	await get_tree().process_frame
	assert_bool(db._modal_open()).is_false()
	assert_int(closed[0]).is_equal(0)
	db.dirty = false
	db._input(_esc())
	db._input(_esc())   # never navigates twice
	assert_int(closed[0]).is_equal(1)


## F24: rapid UI edits land in the data immediately, one per click, never negative.
func test_rapid_ui_edits_are_exact() -> void:
	var db := _builder()
	var id := _first(false)
	CollectionFx.own([id], 12)   # a Basic Unit: owned copy by copy since 11 Dec 2026
	db.show_preview(id)
	for i in 12:
		db.ui_add()
	assert_int(int(db.counts[id])).is_equal(12)
	for i in 20:
		db.ui_remove()
	assert_bool(db.counts.has(id)).is_false()
	assert_object(db.deck_widget(id)).is_null()


func test_dominant_types_ranks_by_frequency() -> void:
	var water := -1
	var fire := -1
	for d in CardDB.all():
		if d["type"] == "Water" and water < 0:
			water = int(d["id"])
		if d["type"] == "Fire" and fire < 0:
			fire = int(d["id"])
	assert_array(DeckBuilder.dominant_types([fire, water, water])).is_equal(["Water", "Fire"])


## F19: deck-construction stats show the value, a dynamic stat reads "?"; owner G7 (7 Dec 2026): no base
## line outside a game (the stats are the base); live-match panels keep it where a stat differs.
func test_construction_stats_have_no_base_split() -> void:
	var db := _builder()
	var dyn := -1
	var plain := -1
	for d in CardDB.all():
		if d["category"] in ["spell", "trap", "power"]:
			continue                      # 2026-11-24: index order puts Spells first; a dynamic stat is a unit's
		if d["race"] != null and d["atk"] == null and dyn < 0:
			dyn = int(d["id"])
		if d["race"] != null and d["atk"] != null and plain < 0:
			plain = int(d["id"])
	var ins := db.inspect_card(plain)
	var info := ins.details()
	assert_bool(info.all_text().contains("ATK %s" % str(CardDB.get_def(plain)["atk"]))).is_true()
	for b in info.find_children("*", "CardStatBox", true, false):
		assert_str((b as CardStatBox).note_text()).is_empty()
	assert_int(info.count_text("Base:")).is_equal(0)
	CardInspector.close_all()
	var ins2 := db.inspect_card(dyn)
	assert_int(ins2.details().count_text("ATK ?")).is_equal(1)
	var live: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	live.show_card(MatchView.summary_view(Series.card_summary(plain)))
	assert_int(live.count_text("Base:")).is_equal(2)


# ---------------------------------------------------------------- owner feedback 6 Dec 2026

func _first_n(extra: bool, n: int) -> Array:
	var out := []
	for d in CardDB.all():
		if CardDB.is_extra_category(d["category"]) == extra and not CardDB.is_disabled(int(d["id"])) \
				and not CardBrowser.is_transform_only(int(d["id"])):
			out.append(int(d["id"]))
		if out.size() == n:
			break
	return out


## D9: one small card front per copy, copies side by side in catalogue order, Main and Extra apart; a
## removal takes one card away.
func test_one_deck_card_per_copy_in_two_sections() -> void:
	var db := _builder()
	var m := _first_n(false, 2)
	var e := _first(true)
	db.add_card(m[1], 2)
	db.add_card(m[0], 3)
	db.add_card(e, 2)
	var main_list: GridContainer = db._sections["main"]["list"]
	var extra_list: GridContainer = db._sections["extra"]["list"]
	assert_array(main_list.get_children().map(func(t): return int(t.card_id))).is_equal([m[0], m[0], m[0], m[1], m[1]])
	assert_array(extra_list.get_children().map(func(t): return int(t.card_id))).is_equal([e, e])
	assert_int(db.deck_tiles().size()).is_equal(7)
	for t in db.deck_tiles():
		assert_bool(t is CardWidget).is_true()
		assert_bool((t as CardWidget).flip_on_hover).is_false()
	db.remove_card(m[0])
	await get_tree().process_frame
	assert_int(db.deck_tiles_of(m[0]).size()).is_equal(2)
	assert_int(main_list.get_child_count()).is_equal(4)


## D8 (6 Dec) made the deck panel thin; owner, 8 Dec 2026: the card list keeps its width at the left and the deck
## panel takes the rest (ui_feedback_2026_12_08_test); the deck's cards keep the card's aspect.
func test_deck_panel_is_wide_beside_the_list_and_its_cards_keep_their_aspect() -> void:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	var db := DeckBuilder.new()
	host.add_child(db)
	for i in 3:
		await get_tree().process_frame
	assert_float(db._panel.size.x).is_greater(500.0)
	assert_float(db.browser.size.x).is_equal_approx(DeckBuilder.CATALOGUE_W, 1.0)
	db.add_card(_first(false), 5)
	await get_tree().process_frame
	await get_tree().process_frame
	var t: Control = db.deck_tiles()[0]
	assert_float(t.size.x / t.size.y).is_equal_approx(GiltCardFace.ASPECT, 0.01)


## D9: hovering a deck card floats its rules back (the flipped side) beside the panel; leaving hides it.
func test_hovering_a_deck_card_shows_its_back() -> void:
	var db := _builder()
	var id := _first(false)
	db.add_card(id, 2)
	await get_tree().process_frame
	assert_object(db.hover_preview()).is_null()
	var t := db.deck_widget(id)
	t.mouse_entered.emit()
	var p := db.hover_preview()
	assert_object(p).is_not_null()
	assert_int(int(p.view.get("id", -1))).is_equal(id)
	assert_float(p.flip_t).is_equal(1.0)
	assert_bool(p.flip_on_hover).is_false()
	assert_float(t.flip_t).is_equal(0.0)   # the deck card itself stays face up
	t.mouse_exited.emit()
	# Owner, 18 Dec 2026 (#6): it holds for PREVIEW_HOLD s after the pointer leaves.
	await get_tree().create_timer(DeckCardGrid.PREVIEW_HOLD + 0.15).timeout
	assert_object(db.hover_preview()).is_null()


## The deck card keeps the row's other interaction: right-click opens the details without editing.
func test_deck_card_right_click_inspects_without_editing() -> void:
	var db := _builder()
	var id := _first(false)
	db.add_card(id, 2)
	db.dirty = false
	var t := db.deck_widget(id)
	t.right_pressed.emit(t)
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_int(int(db.counts[id])).is_equal(2)
	assert_bool(db.dirty).is_false()


## D10: the composition is hidden by default; the chart button shows and hides it; Esc hides it first.
func test_stats_are_hidden_by_default_behind_the_chart_button() -> void:
	var db := _builder()
	var closed := [0]
	db.closed.connect(func(): closed[0] += 1)
	assert_bool(db.stats_shown()).is_false()
	assert_bool(db.stats().is_visible_in_tree()).is_false()
	db.stats_button().button_pressed = true
	assert_bool(db.stats_shown()).is_true()
	assert_bool(db.stats().is_visible_in_tree()).is_true()
	db.stats_button().button_pressed = false
	assert_bool(db.stats_shown()).is_false()
	db.set_stats_shown(true)
	db._input(_esc())
	assert_bool(db.stats_shown()).is_false()
	assert_int(closed[0]).is_equal(0)


## D10: the composition counts races and categories (a Basic unit counts as a Unit) and the average cost.
func test_stats_count_races_categories_and_average() -> void:
	var db := _builder()
	var unit := -1
	var basic := -1
	var spell := -1
	for d in CardDB.collectible():
		if CardDB.is_disabled(int(d["id"])) or d["cost_kind"] != "ap" or d["cost"] == null:
			continue
		if unit < 0 and d["category"] == "unit" and d["race"] != null:
			unit = int(d["id"])
		if basic < 0 and d["category"] == "basic_unit" and d["race"] != null:
			basic = int(d["id"])
		if spell < 0 and d["category"] == "spell":
			spell = int(d["id"])
	db.add_card(unit, 2)
	db.add_card(basic, 1)
	db.add_card(spell, 1)
	var cards := DeckBuilder.counts_to_cards(db.counts)
	var st := db.stats()
	assert_array(st.races).is_equal(DeckFacts.race_counts(cards))
	assert_array(st.categories).is_equal([["unit", 3], ["spell", 1]])
	var want := (2.0 * float(CardDB.get_def(unit)["cost"]) + float(CardDB.get_def(basic)["cost"]) + float(CardDB.get_def(spell)["cost"])) / 4.0
	assert_float(st.avg).is_equal_approx(want, 0.0001)
	assert_str(st.avg_text()).is_equal("%.1f" % want)


## D12: the description under the name is part of the deck: editing it makes the deck dirty, Save Deck
## stores it, opening the deck shows it, an old deck opens with an empty box.
func test_description_is_saved_and_loaded_with_the_deck() -> void:
	var db := _builder()
	db.add_card(_first(false))
	db.deck_name_edit.text = "Described"
	assert_bool(db.save()).is_true()
	assert_bool(db.dirty).is_false()
	var box := db.description_box()
	box.text = "Hold the line, then fuse."
	box.text_changed.emit()
	assert_bool(db.dirty).is_true()
	assert_bool(db.save_button().disabled).is_false()
	assert_bool(db.save()).is_true()
	assert_str(DeckStore.description_of("Described")).is_equal("Hold the line, then fuse.")
	db.new_deck()
	assert_str(db.description()).is_equal("")
	assert_bool(db.open_saved("Described")).is_true()
	assert_str(db.description()).is_equal("Hold the line, then fuse.")
	assert_bool(db.dirty).is_false()
	var f := FileAccess.open(DeckStore.PATH, FileAccess.WRITE)
	f.store_string('[{"name": "Old", "cards": [1]}]')
	f = null
	assert_bool(db.open_saved("Old")).is_true()
	assert_str(db.description()).is_equal("")


## Boundary: the description box takes at most 280 characters.
func test_description_box_stops_at_280_characters() -> void:
	var db := _builder()
	var box := db.description_box()
	box.text = "y".repeat(300)
	box.text_changed.emit()
	assert_int(box.text.length()).is_equal(DeckStore.MAX_DESCRIPTION)


## Renaming the loaded deck keeps its description.
func test_rename_keeps_the_description() -> void:
	var db := _builder()
	db.add_card(_first(false))
	db.deck_name_edit.text = "First"
	db.description_box().set_value("Notes")
	assert_bool(db.save()).is_true()
	db.deck_name_edit.text = "Second"
	assert_bool(db.rename_loaded()).is_true()
	assert_str(DeckStore.description_of("Second")).is_equal("Notes")


## Opening the builder tells Steam friends the player is building a deck (a no-op without Steam).
func test_opening_the_builder_sets_deck_building_presence() -> void:
	SteamBridge.set_presence("online")
	_builder()
	assert_str(String(SteamBridge.presence["state"])).is_equal("deck_building")


## Owner, 9 Dec 2026, batch 4: removing a card shows a toast at the bottom with Undo; Undo puts the copies back.
func test_batch4_removing_a_card_shows_an_undo_toast_that_puts_it_back() -> void:
	var db := _builder()
	db.size = Vector2(1600, 1000)
	var id := int(CardDB.all().filter(func(d): return String(d["category"]) == "unit" and not CardDB.is_disabled(int(d["id"])))[0]["id"])
	db.add_card(id, 2)
	db._select(id)
	assert_bool(db.undo_toast.visible).is_false()
	assert_bool(db.ui_remove()).is_true()
	assert_bool(db.ui_remove()).is_true()
	assert_bool(db.undo_toast.visible).is_true()
	assert_int(db.undo_toast.copies).is_equal(2)
	assert_int(int(db.counts.get(id, 0))).is_equal(0)
	await await_idle_frame()
	# At the bottom centre.
	var r := db.undo_toast.get_rect()
	assert_float(absf(r.get_center().x - db.size.x / 2.0)).is_less(2.0)
	assert_float(absf(r.end.y - (db.size.y - DeckUndoToast.BOTTOM))).is_less(2.0)
	db.undo_toast.undo_button().pressed.emit()
	assert_int(int(db.counts.get(id, 0))).is_equal(2)
	assert_bool(db.undo_toast.visible).is_false()


## Owner, 9 Dec 2026, batch 4: the composition shows inline above the deck's cards, not over them.
func test_batch4_the_composition_is_inline_above_the_cards() -> void:
	var db := _builder()
	var box := db.find_child("StatsOverlay", true, false) as Control
	assert_object(box).is_not_null()
	assert_str(String(box.get_parent().name)).is_equal("DeckContent")
	assert_int(box.get_index()).is_equal(0)
	assert_bool(box is GiltPanel).is_false()
