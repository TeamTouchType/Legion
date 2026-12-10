extends GdUnitTestSuite
## The Card Details modal's Transformations button and the Transformation Graph screen it opens (owner, 9 Dec
## 2026, screens/transform): the button shows only for a card in a chain, sits at the bottom right, opens the
## graph over the details; the graph shows every form as a card, an arrow and pill per transform, and the THIS
## CARD pin over the card the details were opened for. Replaces the TRANSFORMATION LINE.

const BATTLE := 35
const ANGERED := 199
const BLOODLUST := 200
const REVENGE := 202
const PLAIN := 1          # a card in no chain

var host: Control


func before_test() -> void:
	host = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)


func after_test() -> void:
	CardInspector.close_all()


func _open(id: int) -> CardInspector:
	var ins := CardInspector.open(host, MatchView.def_view(id))
	await await_idle_frame()
	await await_idle_frame()
	return ins


func test_button_shows_for_a_chain_card() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var b := ins.transformations_button()
	assert_object(b).is_not_null()
	assert_bool(b.is_visible_in_tree()).is_true()
	assert_str(b.text).is_equal("Transformations")


func test_button_is_hidden_for_a_card_in_no_chain() -> void:
	assert_bool(TransformGraph.in_chain(PLAIN)).is_false()
	var ins: CardInspector = await _open(PLAIN)
	assert_bool(ins.transformations_button().is_visible_in_tree()).is_false()
	assert_object(ins.open_transformations()).is_null()


func test_button_sits_at_the_bottom_right_of_the_modal() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var b := ins.transformations_button().get_global_rect()
	var p := ins.modal().panel.get_global_rect()
	assert_float(p.end.x - b.end.x).is_less(60.0)
	assert_float(p.end.y - b.end.y).is_less(60.0)
	assert_float(b.position.x).is_greater(p.get_center().x)


func test_the_old_transformation_line_is_gone() -> void:
	var ins: CardInspector = await _open(BATTLE)
	assert_object(ins.find_child("TransformLine", true, false)).is_null()
	assert_bool(ins.details().all_text().to_upper().contains("TRANSFORMATION LINE")).is_false()


func test_pressing_the_button_opens_the_graph_over_the_details() -> void:
	# Arrange
	var ins: CardInspector = await _open(BATTLE)
	# Act
	ins.transformations_button().pressed.emit()
	await await_idle_frame()
	# Assert
	var g := ins.graph_view
	assert_object(g).is_not_null()
	assert_bool(g.is_inside_tree()).is_true()
	assert_object(g.get_parent()).is_same(ins)
	assert_int(g.z_index).is_greater(ins.z_index)
	assert_str(g.modal().title_label.text).is_equal("Battle Komodo")
	assert_str(g.modal().eyebrow_label.text).is_equal("TRANSFORMATION GRAPH")
	assert_int(CardInspector.open_count()).is_equal(1)


func test_komodo_graph_shows_each_form_and_an_arrow_per_transform() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var g := ins.open_transformations()
	await await_idle_frame()
	assert_array(g.cards.keys()).contains_exactly_in_any_order([BATTLE, ANGERED, BLOODLUST])
	assert_int(g.graph.edges.size()).is_equal(2)
	assert_int(g.pills.size()).is_equal(2)
	for p in g.pills:
		assert_str((p as TransformGraphView.Pill).label).is_equal("Destroys a Unit")
	# Every form is a real card face at the graph's card size.
	for id in g.cards:
		var w: CardWidget = g.cards[id]
		assert_int(int(w.view["id"])).is_equal(int(id))
		assert_bool(w.flip_on_hover).is_true()
		assert_vector(w.size).is_equal_approx(TransformGraph.CARD, Vector2(0.5, 0.5))


