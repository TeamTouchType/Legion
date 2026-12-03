extends GdUnitTestSuite
## 2026-12-03 (owner: "Within Card Catalogue & Add Exact Card, the filters need to be multi-select.
## We also need a separate checkbox for specifically cards that are Transformed"): CardBrowser's
## category / Type / Race / cost filters tick any number of values (OR within a filter, AND across
## filters, nothing ticked = any), and a browser that lists the transformation-only forms has a
## Transformed check box that narrows the list to them. Clear filters resets all of it.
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
	assert_bool(CardBrowser.matches(d, "", [], [], [], ["ap:5+"])).is_false()


# ---------------------------------------------------------------- the browser's filters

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


func test_set_filter_empty_shows_every_card() -> void:
	var b := _browser()
	b.set_filter("category", ["spell"])
	assert_int(b.visible_count()).is_less(CardDB.collectible().size())
	b.set_filter("category", [])
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


func test_filter_label_is_any_then_name_then_count() -> void:
	var b := _browser()
	assert_str(b.type_filter.text).is_equal("Any Type")
	b.set_filter("type", ["Fire"])
	assert_str(b.type_filter.text).is_equal("Fire")
	b.set_filter("type", ["Fire", "Water"])
	assert_str(b.type_filter.text).is_equal("2 Types")
	b.set_filter("category", ["fusion"])
	assert_str(b.cat_filter.text).is_equal(String(UIStyle.CATEGORY_NAMES["fusion"]))
	b.set_filter("cost", ["ap:0", "ap:1", "kind:spirit"])
	assert_str(b.cost_filter.text).is_equal("3 Costs")


func test_popup_ticks_stay_open_and_any_row_clears() -> void:
	# Arrange
	var b := _browser()
	var f := b.race_filter
	var p := f.get_popup()
	var mage := CardBrowser.MultiFilter.FIRST + CardDB.RACES.find("Mage")
	var dragon := CardBrowser.MultiFilter.FIRST + CardDB.RACES.find("Dragon")
	assert_bool(p.hide_on_checkable_item_selection).is_false()
	assert_bool(p.is_item_checked(0)).is_true()
	# Act: tick two rows the way a click does.
	p.index_pressed.emit(mage)
	p.index_pressed.emit(dragon)
	# Assert
	assert_array(b.filter_values("race")).is_equal(["Mage", "Dragon"])
	assert_bool(p.is_item_checked(mage) and p.is_item_checked(dragon)).is_true()
	assert_bool(p.is_item_checked(0)).is_false()
	assert_int(b.visible_count()).is_equal(_count(func(d): return ["Mage", "Dragon"].has(_str(d["race"]))))
	# Act: untick one, then the "Any Race" row.
	p.index_pressed.emit(mage)
	assert_array(b.filter_values("race")).is_equal(["Dragon"])
	p.index_pressed.emit(0)
	# Assert
	assert_array(b.filter_values("race")).is_empty()
	assert_bool(p.is_item_checked(0)).is_true()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


# ---------------------------------------------------------------- Transformed

func test_transformed_check_shows_only_transform_only_cards() -> void:
	# Arrange
	var b := _browser(true)
	var want := _count(func(d): return CardBrowser.is_transform_only(int(d["id"])), CardDB.all())
	assert_int(want).is_greater(0)
	assert_object(b.transformed_check).is_not_null()
	# Act: the player ticks the box.
	b.transformed_check.button_pressed = true
	# Assert
	assert_bool(b.transformed_only()).is_true()
	assert_int(b.visible_count()).is_equal(want)
	for id in b.visible_ids():
		assert_bool(CardBrowser.is_transform_only(int(id))).is_true()
	b.transformed_check.button_pressed = false
	assert_int(b.visible_count()).is_equal(CardDB.all().size())


func test_transformed_check_combines_with_the_filters() -> void:
	var b := _browser(true)
	b.set_transformed_only(true)
	b.set_filter("race", ["God"])
	var want := _count(func(d): return CardBrowser.is_transform_only(int(d["id"])) and _str(d["race"]) == "God", CardDB.all())
	assert_int(b.visible_count()).is_equal(want)


