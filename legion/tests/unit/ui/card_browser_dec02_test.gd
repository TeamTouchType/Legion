extends GdUnitTestSuite
## Owner playtest of 2 Dec 2026, items 1 and 3 (CardBrowser):
##   1. the card list lists the transformation-only forms in their sheet-index place, marked (no text),
##      and its pane links the card each transforms from; the deck builder and a pool browser (the
##      Add a card reward) stay collectible-only;
##   3. filtering is fast: cached search text, a filtered-out cell is parked by the grid (never hidden,
##      so no card face is redrawn when it returns), the order is only rebuilt when the sort changes,
##      and typing is throttled (immediate first refresh, one trailing refresh per window).

const SOUL := 202     # Soul of Burning Revenge
const GOD := 203      # Zadus The Disavowed (transforms from SOUL)
const SPAWN := 155
const LARVA := 156
const SIPHONOPHORE := 157


func before_test() -> void:
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	CardInspector.close_all()


func _list() -> CardListScreen:
	var s: CardListScreen = auto_free(CardListScreen.new())
	s.size = Vector2(1600, 1000)
	add_child(s)
	return s


func _browser(pool: Array = []) -> CardBrowser:
	var b: CardBrowser = auto_free(CardBrowser.new(true))
	b.pool = pool
	b.size = Vector2(900, 700)
	add_child(b)
	return b


func _settle() -> void:
	for i in 3:
		await await_idle_frame()


# ---------------------------------------------------------------- 1. transformation-only forms

func test_card_list_lists_every_card_in_catalogue_order() -> void:
	var s := _list()
	# 2026-12-03 batch 2 (FB-5): the disabled cards are hidden until Disabled is ticked.
	var want := CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"])))
	want.sort_custom(func(a, b): return CardDB.catalogue_before(a, b))
	assert_array(s.browser.visible_ids()).is_equal(want.map(func(d): return int(d["id"])))
	var ids := s.browser.visible_ids()
	assert_int(ids.find(GOD)).is_equal(ids.find(SOUL) + 1)


func test_only_transformation_only_forms_are_marked() -> void:
	var s := _list()
	for id in s.browser.visible_ids():
		var marked: bool = s.browser.cell_widget(int(id)).get_node_or_null("TransformOnlyMark") != null
		assert_bool(marked).override_failure_message("card %d" % int(id)).is_equal(not CardDB.is_collectible(int(id)))


func test_mark_is_a_graphic_without_text() -> void:
	var s := _list()
	var mark: Control = s.browser.cell_widget(GOD).get_node("TransformOnlyMark")
	assert_array(mark.find_children("*", "Label", true, false)).is_empty()
	assert_int(mark.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)


func test_transforms_from_finds_the_card_that_transforms_into_it() -> void:
	assert_int(CardListScreen.transforms_from(GOD)).is_equal(SOUL)
	assert_int(CardListScreen.transforms_from(LARVA)).is_equal(SPAWN)
	assert_int(CardListScreen.transforms_from(SIPHONOPHORE)).is_equal(LARVA)
	assert_int(CardListScreen.transforms_from(SOUL)).is_equal(-1)
	assert_int(CardListScreen.transforms_from(SPAWN)).is_equal(-1)


func test_pane_links_the_base_card_and_drops_deck_usage() -> void:
	var s := _list()
	s.browser.select(GOD)
	assert_bool(s._from.visible).is_true()
	assert_int(s._from.base_id).is_equal(SOUL)
	assert_bool(s._preview_card.get_node_or_null("TransformOnlyMark") != null).is_true()
	# A transformed form is never in a deck: its details read "Transformed", no owned count or deck use.
	var ins := s.inspect_card(GOD)
	assert_str(ins.pips().mode).is_equal("form")
	assert_str(ins.pips().suffix).is_empty()
	CardInspector.close_all()
	s.browser.select(SOUL)
	assert_bool(s._from.visible).is_false()
	assert_bool(s._into.visible).is_true()          # the Soul links the God it transforms into
	assert_int(s._into.base_id).is_equal(GOD)
	assert_bool(s._preview_card.get_node_or_null("TransformOnlyMark") == null).is_true()
	var ins2 := s.inspect_card(SOUL)
	assert_str(ins2.pips().mode).is_equal("owned")


func test_clicking_the_linked_card_goes_there_clearing_hiding_filters() -> void:
	var s := _list()
	s.browser.set_query("Zadus")
	assert_bool(s.browser.is_shown(SOUL)).is_false()
	s.browser.select(GOD)
	var w := s._from.base_card()
	w.pressed.emit()
	await _settle()
	assert_int(s.browser.selected_id).is_equal(SOUL)
	assert_int(s.shown_id()).is_equal(SOUL)
	assert_bool(s.browser.is_shown(SOUL)).is_true()
	assert_str(s.browser.search.text).is_empty()


func test_deck_builder_lists_forms_and_plain_browser_stays_collectible_only() -> void:
	# 2026-12-03 batch 2 (FB-5): the deck builder lists the forms too (Transformed ticked by default).
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	add_child(db)
	assert_bool(db.browser.is_shown(GOD)).is_true()
	assert_int(db.browser.visible_count()).is_equal(CardDB.all().filter(func(d): return not CardDB.is_disabled(int(d["id"]))).size())
	var b := _browser()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())
	assert_bool(b.cell(GOD) == null).is_true()


# ---------------------------------------------------------------- 3. filtering speed