func test_a_two_form_graph() -> void:
	var ins: CardInspector = await _open(REVENGE)
	var g := ins.open_transformations()
	await await_idle_frame()
	assert_int(g.cards.size()).is_equal(2)
	assert_int(g.graph.edges.size()).is_equal(1)
	assert_str(g.modal().title_label.text).is_equal(String(CardDB.get_def(REVENGE)["name"]))


func test_this_card_tag_sits_over_the_opened_card() -> void:
	# Arrange: opened from the middle form.
	var ins: CardInspector = await _open(ANGERED)
	var g := ins.open_transformations()
	await await_idle_frame()
	# Assert
	assert_int(g.tagged_id()).is_equal(ANGERED)
	var card: CardWidget = g.cards[ANGERED]
	var t := g.tag.get_global_rect()
	var c := card.get_global_rect()
	assert_float(t.end.y).is_less_equal(c.position.y)
	assert_float(c.position.y - t.end.y).is_less(30.0)
	assert_float(absf(t.get_center().x - c.get_center().x)).is_less(2.0)


func test_the_graph_fits_in_its_well_without_overlaps() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var g := ins.open_transformations()
	await await_idle_frame()
	await await_idle_frame()
	var well := g.canvas().get_global_rect()
	var rects: Array = []
	for id in g.cards:
		rects.append((g.cards[id] as Control).get_global_rect())
	for p in g.pills:
		rects.append((p as Control).get_global_rect())
	rects.append(g.tag.get_global_rect())
	for i in rects.size():
		assert_bool(well.encloses(rects[i])).override_failure_message("element %d leaves the well" % i).is_true()
		for j in range(i + 1, rects.size()):
			assert_bool((rects[i] as Rect2).intersects(rects[j])).override_failure_message("%d overlaps %d" % [i, j]).is_false()


func test_wheel_zooms_and_drag_pans() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var g := ins.open_transformations()
	await await_idle_frame()
	var k0 := g.zoom()
	var at := g.canvas().size / 2.0
	g.zoom_at(at, TransformGraphView.ZOOM_STEP)
	assert_float(g.zoom()).is_greater(k0)
	var p0 := g.world().position
	g.pan(Vector2(40, -20))
	assert_vector(g.world().position).is_equal(p0 + Vector2(40, -20))
	for i in 40:
		g.zoom_at(at, TransformGraphView.ZOOM_STEP)
	# Owner, 10 Dec 2026 (b): the limit is where a card fills the well (max_zoom), past the old ZOOM_MAX.
	assert_float(g.zoom()).is_equal_approx(g.max_zoom(), 0.001)


func test_hovering_a_card_marks_it_and_its_arrows() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var g := ins.open_transformations()
	await await_idle_frame()
	(g.cards[BLOODLUST] as CardWidget).mouse_entered.emit()
	assert_int(g.hover_id).is_equal(BLOODLUST)
	(g.cards[BLOODLUST] as CardWidget).mouse_exited.emit()
	assert_int(g.hover_id).is_equal(-1)


func test_closing_the_graph_keeps_the_details_open() -> void:
	var ins: CardInspector = await _open(BATTLE)
	var g := ins.open_transformations()
	await await_idle_frame()
	g.close()
	await await_idle_frame()
	assert_int(CardInspector.open_count()).is_equal(1)
	assert_bool(is_instance_valid(ins) and ins.is_inside_tree()).is_true()


func test_a_synthetic_cycle_draws_both_lanes() -> void:
	# The view draws back-edges as their own lane: A -> B and B -> A on synthetic data.
	var tg := TransformGraph.from_edges([{"from": BATTLE, "to": ANGERED, "label": "a"},
		{"from": ANGERED, "to": BATTLE, "label": "b"}], BATTLE)
	var g := TransformGraphView.open_graph(host, tg)
	await await_idle_frame()
	assert_int(g.pills.size()).is_equal(2)
	var r0 := (g.pills[0] as Control).get_global_rect()
	var r1 := (g.pills[1] as Control).get_global_rect()
	assert_bool(r0.intersects(r1)).is_false()
	g.close()
