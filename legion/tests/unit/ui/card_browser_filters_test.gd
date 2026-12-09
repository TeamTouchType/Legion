extends GdUnitTestSuite
## 2026-12-03 (owner: "Within Card Catalogue & Add Exact Card, the filters need to be multi-select");
## batch 2 (FB-1 / FB-4 / FB-5): CardBrowser's category / Type / Race / cost filters are tick boxes,
## all ticked by default (OR within a filter, AND across filters; all ticked = no filtering, none = no
## card), each list ending in a Clear all / Select all button row; a browser that lists the
## transformation-only forms has Transformed / Disabled ticks (Transformed on, Disabled off by
## default). Clear filters resets all of it. Owner feedback D4 (6 Dec 2026): one Filters button whose
## popup holds every filter as a graphic (Type rings, race pennants, category frames, cost gems, the
## Transformed / Disabled marks) and Clear filters.
## Expectations are counted from CardDB so card data changes do not break them.


func before_test() -> void:
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false


func _browser(with_transform_only: bool = false, pool: Array = []) -> CardBrowser:
	var b: CardBrowser = auto_free(CardBrowser.new(true))
	b.include_transform_only = with_transform_only
	b.pool = pool
	b.size = Vector2(900, 700)
	add_child(b)
	return b


func _str(v: Variant) -> String:
	return String(v) if v != null else ""


## Two Types that collectible cards actually have, and the cards of each.
func _two_types() -> Array:
	var by := {}
	for d in CardDB.collectible():
		var t := _str(d["type"])
		if t != "":
			by[t] = by.get(t, 0) + 1
	var keys := by.keys()
	assert_int(keys.size()).is_greater_equal(2)
	return [String(keys[0]), String(keys[1])]


func _count(pred: Callable, defs: Array = CardDB.collectible()) -> int:
	var n := 0
	for d in defs:
		if pred.call(d):
			n += 1
	return n


# ---------------------------------------------------------------- matches(): pure logic

func test_matches_two_values_in_one_filter_accepts_either() -> void:
	# Arrange
	var types := _two_types()
	var da: Dictionary = CardDB.collectible().filter(func(d): return _str(d["type"]) == types[0])[0]
	var db: Dictionary = CardDB.collectible().filter(func(d): return _str(d["type"]) == types[1])[0]
	# Act / Assert
	assert_bool(CardBrowser.matches(da, "", [], types, [], [])).is_true()
	assert_bool(CardBrowser.matches(db, "", [], types, [], [])).is_true()
	assert_bool(CardBrowser.matches(db, "", [], [types[0]], [], [])).is_false()


func test_matches_across_filters_requires_every_filter() -> void:
	# Arrange: a card with both a Type and a Race, and a Race it does not have.
	var d: Dictionary = CardDB.collectible().filter(func(x): return _str(x["type"]) != "" and _str(x["race"]) != "")[0]
	var other_race := ""
	for r in CardDB.RACES:
		if String(r) != _str(d["race"]):
			other_race = String(r)
			break
	# Act / Assert
	assert_bool(CardBrowser.matches(d, "", [], [d["type"]], [d["race"]], [])).is_true()
	assert_bool(CardBrowser.matches(d, "", [], [d["type"]], [other_race], [])).is_false()
	assert_bool(CardBrowser.matches(d, "", [], [d["type"]], [other_race, d["race"]], [])).is_true()


func test_matches_empty_filters_accept_every_card() -> void:
	for d in CardDB.all():
		assert_bool(CardBrowser.matches(d, "", [], [], [], [])).is_true()
		# A plain "" (the pre-2026-12-03 form, still used by DeckBuilder.matches) is "any" too.
		assert_bool(CardBrowser.matches(d, "", "", "", "", "")).is_true()


func test_matches_cost_values_are_ored() -> void:
	# Arrange: an AP card.
	var d: Dictionary = CardDB.collectible().filter(func(x): return x["cost_kind"] == "ap" and x["cost"] != null and int(x["cost"]) < 5)[0]
	var own := "ap:%d" % int(d["cost"])
	# Act / Assert
	assert_bool(CardBrowser.matches(d, "", [], [], [], ["kind:fusion"])).is_false()
	assert_bool(CardBrowser.matches(d, "", [], [], [], ["kind:fusion", own])).is_true()
	assert_bool(CardBrowser.matches(d, "", [], [], [], ["ap:%d" % (int(d["cost"]) + 1)])).is_false()


# ---------------------------------------------------------------- the browser's filters
# 2026-12-03 batch 2 (owner FB-1 / FB-4): tick boxes only, every value ticked by default, a
# "Clear all" / "Select all" button row last; closed label Any / one name / Multiple / No.


## Cards a browser lists with its default ticks: Disabled unticked hides the disabled cards (a
## browser that holds the forms, FB-5); every card of `defs` otherwise.
func _default_count(defs: Array, has_special: bool) -> int:
	return defs.filter(func(d): return not has_special or not CardDB.is_disabled(int(d["id"]))).size()