func test_search_text_is_cached_and_matches_agree() -> void:
	var b := _browser()
	for d in CardDB.collectible():
		assert_str(String(b._hay[int(d["id"])])).is_equal(CardBrowser.search_text(d))
	var d0: Dictionary = CardDB.collectible()[0]
	var word := String(d0["name"]).to_lower().split(" ", false)[0]
	assert_bool(CardBrowser.matches(d0, word.to_upper(), [], [], [], [])).is_true()
	assert_bool(CardBrowser.words_match(CardBrowser.search_text(d0), PackedStringArray([word]))).is_true()
	assert_bool(CardBrowser.words_match(CardBrowser.search_text(d0), PackedStringArray([word, "zzzz-none"]))).is_false()


func test_filtered_cells_are_parked_not_hidden_and_never_redrawn() -> void:
	var b := _browser()
	await _settle()
	var draws := func() -> int:
		var n := 0
		for id in b._cells:
			n += (b.cell_widget(int(id)) as CardWidget).face_draws
		return n
	var before: int = draws.call()
	b.set_query("dragon")
	await _settle()
	var shown := b.visible_count()
	assert_int(shown).is_greater(0)
	assert_int(shown).is_less(CardDB.collectible().size())
	for id in b._cells:
		assert_bool(b.cell(int(id)).visible).is_true()
		assert_bool(b.grid.is_parked(b.cell(int(id)))).is_equal(not b.is_shown(int(id)))
	b.clear_filters()
	await _settle()
	b.set_query("d")
	await _settle()
	b.set_query("")
	await _settle()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())
	assert_int(draws.call()).is_equal(before)


func test_grid_lays_shown_cells_in_centred_columns_and_parks_the_rest() -> void:
	var b := _browser()
	b.set_query("dragon")
	await _settle()
	var w := b.grid.size.x
	var cols := CardBrowser.grid_columns(w)
	var ids := b.visible_ids()
	assert_int(ids.size()).is_greater(cols)   # more than one row
	var inset := CardBrowser.grid_inset(w)
	for i in ids.size():
		var c := b.cell(int(ids[i]))
		assert_vector(c.position).is_equal(Vector2(inset + (i % cols) * CardBrowser.CELL_W, floorf(float(i) / cols) * c.size.y))
	for id in b._cells:
		if not b.is_shown(int(id)):
			assert_bool(Rect2(Vector2.ZERO, b.grid.size).intersects(b.cell(int(id)).get_rect())).is_false()
	var rows := ceili(float(ids.size()) / cols)
	assert_float(b.grid.get_combined_minimum_size().y).is_equal(rows * b.cell(int(ids[0])).size.y)


func test_short_single_row_is_centred() -> void:
	var b := _browser()
	b.set_query("zadus")   # no collectible card: nothing
	assert_int(b.visible_count()).is_equal(0)
	var d0: Dictionary = CardDB.collectible()[0]
	b.set_query(String(d0["name"]))
	await _settle()
	var ids := b.visible_ids()
	assert_int(ids.size()).is_less(CardBrowser.grid_columns(b.grid.size.x))
	var first := b.cell(int(ids[0]))
	var used := ids.size() * CardBrowser.CELL_W
	assert_float(first.position.x).is_equal(floorf((b.grid.size.x - used) / 2.0))


func test_order_is_rebuilt_only_when_the_sort_changes() -> void:
	var b := _browser()
	var order := func() -> Array: return b.grid.get_children().map(func(c): return int(c.get_meta("card_id")))
	var cat: Array = order.call()
	b.set_query("a")
	b.refresh()
	assert_array(order.call()).is_equal(cat)
	b.sort_opt.select(1)   # Name
	b.refresh()
	assert_str(b._sorted_mode).is_equal("name")
	var by_name: Array = order.call()
	assert_array(by_name).is_not_equal(cat)
	b.set_query("dragon")
	assert_array(order.call()).is_equal(by_name)
	b.clear_filters()
	assert_array(order.call()).is_equal(cat)


func test_typing_refreshes_at_once_then_throttles() -> void:
	var b := _browser()
	# The last search refresh long ago: a keystroke applies at once.
	b._last_search_ms = -100000
	b.search.text = "dragon"
	b.search.text_changed.emit("dragon")
	assert_bool(b.search_pending()).is_false()
	var n := b.visible_count()
	assert_int(n).is_less(CardDB.collectible().size())
	# Another keystroke within the window waits for the trailing refresh.
	b._last_search_ms = Time.get_ticks_msec()
	b.search.text = ""
	b.search.text_changed.emit("")
	assert_bool(b.search_pending()).is_true()
	assert_int(b.visible_count()).is_equal(n)
	# The trailing refresh (forced here instead of waiting) applies the latest text.
	b._search_now()
	assert_bool(b.search_pending()).is_false()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


func test_set_query_and_clear_filters_cancel_a_pending_search() -> void:
	var b := _browser()
	b._last_search_ms = Time.get_ticks_msec()
	b.search.text = "dragon"
	b.search.text_changed.emit("dragon")
	assert_bool(b.search_pending()).is_true()
	b.clear_filters()
	assert_bool(b.search_pending()).is_false()
	assert_int(b.visible_count()).is_equal(CardDB.collectible().size())


func test_pool_browser_keeps_pool_order_and_filters() -> void:
	var pool: Array = CardDB.collectible().slice(0, 12).map(func(d): return int(d["id"]))
	pool.reverse()
	var b := _browser(pool)
	var want := pool.duplicate()
	want.reverse()
	assert_array(b.visible_ids()).is_equal(want)
	b.set_query("zzzz-none")
	assert_int(b.visible_count()).is_equal(0)
	assert_bool(b._no_match.visible).is_true()
