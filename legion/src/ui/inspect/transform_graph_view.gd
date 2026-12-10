class_name TransformGraphView
extends Control
## The Transformation Graph screen (owner, 9 Dec 2026, screens/transform): opened by the Card Details modal's
## Transformations button, over the details. A large Gilt modal (eyebrow TRANSFORMATION GRAPH, the card's
## name, the round close button) holding a dark well with every form of the card's chain as a real card face,
## joined by curved pink arrows, each with a pill naming its trigger (TransformGraph). A THIS CARD pin sits
## over the card the details were opened for; hovering a card turns it to its rules (CardWidget's hover
## flip) inside a gold hover ring. Dragging pans and the wheel zooms the graph (arrow keys and +/- too), in until
## one card fills the well (owner, 10 Dec 2026 (b)). A left or right click on a card (a press and release that did
## not drag) opens that card's details: `card_chosen` is emitted and the graph closes over the Card Details modal,
## which then shows that card (owner, 10 Dec 2026 (b)).
## Close with the button, Esc, or a click outside the panel. Display only: reads CardDB, never game state.
##
## Show, don't tell (CLAUDE.md): the design's caption ("Drag to pan, scroll to zoom...") and its "· 3 FORMS"
## eyebrow count are left out: the cards themselves show both.
##
##   var g := TransformGraphView.open(inspector, 35)   # Battle Komodo's graph over the details

## Emitted once when the screen closes.
signal closed
## Emitted when a card of the graph is clicked (left or right), just before the screen closes: its card id.
signal card_chosen(id: int)

## The modal (the design's 1520 x 880 panel on the 1600 x 1000 frame).
const MODAL_SIZE := Vector2(1520, 880)
## Arrow colour (the design's #E58FD0) and the pill's line and fill.
const EDGE_COLOR := Color("e58fd0")
const PILL_FILL := Color(0.051, 0.043, 0.039, 0.949)    # #0D0B0Af2
const PILL_EDGE := Color(0.898, 0.561, 0.816, 0.6)       # #E58FD099
## Arrow stroke and arrowhead (length, base width); the hovered card's arrows glow with bigger heads.
const EDGE_W := 2.0
const HEAD := 12.0
const HEAD_HOT := 15.0
## The hover ring around a hovered card and the warm glow behind it (the design's Hover Ring / Hover Glow).
const RING_GROW := 8.0
const RING_COLOR := Color("f3dda4")
const RING_GLOW := Color(0.941, 0.753, 0.416, 0.32)     # the design's #F0C06A99 18 px glow (a StyleBox shadow is denser)
const HOVER_GLOW := Color(0.941, 0.753, 0.416, 0.227)   # #F0C06A3a
const HOVER_GLOW_SIZE := Vector2(380, 440)
## The THIS CARD pin: size and gap above its card.
const TAG_SIZE := Vector2(100, 24)
const TAG_GAP := 12.0
## Zoom limits, the wheel's step, the keyboard pan step and the margin kept round the graph when fitted. Owner, 10 Dec
## 2026 (b): zooming in goes on until one card fills the well (max_zoom: the zoom where a card exactly fits), never stopping
## short of ZOOM_MAX (1.75, the old limit, which stopped with a card at about half the well's height).
const ZOOM_MIN := 0.5
const ZOOM_MAX := 1.75
const FILL_K := 1.0
const ZOOM_STEP := 1.12
const KEY_PAN := 48.0
const FIT_MARGIN := 40.0
## How far (px) the pointer may travel between a card's press and release for it to count as a click, not a pan.
const CLICK_SLOP := 6.0
## The arrow layer's custom rect (graph space): large enough that it always overlaps the view, so it is never culled.
const EDGES_NEVER_CULLED := Rect2(-1.0e6, -1.0e6, 2.0e6, 2.0e6)
## The custom (culling) rect given to the arrow layer (Rect2() before it is built).
var edges_custom_rect := Rect2()
## Points an arrow is drawn with.
const CURVE_SAMPLES := 48
## A hub graph: where along each spoke its label sits (0 hub .. 1 version), and the extra gap above the hub before
## the shared way back (the upper spokes have spread apart by then).
const HUB_PILL_T := 0.62
const RETURN_LIFT := 34.0