func test_transformed_check_absent_where_no_transform_only_card_is_listed() -> void:
	assert_object(_browser().transformed_check).is_null()
	assert_object(_browser(false, [int(CardDB.collectible()[0]["id"])]).transformed_check).is_null()
	# set_transformed_only is then a no-op.
	var b := _browser()
	b.set_transformed_only(true)
	assert_bool(b.transformed_only()).is_false()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


# ---------------------------------------------------------------- Clear filters

func test_clear_filters_resets_every_filter_and_the_transformed_box() -> void:
	# Arrange
	var b := _browser(true)
	b.set_filter("category", ["unit", "fusion"])
	b.set_filter("type", ["Fire", "Dark"])
	b.set_filter("race", ["God"])
	b.set_filter("cost", ["ap:2"])
	b.set_transformed_only(true)
	# Act
	b.clear_filters()
	# Assert
	for k in ["category", "type", "race", "cost"]:
		assert_array(b.filter_values(k)).is_empty()
	assert_str(b.cat_filter.text).is_equal("Any category")
	assert_str(b.type_filter.text).is_equal("Any Type")
	assert_str(b.race_filter.text).is_equal("Any Race")
	assert_str(b.cost_filter.text).is_equal("Any cost")
	assert_bool(b.transformed_check.button_pressed).is_false()
	assert_float(b.transformed_check.tick).is_equal(0.0)
	assert_int(b.visible_count()).is_equal(CardDB.all().size())


# ---------------------------------------------------------------- Deck builder: transformed forms
# 2026-12-03 follow-up (owner: "when you search transform it should show units that are transformed
# into, including medium/final evolutions ... in the deck builder/card list"; "not even just the
# filter, but when you search it with text too"): the deck builder lists the transformation-only
# forms while a search is typed or Transformed is ticked, view and inspect only.

const LARVA := 156          # Symbiote Larva: a middle form (Spawn -> Larva -> Siphonophore)
const ANGERED_KOMODO := 199 # a middle form (Battle -> Angered -> Bloodlust Komodo)


func _deck_builder() -> DeckBuilder:
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	add_child(db)
	return db


func _forms() -> Array:
	return CardDB.all().filter(func(d): return CardBrowser.is_transform_only(int(d["id"]))).map(func(d): return int(d["id"]))


func test_deck_builder_transformed_box_lists_every_transform_form() -> void:
	# Arrange
	var db := _deck_builder()
	var forms := _forms()
	assert_int(forms.size()).is_greater_equal(15)   # the sheet's 15 "T from" cards
	assert_object(db.browser.transformed_check).is_not_null()
	# Act
	db.browser.transformed_check.button_pressed = true
	# Assert: every form, middle forms included, and nothing else.
	var shown := db.browser.visible_ids()
	assert_int(shown.size()).is_equal(forms.size())
	for id in forms:
		assert_bool(shown.has(id)).is_true()
	assert_bool(shown.has(LARVA) and shown.has(ANGERED_KOMODO)).is_true()
	# Unticked again: the collectible list of today.
	db.browser.transformed_check.button_pressed = false
	assert_int(db.browser.visible_count()).is_equal(CardDB.collectible().size())


func test_deck_builder_unsearched_list_has_no_transform_forms() -> void:
	var db := _deck_builder()
	db.browser.set_filter("race", ["God"])
	for id in db.browser.visible_ids():
		assert_bool(CardBrowser.is_transform_only(int(id))).is_false()


func test_deck_builder_transform_forms_cannot_be_added() -> void:
	# Arrange
	var db := _deck_builder()
	db.browser.set_transformed_only(true)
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
	# No count tag under a form, and a form cell carries the transform-only mark.
	assert_str(db.cell_count_text(ANGERED_KOMODO)).is_empty()
	assert_object(db._cell_tag(ANGERED_KOMODO)).is_null()
	assert_object(w.get_node_or_null("TransformOnlyMark")).is_not_null()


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
	# Cleared search: the forms leave again.
	db.set_filters("")
	assert_bool(db.browser.is_shown(ANGERED_KOMODO)).is_false()


func test_deck_builder_search_symbiote_lists_all_three() -> void:
	var db := _deck_builder()
	var symbiotes: Array = CardDB.all().filter(func(d): return String(d["name"]).to_lower().contains("symbiote")).map(func(d): return int(d["id"]))
	db.set_filters("symbiote")
	assert_int(symbiotes.size()).is_greater_equal(3)
	for id in symbiotes:
		assert_bool(db.browser.is_shown(id)).is_true()
