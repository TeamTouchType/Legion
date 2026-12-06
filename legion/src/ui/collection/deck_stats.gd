class_name DeckStats
extends Control
## The deck composition (owner feedback 6 Dec 2026, D10 / D12): one drawn block, used by the deck builder
## (behind the chart button by the deck's name) and the Decks page's Selected Deck panel. Four rows, each
## under a small caption at the left:
##   COST      the AP curve: a bar per cost 0, 1, 2, 3, 4+ (copies above, cost below, the tallest in the gold
##             gradient), and at the right the average AP cost of the deck's AP cards.
##   TYPES     each Type's ring and icon with its copies, most common first.
##   RACES     each race's pennant and glyph (the card's own race mark) with its copies, most common first.
##   CATEGORY  each category's colour diamond with its copies: Unit, Spell, Trap, Power, Fusion, Arcane, Spirit
##             (a Basic unit counts as a Unit).
## A row of chips wraps when it does not fit; a row with nothing to count shows a faint dash. Hovering a
## chip names it. Pure display: set_cards() reads DeckFacts.

## Caption column width.
const CAP_W := 68.0
## The cost row: height, bar size range, the tallest bar and the average's column.
const CURVE_H := 70.0
const BAR_W_MAX := 30.0
const BAR_GAP := 8.0
const BAR_MAX_H := 34.0
const AVG_W := 46.0
## Chip rows: line height, gap between rows, gap between chips, icon box.
const ROW_H := 26.0
const ROW_GAP := 12.0
const LINE_GAP := 4.0
const CHIP_GAP := 11.0
const ICON := 22.0
const CAPTIONS := ["COST", "TYPES", "RACES", "CATEGORY"]
const CATEGORY_NAMES := {"unit": "Unit", "spell": "Spell", "trap": "Trap", "power": "Power", "fusion": "Fusion",
	"arcane": "Arcane", "spirit": "Spirit"}

## Copies per AP cost bucket [0, 1, 2, 3, 4+].
var curve: Array = [0, 0, 0, 0, 0]
## The average AP cost (0 when the deck has no AP card).
var avg := 0.0
## [[Type, copies], ...], [[race, copies], ...], [[category, copies], ...].
var types: Array = []
var races: Array = []
var categories: Array = []

## [Rect2, name] of every chip drawn (the tooltip).
var _hits: Array = []
var _laid_w := -1.0


func _init() -> void:
	name = "DeckStats"
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, _height(320.0))
	resized.connect(_relayout)


## Shows the composition of deck id list `cards`.
func set_cards(cards: Array) -> void:
	curve = DeckFacts.curve(cards)
	avg = DeckFacts.avg_cost(cards)
	types = DeckFacts.type_counts(cards)
	races = DeckFacts.race_counts(cards)
	categories = DeckFacts.category_counts(cards)
	_laid_w = -1.0
	_relayout()
	queue_redraw()


## The average cost as drawn ("1.4", "–" when the deck has no AP card).
func avg_text() -> String:
	return "%.1f" % avg if avg > 0.0 else "–"


## The chips' names in drawing order (tests): {"types": [...], "races": [...], "categories": [...]}.
func chip_names() -> Dictionary:
	return {"types": types.map(func(e): return String(e[0])), "races": races.map(func(e): return String(e[0])),
		"categories": categories.map(func(e): return String(e[0]))}


func _relayout() -> void:
	var w := size.x if size.x > 0.0 else 320.0
	if is_equal_approx(w, _laid_w):
		return
	_laid_w = w
	var h := _height(w)
	if not is_equal_approx(custom_minimum_size.y, h):
		custom_minimum_size.y = h
		update_minimum_size()


func _height(w: float) -> float:
	var h := CURVE_H
	for row in [[types, "type"], [races, "race"], [categories, "category"]]:
		var lines := _lines(row[0], String(row[1]), w - CAP_W)
		h += ROW_GAP + lines * ROW_H + (lines - 1) * LINE_GAP
	return h


## Lines a chip row needs in `avail` px (at least one).
func _lines(list: Array, kind: String, avail: float) -> int:
	var lines := 1
	var x := 0.0
	for e in list:
		var cw := _chip_w(e, kind)
		if x > 0.0 and x + cw > avail:
			lines += 1
			x = 0.0
		x += cw + CHIP_GAP
	return lines