## The graph shown (model and layout).
var graph: TransformGraph
## Form id -> top-left of its card in graph space.
var positions: Dictionary = {}
## Form id -> its card.
var cards: Dictionary = {}
## The pill of each edge, in graph.edges order.
var pills: Array = []
## A hub graph's shared way back, under the hub (null for other graphs).
var return_pill: Control = null
## The THIS CARD pin.
var tag: Control
## The form under the pointer (-1 when none).
var hover_id: int = -1
var _modal: GiltModal
var _canvas: Control
var _world: Control
## The arrows, card shadows and hover ring, under the cards. A Node2D, not the world Control itself: a Control is
## culled by its own rect (the world's is empty at its top-left), so zoomed in with the graph's origin off the well
## every arrow vanished though it crossed the view (owner, 10 Dec 2026 (b)). A Node2D is culled by what it draws.
var _edges: Node2D
## The card a left press landed on (-1: none) and how far the pointer has travelled since (a click or a pan).
var _press_id: int = -1
var _press_travel: float = 0.0
var _closing := false
var _dragging := false
## The player panned or zoomed: a resize no longer refits the graph.
var _moved := false
var _glow_tex: GradientTexture2D
var _well_tex: GradientTexture2D


## Opens the graph of card `id` over `parent` (the Card Details modal). Null when `id` is in no chain.
static func open(parent: Node, id: int) -> TransformGraphView:
	if parent == null or not TransformGraph.in_chain(id):
		return null
	var v := TransformGraphView.new()
	v._build(TransformGraph.for_card(id))
	parent.add_child(v)
	v._appear()
	return v


## The graph of an arbitrary TransformGraph `g` over `parent` (tests and dev drivers: synthetic edges).
static func open_graph(parent: Node, g: TransformGraph) -> TransformGraphView:
	var v := TransformGraphView.new()
	v._build(g)
	parent.add_child(v)
	v._appear()
	return v


## The modal (eyebrow, title, close button).
func modal() -> GiltModal:
	return _modal


## The dark well the graph is drawn in.
func canvas() -> Control:
	return _canvas


## The pan / zoom layer holding the cards, arrows and pills (its position is the pan, its scale the zoom).
func world() -> Control:
	return _world


## The layer the arrows are drawn on (first child of the world, under the cards).
func edge_layer() -> Node2D:
	return _edges


## The zoom (1 = the design's size).
func zoom() -> float:
	return _world.scale.x


## The id of the card the THIS CARD pin sits on.
func tagged_id() -> int:
	return graph.start


## The arrow of edge `i` in graph space ([tail, control, tip]).
func edge_curve(i: int) -> PackedVector2Array:
	return graph.curve(graph.edges[i], positions)


## Closes the screen (idempotent); it fades out and frees itself.
func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	if not is_inside_tree():
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.play("panel_close")
	if UIStyle.reduce_motion:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(0.12))
	tw.tween_callback(queue_free)


