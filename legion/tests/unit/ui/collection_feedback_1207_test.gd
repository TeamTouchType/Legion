extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026, collection area (design/ui-feedback-2026-12-07.md):
##   CO1  a hovered top-row card of the Collection grid is not clipped (CardBrowser.HOVER_ROOM);
##   G4   filters of different groups combine with AND (Fire + Warrior = Fire Warriors only), values of one
##        group with OR, everywhere the Filters popup is used, the Add a card reward's pool list too;
##   G7   the Card Details' ATK / DEF boxes show no base line outside a game (the stats are the base); in a
##        game only a stat that differs from its base shows it;
##   G8   big card lists (the pile browser) never shrink a card under the Add a card grid card's width;
##   DL2  the popup's race / Type / category toggles are the bare CardIcons glyphs.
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


func _str(v: Variant) -> String:
	return String(v) if v != null else ""


## The pool browser of the Add a card reward (a CardBrowser with a `pool`, as GameRewardPanels.browser_for).
func _pool_browser(pool: Array) -> CardBrowser:
	var b := CardBrowser.new(true)
	b.pool = pool
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host(Vector2(900, 800)).add_child(b)
	return b


## The global rect a grid card covers while hovered: its resting rect grown by the hover scale about its
## centre, raised by the hover rise, then grown by its halo.
static func _hover_extent(rest: Rect2) -> Rect2:
	var k := CardBrowser.HOVER_K
	var sz := rest.size * k
	var r := Rect2(rest.get_center() - sz / 2.0 - Vector2(0, CardBrowser.HOVER_RISE), sz)
	return r.grow(CardOverlays.halo_extent(r))


# ---------------------------------------------------------------- CO1

func test_top_row_hover_fits_inside_the_collection_scroll_clip() -> void:
	# Arrange
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	var b := s.browser
	var clip := b.scroll.get_global_rect()
	# Act / Assert: every card of the first row, hovered, stays inside the scroll view (it clips).
	for i in CardListScreen.COLUMNS:
		var w := b.cell_widget(int(b.visible_ids()[i]))
		var lifted := _hover_extent(w.get_global_rect())
		assert_float(lifted.position.y).is_greater_equal(clip.position.y)
		assert_float(lifted.position.x).is_greater_equal(clip.position.x - 0.5)


func test_hover_room_keeps_the_cards_resting_where_they_were() -> void:
	# The room is taken from the gap under the filter row: the scroll view starts HOVER_ROOM above the grid
	# stack and the grid sits HOVER_ROOM down inside it, so the first card still starts CELL_PAD under the
	# stack's top.
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	var b := s.browser
	var stack := b.get_node("GridStack") as Control
	assert_float(b.scroll.get_global_rect().position.y).is_equal_approx(stack.get_global_rect().position.y - CardBrowser.HOVER_ROOM, 0.5)
	var first := b.cell_widget(int(b.visible_ids()[0])).get_global_rect()
	assert_float(first.position.y).is_equal_approx(stack.get_global_rect().position.y + CardBrowser.CELL_PAD, 0.5)
	# The filter row is not overlapped by the room.
	var row := b._search_row.get_global_rect()
	assert_float(b.scroll.get_global_rect().position.y).is_greater_equal(row.end.y)


func test_paged_grid_does_not_clip_a_hovered_first_row_card() -> void:
	var b := CardBrowser.new(false, CardBrowser.FOOT_H)
	b.paged_rows = 2
	b.pips_mode = "deck"
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host(Vector2(1000, 860)).add_child(b)
	await _settle()
	var stack := b.get_node("GridStack") as Control
	assert_bool(stack.clip_contents).is_false()


func test_reveal_brings_the_first_row_back_with_its_hover_room() -> void:
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	var b := s.browser
	b.scroll.scroll_vertical = 600
	await _settle(2)
	b.reveal(int(b.visible_ids()[0]))
	await _settle(2)
	assert_int(b.scroll.scroll_vertical).is_equal(0)


# ---------------------------------------------------------------- G4

func _ids(pred: Callable) -> Array:
	return CardDB.collectible().filter(pred).map(func(d): return int(d["id"]))


func test_add_a_card_pool_fire_plus_warrior_is_fire_warriors_only() -> void:
	# Arrange: the whole collectible list as the reward's pool.
	var pool := _ids(func(_d): return true)
	var b := _pool_browser(pool)
	await _settle()
	var m := b.filter_menu
	# Act: light Fire (a Type) and Warrior (a race) in the popup.
	m.toggle_for("type", "Fire").button_pressed = true
	m.toggle_for("race", "Warrior").button_pressed = true
	# Assert: AND across the two groups.
	var want := _ids(func(d): return _str(d["type"]) == "Fire" and _str(d["race"]) == "Warrior")
	assert_int(want.size()).is_greater(0)
	assert_array(b.visible_ids()).contains_exactly_in_any_order(want)
	for id in b.visible_ids():
		var d := CardDB.get_def(int(id))
		assert_str(_str(d["type"])).is_equal("Fire")
		assert_str(_str(d["race"])).is_equal("Warrior")