func _chip_w(e: Array, kind: String) -> float:
	var f := Gilt.heading_font(0.5, 600)
	return _icon_w(kind) + 5.0 + f.get_string_size(str(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x


## Width of a chip's mark: the Type ring, the race pennant, the category diamond.
func _icon_w(kind: String) -> float:
	return 16.0 if kind == "category" else (18.0 if kind == "race" else ICON)


func _get_tooltip(at: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(at):
			return String(h[1])
	return ""


func _draw() -> void:
	_hits.clear()
	var lf := Gilt.label_font(1.5)
	var y := 0.0
	# Captions.
	var cap_y := [14.0]
	_draw_curve()
	y = CURVE_H
	var rows := [[types, "type"], [races, "race"], [categories, "category"]]
	for i in rows.size():
		y += ROW_GAP
		cap_y.append(y + ROW_H / 2.0 + 4.0)
		y = _draw_chips(rows[i][0], String(rows[i][1]), y)
	for i in CAPTIONS.size():
		draw_string(lf, Vector2(0, cap_y[i]), CAPTIONS[i], HORIZONTAL_ALIGNMENT_LEFT, CAP_W - 4.0, 10, Gilt.DIM)


func _draw_curve() -> void:
	var hf := Gilt.heading_font(0.0)
	var lf := Gilt.label_font(0.5)
	var area := size.x - CAP_W - AVG_W - 10.0
	var bw := clampf((area - 4.0 * BAR_GAP) / 5.0, 16.0, BAR_W_MAX)
	var top := 0
	for v in curve:
		top = maxi(top, int(v))
	var base_y := CURVE_H - 20.0
	for i in curve.size():
		var n := int(curve[i])
		var h := 0.0 if top <= 0 else maxf(3.0 if n > 0 else 0.0, BAR_MAX_H * float(n) / float(top))
		var x := CAP_W + i * (bw + BAR_GAP)
		var hi := n == top and n > 0
		if h > 0.0:
			var br := Rect2(x, base_y - h, bw, h)
			var cols: Array = Gilt.GOLD_GRAD if hi else [Color("8a6e3e"), Color("6a5530"), Color("4a3a24")]
			draw_polygon(PackedVector2Array([br.position, Vector2(br.end.x, br.position.y), br.end, Vector2(br.position.x, br.end.y)]),
				PackedColorArray([cols[0], cols[0], cols[2], cols[2]]))
			GiltDraw.box(self, br, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.25), 1.0)
		else:
			GiltDraw.hline(self, Vector2(x, base_y - 0.5), Vector2(x + bw, base_y - 0.5), Color(Gilt.GOLD_D, 0.5), Color(Gilt.GOLD_D, 0.5))
		var s := str(n)
		var sw := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(hf, Vector2(x + (bw - sw) / 2.0, base_y - h - 5.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Gilt.GOLD_L if hi else Gilt.MUTED)
		var lab := "4+" if i == 4 else str(i)
		var lw := lf.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(lf, Vector2(x + (bw - lw) / 2.0, CURVE_H - 4.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Gilt.DIM)
	# The average, right-aligned beside the curve: AVG over the value.
	var ax := size.x
	var cap := Gilt.label_font(2.0)
	var cw := cap.get_string_size("AVG", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(cap, Vector2(ax - cw, 14.0), "AVG", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.DIM)
	var vf := Gilt.heading_font(1.0, 700)
	var v := avg_text()
	var vw := vf.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	GiltDraw.text(self, vf, Vector2(ax - vw, base_y - 2.0), v, 24, Gilt.GOLD_L if avg > 0.0 else Gilt.DIM, 0.7)
	var apw := cap.get_string_size("AP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if avg > 0.0:
		draw_string(cap, Vector2(ax - apw, CURVE_H - 4.0), "AP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gilt.DIM)
	_hits.append([Rect2(ax - maxf(vw, cw), 0, maxf(vw, cw), CURVE_H), "Average AP cost"])


## Draws one wrapped chip row starting at `y`; returns the y under it.
func _draw_chips(list: Array, kind: String, y: float) -> float:
	var hf := Gilt.heading_font(0.5, 600)
	var avail := size.x - CAP_W
	if list.is_empty():
		GiltDraw.hline(self, Vector2(CAP_W, y + ROW_H / 2.0), Vector2(CAP_W + 18.0, y + ROW_H / 2.0), Color(Gilt.GOLD_D, 0.6), Color(Gilt.GOLD_D, 0.6))
		return y + ROW_H
	var x := 0.0
	var line_y := y
	var iw := _icon_w(kind)
	for e in list:
		var cw := _chip_w(e, kind)
		if x > 0.0 and x + cw > avail:
			x = 0.0
			line_y += ROW_H + LINE_GAP
		var ir := Rect2(CAP_W + x, line_y + (ROW_H - ICON) / 2.0, iw, ICON)
		var key := String(e[0])
		match kind:
			"type":
				GiltDraw.tex(self, Gilt.part("type_ring"), ir)
				var isz := ICON * 0.58
				GiltDraw.tex_fit(self, Gilt.type_icon(key), Rect2(ir.get_center() - Vector2(isz, isz) / 2.0, Vector2(isz, isz)))
			"race":
				var pr := Rect2(ir.position.x + 1.0, line_y, iw - 2.0, ROW_H)
				GiltDraw.tex(self, Gilt.part("pennant"), pr)
				var gs := pr.size.x * 0.62
				GiltDraw.tex_fit(self, Gilt.race_icon(key), Rect2(pr.position.x + (pr.size.x - gs) / 2.0, pr.position.y + pr.size.y * 0.36, gs, gs))
			_:
				var col := Gilt.category_color(key)
				var c := ir.get_center()
				GiltDraw.diamond(self, c, 15.0, 15.0, 1.0, [col.lightened(0.25), col, col.darkened(0.35)], Color(0, 0, 0, 0.8))
		var s := str(e[1])
		var by := line_y + ROW_H / 2.0 + (hf.get_ascent(14) - hf.get_descent(14)) / 2.0
		GiltDraw.text(self, hf, Vector2(ir.end.x + 5.0, by), s, 14, Gilt.PARCH, 0.6)
		var nm := String(CATEGORY_NAMES.get(key, key.capitalize())) if kind == "category" else key
		_hits.append([Rect2(ir.position.x, line_y, cw, ROW_H), nm])
		x += cw + CHIP_GAP
	return line_y + ROW_H
