extends GdUnitTestSuite
## The deck composition (owner feedback 6 Dec 2026, D10 / D12; 7 Dec 2026, DL2): DeckFacts counts copies per
## race and per category, and DeckCompositionCharts (shared by the deck builder, the Decks page and the final
## draft screen) shows four bar charts, cost (with the average), Types, races and categories, each bar with
## its icon as the x-axis legend, laid out by the width its parent gives it.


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


## One card of every Type.
func _one_per_type() -> Array:
	var cards := []
	for t in CardDB.ELEMENTS:
		for d in CardDB.collectible():
			if String(d["type"]) == t:
				cards.append(int(d["id"]))
				break
	return cards


func _hosted(w: float) -> DeckCompositionCharts:
	var host := Control.new()
	host.size = Vector2(w, 600)
	add_child(host)
	auto_free(host)
	var ch := DeckCompositionCharts.new()
	ch.size = Vector2(w, 0)
	host.add_child(ch)
	return ch


func test_race_counts_rank_by_copies_then_race_order() -> void:
	var mage := _of_race("Mage")
	var dragon := _of_race("Dragon")
	var warrior := _of_race("Warrior")
	assert_array(DeckFacts.composition([dragon, mage, mage, warrior])["race"]).is_equal([["Mage", 2], ["Dragon", 1], ["Warrior", 1]])
	assert_array(DeckFacts.composition([])["race"]).is_empty()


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
	var got: Array = DeckFacts.composition([fusion, spell, basic, unit, unit])["category"]
	assert_array(got).is_equal([["unit", 3], ["spell", 1], ["fusion", 1]])
	assert_str(DeckFacts.category_of(basic)).is_equal("unit")
	assert_array(DeckFacts.CATEGORIES).is_equal(["unit", "spell", "trap", "power", "fusion", "arcane", "spirit"])


func test_charts_show_the_deck_and_the_average_cost() -> void:
	var ch: DeckCompositionCharts = auto_free(DeckCompositionCharts.new())
	var cards: Array = _cards("unit", 3)
	ch.set_cards(cards)
	var want := DeckFacts.composition(cards)
	assert_array(ch.costs).is_equal(want["cost"])
	assert_array(ch.types).is_equal(want["type"])
	assert_array(ch.races).is_equal(want["race"])
	assert_array(ch.categories).is_equal([["unit", 3]])
	assert_float(ch.avg).is_equal_approx(want["avg"], 0.0001)
	assert_str(ch.avg_text()).is_equal("%.1f" % want["avg"])
	assert_array(ch.bar_names()["categories"]).is_equal(["unit"])


## B5 (owner, 7 Dec 2026): every chart, COST too, has bars only for what the deck holds; an empty deck none.
func test_charts_have_only_present_entries() -> void:
	var ch: DeckCompositionCharts = auto_free(DeckCompositionCharts.new())
	ch.set_cards([])
	assert_array(ch.entries("cost")).is_empty()
	assert_array(ch.entries("type")).is_empty()
	assert_array(ch.entries("race")).is_empty()
	assert_array(ch.entries("category")).is_empty()
	assert_str(ch.avg_text()).is_equal("–")


## One column in a narrow parent (the builder's panel), two in the deck list's panel, four in a row when
## wide: the height follows.
func test_columns_follow_the_width_and_the_height_follows() -> void:
	assert_int(DeckCompositionCharts.columns_for(276.0)).is_equal(1)
	assert_int(DeckCompositionCharts.columns_for(324.0)).is_equal(2)
	assert_int(DeckCompositionCharts.columns_for(800.0)).is_equal(4)
	assert_float(DeckCompositionCharts.height_for(276.0)).is_greater(DeckCompositionCharts.height_for(324.0))
	assert_float(DeckCompositionCharts.height_for(324.0)).is_greater(DeckCompositionCharts.height_for(800.0))
	var ch := _hosted(324.0)
	ch.set_cards(_one_per_type())
	await get_tree().process_frame
	assert_float(ch.custom_minimum_size.y).is_equal(DeckCompositionCharts.height_for(324.0))
	# Two by two: cost beside Types, races beside categories.
	assert_float(ch.chart_rect(1).position.y).is_equal(ch.chart_rect(0).position.y)
	assert_float(ch.chart_rect(2).position.y).is_greater(ch.chart_rect(0).end.y)


## Every bar sits inside its chart, however many entries (all seven Types in a narrow chart).
func test_bars_stay_inside_their_chart() -> void:
	var ch := _hosted(324.0)
	ch.set_cards(_one_per_type())
	assert_int(ch.types.size()).is_equal(CardDB.ELEMENTS.size())
	await get_tree().process_frame
	ch.queue_redraw()
	await get_tree().process_frame
	for h in ch._hits:
		if String(h[1]).begins_with("type:"):
			var r := h[0] as Rect2
			assert_bool(ch.chart_rect(1).grow(0.5).encloses(r)).is_true()


## Hovering a bar names it (the Type, the race, the category, the cost).
func test_bars_are_named_on_hover() -> void:
	var ch := _hosted(320.0)
	ch.set_cards(_cards("unit", 2))
	await get_tree().process_frame
	ch.queue_redraw()
	await get_tree().process_frame
	var names: Array = ch._hits.map(func(h): return String(h[2]))
	assert_bool(names.has("Unit")).is_true()
	assert_bool(names.has(String(ch.types[0][0]))).is_true()
	assert_bool(names.has("Average AP cost")).is_true()
	var last: Array = ch._hits.back()
	assert_str(ch._get_tooltip((last[0] as Rect2).get_center())).is_equal(String(last[2]))


## A new deck grows the bars from what they showed; under Reduce motion they jump straight there.
func test_bars_animate_unless_reduce_motion() -> void:
	var was := UIStyle.reduce_motion
	var ch := _hosted(320.0)
	UIStyle.reduce_motion = false
	ch.set_cards(_cards("unit", 3))
	assert_float(ch._anim).is_less(1.0)
	await get_tree().create_timer(DeckCompositionCharts.GROW + 0.15).timeout
	assert_float(ch._anim).is_equal(1.0)
	UIStyle.reduce_motion = true
	ch.set_cards(_one_per_type())
	assert_float(ch._anim).is_equal(1.0)
	UIStyle.reduce_motion = was
