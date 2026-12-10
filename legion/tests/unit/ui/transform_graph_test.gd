extends GdUnitTestSuite
## TransformGraph (owner, 9 Dec 2026, screens/transform): the forms and arrows of a card's transformation graph,
## built only from the game's data (CardDB.transforms_into and each card's own Transform wording), and its
## layout and arrow geometry, including back-edges and cycles on synthetic edges.

const BATTLE := 35       # Battle Komodo -> Angered Komodo -> Bloodlust Komodo
const ANGERED := 199
const BLOODLUST := 200
const REVENGE := 202     # Soul of Burning Revenge -> 203 (a two-form chain)


func before() -> void:
	CardDB.ensure_loaded()


func _ids(g: TransformGraph) -> Array:
	return g.nodes.map(func(i): return int(i))


# ---- real data ----

func test_the_komodo_ids_name_the_three_forms() -> void:
	assert_str(String(CardDB.get_def(BATTLE)["name"])).is_equal("Battle Komodo")
	assert_str(String(CardDB.get_def(ANGERED)["name"])).is_equal("Angered Komodo")
	assert_str(String(CardDB.get_def(BLOODLUST)["name"])).is_equal("Bloodlust Komodo")


func test_komodo_graph_has_its_three_forms_in_chain_order() -> void:
	# Act
	var g := TransformGraph.for_card(BATTLE)
	# Assert
	assert_array(_ids(g)).is_equal([BATTLE, ANGERED, BLOODLUST])
	assert_int(g.root).is_equal(BATTLE)
	assert_int(g.rank[BATTLE]).is_equal(0)
	assert_int(g.rank[ANGERED]).is_equal(1)
	assert_int(g.rank[BLOODLUST]).is_equal(2)


func test_komodo_graph_edges_are_the_games_transforms_only() -> void:
	# Act
	var g := TransformGraph.for_card(ANGERED)
	# Assert: exactly the two transforms in the data, each labelled with its card's own condition wording.
	assert_int(g.edges.size()).is_equal(2)
	var a := g.edge(BATTLE, ANGERED)
	var b := g.edge(ANGERED, BLOODLUST)
	assert_bool(a.is_empty()).is_false()
	assert_bool(b.is_empty()).is_false()
	assert_str(String(a["label"])).is_equal(TransformGraph.trigger_label(String(CardDB.get_def(BATTLE)["transform"])))
	assert_str(String(b["label"])).is_equal(TransformGraph.trigger_label(String(CardDB.get_def(ANGERED)["transform"])))
	assert_str(String(a["label"])).is_equal("Destroys a Unit")
	assert_bool(a["back"]).is_false()
	assert_bool(b["back"]).is_false()
	assert_bool(g.edge(ANGERED, BATTLE).is_empty()).is_true()
	assert_bool(g.edge(BLOODLUST, BATTLE).is_empty()).is_true()


func test_the_graph_is_the_same_from_any_form() -> void:
	var from_base := TransformGraph.for_card(BATTLE)
	var from_last := TransformGraph.for_card(BLOODLUST)
	assert_array(_ids(from_last)).is_equal(_ids(from_base))
	assert_int(from_last.edges.size()).is_equal(from_base.edges.size())
	assert_int(from_last.start).is_equal(BLOODLUST)


func test_two_form_chain_has_two_nodes_and_one_edge() -> void:
	# Arrange
	var into := CardDB.transforms_into(REVENGE)
	assert_int(into).is_not_equal(-1)
	# Act
	var g := TransformGraph.for_card(REVENGE)
	# Assert
	assert_array(_ids(g)).is_equal([REVENGE, into])
	assert_int(g.edges.size()).is_equal(1)
	assert_str(String(g.edges[0]["label"])).is_equal("Has 16 or more Burn applied")


func test_in_chain_is_true_only_for_chain_cards() -> void:
	assert_bool(TransformGraph.in_chain(BATTLE)).is_true()
	assert_bool(TransformGraph.in_chain(BLOODLUST)).is_true()
	assert_bool(TransformGraph.in_chain(1)).is_false()
	assert_bool(TransformGraph.in_chain(-1)).is_false()


func test_every_chain_edge_has_a_label() -> void:
	for d in CardDB.all():
		var id := int(d["id"])
		for e in TransformGraph.out_edges(id):
			assert_str(String(e["label"])).override_failure_message("card %d has no trigger label" % id).is_not_empty()


