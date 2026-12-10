extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026 (b), group B1 (design/owner-feedback-2026-12-10b.md):
##  #1  an Extra Deck unit's COST tile reads MATERIAL in the details pane and the Card Details modal;
##  #3  the Transformation Graph zooms in until one card fills the well, and its arrows are drawn on a layer that is
##      culled by what it draws (they vanished while the graph's origin was off the well);
##  #4  the Card Details modal's Transformations button wears the transform pink;
##  #20 a left or right click on a card of the graph opens that card's details;
##  #30 the details pane's STATUSES list shows names and amounts only, the effect in the instant status tooltip.

const SPAWN := 155       # Symbiote Spawn -> Symbiote Larva (156) -> Symbiote Siphonophore (157)
const LARVA := 156
const SIPHON := 157
const MIMIC := 95        # Arcane, 2 Runes
const SANDWORM := 171    # Spirit, 1
const ABYSSLORD := 59    # Fusion
const BASIC := 1         # an AP unit
const UNIT := 23         # any unit, for statuses

var host: Control


func before_test() -> void:
	UIStyle.reduce_motion = false
	host = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)


func after_test() -> void:
	CardInspector.close_all()
	StatusTip.hide_all()


func _pane(view: Dictionary) -> CardDetailsPanel:
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.gilt = true
	p.size = Vector2(300, 800)
	host.add_child(p)
	p.show_card(view, [])
	return p


## The caption of the pane's Cost box (its first Label), or "" when it has none.
func _pane_caption(p: CardDetailsPanel) -> String:
	var box := p.find_child("CostBox", true, false)
	if box == null:
		return ""
	return (box.find_children("*", "Label", true, false)[0] as Label).text


func _open(id: int) -> CardInspector:
	var ins := CardInspector.open(host, MatchView.def_view(id))
	await await_idle_frame()
	await await_idle_frame()
	return ins


func _graph(id: int) -> Array:
	var ins: CardInspector = await _open(id)
	var g := ins.open_transformations()
	await await_idle_frame()
	await await_idle_frame()
	return [ins, g]


func _mouse(button: MouseButton, pressed: bool, mask: int = 0) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.button_mask = mask
	return ev


