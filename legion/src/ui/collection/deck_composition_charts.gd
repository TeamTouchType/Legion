class_name DeckCompositionCharts
extends Control
## The gap above and below the inline block's rule (inline_block).
const INLINE_GAP := 12
## A deck's composition as four small bar charts (owner feedback 7 Dec 2026, DL2; replaces the 6 Dec
## DeckStats chips): COST (copies per AP cost, with the average AP cost at the right of its caption), TYPES,
## RACES and CATEGORIES (copies per Type, race and card category the deck holds; a Basic unit counts as a
## Unit). B5 (7 Dec 2026): every chart, COST too, has a bar only for what the deck holds (cheapest first). Every chart is drawn the same way: a caption, a thin gold baseline, one bar per entry
## (the tallest in the gold gradient, the others bronze) with its copies above it, and the x-axis legend under
## it: the cost number, or the entry's icon from CardIcons (type glyph, race glyph, category icon). Types and
## races run most common first, categories in catalogue order, costs cheapest first; entries the deck lacks are
## left out.
##
## Reusable (deck list, deck builder, the final draft screen): sized by its parent. The charts sit in one
## column below 300 px of width, two columns below 640 px, four in a row from there; the minimum height
## follows. A change of cards grows / shrinks the bars from what they showed (no motion under Reduce motion).
## Hovering a bar lights it and names it. Pure display: set_cards() reads DeckFacts.

const CHARTS := ["cost", "type", "race", "category"]
const CAPTIONS := {"cost": "COST", "type": "TYPES", "race": "RACES", "category": "CATEGORIES"}
const CATEGORY_NAMES := {"unit": "Unit", "spell": "Spell", "trap": "Trap", "power": "Power", "fusion": "Fusion",
	"arcane": "Arcane", "spirit": "Spirit"}
## Widths below which the charts take one / two columns.
const ONE_COLUMN_BELOW := 300.0
const TWO_COLUMNS_BELOW := 640.0
## Gaps between chart cells.
const COL_GAP := 28.0
const ROW_GAP := 16.0
## One chart: caption line, count line above the bars, the tallest bar, legend line, inner gaps.
const CAP_H := 16.0
const COUNT_H := 15.0
const BAR_MAX_H := 36.0
const LEGEND_H := 20.0
const GAP := 5.0
## Bar width bounds, and the least slots a chart is spread over (so few bars stay as wide as the cost bars).
const BAR_W_MAX := 26.0
const BAR_W_MIN := 9.0
const MIN_SLOTS := 5
## Legend icon size (at most; shrinks with narrow slots).
const ICON := 18.0
## Seconds the bars take to reach new values.
const GROW := 0.26

## Copies per AP cost bucket [0, 1, 2, 3, 4+] (DeckFacts.curve; kept for callers, not drawn).
var curve: Array = [0, 0, 0, 0, 0]
## Copies per AP cost the deck has, cheapest first: [[cost, copies], ...] (B5: what the COST chart draws).
var costs: Array = []
## The average AP cost (0 when the deck has no AP card).
var avg := 0.0
## [[Type, copies], ...] most first, [[race, copies], ...] most first, [[category, copies], ...] catalogue order.
var types: Array = []
var races: Array = []
var categories: Array = []

## Bar heights as fractions of their chart's tallest: shown before the last change and now ("kind:key" -> f).
var _from: Dictionary = {}
var _to: Dictionary = {}
var _anim := 1.0
var _tw: Tween
## [Rect2, "kind:key", name] of every bar slot drawn (hover and the tooltip).
var _hits: Array = []
var _hover_key := ""
var _laid_w := -1.0


func _init() -> void:
	name = "DeckCompositionCharts"
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, height_for(320.0))
	resized.connect(_relayout)
	mouse_exited.connect(func():
		if _hover_key != "":
			_hover_key = ""
			queue_redraw())


## Shows the composition of `ids` (card ids, one per copy).
func set_cards(ids: Array) -> void:
	_from = _shown_fractions()
	curve = DeckFacts.curve(ids)
	costs = DeckFacts.cost_counts(ids)
	avg = DeckFacts.avg_cost(ids)
	types = DeckFacts.type_counts(ids)
	races = DeckFacts.race_counts(ids)
	categories = DeckFacts.category_counts(ids)
	_to = _fractions()
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree() or _from == _to:
		_anim = 1.0
	else:
		_anim = 0.0
		_tw = create_tween()
		_tw.tween_method(_set_anim, 0.0, 1.0, GROW).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_laid_w = -1.0
	_relayout()
	queue_redraw()


## The average cost as drawn ("1.4", "–" when the deck has no AP card).
func avg_text() -> String:
	return "%.1f" % avg if avg > 0.0 else "–"