func test_two_values_of_one_group_are_either_and_still_and_with_other_groups() -> void:
	var b := _pool_browser(_ids(func(_d): return true))
	await _settle()
	var m := b.filter_menu
	m.toggle_for("type", "Fire").button_pressed = true
	m.toggle_for("type", "Water").button_pressed = true
	var either := _ids(func(d): return _str(d["type"]) in ["Fire", "Water"])
	assert_array(b.visible_ids()).contains_exactly_in_any_order(either)
	# A race on top narrows both Types to that race (AND across groups).
	m.toggle_for("race", "Warrior").button_pressed = true
	m.toggle_for("category", "unit").button_pressed = true
	var want := _ids(func(d): return _str(d["type"]) in ["Fire", "Water"] and _str(d["race"]) == "Warrior" and d["category"] == "unit")
	assert_array(b.visible_ids()).contains_exactly_in_any_order(want)


func test_add_a_card_filters_and_with_the_cost_gems_and_the_search() -> void:
	var b := _pool_browser(_ids(func(_d): return true))
	await _settle()
	var m := b.filter_menu
	m.toggle_for("race", "Dragon").button_pressed = true
	m.toggle_for("cost", "ap:2").button_pressed = true
	var want := _ids(func(d): return _str(d["race"]) == "Dragon" and CardBrowser.cost_matches(d, "ap:2"))
	assert_array(b.visible_ids()).contains_exactly_in_any_order(want)


# ---------------------------------------------------------------- G7

func _a_unit() -> int:
	for d in CardDB.collectible():
		if d["category"] == "unit" and d["atk"] != null and int(d["atk"]) > 0 and int(d["atk"]) != int(d["def"]):
			return int(d["id"])
	return -1


func test_card_details_outside_a_game_show_no_base_line() -> void:
	# Arrange: the collection's right-click inspect (a summary view, no live instance).
	var id := _a_unit()
	assert_int(id).is_greater(0)
	var d := CardDB.get_def(id)
	var s := CardListScreen.new()
	_host(Vector2(1600, 1000)).add_child(s)
	await _settle()
	# Act
	var ins := s.inspect_card(id)
	await _settle(2)
	# Assert: ATK and DEF with their values, no "Base" line (the stats are the base outside a game).
	var boxes := ins.details().find_children("*", "CardStatBox", true, false)
	assert_int(boxes.size()).is_equal(3)   # ATK, DEF and the Cost box (owner D6, 7 Dec 2026)
	for b in boxes:
		assert_bool((b as CardStatBox).show_base).is_false()
		assert_str((b as CardStatBox).note_text()).is_empty()
	assert_str((boxes[0] as CardStatBox).value_text()).is_equal(str(int(d["atk"])))
	assert_str(ins.details().all_text()).not_contains("Base")


func test_no_out_of_game_view_shows_a_base_line() -> void:
	# The views every out-of-game inspect builds (summary_view: collection, deck builder, rewards, draft;
	# def_view: log, transformation line) have no live instance: no base line on any unit.
	for d in CardDB.all():
		if not CardDB.is_unit_category(String(d["category"])):
			continue
		for v in [MatchView.summary_view(Series.card_summary(int(d["id"]))), MatchView.def_view(int(d["id"]))]:
			var info: CardInfo = auto_free(CardInfo.new())
			info.show_card(v)
			assert_bool(info.sections.has("stats")).is_true()
			for b in info.find_children("*", "CardStatBox", true, false):
				assert_bool((b as CardStatBox).show_base).is_false()
				assert_str((b as CardStatBox).note_text()).is_empty()


func _live_unit(atk: int, printed_atk: int, def: int, printed_def: int, base_atk: Variant = null) -> Dictionary:
	var v := MatchView.def_view(_a_unit())
	v["uid"] = 7   # a live instance of a game
	v["zone"] = "unit"
	v["atk"] = atk
	v["printed_atk"] = printed_atk
	v["def"] = def
	v["printed_def"] = printed_def
	if base_atk != null:
		v["base_atk"] = base_atk
	return v


func test_in_game_a_modified_stat_shows_its_base_and_an_unmodified_one_does_not() -> void:
	# Arrange: a live unit buffed to 14 ATK (printed 10), DEF unchanged.
	var info: CardInfo = auto_free(CardInfo.new())
	# Act
	info.show_card(_live_unit(14, 10, 6, 6))
	# Assert
	var boxes := info.find_children("*", "CardStatBox", true, false)
	assert_bool((boxes[0] as CardStatBox).show_base).is_true()
	assert_str((boxes[0] as CardStatBox).note_text()).is_equal("Base 10")
	assert_bool((boxes[1] as CardStatBox).show_base).is_false()
	assert_str((boxes[1] as CardStatBox).note_text()).is_empty()