func test_a_straight_evolution_is_one_row_with_straight_arrows() -> void:
	# Arrange: the real three-form Komodo chain and a real two-form chain.
	for id in [BATTLE, REVENGE]:
		var g := TransformGraph.for_card(id)
		# Act
		var at := g.layout()
		# Assert: one row, left to right in evolution order, every arrow a horizontal straight line.
		assert_bool(g.linear).is_true()
		for i in range(1, g.nodes.size()):
			assert_float((at[g.nodes[i]] as Vector2).y).is_equal((at[g.nodes[0]] as Vector2).y)
			assert_float((at[g.nodes[i]] as Vector2).x).is_greater((at[g.nodes[i - 1]] as Vector2).x)
		for e in g.edges:
			var q := g.curve(e, at)
			assert_float(q[0].y).is_equal(q[2].y)
			assert_vector(q[1]).is_equal_approx((q[0] + q[2]) / 2.0, Vector2(0.01, 0.01))
			assert_float(q[2].x).is_greater(q[0].x)


func test_a_back_edge_makes_the_graph_curved() -> void:
	# Arrange: A -> B and B -> A (a reverse transform).
	var g := TransformGraph.from_edges([{"from": 1, "to": 2, "label": "a"}, {"from": 2, "to": 1, "label": "b"}], 1)
	# Act
	var at := g.layout()
	# Assert: not a straight evolution; both arrows bow off their chords.
	assert_bool(g.linear).is_false()
	for e in g.edges:
		var q := g.curve(e, at)
		assert_float(q[1].distance_to((q[0] + q[2]) / 2.0)).is_greater(5.0)


func test_a_branch_is_not_a_straight_evolution() -> void:
	var g := TransformGraph.from_edges([{"from": 1, "to": 2, "label": "a"}, {"from": 1, "to": 3, "label": "b"}], 1)
	assert_bool(g.linear).is_false()


# ---- trigger labels ----

func test_trigger_label_keeps_the_cards_condition_words() -> void:
	assert_str(TransformGraph.trigger_label("If this Unit Destroys a Unit: you can Transform this Unit.")).is_equal("Destroys a Unit")
	assert_str(TransformGraph.trigger_label("At the start of your turn: you can Transform this Unit.")).is_equal("At the start of your turn")
	assert_str(TransformGraph.trigger_label("If this Spell is activated: Transform this Spell.")).is_equal("Is activated")
	assert_str(TransformGraph.trigger_label("You can lose -3 AP to Transform this Unit.")).is_equal("Lose -3 AP")
	assert_str(TransformGraph.trigger_label("If you Fusion Summon: you can Transform this unit.")).is_equal("You Fusion Summon")
	assert_str(TransformGraph.trigger_label("")).is_equal("")


# ---- synthetic graphs: back-edges and cycles ----

func test_a_two_way_pair_is_a_forward_and_a_back_edge() -> void:
	# Arrange: A -> B and B -> A.
	var g := TransformGraph.from_edges([
		{"from": 1, "to": 2, "label": "Destroys a Unit"},
		{"from": 2, "to": 1, "label": "Is Damaged"}], 1)
	# Act
	var at := g.layout()
	var fwd := g.curve(g.edge(1, 2), at)
	var back := g.curve(g.edge(2, 1), at)
	# Assert
	assert_array(_ids(g)).is_equal([1, 2])
	assert_int(g.root).is_equal(1)
	assert_bool(g.edge(1, 2)["back"]).is_false()
	assert_bool(g.edge(2, 1)["back"]).is_true()
	assert_bool(g.edge(1, 2)["pair"]).is_true()
	assert_bool(g.edge(2, 1)["pair"]).is_true()
	# The forward arrow leaves A's right side for B's left; the back arrow returns the other way.
	var ra := Rect2(at[1], TransformGraph.CARD)
	var rb := Rect2(at[2], TransformGraph.CARD)
	assert_float(fwd[0].x).is_greater(ra.end.x)
	assert_float(fwd[2].x).is_less(rb.position.x)
	assert_float(back[0].x).is_less(rb.position.x)
	assert_float(back[2].x).is_greater(ra.end.x)
	# Two lanes: the two arrows do not share a midpoint.
	var m1 := TransformGraph.point(fwd, 0.5)
	var m2 := TransformGraph.point(back, 0.5)
	assert_float(m1.distance_to(m2)).is_greater(TransformGraph.PAIR_SHIFT)


func test_a_three_cycle_routes_its_long_back_edge_under_the_middle_form() -> void:
	# Arrange: the design's example shape, A -> B -> C -> A.
	var g := TransformGraph.from_edges([
		{"from": 10, "to": 11, "label": "x"},
		{"from": 11, "to": 12, "label": "y"},
		{"from": 12, "to": 10, "label": "z"}], 11)
	# Act
	var at := g.layout()
	var q := g.curve(g.edge(12, 10), at)
	# Assert: a pure cycle starts its columns at the opened form.
	assert_int(g.root).is_equal(11)
	assert_int(g.rank[11]).is_equal(0)
	assert_int(g.rank[12]).is_equal(1)
	assert_int(g.rank[10]).is_equal(2)
	var e := g.edge(10, 11)
	assert_bool(e["back"]).is_true()
	assert_int(int(e["span"])).is_equal(2)
	# The long back arrow sags below the middle column's card.
	var lq := g.curve(e, at)
	var mid_bottom: float = (at[12] as Vector2).y + TransformGraph.CARD.y
	assert_float(TransformGraph.point(lq, 0.5).y).is_greater(mid_bottom)
	assert_float(q[2].x).is_less((at[10] as Vector2).x)


