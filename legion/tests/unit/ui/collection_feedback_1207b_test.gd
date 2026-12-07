extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, second list, collection area (design/ui-feedback-2026-12-07b.md):
##   B1  the cost gems are 0 1 2 3 4 and Fusion (no "4+"); an Arcane or Spirit card's cost number counts as its
##       cost (regression: they matched no cost gem); the Fusion gem (the card's Fusion cost gem art) lists the
##       Fusion units, which have no number cost;
##   B3  the Collection shows six cards per row, the grid centred, a hovered top-row card unclipped;
##   B7  every filter option is un-greyed by default with no gold underline; lighting one greys the rest of its
##       section; more lit options of a section are added (either); unlighting the last lit one un-greys the
##       section; each change eases. The same in every browser (the Add a card reward's pool list too).
## Expectations are counted from CardDB so card data changes do not break them.


func before_test() -> void:
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	CardInspector.close_all()


func _host(sz: Vector2) -> Control:
	var host: Control = auto_free(Control.new())
	host.size = sz
	add_child(host)
	return host


func _settle(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame


func _ids(pred: Callable, defs: Array = CardDB.collectible()) -> Array:
	return defs.filter(pred).map(func(d): return int(d["id"]))


## A browser of every collectible card (the Collection's model set, no transformation-only forms).
func _browser() -> CardBrowser:
	var b := CardBrowser.new(true)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host(Vector2(900, 800)).add_child(b)
	return b


## The Add a card reward's list (a CardBrowser with a `pool`, as GameRewardPanels.browser_for).
func _pool_browser() -> CardBrowser:
	var b := CardBrowser.new(true)
	b.pool = _ids(func(_d): return true)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host(Vector2(900, 800)).add_child(b)
	return b


func _toggle(b: CardBrowser, key: String, value: String) -> CardFilterMenu.FilterToggle:
	return b.filter_menu.toggle_for(key, value) as CardFilterMenu.FilterToggle


## A click on a filter toggle (BaseButton toggle mode flips button_pressed and emits toggled).
func _click(t: BaseButton) -> void:
	t.button_pressed = not t.button_pressed


# ---------------------------------------------------------------- B1

## Regression (owner B1): an Arcane or Spirit card with cost N passes the cost gem N. Before the fix
## cost_matches() read only AP costs, so these cards vanished as soon as any cost gem was lit.
func test_arcane_and_spirit_cards_match_the_gem_of_their_cost_number() -> void:
	var numbered := CardDB.all().filter(func(d): return String(d["cost_kind"]) in ["arcane", "spirit"] and d["cost"] != null)
	assert_int(numbered.size()).is_greater(0)
	for d in numbered:
		var spec := "ap:%d" % int(d["cost"])
		assert_bool(CardBrowser.cost_matches(d, spec)).override_failure_message(
			"%s (%s %d) should match %s" % [d["name"], d["cost_kind"], int(d["cost"]), spec]).is_true()
		assert_bool(CardBrowser.matches(d, "", [], [], [], [spec])).is_true()
		var other := "ap:%d" % ((int(d["cost"]) + 1) % 5)
		assert_bool(CardBrowser.cost_matches(d, other)).is_false()


func test_a_lit_cost_gem_lists_the_arcane_and_spirit_cards_of_that_cost() -> void:
	# Arrange: the Collection (every card, the Arcane and Spirit units among them).
	var b := _browser()
	await _settle()
	# Act: light the 2 gem.
	_click(_toggle(b, "cost", "ap:2"))
	# Assert: every card whose cost number is 2, whatever its kind; Arcane and Spirit ones among them.
	var want := _ids(func(d): return d["cost"] != null and String(d["cost_kind"]) != "fusion" and int(d["cost"]) == 2)
	assert_array(b.visible_ids()).contains_exactly_in_any_order(want)
	var kinds := {}
	for id in b.visible_ids():
		kinds[String(CardDB.get_def(int(id))["cost_kind"])] = true
	assert_bool(kinds.has("arcane") and kinds.has("spirit")).is_true()


func test_the_cost_gems_are_zero_to_four_and_fusion_with_no_four_plus() -> void:
	var labels: Array = CardBrowser.COST_CHIPS.map(func(c): return String(c[0]))
	assert_array(labels).is_equal(["0", "1", "2", "3", "4", CardBrowser.FUSION_COST])
	assert_bool(labels.has("4+")).is_false()
	var b := _browser()
	await _settle()
	var m := b.filter_menu
	assert_int(m.cost_chips.size()).is_equal(6)
	assert_object(m.find_child("Cost4Plus", true, false)).is_null()
	assert_object(m.popover.find_child("CostFusion", true, false)).is_not_null()


func test_the_four_gem_is_a_plain_four() -> void:
	var b := _browser()
	await _settle()
	_click(_toggle(b, "cost", "ap:4"))
	assert_array(b.filter_values("cost")).is_equal(["ap:4"])
	var want := _ids(func(d): return d["cost"] != null and String(d["cost_kind"]) != "fusion" and int(d["cost"]) == 4)
	assert_int(want.size()).is_greater(0)
	assert_array(b.visible_ids()).contains_exactly_in_any_order(want)


func test_the_fusion_gem_lists_the_fusion_units_and_wears_the_fusion_gem_art() -> void:
	var b := _browser()
	await _settle()
	var g := _toggle(b, "cost", "kind:fusion")
	assert_object(g).is_not_null()
	assert_object(g.glyph()).is_same(Gilt.part("cost_gem_fusion"))
	assert_object(_toggle(b, "cost", "ap:1").glyph()).is_same(Gilt.part("cost_gem"))
	_click(g)
	var want := _ids(func(d): return String(d["cost_kind"]) == "fusion")
	assert_int(want.size()).is_greater(0)
	assert_array(b.visible_ids()).contains_exactly_in_any_order(want)
	# Fusion and a number gem: either.
	_click(_toggle(b, "cost", "ap:1"))
	var either := _ids(func(d): return String(d["cost_kind"]) == "fusion" or (d["cost"] != null and int(d["cost"]) == 1))
	assert_array(b.visible_ids()).contains_exactly_in_any_order(either)


func test_every_cost_gem_lit_is_no_cost_filter() -> void:
	# The gems cover the cost model: lighting them all is "any cost" (a card with no cost number, e.g. an
	# Arcane "?" rune, is listed again), and the section returns to its un-greyed rest.
	var b := _browser()
	await _settle()
	for c in CardBrowser.COST_CHIPS:
		_click(_toggle(b, "cost", String(c[1][0])))
	assert_bool(b.cost_filter.all_ticked()).is_true()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())
	for t in b.filter_menu.cost_chips:
		assert_bool((t as BaseButton).button_pressed).is_false()
		assert_float((t as CardFilterMenu.FilterToggle).grey_t).is_equal(0.0)


