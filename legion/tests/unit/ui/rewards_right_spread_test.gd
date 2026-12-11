extends GdUnitTestSuite
## Owner, 11 Dec 2026 (#9): "on the rewards screen we can add a bit more space between the elements on the right so that
## the content takes up the full height of the pane". GameRewardPanels.SpreadGaps grows the right panel's gaps into its
## free height (by weight, each up to its most); the chosen cards' list keeps its content's height while it fits and
## scrolls (the gaps at their base) once it does not.

const Spread := GameRewardPanels.SpreadGaps


func test_free_height_is_shared_by_weight() -> void:
	var out := Spread.shares(30.0, [1.0, 2.0], [100.0, 100.0])
	assert_float(float(out[0])).is_equal_approx(10.0, 0.01)
	assert_float(float(out[1])).is_equal_approx(20.0, 0.01)


func test_a_full_gap_passes_its_share_to_the_others() -> void:
	var out := Spread.shares(60.0, [1.0, 1.0, 0.0], [10.0, 100.0, 100.0])
	assert_float(float(out[0])).is_equal(10.0)
	assert_float(float(out[1])).is_equal_approx(50.0, 0.01)
	assert_float(float(out[2])).is_equal(0.0)


func test_every_gap_stops_at_its_most() -> void:
	var out := Spread.shares(1000.0, [1.0, 2.0], [14.0, 60.0])
	assert_array(out).is_equal([14.0, 60.0])
	assert_array(Spread.shares(0.0, [1.0], [10.0])).is_equal([0.0])


## A column 600 px high: a 100 px header, a 20 px title and a list whose content is `content_h` px.
func _column(content_h: float) -> Array:
	var col: VBoxContainer = auto_free(VBoxContainer.new())
	col.size = Vector2(300, 600)
	add_child(col)
	for spec in [["Head", 100.0], ["SectionChosen", 20.0]]:
		var c := Control.new()
		c.name = spec[0]
		c.custom_minimum_size = Vector2(10, spec[1])
		col.add_child(c)
	var sc := ScrollContainer.new()
	sc.name = "ChosenScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sc)
	var inner := Control.new()
	inner.custom_minimum_size = Vector2(10, content_h)
	sc.add_child(inner)
	var sg := Spread.install(col, sc, {"Head": [8.0, 2.0, 200.0], "SectionChosen": [8.0, 0.0, 0.0]})
	return [col, sc, sg]


func test_the_gaps_take_the_free_height_and_the_content_reaches_the_foot() -> void:
	# Arrange / Act
	var parts := _column(300.0)
	await await_idle_frame()
	await await_idle_frame()
	var col: VBoxContainer = parts[0]
	var sc: ScrollContainer = parts[1]
	# Assert: the list is as tall as its content, the head's gap took the rest (600 - 100 - 20 - 300 - 8 - 8 = 164).
	assert_float(sc.size.y).is_equal(300.0)
	assert_float((col.get_node("GapHead") as Control).size.y).is_equal(8.0 + 164.0)
	assert_float(sc.get_rect().end.y).is_equal_approx(600.0, 1.0)


func test_a_list_taller_than_the_room_scrolls_with_the_gaps_at_their_base() -> void:
	var parts := _column(900.0)
	await await_idle_frame()
	await await_idle_frame()
	var col: VBoxContainer = parts[0]
	var sc: ScrollContainer = parts[1]
	assert_float((col.get_node("GapHead") as Control).size.y).is_equal(8.0)
	assert_float(sc.size.y).is_equal_approx(600.0 - 100.0 - 20.0 - 16.0, 1.0)


func test_the_series_panel_spreads_its_header() -> void:
	# Arrange: the rewards' right panel built as the page builds it, laid out at its page size.
	var sp := SeriesPanel.new(3, false)
	sp.add_player("Ana", 0, true)
	sp.add_player("Ben", 1, false)
	sp.make_compact()
	sp.size = Vector2(340, 848)
	add_child(auto_free(sp))
	GameRewardPanels.SpreadGaps.install(sp.box, null, GameRewardPanels.SERIES_GAPS)
	await await_idle_frame()
	await await_idle_frame()
	# Assert: every header gap grew to its most (no list: plenty of room).
	for k in ["Caption", "SeriesDial", "Player0"]:
		var spec: Array = GameRewardPanels.SERIES_GAPS[k]
		assert_float((sp.box.get_node("Gap" + k) as Control).size.y).override_failure_message(k).is_equal(float(spec[0]) + float(spec[2]))
