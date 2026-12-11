extends GdUnitTestSuite
## Owner, 11 Dec 2026: "when a prompt lets you pick a card from a pile, the button to enlarge the options brings up a
## modal, in that modal we should separate by draw and spent and also make it wider so five cards fit in a row".

const OptionsModal := preload("res://src/ui/game/prompt_options_modal.gd")


func _opts(spent: int, draw: int) -> Array:
	var view := MatchView.def_view(1)   # Basic Mage
	var out := []
	for i in spent:
		out.append({"i": i, "card": view, "head": "Spent"})
	for j in draw:
		out.append({"i": spent + j, "card": view, "head": "Draw"})
	return out


func _heads(m: Control) -> int:
	return m.find_children("*", "", true, false).filter(func(n): return n.has_meta("source_head")).size()


func _open(opts: Array) -> Control:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var m := OptionsModal.open(host, "Summon a unit", opts, false)
	m._relayout()
	return m


func test_two_sources_get_a_header_and_a_grid_each() -> void:
	var m := _open(_opts(3, 4))
	await get_tree().process_frame
	assert_array(m.group_heads()).is_equal(["Spent", "Draw"])
	assert_int(m._grids.size()).is_equal(2)
	assert_int((m._grids[0] as GridContainer).get_child_count()).is_equal(3)
	assert_int((m._grids[1] as GridContainer).get_child_count()).is_equal(4)
	assert_int(_heads(m)).is_equal(2)
	assert_int(m.card_widgets().size()).is_equal(7)
	m.close()


func test_one_source_shows_no_header() -> void:
	var m := _open(_opts(6, 0))
	await get_tree().process_frame
	assert_int(m._grids.size()).is_equal(1)
	assert_int(_heads(m)).is_equal(0)
	m.close()


func test_five_cards_fit_in_a_row_at_full_size() -> void:
	var m := _open(_opts(8, 0))
	await get_tree().process_frame
	var lay: Dictionary = m.current_layout()
	assert_int(int(lay["cols"])).is_equal(5)
	assert_float(float(lay["w"])).is_greater_equal(OptionsModal.CARD_MAX_W - 1.0)
	m.close()


func test_a_pick_reports_the_cards_own_option_index() -> void:
	var m := _open(_opts(2, 2))
	await get_tree().process_frame
	var got := []
	m.picked.connect(func(i): got.append(i))
	var draw_first: CardWidget = (m._grids[1] as GridContainer).get_child(0)
	draw_first.pressed.emit(draw_first)
	assert_array(got).is_equal([2])
	m.close()