# ---------------------------------------------------------------- B3

func test_collection_shows_six_cards_per_row_centred() -> void:
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	var b := s.browser
	assert_int(CardListScreen.COLUMNS).is_equal(6)
	assert_int(b.columns()).is_equal(6)
	var ids := b.visible_ids()
	var first := b.cell_widget(int(ids[0])).get_global_rect()
	var sixth := b.cell_widget(int(ids[5])).get_global_rect()
	var seventh := b.cell_widget(int(ids[6])).get_global_rect()
	assert_float(sixth.position.y).is_equal(first.position.y)
	assert_float(seventh.position.y).is_greater(first.end.y)
	assert_float(seventh.position.x).is_equal(first.position.x)
	# Centred on the page: the margins either side of the row differ by no more than a few px.
	var left := first.position.x
	var right := 1600.0 - sixth.end.x
	assert_float(absf(left - right)).is_less_equal(4.0)
	assert_float(left).is_equal(CollectionUi.LEFT)
	var cs := b.card_size()
	assert_float(absf(cs.x / cs.y - GiltCardFace.ASPECT)).is_less(0.01)
	assert_float(cs.x).is_greater_equal(CardBrowser.READABLE_W)


func test_six_columns_keep_every_top_row_hover_inside_the_clip() -> void:
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	var b := s.browser
	var clip := b.scroll.get_global_rect()
	for i in 6:
		var w := b.cell_widget(int(b.visible_ids()[i]))
		var rest := w.get_global_rect()
		var sz := rest.size * CardBrowser.HOVER_K
		var r := Rect2(rest.get_center() - sz / 2.0 - Vector2(0, CardBrowser.HOVER_RISE), sz)
		r = r.grow(CardOverlays.halo_extent(r))
		assert_float(r.position.y).is_greater_equal(clip.position.y)
		assert_float(r.position.x).is_greater_equal(clip.position.x - 0.5)
		assert_float(r.end.x).is_less_equal(clip.end.x + 0.5)


# ---------------------------------------------------------------- B7

func _narrowing(m: CardFilterMenu) -> Array:
	return m.type_chips.values() + m.race_toggles.values() + m.category_toggles.values() + m.cost_chips


func test_every_option_starts_un_greyed_without_the_underline() -> void:
	for b in [_browser(), _pool_browser()]:
		await _settle()
		for t in _narrowing(b.filter_menu):
			var ft := t as CardFilterMenu.FilterToggle
			assert_bool(ft.button_pressed).is_false()
			assert_float(ft.lit_t).is_equal(0.0)   # no bloom, no gold underline
			assert_float(ft.grey_t).is_equal(0.0)  # un-greyed
			assert_bool(ft.greyed()).is_false()