func test_filters_start_with_every_value_ticked_and_no_any_row() -> void:
	# Arrange / Act
	var b := _browser()
	# Assert
	for f in [b.cat_filter, b.type_filter, b.race_filter, b.cost_filter]:
		var mf := f as CardBrowser.MultiFilter
		var p := mf.get_popup()
		assert_bool(mf.all_ticked()).is_true()
		assert_int(mf.values().size()).is_equal(mf.options.size())
		# Rows: one tick box per value, a separator, the button row; no "Any ..." row.
		assert_int(p.item_count).is_equal(mf.options.size() + 2)
		for i in mf.options.size():
			assert_bool(p.is_item_checkable(i)).is_true()
			assert_bool(p.is_item_checked(i)).is_true()
			assert_bool(p.get_item_text(i).begins_with("Any")).is_false()
		assert_bool(p.is_item_separator(mf.options.size())).is_true()
		assert_int(mf.button_index()).is_equal(p.item_count - 1)
		assert_bool(p.is_item_checkable(mf.button_index())).is_false()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


func test_set_filter_two_types_shows_cards_of_either() -> void:
	# Arrange
	var b := _browser()
	var types := _two_types()
	var want := _count(func(d): return types.has(_str(d["type"])))
	# Act
	b.set_filter("type", types)
	# Assert
	assert_int(b.visible_count()).is_equal(want)
	for id in b.visible_ids():
		assert_bool(types.has(_str(CardDB.get_def(int(id))["type"]))).is_true()
	assert_array(b.filter_values("type")).is_equal(types)


func test_set_filter_type_and_race_shows_only_cards_with_both() -> void:
	# Arrange
	var b := _browser()
	var types := _two_types()
	var races := ["Dragon", "Mage"]
	var want := _count(func(d): return types.has(_str(d["type"])) and races.has(_str(d["race"])))
	# Act
	b.set_filter("type", types)
	b.set_filter("race", races)
	# Assert
	assert_int(b.visible_count()).is_equal(want)
	for id in b.visible_ids():
		var d := CardDB.get_def(int(id))
		assert_bool(types.has(_str(d["type"])) and races.has(_str(d["race"]))).is_true()


func test_all_ticked_filters_nothing_and_none_ticked_shows_no_card() -> void:
	# Arrange: every Type ticked lets cards without a Type (Spells ...) through too.
	var b := _browser()
	var untyped := _count(func(d): return _str(d["type"]) == "")
	assert_int(untyped).is_greater(0)
	# Act / Assert
	b.set_filter("type", Array(CardDB.ELEMENTS))
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())
	b.set_filter("type", [])
	assert_int(b.visible_count()).is_equal(0)
	assert_bool(b._no_match.visible).is_true()
	b.reset_filter("type")
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())
	assert_bool(b.type_filter.all_ticked()).is_true()


func test_closed_label_any_one_multiple_none() -> void:
	var b := _browser()
	# All ticked.
	assert_str(b.cat_filter.text).is_equal("All Categories")
	assert_str(b.type_filter.text).is_equal("Any Type")
	assert_str(b.race_filter.text).is_equal("All Races")
	assert_str(b.cost_filter.text).is_equal("Any cost")
	# Exactly one: its name.
	b.set_filter("type", ["Fire"])
	assert_str(b.type_filter.text).is_equal("Fire")
	b.set_filter("category", ["fusion"])
	assert_str(b.cat_filter.text).is_equal(String(UIStyle.CATEGORY_NAMES["fusion"]))
	# Several, not all.
	b.set_filter("type", ["Fire", "Water"])
	assert_str(b.type_filter.text).is_equal("Multiple Types")
	b.set_filter("cost", ["ap:0", "ap:1", "kind:fusion"])
	assert_str(b.cost_filter.text).is_equal("Multiple costs")
	b.set_filter("race", ["Mage", "Dragon"])
	assert_str(b.race_filter.text).is_equal("Multiple Races")
	b.set_filter("category", ["unit", "spell"])
	assert_str(b.cat_filter.text).is_equal("Multiple categories")
	# None.
	b.set_filter("cost", [])
	assert_str(b.cost_filter.text).is_equal("No costs")
	b.set_filter("type", [])
	assert_str(b.type_filter.text).is_equal("No Types")


func test_popup_ticks_stay_open_and_untick_narrows() -> void:
	# Arrange
	var b := _browser()
	var f := b.race_filter
	var p := f.get_popup()
	var mage := CardBrowser.MultiFilter.FIRST + CardDB.RACES.find("Mage")
	var dragon := CardBrowser.MultiFilter.FIRST + CardDB.RACES.find("Dragon")
	assert_bool(p.hide_on_checkable_item_selection).is_false()
	# Act: clear, then tick two rows the way a click does.
	p.index_pressed.emit(f.button_index())
	p.index_pressed.emit(mage)
	p.index_pressed.emit(dragon)
	# Assert
	assert_array(b.filter_values("race")).is_equal(["Mage", "Dragon"])
	assert_bool(p.is_item_checked(mage) and p.is_item_checked(dragon)).is_true()
	assert_int(b.visible_count()).is_equal(_count(func(d): return ["Mage", "Dragon"].has(_str(d["race"]))))
	# Act: untick one.
	p.index_pressed.emit(mage)
	# Assert
	assert_array(b.filter_values("race")).is_equal(["Dragon"])
	assert_bool(p.is_item_checked(mage)).is_false()
	assert_int(b.visible_count()).is_equal(_count(func(d): return _str(d["race"]) == "Dragon"))