func test_a_cycle_with_a_base_lays_out_like_the_design() -> void:
	# Arrange: Battle -> Angered -> Bloodlust, Angered -> Battle, Bloodlust -> Battle (the design's drawing).
	var g := TransformGraph.from_edges([
		{"from": 1, "to": 2, "label": "a"}, {"from": 2, "to": 3, "label": "b"},
		{"from": 2, "to": 1, "label": "c"}, {"from": 3, "to": 1, "label": "d"}], 1)
	# Act
	var at := g.layout()
	# Assert: the zigzag (low, high, low) and the columns in order.
	assert_int(g.root).is_equal(1)
	assert_float((at[2] as Vector2).y).is_less((at[1] as Vector2).y)
	assert_float((at[3] as Vector2).y).is_equal((at[1] as Vector2).y)
	assert_float((at[2] as Vector2).x).is_greater((at[1] as Vector2).x)
	assert_float((at[3] as Vector2).x).is_greater((at[2] as Vector2).x)
	assert_bool(g.edge(3, 1)["back"]).is_true()
	assert_bool(g.edge(3, 1)["pair"]).is_false()


func test_a_branch_stacks_its_forms_in_one_column() -> void:
	var g := TransformGraph.from_edges([{"from": 1, "to": 2, "label": "a"}, {"from": 1, "to": 3, "label": "b"}], 1)
	var at := g.layout()
	assert_float((at[2] as Vector2).x).is_equal((at[3] as Vector2).x)
	assert_float(absf((at[3] as Vector2).y - (at[2] as Vector2).y)).is_greater_equal(TransformGraph.CARD.y)


func test_a_wide_label_widens_its_column_gap() -> void:
	var long := "You have 'Divine Serpent - Head', 'Divine Serpent - Body' and 'Divine Serpent - Tail'"
	var g := TransformGraph.from_edges([{"from": 1, "to": 2, "label": long}], 1)
	var at := g.layout()
	var gap: float = (at[2] as Vector2).x - (at[1] as Vector2).x - TransformGraph.CARD.x
	assert_float(gap).is_greater_equal(TransformGraph.pill_size(long).x)
	assert_int(TransformGraph.pill_lines(long).size()).is_greater(1)


## Owner, 9 Dec 2026, batch 4: a form with several ways out (the Domain Tesseracts then) is a hub (the base in the middle,
## the versions round it), each spoke one arrow both ways labelled with the version's own condition, and the shared way
## back shown once. 10 Dec 2026 (b): the Tesseract versions are deleted, so the hub is checked on an edge list.
func test_batch4_a_base_with_many_forms_is_a_hub_with_two_way_spokes_and_one_return_label() -> void:
	var edges := []
	for v in range(2, 9):
		edges.append({"from": 1, "to": v, "label": "If you have 2 or more %d Units and only %d Units" % [v, v]})
		edges.append({"from": v, "to": 1, "label": "This Power's condition is not met"})
	var g := TransformGraph.from_edges(edges, 1)
	assert_int(g.hub).is_equal(1)
	assert_int(g.nodes.size()).is_equal(8)
	assert_int(g.edges.size()).is_equal(7)
	for e in g.edges:
		assert_int(int(e["from"])).is_equal(1)
		assert_bool(bool(e.get("both", false))).is_true()
		assert_str(String(e["label"])).contains(" Units and only ")
	assert_str(g.return_label).is_equal("This Power's condition is not met")
	assert_bool(g.card.x < TransformGraph.CARD.x).is_true()
	# Opened from a version: the same hub.
	assert_int(TransformGraph.from_edges(edges, 5).hub).is_equal(1)


## 10 Dec 2026 (b): the Domain Tesseracts no longer transform: each is a graph of one form and no edges.
func test_the_domain_tesseracts_have_no_transformations() -> void:
	for id in [236, 244]:
		var g := TransformGraph.for_card(id)
		assert_int(g.nodes.size()).is_equal(1)
		assert_int(g.edges.size()).is_equal(0)
		assert_int(g.hub).is_equal(-1)


## Alasdair the Inventor and the Invoker transform into each other: two forms, two arrows, curved.
func test_batch4_alasdair_transforms_both_ways() -> void:
	var g := TransformGraph.for_card(40)
	assert_int(g.nodes.size()).is_equal(2)
	assert_int(g.edges.size()).is_equal(2)
	assert_bool(g.linear).is_false()
	assert_int(g.hub).is_equal(-1)
	assert_int(g.root).is_equal(40)