func test_in_game_the_base_an_effect_set_is_the_reference() -> void:
	# A copied base (base_atk 20, printed 10) at 20 ATK is unmodified: no line; at 24 it reads "Base 20".
	assert_bool(CardInfo.shows_base(_live_unit(20, 10, 6, 6, 20), "atk")).is_false()
	var v := _live_unit(24, 10, 6, 6, 20)
	assert_bool(CardInfo.shows_base(v, "atk")).is_true()
	var info: CardInfo = auto_free(CardInfo.new())
	info.show_card(v)
	assert_str(info.all_text()).contains("ATK 24 Base 20")
	# Outside a game nothing shows, whatever the numbers.
	v["uid"] = -1001
	assert_bool(CardInfo.shows_base(v, "atk")).is_false()


# ---------------------------------------------------------------- G8

func test_readable_layout_never_shrinks_a_card_under_the_add_a_card_width() -> void:
	for n in [1, 3, 8, 22, 60]:
		for width in [400.0, 700.0, 946.0, 1200.0]:
			var lay := PileBrowser.readable_layout(n, width, CardBrowser.READABLE_W, PileBrowser.CARD_MAX_W, PileBrowser.GAP)
			assert_float(float(lay["w"])).is_greater_equal(CardBrowser.READABLE_W)
			assert_int(int(lay["cols"])).is_between(1, n)
			if int(lay["cols"]) > 1:
				var used := int(lay["cols"]) * float(lay["w"]) + (int(lay["cols"]) - 1) * PileBrowser.GAP
				assert_float(used).is_less_equal(width + 0.5)


func test_pile_browser_with_many_cards_keeps_readable_cards_and_scrolls() -> void:
	# Arrange: 40 cards (a big Spent pile), in a full window and in a narrow one.
	var views: Array = CardDB.collectible().slice(0, 40).map(func(d): return MatchView.def_view(int(d["id"])))
	for sz in [Vector2(1600, 1000), Vector2(1000, 1000)]:
		var host := _host(sz)
		var pb := PileBrowser.open(host, "Spent", views)
		await _settle(3)
		# Assert
		for w in pb.card_widgets():
			assert_float((w as Control).size.x).is_greater_equal(CardBrowser.READABLE_W - 0.5)
		var sc := pb.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		assert_float(sc.get_v_scroll_bar().max_value).is_greater(sc.size.y)
		pb.close()


func test_readable_width_is_the_add_a_card_grid_card() -> void:
	# The reference: the Add a card reward's grid (a CardBrowser with a pool, no fit columns) holds CARD_W cards.
	var b := _pool_browser(_ids(func(_d): return true).slice(0, 12))
	await _settle()
	assert_float(b.card_size().x).is_equal(CardBrowser.READABLE_W)


# ---------------------------------------------------------------- DL2

func test_filter_toggles_are_the_bare_card_icons() -> void:
	var b := _pool_browser(_ids(func(_d): return true).slice(0, 12))
	await _settle()
	var m := b.filter_menu
	for t in CardBrowser.TYPE_ORDER:
		var tg := m.type_chips[String(t)] as CardFilterMenu.FilterToggle
		assert_object(tg).is_not_null()
		assert_object(tg.glyph()).is_same(CardIcons.type(String(t)))
	for r in CardDB.RACES:
		var tg := m.race_toggles[String(r)] as CardFilterMenu.FilterToggle
		assert_object(tg.glyph()).is_same(CardIcons.race(String(r)))
		assert_object(tg.glyph()).is_not_null()
	for c in CardFilterMenu.CATEGORY_ORDER:
		var tg := m.category_toggles[String(c)] as CardFilterMenu.FilterToggle
		assert_object(tg.glyph()).is_same(CardIcons.category(String(c)))
		assert_object(tg.glyph()).is_not_null()
	# No ring or pennant toggle (the old GiltToggleChip type rings) anywhere in the popup.
	assert_array(m.popover.find_children("*", "GiltToggleChip", true, false)).is_empty()


func test_a_lit_toggle_eases_to_lit_and_back() -> void:
	var b := _pool_browser(_ids(func(_d): return true).slice(0, 12))
	await _settle()
	var tg := b.filter_menu.toggle_for("race", "Dragon") as CardFilterMenu.FilterToggle
	tg.button_pressed = true
	assert_float(tg.lit_t).is_equal(1.0)   # Reduce motion: at once
	tg.button_pressed = false
	assert_float(tg.lit_t).is_equal(0.0)
	# Set in code (Clear filters) the toggle follows too.
	tg.button_pressed = true
	b.filter_menu.clear()
	assert_float(tg.lit_t).is_equal(0.0)