func test_button_row_clear_all_then_select_all() -> void:
	# Arrange
	var b := _browser()
	var f := b.cost_filter
	var p := f.get_popup()
	var bi := f.button_index()
	var changes := [0]
	f.changed.connect(func(): changes[0] += 1)
	assert_bool(p.hide_on_item_selection).is_false()   # the button keeps the list open
	assert_str(p.get_item_text(bi)).is_equal("Clear all")
	# Act: Clear all.
	p.index_pressed.emit(bi)
	# Assert
	assert_bool(f.none_ticked()).is_true()
	assert_str(p.get_item_text(bi)).is_equal("Select all")
	assert_str(f.text).is_equal("No costs")
	assert_int(b.visible_count()).is_equal(0)
	# Act: tick one, then Select all (the button still reads Select all with one ticked).
	p.index_pressed.emit(0)
	assert_str(p.get_item_text(bi)).is_equal("Select all")
	p.index_pressed.emit(bi)
	# Assert
	assert_bool(f.all_ticked()).is_true()
	for i in f.options.size():
		assert_bool(p.is_item_checked(i)).is_true()
	assert_str(p.get_item_text(bi)).is_equal("Clear all")
	assert_str(f.text).is_equal("Any cost")
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())
	assert_int(changes[0]).is_equal(3)


func test_unticking_one_value_of_all_from_the_popup() -> void:
	# Arrange: every cost ticked; untick Fusion with a click.
	var b := _browser()
	var p := b.cost_filter.get_popup()
	var fusion := -1
	for i in CardBrowser.COST_OPTIONS.size():
		if String(CardBrowser.COST_OPTIONS[i][1]) == "kind:fusion":
			fusion = i
	# Act
	p.index_pressed.emit(fusion)
	# Assert
	assert_str(b.cost_filter.text).is_equal("Multiple costs")
	assert_int(b.visible_count()).is_equal(_count(func(d): return d["cost_kind"] != "fusion" and CardBrowser.COST_OPTIONS.any(
		func(o): return String(o[1]) != "kind:fusion" and CardBrowser.cost_matches(d, String(o[1])))))
	for id in b.visible_ids():
		assert_str(String(CardDB.get_def(int(id))["cost_kind"])).is_not_equal("fusion")


func test_pool_browser_add_a_card_gets_the_tick_box_filters() -> void:
	# The Add a card reward's list (a pool) has the same filters and no Transformed / Disabled dropdown.
	var pool: Array = CardDB.collectible().slice(0, 12).map(func(d): return int(d["id"]))
	var b := _browser(false, pool)
	assert_bool(b.cost_filter.all_ticked()).is_true()
	assert_str(b.cost_filter.text).is_equal("Any cost")
	assert_object(b.special_filter).is_null()
	assert_int(b.visible_count()).is_equal(pool.size())
	b.set_filter("cost", [])
	assert_int(b.visible_count()).is_equal(0)


# ---------------------------------------------------------------- Transformed / Disabled (FB-5)

func _disabled_ids() -> Array:
	return CardDB.all().filter(func(d): return CardDB.is_disabled(int(d["id"]))).map(func(d): return int(d["id"]))


func test_special_dropdown_defaults_transformed_on_disabled_off() -> void:
	# Arrange / Act
	var b := _browser(true)
	var sp := b.special_filter
	# Assert
	assert_object(sp).is_not_null()
	assert_array(sp.options.map(func(o): return String(o[0]))).is_equal(["Transformed", "Disabled"])
	assert_array(b.filter_values("special")).is_equal([CardBrowser.SPECIAL_TRANSFORMED])
	assert_bool(b.shows_transformed()).is_true()
	assert_bool(b.shows_disabled()).is_false()
	assert_str(sp.text).is_equal("Transformed")
	assert_int(sp.get_popup().item_count).is_equal(4)   # two tick boxes, separator, button
	assert_str(sp.get_popup().get_item_text(sp.button_index())).is_equal("Select all")
	# Forms listed, disabled cards hidden.
	assert_int(b.visible_count()).is_equal(_default_count(CardDB.all(), true))
	assert_int(_disabled_ids().size()).is_greater(0)
	for id in _disabled_ids():
		assert_bool(b.is_shown(int(id))).is_false()
	for d in CardDB.all():
		if CardBrowser.is_transform_only(int(d["id"])) and not CardDB.is_disabled(int(d["id"])):
			assert_bool(b.is_shown(int(d["id"]))).is_true()