func _build(g: TransformGraph) -> void:
	graph = g
	name = "TransformGraphView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.CARD_INSPECTOR + 1
	z_as_relative = false
	var title := String(CardDB.get_def(g.start).get("name", "")) if CardDB.has(g.start) else ""
	_modal = GiltModal.new("Transformation graph", title, MODAL_SIZE)
	_modal.locked = true
	_modal.close_button.pressed.disconnect(_modal.close)
	_modal.close_button.pressed.connect(close)
	_modal.gui_input.connect(_on_scrim_input)
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = Control.new()
	_canvas.name = "GraphCanvas"
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.resized.connect(_on_canvas_resized)
	_modal.body.add_child(_canvas)
	_world = Control.new()
	_world.name = "Graph"
	_world.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.add_child(_world)
	_edges = Node2D.new()
	_edges.name = "Edges"
	_edges.draw.connect(_draw_world)
	_world.add_child(_edges)
	# Owner, 10 Dec 2026: "I don't want the arrows to ever disappear, regardless of zoom". The renderer culls a canvas
	# item whose drawn bounds miss the view; an effectively infinite custom rect means the arrow layer is never culled,
	# however far in or out the graph is zoomed or panned (the canvas still clips it to the well).
	RenderingServer.canvas_item_set_custom_rect(_edges.get_canvas_item(), true, EDGES_NEVER_CULLED)
	edges_custom_rect = EDGES_NEVER_CULLED
	positions = g.layout()
	for id in g.nodes:
		_add_card(int(id))
	for e in g.edges:
		var p := Pill.new(String(e["label"]))
		p.name = "Pill%d_%d" % [int(e["from"]), int(e["to"])]
		p.visible = p.label != ""
		_world.add_child(p)
		pills.append(p)
	if g.return_label != "":
		# A hub's shared way back (2026-12-09), once, under the hub.
		return_pill = Pill.new(g.return_label)
		return_pill.name = "ReturnPill"
		_world.add_child(return_pill)
	tag = ThisCardTag.new()
	tag.name = "ThisCard"
	_world.add_child(tag)
	_place_overlays()
	_glow_tex = _radial(HOVER_GLOW)
	_well_tex = _radial(Color(Gilt.GOLD, 0.05))   # the well's #D4AF6A0d glow


## A radial glow texture: `c` at the centre fading to clear at the edge.
static func _radial(c: Color) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, c)
	gr.set_color(1, Color(c, 0.0))
	t.gradient = gr
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _ready() -> void:
	# Sized again once in the tree: outside it a Control keeps its cached minimum (the larger "big" card size),
	# which clamps the smaller graph size.
	for id in cards:
		GameUi.resize_card(cards[id], graph.card)
		(cards[id] as Control).position = positions[id]


func _add_card(id: int) -> void:
	var w := CardWidget.new()
	w.name = "Card%d" % id
	w.auto_hover = false
	w.show_tooltip = false
	var face := MatchView.def_view(id)
	face["face_up"] = true
	w.setup(face, "big")
	w.flip_on_hover = true
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND   # a click opens its details
	w.mouse_entered.connect(func(): _set_hover(id))
	w.mouse_exited.connect(func():
		if hover_id == id:
			_set_hover(-1))
	# A drag that starts on a card pans too (the card takes the press; the motion and the release reach the canvas,
	# which tells a click from a pan). A right press opens the card at once.
	w.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_begin_drag()
			_press_id = id
			_press_travel = 0.0
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			choose(id))
	_world.add_child(w)
	GameUi.resize_card(w, graph.card)
	w.position = positions[id]
	# Stretch the card's internal canvas items over it so it is not culled while its top-left is out of view
	# (CardBrowser.GridCell._cull_rects, owner D6).
	var own := w.get_children(false)
	for ch in w.get_children(true):
		var ci := ch as Control
		if ci != null and not own.has(ci) and ci.position == Vector2.ZERO and ci.anchor_right == 0.0:
			ci.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cards[id] = w


## Puts each pill on its arrow's midpoint and the pin over its card.
func _place_overlays() -> void:
	for i in graph.edges.size():
		var p: Pill = pills[i]
		# A hub's spoke label sits out towards its version, leaving the space round the hub clear.
		var mid := TransformGraph.point(edge_curve(i), HUB_PILL_T if graph.hub != -1 else 0.5)
		p.size = p.get_combined_minimum_size()
		p.position = (mid - p.size / 2.0).round()
	if return_pill != null and positions.has(graph.hub):
		# Below the hub, where the spokes have spread apart.
		var hp: Vector2 = positions[graph.hub]
		return_pill.size = return_pill.get_combined_minimum_size()
		return_pill.position = Vector2(hp.x + (graph.card.x - return_pill.size.x) / 2.0,
			hp.y + graph.card.y + RETURN_LIFT).round()
	if positions.has(graph.start):
		var at: Vector2 = positions[graph.start]
		tag.size = TAG_SIZE
		tag.position = Vector2(at.x + (graph.card.x - TAG_SIZE.x) / 2.0, at.y - TAG_GAP - TAG_SIZE.y).round()