## The bars' names per chart in drawing order (tests): {"costs": [...], "types": [...], "races": [...],
## "categories": [...]}.
func bar_names() -> Dictionary:
	return {"costs": entries("cost").map(func(e): return String(e[0])), "types": types.map(func(e): return String(e[0])),
		"races": races.map(func(e): return String(e[0])), "categories": categories.map(func(e): return String(e[0]))}


## The entries of chart `kind` ("cost", "type", "race", "category") as [[key, copies], ...].
func entries(kind: String) -> Array:
	match kind:
		"cost":
			return costs.map(func(e): return [str(int(e[0])), int(e[1])])
		"type":
			return types
		"race":
			return races
		_:
			return categories


func _set_anim(v: float) -> void:
	_anim = v
	queue_redraw()


## Charts per row at width `w`.
static func columns_for(w: float) -> int:
	if w < ONE_COLUMN_BELOW:
		return 1
	return 2 if w < TWO_COLUMNS_BELOW else 4


## The height the charts need at width `w`.
static func height_for(w: float) -> float:
	var cols := columns_for(w)
	var rows := ceili(float(CHARTS.size()) / float(cols))
	return rows * _cell_h() + (rows - 1) * ROW_GAP


static func _cell_h() -> float:
	return CAP_H + GAP + COUNT_H + BAR_MAX_H + GAP + LEGEND_H


## The rect of chart `i` at the current size.
func chart_rect(i: int) -> Rect2:
	var w := size.x if size.x > 0.0 else 320.0
	var cols := columns_for(w)
	var cw := (w - (cols - 1) * COL_GAP) / cols
	@warning_ignore("integer_division")
	var row := i / cols
	var col := i % cols
	return Rect2(col * (cw + COL_GAP), row * (_cell_h() + ROW_GAP), cw, _cell_h())


func _relayout() -> void:
	var w := size.x if size.x > 0.0 else 320.0
	if is_equal_approx(w, _laid_w):
		return
	_laid_w = w
	var h := height_for(w)
	if not is_equal_approx(custom_minimum_size.y, h):
		custom_minimum_size.y = h
		update_minimum_size()
	queue_redraw()


## Target fractions of every bar: copies / the chart's most.
func _fractions() -> Dictionary:
	var out := {}
	for kind in CHARTS:
		var list := entries(kind)
		var top := 0
		for e in list:
			top = maxi(top, int(e[1]))
		for e in list:
			out[kind + ":" + String(e[0])] = 0.0 if top <= 0 else float(e[1]) / float(top)
	return out


## The fractions as drawn right now (mid-animation included).
func _shown_fractions() -> Dictionary:
	var out := {}
	var keys := _to.keys()
	for k in _from:
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		out[k] = lerpf(float(_from.get(k, 0.0)), float(_to.get(k, 0.0)), _anim)
	return out


func _gui_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm == null:
		return
	var key := ""
	for h in _hits:
		if (h[0] as Rect2).has_point(mm.position):
			key = String(h[1])
	if key != _hover_key:
		_hover_key = key
		queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(at):
			return String(h[2])
	return ""


func _draw() -> void:
	_hits.clear()
	for i in CHARTS.size():
		_draw_chart(String(CHARTS[i]), chart_rect(i))