func _motion(rel: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	return ev


# ------------------------------------------------------------ #1 MATERIAL

func test_an_arcane_or_spirit_unit_shows_material_not_cost_in_the_pane() -> void:
	for id in [MIMIC, SANDWORM]:
		var p := _pane(MatchView.def_view(id))
		assert_str(_pane_caption(p)).override_failure_message("card %d" % id).is_equal("MATERIAL")
		assert_bool(p.all_text().contains("COST")).override_failure_message("card %d" % id).is_false()


func test_an_ap_card_keeps_its_cost_tile_and_a_fusion_still_has_none() -> void:
	assert_str(_pane_caption(_pane(MatchView.def_view(BASIC)))).is_equal("COST")
	var fu := _pane(MatchView.def_view(ABYSSLORD))
	assert_object(fu.find_child("CostBox", true, false)).is_null()
	# Its materials stay in the Tribute Materials section, word for word.
	assert_bool(fu.all_text().contains(String(CardDB.get_def(ABYSSLORD)["material"]))).is_true()


func test_the_material_tile_keeps_the_rune_count_in_its_gem() -> void:
	var p := _pane(MatchView.def_view(MIMIC))
	var v := p.find_child("CostBox", true, false).find_child("Value", true, false) as Label
	assert_str(v.text).is_equal(str(CardDB.get_def(MIMIC)["cost"]))


func test_the_card_details_modal_shows_material_for_an_extra_deck_unit() -> void:
	for pair in [[MIMIC, "Material"], [SANDWORM, "Material"], [BASIC, "Cost"]]:
		var ins: CardInspector = await _open(int(pair[0]))
		var box := ins.details().find_child("CostBox", true, false) as CardStatBox
		assert_object(box).is_not_null()
		assert_str(box.label).override_failure_message("card %d" % int(pair[0])).is_equal(String(pair[1]))
		CardInspector.close_all()
		await await_idle_frame()


func test_cost_box_info_names_its_caption() -> void:
	assert_str(String(CardDetailsPanel.cost_box_info(MatchView.def_view(MIMIC))["caption"])).is_equal(CardDetailsPanel.MATERIAL_CAPTION)
	assert_str(String(CardDetailsPanel.cost_box_info(MatchView.def_view(BASIC))["caption"])).is_equal(CardDetailsPanel.COST_CAPTION)


# ------------------------------------------------------------ #30 statuses

func _status_pane() -> CardDetailsPanel:
	var m := TB.make()
	var uid := TB.unit(m, 0, UNIT, 0)
	m.cards[uid]["st"]["poison"] = 2
	m.cards[uid]["st"]["nimble"] = 1
	m.cards[uid]["runes"] = 3
	return _pane(MatchView.card_view(m, uid, 0))


func test_the_statuses_list_shows_names_and_amounts_only() -> void:
	var p := _status_pane()
	await await_idle_frame()
	var rows := p.find_children("Status_*", "PanelContainer", true, false)
	assert_int(rows.size()).is_equal(3)
	var text := p.all_text()
	for s in ["Poison ×2", "Nimble ×1", "Rune ×3"]:
		assert_bool(text.contains(s)).override_failure_message(s).is_true()
	for k in ["poison", "nimble", "rune"]:
		assert_bool(text.contains(StatusHelp.describe(k))).override_failure_message("%s's effect shows" % k).is_false()
	for cap in ["Buff", "Debuff"]:
		assert_bool(Array(text.split("\n")).has(cap)).override_failure_message(cap).is_false()


func test_hovering_a_status_row_shows_its_effect_in_the_status_tooltip() -> void:
	var p := _status_pane()
	await await_idle_frame()
	var row := p.find_child("Status_poison", true, false) as CardDetailsPanel.StatusRow
	row.mouse_entered.emit()
	assert_str(StatusTip.shown_text()).is_equal("Poison ×2")
	assert_str(StatusTip._tip._detail.text).is_equal(StatusHelp.describe("poison"))
	assert_str(StatusTip._tip._kind.text).is_equal("Debuff")
	row.mouse_exited.emit()
	assert_str(StatusTip.shown_text()).is_equal("")


func test_a_status_row_lets_the_wheel_reach_the_pane() -> void:
	var p := _status_pane()
	var row := p.find_child("Status_poison", true, false) as Control
	assert_int(row.mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)


# ------------------------------------------------------------ #4 pink button

func test_the_transformations_button_wears_the_transform_pink() -> void:
	var ins: CardInspector = await _open(SPAWN)
	var b := ins.transformations_button()
	assert_bool(b.is_visible_in_tree()).is_true()
	assert_str(b.accent.to_html()).is_equal(TransformGraphView.EDGE_COLOR.to_html())
	assert_str(CardInspector.TRANSFORM_PINK.to_html()).is_equal(Gilt.SECTION_STYLE["Transform"][0].to_html())


func test_other_secondary_buttons_keep_the_house_gold() -> void:
	var b: GiltButton = auto_free(GiltButton.new("Back", "secondary"))
	assert_float(b.accent.a).is_equal(0.0)


# ------------------------------------------------------------ #3 zoom and arrows

func test_zoom_goes_in_until_a_card_fills_the_well() -> void:
	var pair: Array = await _graph(SPAWN)
	var g: TransformGraphView = pair[1]
	var at := g.canvas().size / 2.0
	for i in 60:
		g.zoom_at(at, TransformGraphView.ZOOM_STEP)
	assert_float(g.zoom()).is_equal_approx(g.max_zoom(), 0.001)
	assert_float(g.max_zoom()).is_greater(TransformGraphView.ZOOM_MAX)
	# A card at the deepest zoom is as tall as the well (or as wide, in a narrow one).
	var card := g.graph.card * g.zoom()
	var well := g.canvas().size
	assert_float(maxf(card.x / well.x, card.y / well.y)).is_equal_approx(TransformGraphView.FILL_K, 0.01)


func test_zoom_out_still_stops_at_its_floor() -> void:
	var pair: Array = await _graph(SPAWN)
	var g: TransformGraphView = pair[1]
	for i in 60:
		g.zoom_at(g.canvas().size / 2.0, 1.0 / TransformGraphView.ZOOM_STEP)
	assert_float(g.zoom()).is_equal_approx(TransformGraphView.ZOOM_MIN, 0.001)


func test_arrows_are_drawn_on_a_node2d_layer_under_the_cards() -> void:
	# A Control is culled by its own rect: the world's is empty at its top-left, so its drawing (the arrows) vanished
	# whenever the graph's origin left the well, zoomed in. A Node2D is culled by the bounds of what it draws.
	var pair: Array = await _graph(SPAWN)
	var g: TransformGraphView = pair[1]
	var layer := g.edge_layer()
	assert_object(layer).is_not_null()
	assert_bool(layer is Node2D).is_true()
	assert_object(layer.get_parent()).is_same(g.world())
	assert_int(layer.get_index()).is_equal(0)
	assert_bool(layer.draw.is_connected(g._draw_world)).is_true()
	assert_bool(g.world().draw.is_connected(g._draw_world)).is_false()


func test_the_arrow_layer_is_never_culled_at_any_zoom_or_pan() -> void:
	# Owner, 10 Dec 2026: "I don't want the arrows to ever disappear, regardless of zoom". The layer's culling rect is
	# effectively infinite, so it always overlaps the view: every arrow is drawn wherever the graph is panned or zoomed.
	var pair: Array = await _graph(SPAWN)
	var g: TransformGraphView = pair[1]
	var r := g.edges_custom_rect
	assert_bool(r.has_area()).is_true()
	for z in [TransformGraphView.ZOOM_MIN, 1.0, g.max_zoom()]:
		# the visible well in graph space, at this zoom, panned far in any direction
		var view := Rect2(Vector2.ZERO, g.canvas().size / z)
		for off in [Vector2(-5000, -5000), Vector2(5000, 5000), Vector2(0, 0)]:
			assert_bool(r.encloses(Rect2(view.position + off, view.size))).is_true()


# ------------------------------------------------------------ #20 click a graph card

func test_a_right_click_on_a_graph_card_opens_its_details() -> void:
	var pair: Array = await _graph(SPAWN)
	var ins: CardInspector = pair[0]
	var g: TransformGraphView = pair[1]
	var chosen := []
	g.card_chosen.connect(func(id): chosen.append(id))
	(g.cards[LARVA] as CardWidget).gui_input.emit(_mouse(MOUSE_BUTTON_RIGHT, true))
	await await_idle_frame()
	assert_array(chosen).is_equal([LARVA])
	assert_int(int(ins.card()["id"])).is_equal(LARVA)
	assert_str(ins.modal().title_label.text).is_equal(String(CardDB.get_def(LARVA)["name"]))
	assert_bool(g._closing).is_true()
	assert_int(CardInspector.open_count()).is_equal(1)


func test_a_left_click_on_a_graph_card_opens_its_details() -> void:
	var pair: Array = await _graph(SPAWN)
	var ins: CardInspector = pair[0]
	var g: TransformGraphView = pair[1]
	(g.cards[SIPHON] as CardWidget).gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT))
	g._on_canvas_input(_motion(Vector2(2, 1)))
	g._on_canvas_input(_mouse(MOUSE_BUTTON_LEFT, false))
	await await_idle_frame()
	assert_int(int(ins.card()["id"])).is_equal(SIPHON)
	assert_bool(g._closing).is_true()