func test_special_dropdown_labels() -> void:
	var b := _browser(true)
	b.set_filter("special", [CardBrowser.SPECIAL_TRANSFORMED, CardBrowser.SPECIAL_DISABLED])
	assert_str(b.special_filter.text).is_equal("Transformed, Disabled")
	b.set_filter("special", [CardBrowser.SPECIAL_DISABLED])
	assert_str(b.special_filter.text).is_equal("Disabled")
	b.set_filter("special", [])
	assert_str(b.special_filter.text).is_equal("Standard cards")


func test_ticking_disabled_lists_disabled_cards_greyed() -> void:
	# Arrange
	var b := _browser(true)
	# Act: tick Disabled the way a click does.
	b.special_filter.get_popup().index_pressed.emit(1)
	# Assert
	assert_bool(b.shows_disabled()).is_true()
	assert_int(b.visible_count()).is_equal(CardDB.all().size())
	for id in _disabled_ids():
		assert_bool(b.is_shown(int(id))).is_true()
		assert_object(b.cell_widget(int(id)).get_node_or_null("DisabledBand")).is_not_null()


func test_unticking_transformed_hides_every_form_even_on_search() -> void:
	# Arrange
	var b := _browser(true)
	# Act
	b.special_filter.get_popup().index_pressed.emit(0)
	# Assert: standard cards only (no form, no disabled card), a search does not bring forms back.
	assert_bool(b.shows_transformed()).is_false()
	assert_str(b.special_filter.text).is_equal("Standard cards")
	assert_int(b.visible_count()).is_equal(_default_count(CardDB.collectible(), true))
	b.set_query(CardBrowser.TRANSFORM_ONLY_WORD)
	for id in b.visible_ids():
		assert_bool(CardBrowser.is_transform_only(int(id))).is_false()


func test_special_combines_with_the_filters() -> void:
	var b := _browser(true)
	b.set_filter("race", ["God"])
	var want := _count(func(d): return _str(d["race"]) == "God" and not CardDB.is_disabled(int(d["id"])), CardDB.all())
	assert_int(b.visible_count()).is_equal(want)


func test_special_dropdown_absent_where_no_transform_only_card_is_listed() -> void:
	assert_object(_browser().special_filter).is_null()
	assert_object(_browser(false, [int(CardDB.collectible()[0]["id"])]).special_filter).is_null()
	# Without it every card of the browser is listed (shows_transformed / shows_disabled true).
	var b := _browser()
	assert_bool(b.shows_transformed() and b.shows_disabled()).is_true()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


# ---------------------------------------------------------------- Clear filters

func test_clear_filters_resets_every_filter_to_its_defaults() -> void:
	# Arrange
	var b := _browser(true)
	b.set_filter("category", ["unit", "fusion"])
	b.set_filter("type", ["Fire", "Dark"])
	b.set_filter("race", ["God"])
	b.set_filter("cost", [])
	b.set_filter("special", [CardBrowser.SPECIAL_DISABLED])
	# Act
	b.clear_filters()
	# Assert
	for k in ["category", "type", "race", "cost"]:
		assert_bool((b._filters()[k] as CardBrowser.MultiFilter).all_ticked()).is_true()
	assert_str(b.cat_filter.text).is_equal("All Categories")
	assert_str(b.type_filter.text).is_equal("Any Type")
	assert_str(b.race_filter.text).is_equal("All Races")
	assert_str(b.cost_filter.text).is_equal("Any cost")
	assert_array(b.filter_values("special")).is_equal([CardBrowser.SPECIAL_TRANSFORMED])
	assert_str(b.special_filter.text).is_equal("Transformed")
	assert_int(b.visible_count()).is_equal(_default_count(CardDB.all(), true))


# ---------------------------------------------------------------- Deck builder: transformed forms
# 2026-12-03 follow-up (owner: "when you search transform it should show units that are transformed
# into, including medium/final evolutions ... in the deck builder/card list"); batch 2 FB-5: the deck
# builder lists the transformation-only forms while Transformed is ticked (the default), view and
# inspect only.

const LARVA := 156          # Symbiote Larva: a middle form (Spawn -> Larva -> Siphonophore)
const ANGERED_KOMODO := 199 # a middle form (Battle -> Angered -> Bloodlust Komodo)


func _deck_builder() -> DeckBuilder:
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	add_child(db)
	return db


func _forms() -> Array:
	return CardDB.all().filter(func(d): return CardBrowser.is_transform_only(int(d["id"]))).map(func(d): return int(d["id"]))