func test_lighting_one_greys_the_rest_of_its_section_only() -> void:
	var b := _browser()
	await _settle()
	var fire := _toggle(b, "type", "Fire")
	_click(fire)
	assert_bool(fire.button_pressed).is_true()
	assert_float(fire.lit_t).is_equal(1.0)
	assert_float(fire.grey_t).is_equal(0.0)
	for t in b.filter_menu.type_chips.values():
		if t != fire:
			assert_float((t as CardFilterMenu.FilterToggle).grey_t).is_equal(1.0)
			assert_bool((t as CardFilterMenu.FilterToggle).greyed()).is_true()
	# The other sections stay at their un-greyed rest.
	for t in b.filter_menu.race_toggles.values() + b.filter_menu.cost_chips:
		assert_float((t as CardFilterMenu.FilterToggle).grey_t).is_equal(0.0)
	assert_array(b.filter_values("type")).is_equal(["Fire"])


func test_more_options_of_a_section_add_up_and_the_last_one_off_un_greys_it() -> void:
	for b in [_browser(), _pool_browser()]:
		await _settle()
		var fire := _toggle(b, "type", "Fire")
		var water := _toggle(b, "type", "Water")
		# Fire, then Water: both lit, the section matches either.
		_click(fire)
		_click(water)
		assert_bool(fire.button_pressed and water.button_pressed).is_true()
		assert_float(water.grey_t).is_equal(0.0)
		assert_float(_toggle(b, "type", "Earth").grey_t).is_equal(1.0)
		var either := _ids(func(d): return d["type"] in ["Fire", "Water"])
		assert_array(b.visible_ids()).contains_exactly_in_any_order(either)
		# Fire off: Water alone lit, Fire greyed.
		_click(fire)
		assert_bool(fire.button_pressed).is_false()
		assert_float(fire.grey_t).is_equal(1.0)
		assert_array(b.filter_values("type")).is_equal(["Water"])
		# Water (the last lit) off: every Type un-greyed, no filter.
		_click(water)
		assert_bool(b.type_filter.all_ticked()).is_true()
		for t in b.filter_menu.type_chips.values():
			assert_bool((t as BaseButton).button_pressed).is_false()
			assert_float((t as CardFilterMenu.FilterToggle).grey_t).is_equal(0.0)
			assert_float((t as CardFilterMenu.FilterToggle).lit_t).is_equal(0.0)
		assert_int(b.visible_count()).is_equal(b.pool.size() if not b.pool.is_empty() else CardDB.collectible().size())


func test_clear_filters_and_filters_set_in_code_un_grey_and_grey() -> void:
	var b := _browser()
	await _settle()
	b.set_filter("race", ["Dragon"])
	assert_float(_toggle(b, "race", "Dragon").grey_t).is_equal(0.0)
	assert_float(_toggle(b, "race", "Mage").grey_t).is_equal(1.0)
	b.filter_menu.clear()
	for t in _narrowing(b.filter_menu):
		assert_float((t as CardFilterMenu.FilterToggle).grey_t).is_equal(0.0)


func test_the_transformed_and_disabled_marks_stay_on_off_switches() -> void:
	# The marks are switches, not a narrowing section: Disabled greyed (off), Transformed lit by default.
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	var m := s.browser.filter_menu
	var tr := m.special_toggles[CardBrowser.SPECIAL_TRANSFORMED] as CardFilterMenu.FilterToggle
	var di := m.special_toggles[CardBrowser.SPECIAL_DISABLED] as CardFilterMenu.FilterToggle
	assert_bool(tr.button_pressed).is_true()
	assert_bool(di.greyed()).is_true()
	_click(di)
	assert_bool(di.greyed()).is_false()
	assert_bool(tr.greyed()).is_false()


func test_greying_eases_in_rather_than_jumping() -> void:
	UIStyle.reduce_motion = false
	var b := _browser()
	await _settle()
	var water := _toggle(b, "type", "Water")
	_click(_toggle(b, "type", "Fire"))
	# Just after the click Water is on its way to greyed, not there yet.
	assert_float(water.grey_t).is_less(1.0)
	await get_tree().create_timer(0.5).timeout
	assert_float(water.grey_t).is_equal_approx(1.0, 0.001)
	# And back when Fire goes off.
	_click(_toggle(b, "type", "Fire"))
	assert_float(water.grey_t).is_greater(0.0)
	await get_tree().create_timer(0.5).timeout
	assert_float(water.grey_t).is_equal_approx(0.0, 0.001)