func _draw_chart(kind: String, r: Rect2) -> void:
	var cap := Gilt.label_font(2.0)
	var cap_base := r.position.y + 11.0
	draw_string(cap, Vector2(r.position.x, cap_base), CAPTIONS[kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.GOLD_D.lightened(0.15))
	if kind == "cost":
		# The average AP cost at the right of the caption: the value in Cinzel, "AVG" before it.
		var vf := Gilt.heading_font(0.5, 700)
		var v := avg_text()
		var vw := vf.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var vx := r.end.x - vw
		GiltDraw.text(self, vf, Vector2(vx, cap_base + 2.0), v, 15, Gilt.GOLD_L if avg > 0.0 else Gilt.DIM, 0.6)
		var aw := cap.get_string_size("AVG", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(cap, Vector2(vx - aw - 6.0, cap_base), "AVG", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.DIM)
		_hits.append([Rect2(vx - aw - 6.0, r.position.y, aw + vw + 6.0, CAP_H), "", "Average AP cost"])
	var list := entries(kind)
	var base_y := r.position.y + CAP_H + GAP + COUNT_H + BAR_MAX_H
	# The baseline: gold fading out to the right.
	GiltDraw.hline(self, Vector2(r.position.x, base_y + 0.5), Vector2(r.end.x, base_y + 0.5),
		Color(Gilt.GOLD_D, 0.75), Color(Gilt.GOLD_D, 0.0))
	if list.is_empty():
		var c := Vector2(r.position.x + 14.0, base_y - 9.0)
		GiltDraw.hline(self, c - Vector2(8, 0), c + Vector2(8, 0), Color(Gilt.GOLD_D, 0.6), Color(Gilt.GOLD_D, 0.6))
		return
	var slots := maxi(list.size(), MIN_SLOTS)
	var slot := r.size.x / float(slots)
	var bw := clampf(slot * 0.62, BAR_W_MIN, BAR_W_MAX)
	var top := 0
	for e in list:
		top = maxi(top, int(e[1]))
	var hf := Gilt.heading_font(0.0, 600)
	var lf := Gilt.heading_font(0.5, 500)
	var shown := _shown_fractions()
	for i in list.size():
		var key := String(list[i][0])
		var n := int(list[i][1])
		var hk := kind + ":" + key
		var hot := hk == _hover_key
		var cx := r.position.x + slot * (i + 0.5)
		var frac := float(shown.get(hk, 0.0))
		var h := BAR_MAX_H * frac
		if n > 0:
			h = maxf(h, 2.0 * minf(1.0, _anim * 4.0))
		var best := n == top and n > 0
		if h > 0.5:
			var br := Rect2(cx - bw / 2.0, base_y - h, bw, h)
			var cols: Array = Gilt.GOLD_GRAD if best else [Color("9a7b45"), Color("6e5832"), Color("4a3a24")]
			if hot:
				cols = [cols[0].lightened(0.2), cols[1].lightened(0.2), cols[2].lightened(0.15)]
			if best or hot:
				GiltDraw.shadow(self, br, Color(0.95, 0.78, 0.45, 0.22 if hot else 0.14), 8.0, 0.0, 1.0)
			draw_polygon(PackedVector2Array([br.position, Vector2(br.end.x, br.position.y), br.end, Vector2(br.position.x, br.end.y)]),
				PackedColorArray([cols[0], cols[0], cols[2], cols[2]]))
			# A bright cap line on the top edge, and a thin outline.
			draw_line(br.position + Vector2(0.5, 0.5), Vector2(br.end.x - 0.5, br.position.y + 0.5), Color(1, 0.93, 0.75, 0.55 if best else 0.25), 1.0)
			GiltDraw.box(self, br, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.3), 1.0)
		else:
			GiltDraw.hline(self, Vector2(cx - bw / 2.0, base_y - 0.5), Vector2(cx + bw / 2.0, base_y - 0.5), Color(Gilt.GOLD_D, 0.55), Color(Gilt.GOLD_D, 0.55))
		# Copies above the bar.
		var s := str(n)
		var sw := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var count_col := Gilt.GOLD_L if best or hot else (Gilt.MUTED if n > 0 else Gilt.DIM)
		draw_string(hf, Vector2(cx - sw / 2.0, base_y - h - 4.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, count_col)
		# The legend under the baseline.
		var ly := base_y + GAP
		var label := ""
		if kind == "cost":
			var lw := lf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(lf, Vector2(cx - lw / 2.0, ly + 13.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
				Gilt.PARCH if hot else (Gilt.MUTED if n > 0 else Gilt.DIM))
			label = "Cost %s" % key
		else:
			var isz := minf(ICON, slot - 3.0)
			var ir := Rect2(cx - isz / 2.0, ly + (LEGEND_H - isz) / 2.0, isz, isz)
			var tex := _icon(kind, key)
			if tex != null:
				GiltDraw.tex_fit(self, tex, ir, Color(1, 1, 1, 1.0) if hot or best else Color(1, 1, 1, 0.85))
			elif kind == "category":
				var col := Gilt.category_color(key)
				GiltDraw.diamond(self, ir.get_center(), isz * 0.8, isz * 0.8, 1.0, [col.lightened(0.25), col, col.darkened(0.35)], Color(0, 0, 0, 0.8))
			label = String(CATEGORY_NAMES.get(key, key.capitalize())) if kind == "category" else key
		_hits.append([Rect2(cx - slot / 2.0, r.position.y + CAP_H, slot, r.size.y - CAP_H), hk, label])


## The legend icon of `key` in chart `kind` (CardIcons: transparent, square, cached).
func _icon(kind: String, key: String) -> Texture2D:
	match kind:
		"type":
			return CardIcons.type(key)
		"race":
			return CardIcons.race(key)
		_:
			return CardIcons.category(key)


## The charts inline in a panel's content (owner, 9 Dec 2026, batch 4: "instead of it being a popup it should appear
## inline with the content of the panel"): a VBoxContainer named `node_name` holding `charts` and a Gilt rule under
## them, set above the panel's cards so the cards flow on below; hidden until the chart button shows it.
static func inline_block(charts: DeckCompositionCharts, node_name: String = "StatsOverlay") -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = node_name
	box.add_theme_constant_override("separation", INLINE_GAP)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.visible = false
	charts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(charts)
	var rule := GiltRule.new()
	rule.name = "ChartsRule"
	box.add_child(rule)
	var after := Control.new()
	after.custom_minimum_size.y = INLINE_GAP
	after.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(after)
	return box