func test_deck_builder_lists_every_transform_form_by_default() -> void:
	# Arrange / Act
	var db := _deck_builder()
	var forms := _forms()
	assert_int(forms.size()).is_greater_equal(15)   # the sheet's 15 "T from" cards
	assert_object(db.browser.special_filter).is_not_null()
	# Assert: every form, middle forms included, beside the enabled collectible cards.
	assert_bool(db.browser.shows_transformed()).is_true()
	for id in forms:
		assert_bool(db.browser.is_shown(int(id))).is_true()
	assert_bool(db.browser.is_shown(LARVA) and db.browser.is_shown(ANGERED_KOMODO)).is_true()
	# D1 (7 Dec 2026): the deck builder hides the Basic Units by default.
	var no_basics := func(defs: Array) -> Array: return defs.filter(func(d): return String(d["category"]) != "basic_unit")
	assert_int(db.browser.visible_count()).is_equal(_default_count(no_basics.call(CardDB.all()), true))
	# Transformed unticked: the enabled collectible cards alone.
	db.browser.special_filter.get_popup().index_pressed.emit(0)
	assert_int(db.browser.visible_count()).is_equal(_default_count(no_basics.call(CardDB.collectible()), true))


func test_deck_builder_hides_disabled_cards_until_ticked() -> void:
	var db := _deck_builder()
	var dis := _disabled_ids()
	for id in dis:
		assert_bool(db.browser.is_shown(int(id))).is_false()
	db.browser.set_filter("special", [CardBrowser.SPECIAL_TRANSFORMED, CardBrowser.SPECIAL_DISABLED])
	for id in dis:
		assert_bool(db.browser.is_shown(int(id))).is_true()


func test_deck_builder_transform_forms_cannot_be_added() -> void:
	# Arrange
	var db := _deck_builder()
	var w := db.cell_widget(ANGERED_KOMODO)
	# Act: a click on its cell, Enter / + on it, and the editing API.
	w.pressed.emit(w)
	var by_key := db.ui_add()
	var by_api := db.add_card(LARVA, 2)
	# Assert
	assert_bool(by_key).is_false()
	assert_int(by_api).is_equal(0)
	assert_bool(db.counts.is_empty()).is_true()
	assert_bool(db.can_add_shown()).is_false()
	assert_str(db.add_block_reason(LARVA)).is_not_empty()
	# No count tag under a form: its footer reads "Transformed" (owner D3: no dark tint or mark on it).
	assert_str(db.cell_count_text(ANGERED_KOMODO)).is_empty()
	assert_object(db._cell_tag(ANGERED_KOMODO)).is_null()
	assert_str(db.browser.pips(ANGERED_KOMODO).mode).is_equal("form")
	assert_object(w.get_node_or_null("TransformOnlyMark")).is_null()


func test_search_transform_lists_the_forms_and_cards_that_mention_it() -> void:
	# Arrange: the deck builder's and the card list's browsers.
	var db := _deck_builder()
	var cat := _browser(true)
	var mention: Array = CardDB.collectible().filter(func(d): return String(MatchView._rules_text(d)).to_lower().contains("transform"))
	assert_int(mention.size()).is_greater(0)
	for b in [db.browser, cat]:
		# Act
		b.set_query("transform")
		# Assert
		for id in _forms():
			assert_bool(b.is_shown(id)).is_true()
		for d in mention:
			assert_bool(b.is_shown(int(d["id"]))).is_true()


func test_deck_builder_search_komodo_lists_every_komodo_form() -> void:
	# Arrange
	var db := _deck_builder()
	var komodos: Array = CardDB.all().filter(func(d): return String(d["name"]).to_lower().contains("komodo")).map(func(d): return int(d["id"]))
	# Act
	db.set_filters("Komodo")
	# Assert: Battle Komodo and its forms (Angered, Bloodlust) alike.
	assert_int(komodos.size()).is_greater_equal(3)
	for id in komodos:
		assert_bool(db.browser.is_shown(id)).is_true()
	assert_bool(db.browser.is_shown(ANGERED_KOMODO)).is_true()
	assert_bool(komodos.any(func(id): return CardDB.is_collectible(int(id)))).is_true()


func test_deck_builder_search_symbiote_lists_all_three() -> void:
	var db := _deck_builder()
	var symbiotes: Array = CardDB.all().filter(func(d): return String(d["name"]).to_lower().contains("symbiote")).map(func(d): return int(d["id"]))
	db.set_filters("symbiote")
	assert_int(symbiotes.size()).is_greater_equal(3)
	for id in symbiotes:
		assert_bool(db.browser.is_shown(id)).is_true()


# ---------------------------------------------------------------- the Filters popup (owner D4, 6 Dec 2026)
# One Filters button (icon + short label, a gold state and a count badge while filters are on) opens a
# small Gilt popup holding every filter as a graphic; lit = narrow to those, none lit = all; Clear filters.


func _tree_browser(with_transform_only: bool = false) -> CardBrowser:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var b := CardBrowser.new(true)
	b.include_transform_only = with_transform_only
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(b)
	return b


