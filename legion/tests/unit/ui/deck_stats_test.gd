extends GdUnitTestSuite
## The deck composition (owner feedback 6 Dec 2026, D10 / D12): DeckFacts counts copies per race and per
## category, and DeckStats (shared by the deck builder and the Decks page) shows the cost curve with the
## average, Types, races and categories.


## The first `n` cards of `category` with a race (and an AP cost), not disabled.
func _cards(category: String, n: int) -> Array:
	var out := []
	for d in CardDB.collectible():
		if d["category"] == category and not CardDB.is_disabled(int(d["id"])) and d["race"] != null:
			out.append(int(d["id"]))
		if out.size() == n:
			break
	return out


func _of_race(race: String) -> int:
	for d in CardDB.collectible():
		if String(d["race"]) == race and not CardDB.is_disabled(int(d["id"])):
			return int(d["id"])
	return -1


func test_race_counts_rank_by_copies_then_race_order() -> void:
	var mage := _of_race("Mage")
	var dragon := _of_race("Dragon")
	var warrior := _of_race("Warrior")
	assert_array(DeckFacts.race_counts([dragon, mage, mage, warrior])).is_equal([["Mage", 2], ["Dragon", 1], ["Warrior", 1]])
	assert_array(DeckFacts.race_counts([])).is_empty()


func test_category_counts_follow_catalogue_order_and_merge_basic_units() -> void:
	var basic: int = _cards("basic_unit", 1)[0]
	var unit: int = _cards("unit", 1)[0]
	var spell := -1
	var fusion := -1
	for d in CardDB.collectible():
		if spell < 0 and d["category"] == "spell":
			spell = int(d["id"])
		if fusion < 0 and d["category"] == "fusion":
			fusion = int(d["id"])
	var got := DeckFacts.category_counts([fusion, spell, basic, unit, unit])
	assert_array(got).is_equal([["unit", 3], ["spell", 1], ["fusion", 1]])
	assert_str(DeckFacts.category_of(basic)).is_equal("unit")
	assert_array(DeckFacts.CATEGORIES).is_equal(["unit", "spell", "trap", "power", "fusion", "arcane", "spirit"])


func test_stats_show_the_deck_and_the_average_cost() -> void:
	var st: DeckStats = auto_free(DeckStats.new())
	var cards: Array = _cards("unit", 3)
	st.set_cards(cards)
	assert_array(st.curve).is_equal(DeckFacts.curve(cards))
	assert_array(st.types).is_equal(DeckFacts.type_counts(cards))
	assert_array(st.races).is_equal(DeckFacts.race_counts(cards))
	assert_array(st.categories).is_equal([["unit", 3]])
	assert_float(st.avg).is_equal_approx(DeckFacts.avg_cost(cards), 0.0001)
	assert_str(st.avg_text()).is_equal("%.1f" % DeckFacts.avg_cost(cards))
	assert_array(st.chip_names()["categories"]).is_equal(["unit"])


func test_empty_deck_shows_a_dash_for_the_average() -> void:
	var st: DeckStats = auto_free(DeckStats.new())
	st.set_cards([])
	assert_str(st.avg_text()).is_equal("–")
	assert_array(st.types).is_empty()
	assert_array(st.races).is_empty()
	assert_array(st.categories).is_empty()


## A row of chips wraps instead of overflowing a narrow panel: the block grows taller.
func test_narrow_width_wraps_rows_and_grows_taller() -> void:
	var st: DeckStats = auto_free(DeckStats.new())
	var cards := []
	for t in CardDB.ELEMENTS:
		for d in CardDB.collectible():
			if String(d["type"]) == t:
				cards.append(int(d["id"]))
				break
	st.set_cards(cards)
	assert_int(st.types.size()).is_equal(CardDB.ELEMENTS.size())
	assert_float(st._height(200.0)).is_greater(st._height(700.0))


## Hovering a chip names it.
func test_chips_are_named_on_hover() -> void:
	var host := Control.new()
	host.size = Vector2(320, 300)
	add_child(host)
	auto_free(host)
	var st := DeckStats.new()
	st.size = Vector2(320, 0)
	host.add_child(st)
	st.set_cards(_cards("unit", 2))
	await get_tree().process_frame
	st.queue_redraw()
	await get_tree().process_frame
	var names: Array = st._hits.map(func(h): return String(h[1]))
	assert_bool(names.has("Unit")).is_true()
	assert_bool(names.has(String(st.types[0][0]))).is_true()
	assert_str(st._get_tooltip((st._hits.back()[0] as Rect2).get_center())).is_equal(String(st._hits.back()[1]))