## Everything drawn in graph space (cards, pin, pills).
func graph_bounds() -> Rect2:
	var r := Rect2()
	var first := true
	for id in positions:
		var cr := Rect2(positions[id], graph.card)
		r = cr if first else r.merge(cr)
		first = false
	if tag != null and positions.has(graph.start):
		r = r.merge(Rect2(tag.position, TAG_SIZE))
	for p in pills:
		if (p as Control).visible:
			r = r.merge(Rect2((p as Control).position, (p as Control).size))
	for i in graph.edges.size():
		var q := edge_curve(i)
		r = r.expand(TransformGraph.point(q, 0.5))
	return r


## Fits the whole graph in the well (never above the design's size) and centres it.
func fit() -> void:
	if _canvas == null or _canvas.size.x <= 0.0:
		return
	var b := graph_bounds().grow(FIT_MARGIN)
	var k := minf(1.0, minf(_canvas.size.x / b.size.x, _canvas.size.y / b.size.y))
	k = clampf(k, ZOOM_MIN, 1.0)
	_world.scale = Vector2(k, k)
	_world.position = ((_canvas.size - b.size * k) / 2.0 - b.position * k).round()


## The zoom at which one card exactly fits the well (its height, or its width in a narrow well); 0 before layout.
func fill_zoom() -> float:
	if _canvas == null or _canvas.size.x <= 0.0 or graph.card.x <= 0.0:
		return 0.0
	return minf(_canvas.size.x / graph.card.x, _canvas.size.y / graph.card.y)


## The deepest zoom: a card filling the well (times FILL_K), at least ZOOM_MAX.
func max_zoom() -> float:
	return maxf(ZOOM_MAX, fill_zoom() * FILL_K)


## Zooms by `factor` about canvas point `at` (clamped to ZOOM_MIN..max_zoom()).
func zoom_at(at: Vector2, factor: float) -> void:
	var k0 := _world.scale.x
	var k1 := clampf(k0 * factor, ZOOM_MIN, max_zoom())
	if is_equal_approx(k0, k1):
		return
	var g := (at - _world.position) / k0
	_world.scale = Vector2(k1, k1)
	_world.position = at - g * k1
	_moved = true


## Pans the graph by `d` canvas pixels.
func pan(d: Vector2) -> void:
	_world.position += d
	_moved = true


## Opens card `id`'s details: emits card_chosen and closes the graph (once; nothing while closing).
func choose(id: int) -> void:
	if _closing or not cards.has(id):
		return
	_press_id = -1
	Sfx.play("select")
	card_chosen.emit(id)
	close()


func _on_canvas_resized() -> void:
	if not _moved:
		fit()


func _begin_drag() -> void:
	_dragging = true
	_canvas.mouse_default_cursor_shape = Control.CURSOR_DRAG


func _on_canvas_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_id = -1   # a press on the well itself (a card's press never reaches here)
				_begin_drag()
			else:
				_dragging = false
				_canvas.mouse_default_cursor_shape = Control.CURSOR_ARROW
				var id := _press_id
				_press_id = -1
				if id != -1 and _press_travel <= CLICK_SLOP:
					choose(id)
			_canvas.accept_event()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var f := ZOOM_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP
			zoom_at(mb.position, pow(f, maxf(mb.factor, 1.0)) if mb.factor > 0.0 else f)
			_canvas.accept_event()
		return
	var mm := ev as InputEventMouseMotion
	if mm != null and _dragging:
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_press_travel += mm.relative.length()
			if _press_id == -1 or _press_travel > CLICK_SLOP:
				pan(mm.relative)
		else:
			_dragging = false
			_canvas.mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	var pg := ev as InputEventMagnifyGesture
	if pg != null:
		zoom_at(pg.position, pg.factor)
		_canvas.accept_event()
		return
	var pn := ev as InputEventPanGesture
	if pn != null:
		pan(-pn.delta * 8.0)
		_canvas.accept_event()