func test_filter_row_is_search_filters_button_and_clear_then_sort_at_the_right() -> void:
	# Owner, 9 Dec 2026, batch 4: search, Filters and Clear filters at the left; Sort aligned to the right (later).
	var b := _browser(true)
	var row: Array = b._search_row.get_children()
	assert_array(row.map(func(c): return String(c.name))).is_equal(["Search", "FilterMenu", "ClearFilters"])
	assert_array(b._search_row.get_parent().get_children().map(func(c): return String(c.name))).is_equal(["SearchRow", "Sort"])
	# Design review m24: Sort in the Filters face, after its sort glyph at the icons' place.
	assert_object(b.sort_opt.get_theme_font("font")).is_same(Gilt.label_font(0.5))
	assert_int(b.sort_opt.get_theme_font_size("font_size")).is_equal(16)
	assert_object(b.sort_opt.find_child("SortGlyph", false, false)).is_not_null()
	assert_float((b.sort_opt.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_left).is_equal(float(CardBrowser.SortGlyph.TEXT_X))
	assert_bool(b.search.is_visible_in_tree()).is_true()
	# No chip, gem or dropdown left in the row: they all live in the popup.
	for c in b._search_row.find_children("*", "GiltToggleChip", true, false):
		assert_bool(b.filter_menu.popover.is_ancestor_of(c)).is_true()
	assert_bool(b.filter_menu.is_open()).is_false()


func test_popup_opens_and_holds_every_filter_as_a_graphic() -> void:
	# Arrange
	var b := _tree_browser(true)
	await await_idle_frame()
	var m := b.filter_menu
	# Act
	m.pressed.emit()
	await await_idle_frame()
	# Assert: open, under the button, every value of every filter as a toggle with no text of its own.
	assert_bool(b.filters_open()).is_true()
	assert_bool(m.popover.visible).is_true()
	var panel := m.popover.panel.get_global_rect()
	assert_float(panel.position.y).is_greater_equal(m.get_global_rect().end.y)
	assert_int(m.type_chips.size()).is_equal(CardBrowser.TYPE_ORDER.size())
	assert_int(m.race_toggles.size()).is_equal(CardDB.RACES.size())
	assert_int(m.category_toggles.size()).is_equal(CardFilterMenu.CATEGORY_ORDER.size())
	assert_int(m.cost_chips.size()).is_equal(CardBrowser.COST_CHIPS.size())
	assert_array(m.special_toggles.keys()).contains_exactly_in_any_order([CardBrowser.SPECIAL_TRANSFORMED, CardBrowser.SPECIAL_DISABLED])
	for r in CardDB.RACES:
		assert_object(Gilt.race_icon(String(r))).is_not_null()
	var labels := m.popover.content.find_children("*", "Label", true, false)
	assert_array(labels).is_empty()   # graphics only
	assert_array(m.popover.content.find_children("*", "BaseButton", true, false).filter(func(c): return not c is CardFilterMenu.FilterToggle)).is_empty()
	# The default state: nothing narrowed, Transformed lit, Disabled unlit, no badge.
	for t in m.type_chips.values() + m.race_toggles.values() + m.category_toggles.values() + m.cost_chips:
		assert_bool((t as BaseButton).button_pressed).is_false()
	assert_bool(m.special_toggles[CardBrowser.SPECIAL_TRANSFORMED].button_pressed).is_true()
	assert_bool(m.special_toggles[CardBrowser.SPECIAL_DISABLED].button_pressed).is_false()
	assert_int(m.active_count()).is_equal(0)
	assert_bool(b.clear_button.disabled).is_true()
	# A second press of the button (the click lands on the popup's catcher outside the panel) closes it.
	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	outside.global_position = Vector2(1500, 900)
	m.popover._gui_input(outside)
	assert_bool(b.filters_open()).is_false()


func test_popup_toggles_narrow_and_combine() -> void:
	# Arrange
	var b := _browser(true)
	var m := b.filter_menu
	# Act: light Dragon and Mage, and the Unit category.
	m.race_toggles["Dragon"].button_pressed = true
	m.race_toggles["Mage"].button_pressed = true
	m.category_toggles["unit"].button_pressed = true
	# Assert
	var races := b.filter_values("race")
	races.sort()
	assert_array(races).is_equal(["Dragon", "Mage"])
	assert_array(b.filter_values("category")).is_equal(["unit"])
	var pick := func(d: Dictionary) -> bool:
		return ["Dragon", "Mage"].has(_str(d["race"])) and d["category"] == "unit" and not CardDB.is_disabled(int(d["id"]))
	var want := _count(pick, CardDB.all())
	assert_int(b.visible_count()).is_equal(want)
	assert_int(m.active_count()).is_equal(2)
	assert_int(b.active_filter_count()).is_equal(2)
	assert_bool(b.clear_button.disabled).is_false()
	# Unlighting every race lets every race through again.
	m.race_toggles["Dragon"].button_pressed = false
	m.race_toggles["Mage"].button_pressed = false
	assert_bool(b.race_filter.all_ticked()).is_true()
	assert_int(m.active_count()).is_equal(1)


func test_popup_marks_show_transformed_and_disabled() -> void:
	var b := _browser(true)
	var m := b.filter_menu
	m.special_toggles[CardBrowser.SPECIAL_DISABLED].button_pressed = true
	assert_bool(b.shows_disabled()).is_true()
	assert_int(b.visible_count()).is_equal(CardDB.all().size())
	m.special_toggles[CardBrowser.SPECIAL_TRANSFORMED].button_pressed = false
	assert_bool(b.shows_transformed()).is_false()
	for id in b.visible_ids():
		assert_bool(CardBrowser.is_transform_only(int(id))).is_false()


func test_clear_button_resets_every_filter_and_the_search_but_not_the_sort() -> void:
	# Owner, 9 Dec 2026, batch 4: "make the clear filters clear the search box too".
	# Arrange
	var b := _browser(true)
	var m := b.filter_menu
	b.set_query("dragon")
	m.type_chips["Fire"].button_pressed = true
	m.cost_chips[1].button_pressed = true
	m.category_toggles["spell"].button_pressed = true
	m.special_toggles[CardBrowser.SPECIAL_DISABLED].button_pressed = true
	b.sort_opt.select(1)
	assert_int(m.active_count()).is_equal(4)
	assert_bool(b.clear_button.disabled).is_false()
	# Act
	b.clear_button.pressed.emit()
	# Assert
	for k in ["category", "type", "race", "cost"]:
		assert_bool((b._filters()[k] as CardBrowser.MultiFilter).all_ticked()).is_true()
	assert_array(b.filter_values("special")).is_equal([CardBrowser.SPECIAL_TRANSFORMED])
	assert_int(m.active_count()).is_equal(0)
	assert_bool(m.type_chips["Fire"].button_pressed).is_false()
	assert_str(b.search.text).is_equal("")
	assert_int(b.sort_opt.selected).is_equal(1)
	assert_bool(b.clear_button.disabled).is_true()
	assert_int(b.visible_count()).is_equal(_default_count(CardDB.all(), true))


func test_clear_button_is_dimmed_until_a_filter_or_a_search_is_in_use() -> void:
	# Arrange
	var b := _browser(true)
	# Assert: nothing to clear at rest (the default Basic / Transformed ticks are not filters).
	assert_bool(b.can_clear()).is_false()
	assert_bool(b.clear_button.disabled).is_true()
	assert_int(b.clear_button.mouse_default_cursor_shape).is_equal(Control.CURSOR_ARROW)
	# Act / Assert: a typed letter wakes it at once (before the throttled refresh).
	b.search.text = "d"
	b.search.text_changed.emit("d")   # what a keystroke emits
	assert_bool(b.clear_button.disabled).is_false()
	assert_int(b.clear_button.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	b.set_query("")
	assert_bool(b.clear_button.disabled).is_true()
	# A filter alone wakes it too; a sort does not.
	b.sort_opt.select(2)
	b.sort_opt.item_selected.emit(2)
	assert_bool(b.clear_button.disabled).is_true()
	b.set_filter("race", ["Dragon"])
	assert_bool(b.clear_button.disabled).is_false()
	b.reset_filter("race")
	assert_bool(b.clear_button.disabled).is_true()


func test_deck_builder_row_has_no_sort_and_ends_with_clear() -> void:
	# Arrange / Act: the deck builder's browser (no Sort) gets the same row, starting at the search field.
	var b: CardBrowser = auto_free(CardBrowser.new(false, CardBrowser.FOOT_H))
	b.include_transform_only = true
	b.size = Vector2(900, 700)
	add_child(b)
	# Assert
	var row: Array = b._search_row.get_children()
	assert_array(row.map(func(c): return String(c.name))).is_equal(["Search", "FilterMenu", "ClearFilters"])
	b.set_query("mage")
	b.clear_button.pressed.emit()
	assert_str(b.search.text).is_equal("")


func test_filter_icons_name_themselves_at_once_without_an_engine_tooltip() -> void:
	# Owner, 9 Dec 2026, batch 4: "the tooltip on the icon in the filters should appear immediately, no delay".
	# Arrange
	var b := _tree_browser(true)
	await await_idle_frame()
	var m := b.filter_menu
	m.set_open(true)
	await await_idle_frame()
	var toggles: Array = m.type_chips.values() + m.race_toggles.values() + m.category_toggles.values() \
		+ m.cost_chips + m.special_toggles.values()
	for t in toggles:
		# No engine tooltip (it would wait for the project-wide delay); each names itself through `tip`.
		assert_str((t as Control).tooltip_text).is_equal("")
		assert_str(String(t.tip)).is_not_empty()
	# Act: the pointer enters the Fire glyph.
	var fire: Control = m.type_chips["Fire"]
	fire.mouse_entered.emit()
	# Assert: the name is up in the same frame. Every icon's tip opens above it, centred, 6 px clear (design review of
	# batch 4, round 2), the top row's over the toolbar and the Filters button, drawn over them (the popup's layer).
	assert_str(m.shown_tip()).is_equal("Fire")
	for t in toggles:
		var c := t as Control
		c.mouse_entered.emit()
		var r := m.popover.tip.get_global_rect()
		var ir := c.get_global_rect()
		assert_float(r.end.y).is_equal_approx(ir.position.y - CardFilterMenu.Popover.TIP_GAP, 1.0)
		assert_float(r.get_center().x).is_equal_approx(ir.get_center().x, 1.0)
		c.mouse_exited.emit()
	assert_bool(m.popover.is_ancestor_of(m.popover.tip) and m.popover.top_level).is_true()
	assert_int(m.popover.z_index).is_greater(m.z_index)
	fire.mouse_entered.emit()
	fire.mouse_exited.emit()
	# Moving to the next icon swaps the name; leaving hides it; closing the popup hides it too.
	var mage: Control = m.race_toggles["Mage"]
	mage.mouse_entered.emit()
	assert_str(m.shown_tip()).is_equal("Mage")
	assert_float(m.popover.tip.get_global_rect().end.y).is_less_equal(mage.get_global_rect().position.y)
	mage.mouse_exited.emit()
	assert_str(m.shown_tip()).is_equal("")
	m.cost_chips[0].mouse_entered.emit()
	assert_str(m.shown_tip()).is_equal("Cost 0")
	m.set_open(false)
	assert_str(m.shown_tip()).is_equal("")


func test_filters_set_in_code_light_the_popup_and_the_badge() -> void:
	var b := _browser(true)
	var m := b.filter_menu
	b.set_filter("race", ["God"])
	b.set_filter("category", ["fusion", "arcane"])
	assert_bool(m.race_toggles["God"].button_pressed).is_true()
	assert_bool(m.race_toggles["Mage"].button_pressed).is_false()
	assert_bool(m.category_toggles["fusion"].button_pressed and m.category_toggles["arcane"].button_pressed).is_true()
	assert_int(m.active_count()).is_equal(2)
	b.reset_filters()
	assert_int(m.active_count()).is_equal(0)
	assert_bool(m.race_toggles["God"].button_pressed).is_false()


func test_type_chips_filter_by_the_lit_types_and_none_lit_shows_every_type() -> void:
	# Arrange
	var b := _browser()
	var types := _two_types()
	# Act
	(b.type_chips[types[0]] as BaseButton).button_pressed = true
	(b.type_chips[types[1]] as BaseButton).button_pressed = true
	# Assert
	var vals := b.filter_values("type")
	vals.sort()
	var want := types.duplicate()
	want.sort()
	assert_array(vals).is_equal(want)
	assert_int(b.visible_count()).is_equal(_count(func(d): return types.has(_str(d["type"]))))
	(b.type_chips[types[0]] as BaseButton).button_pressed = false
	(b.type_chips[types[1]] as BaseButton).button_pressed = false
	assert_bool(b.type_filter.all_ticked()).is_true()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


func test_cost_gem_four_ticks_cost_four_only() -> void:
	# Owner B1 (7 Dec 2026, second list): a plain "4" gem (no "4+"); an Arcane / Spirit cost counts as its number.
	# Arrange
	var b := _browser()
	# Act
	(b.cost_chips[4] as BaseButton).button_pressed = true
	# Assert
	assert_array(b.filter_values("cost")).is_equal(["ap:4"])
	assert_int(b.visible_count()).is_equal(_count(func(d): return d["cost_kind"] != "fusion" and d["cost"] != null and int(d["cost"]) == 4))


func test_chips_follow_filters_set_in_code_and_clear() -> void:
	# Arrange
	var b := _browser()
	# Act
	b.set_filter("type", ["Fire"])
	b.set_filter("cost", ["ap:1"])
	# Assert
	assert_bool((b.type_chips["Fire"] as BaseButton).button_pressed).is_true()
	assert_bool((b.type_chips["Water"] as BaseButton).button_pressed).is_false()
	assert_bool((b.cost_chips[1] as BaseButton).button_pressed).is_true()
	b.clear_filters()
	assert_bool((b.type_chips["Fire"] as BaseButton).button_pressed).is_false()
	assert_bool((b.cost_chips[1] as BaseButton).button_pressed).is_false()


## Owner, 9 Dec 2026, batch 4: Sort sits at the right of the filter row, apart from the search and filters, and the
## deck builder's card list has it too.
func test_batch4_sort_is_right_aligned_and_in_the_deck_builder() -> void:
	var b: CardBrowser = auto_free(CardBrowser.new(true))
	b.size = Vector2(1200, 700)
	add_child(b)
	await await_idle_frame()
	await await_idle_frame()
	var row := b.find_child("SearchRow", true, false) as Control
	assert_object(b.sort_opt).is_not_null()
	assert_bool(row.is_ancestor_of(b.sort_opt)).is_false()
	assert_float(b.sort_opt.get_global_rect().position.x).is_greater(b.search.get_global_rect().end.x)
	var line := b.find_child("FilterLine", true, false) as Control
	assert_float(absf(b.sort_opt.get_global_rect().end.x - line.get_global_rect().end.x)).is_less(1.0)
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	add_child(db)
	await await_idle_frame()
	assert_object(db.browser.sort_opt).is_not_null()