func test_a_drag_that_starts_on_a_card_pans_and_opens_nothing() -> void:
	var pair: Array = await _graph(SPAWN)
	var ins: CardInspector = pair[0]
	var g: TransformGraphView = pair[1]
	var p0 := g.world().position
	(g.cards[LARVA] as CardWidget).gui_input.emit(_mouse(MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT))
	for i in 5:
		g._on_canvas_input(_motion(Vector2(10, 0)))
	g._on_canvas_input(_mouse(MOUSE_BUTTON_LEFT, false))
	await await_idle_frame()
	assert_int(int(ins.card()["id"])).is_equal(SPAWN)
	assert_bool(g._closing).is_false()
	assert_float(g.world().position.x).is_greater(p0.x)


func test_a_click_on_the_well_opens_nothing() -> void:
	var pair: Array = await _graph(SPAWN)
	var ins: CardInspector = pair[0]
	var g: TransformGraphView = pair[1]
	g._on_canvas_input(_mouse(MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT))
	g._on_canvas_input(_mouse(MOUSE_BUTTON_LEFT, false))
	await await_idle_frame()
	assert_int(int(ins.card()["id"])).is_equal(SPAWN)
	assert_bool(g._closing).is_false()


func test_the_chosen_card_keeps_the_view_kind_of_the_catalogue() -> void:
	# The card list opens a catalogue summary; the form it switches to is a summary too (its uid range).
	var ins := CardInspector.open(host, MatchView.summary_view(Series.card_summary(SPAWN)), Callable(), Rect2(), {"owned": true})
	await await_idle_frame()
	ins.show_form(LARVA)
	assert_int(ins.card_uid()).is_equal(-1000 - LARVA)
	assert_bool(ins.transformations_button().visible).is_true()


func test_reopened_graph_pins_this_card_on_the_chosen_form() -> void:
	var pair: Array = await _graph(SPAWN)
	var ins: CardInspector = pair[0]
	var g: TransformGraphView = pair[1]
	g.choose(LARVA)
	await await_millis(300)
	var g2 := ins.open_transformations()
	await await_idle_frame()
	assert_object(g2).is_not_same(g)
	assert_int(g2.tagged_id()).is_equal(LARVA)


func test_the_pane_puts_the_material_tile_on_its_own_row_and_atk_def_split_evenly() -> void:
	var p := _pane(MatchView.def_view(MIMIC))
	await await_idle_frame()
	await await_idle_frame()
	var row := p.find_child("Stats", false, false) as HBoxContainer
	var mrow := p.find_child("MaterialRow", false, false) as HBoxContainer
	assert_object(mrow).is_not_null()
	assert_int(row.get_child_count()).is_equal(2)
	var a := (row.get_child(0) as Control).size.x
	var d := (row.get_child(1) as Control).size.x
	assert_float(absf(a - d)).is_less_equal(1.0)
	var box := mrow.find_child("CostBox", true, false) as Control
	assert_float(box.size.x).is_equal_approx(row.size.x, 1.0)
	# An AP unit keeps its three boxes in one row.
	var q := _pane(MatchView.def_view(BASIC))
	assert_object(q.find_child("MaterialRow", false, false)).is_null()
	assert_int((q.find_child("Stats", false, false) as HBoxContainer).get_child_count()).is_equal(3)