func _on_scrim_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or not (mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return
	if not _modal.panel.get_global_rect().has_point(mb.global_position):
		close()
		_modal.accept_event()


func _set_hover(id: int) -> void:
	if id == hover_id:
		return
	hover_id = id
	_edges.queue_redraw()


func _appear() -> void:
	if not is_inside_tree():
		return
	Sfx.play("panel_open")
	if UIStyle.reduce_motion:
		return
	modulate.a = 0.0
	_modal.panel.scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(0.16))
	tw.tween_property(_modal.panel, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _unhandled_input(ev: InputEvent) -> void:
	if _closing:
		return
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var d := Vector2.ZERO
	if ev.is_action_pressed("ui_left", true):
		d.x = KEY_PAN
	elif ev.is_action_pressed("ui_right", true):
		d.x = -KEY_PAN
	elif ev.is_action_pressed("ui_up", true):
		d.y = KEY_PAN
	elif ev.is_action_pressed("ui_down", true):
		d.y = -KEY_PAN
	if d != Vector2.ZERO:
		pan(d)
		get_viewport().set_input_as_handled()
		return
	var ke := ev as InputEventKey
	if ke != null and ke.pressed:
		if ke.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			zoom_at(_canvas.size / 2.0, ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif ke.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			zoom_at(_canvas.size / 2.0, 1.0 / ZOOM_STEP)
			get_viewport().set_input_as_handled()


## The well (the design's Graph Canvas): a dark fill warmed by a faint gold glow left of centre, a thin line.
func _draw_canvas() -> void:
	var r := Rect2(Vector2.ZERO, _canvas.size)
	GiltDraw.box(_canvas, r, Gilt.INK_SOFT, Color.TRANSPARENT, 4.0)
	if _well_tex != null:
		_canvas.draw_texture_rect(_well_tex, Rect2(r.size.x * 0.4 - r.size.x / 2.0, 0.0, r.size.x, r.size.y), false)
	GiltDraw.box(_canvas, r, Color.TRANSPARENT, Gilt.LINE_SOFT, 4.0)


## Graph space, under the cards: the hover glow, card shadows, the arrows and their heads, the hover ring.
func _draw_world() -> void:
	var rad := GiltCardFace.radius_for(graph.card.x)
	if hover_id != -1 and positions.has(hover_id):
		var c := Rect2(positions[hover_id], graph.card).get_center()
		_edges.draw_texture_rect(_glow_tex, Rect2(c - HOVER_GLOW_SIZE / 2.0, HOVER_GLOW_SIZE), false)
	for id in positions:
		GiltDraw.shadow(_edges, Rect2(positions[id], graph.card), Color(0, 0, 0, 0.7), 26.0, 12.0, rad)
	for i in graph.edges.size():
		var e: Dictionary = graph.edges[i]
		var hot := hover_id != -1 and (int(e["from"]) == hover_id or int(e["to"]) == hover_id)
		_draw_edge(edge_curve(i), hot, bool(e.get("both", false)))
	if hover_id != -1 and positions.has(hover_id):
		var rr := Rect2(positions[hover_id], graph.card).grow(RING_GROW)
		GiltDraw.shadow(_edges, rr, RING_GLOW, 18.0, 0.0, 14.0)
		GiltDraw.box(_edges, rr, Color.TRANSPARENT, RING_COLOR, 14.0, 2.0)


## One arrow: the curve stopped short of its head, then the head (with a soft pink glow); `hot` adds a wider
## glow along the curve and a bigger head (the hovered card's arrows).
func _draw_edge(q: PackedVector2Array, hot: bool, both: bool = false) -> void:
	var head := HEAD_HOT if hot else HEAD
	var dir := TransformGraph.tangent(q, 1.0)
	var tip := q[2]
	var base := tip - dir * head
	# Stop the curve where it meets the head's base (and the tail's, for an arrow both ways).
	var cut := PackedVector2Array()
	for s in CURVE_SAMPLES + 1:
		var p := TransformGraph.point(q, float(s) / CURVE_SAMPLES)
		if p.distance_to(tip) < head * 0.8:
			break
		if both and p.distance_to(q[0]) < head * 0.8:
			continue
		cut.append(p)
	cut.append(tip - dir * head * 0.8)
	if both:
		var back_dir := -TransformGraph.tangent(q, 0.0)
		var t0 := q[0]
		var b0 := t0 - back_dir * head
		var s0 := Vector2(-back_dir.y, back_dir.x) * head * 0.5
		_edges.draw_colored_polygon(PackedVector2Array([t0, b0 + s0, b0 - s0]), EDGE_COLOR)
	if hot:
		_edges.draw_polyline(cut, Color(EDGE_COLOR, 0.14), 8.0, true)
		_edges.draw_polyline(cut, Color(EDGE_COLOR, 0.3), 4.5, true)
	else:
		_edges.draw_polyline(cut, Color(EDGE_COLOR, 0.12), 5.0, true)
	_edges.draw_polyline(cut, EDGE_COLOR, EDGE_W, true)
	var side := Vector2(-dir.y, dir.x) * head * 0.5
	var tri := PackedVector2Array([tip, base + side, base - side])
	var glow := PackedVector2Array([tip + dir * 2.0, base + side * 1.35 - dir * 1.5, base - side * 1.35 - dir * 1.5])
	_edges.draw_colored_polygon(glow, Color(EDGE_COLOR, 0.3))
	_edges.draw_colored_polygon(tri, EDGE_COLOR)


## The trigger pill on an arrow (the design's Condition Pill): a dark rounded pill with a thin pink line, the
## pink refresh icon and the trigger in EB Garamond; a long trigger wraps (TransformGraph.pill_lines).
class Pill extends Control:
	var label := ""
	var _lines := PackedStringArray()

	func _init(p_label: String) -> void:
		label = p_label
		_lines = TransformGraph.pill_lines(label)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = TransformGraph.pill_size(label)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := minf(TransformGraph.PILL_H / 2.0, size.y / 2.0)
		GiltDraw.box(self, r, TransformGraphView.PILL_FILL, TransformGraphView.PILL_EDGE, rad)
		var f := Gilt.body_font()
		var px := int(TransformGraph.PILL_PX)
		var line_h := f.get_height(px)
		var ic := Gilt.icon("refresh-cw")
		var x := TransformGraph.PILL_PAD
		var top := (size.y - line_h * _lines.size()) / 2.0
		if ic != null:
			var isz := TransformGraph.PILL_ICON
			var iy := (size.y - isz) / 2.0 if _lines.size() <= 1 else top + (line_h - isz) / 2.0
			draw_texture_rect(ic, Rect2(Vector2(x, iy), Vector2(isz, isz)), false, TransformGraphView.EDGE_COLOR)
		x += TransformGraph.PILL_ICON + TransformGraph.PILL_ICON_GAP
		for i in _lines.size():
			var y := top + i * line_h + f.get_ascent(px)
			draw_string(f, Vector2(x, y), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Gilt.PARCH)


## The THIS CARD pin over the card the details were opened for (the design's This Card Tag): a 100 x 24 pill,
## warm dark fill, gold line, a gold map pin and THIS CARD in tracked Cormorant italic.
class ThisCardTag extends Control:
	const TEXT := "THIS CARD"
	const PX := 11
	const FILL := Color("1a140e")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = TransformGraphView.TAG_SIZE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, FILL, Gilt.GOLD, size.y / 2.0)
		var f := Gilt.label_font(2.0)
		var tw := f.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
		var isz := 11.0
		var gap := 6.0
		var x := (size.x - (isz + gap + tw)) / 2.0
		var ic := Gilt.icon("map-pin")
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(x, (size.y - isz) / 2.0), Vector2(isz, isz)), false, Gilt.GOLD)
		var asc := f.get_ascent(PX)
		var y := (size.y - (asc + f.get_descent(PX))) / 2.0 + asc
		draw_string(f, Vector2(x + isz + gap, y), TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Gilt.GOLD_L)
