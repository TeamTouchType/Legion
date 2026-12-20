class_name CardGrid
extends Container
## The card browser's grid: equal cells in columns, left to right. A filtered-out cell is parked far outside the view
## instead of hidden: it keeps its drawn face, so a filter change that brings back 200 cards moves them instead of redrawing
## them. With `fit_cols` > 0 the cells are sized to fill the width in that many columns (`card_size_changed` tells the
## browser to resize its cells); without, as many cells of their own size as fit, centred.

## The fit card size changed (fit_cols > 0).
signal card_size_changed(card: Vector2)
## Where parked cells wait (outside any scroll view's clip: never drawn on screen, never hit).
const PARK := Vector2(-200000, -200000)
## Columns to fill (0: as many CELL_W cells as fit).
var fit_cols := 0
## Height a cell adds to its card (2 * CELL_PAD + footer).
var extra_h := 0.0
## A scrolling fit grid's scroll view: the cells fit its width less the scroll bar's room whether the
## bar shows or not (else a bar that hides when the cards fit widens them until it is needed again).
var fit_scroll: ScrollContainer
## Px of the scroll view's width left of the grid (the browser's HOVER_SIDE room): not cell width.
var fit_inset := 0.0
var _parked: Dictionary = {}
var _fit_card := Vector2(CardBrowser.CARD_W, CardBrowser.CARD_H)


## Shows (`on`) or parks cell `c`.
func set_shown(c: Control, on: bool) -> void:
	if on == not _parked.has(c):
		return
	if on:
		_parked.erase(c)
	else:
		_parked[c] = true
	queue_sort()
	update_minimum_size()


## True when cell `c` is parked (filtered out).
func is_parked(c: Control) -> bool:
	return _parked.has(c)


## Number of cells in the flow.
func shown_count() -> int:
	return get_child_count() - _parked.size()


## The card size of the cells (the fit size, or the first cell's).
func card_size() -> Vector2:
	if fit_cols > 0:
		return _fit_card
	var cs := _cell_size()
	return Vector2(cs.x - CardBrowser.CELL_PAD * 2.0, cs.y - extra_h)


func _cell_size() -> Vector2:
	if fit_cols > 0:
		return Vector2(_fit_card.x + CardBrowser.CELL_PAD * 2.0, _fit_card.y + extra_h)
	for c in get_children():
		if c is Control:
			return (c as Control).get_combined_minimum_size()
	return Vector2(CardBrowser.CELL_W, CardBrowser.CELL_W)


## Columns laid out now.
func columns() -> int:
	return _cols()


func _cols() -> int:
	if fit_cols > 0:
		return fit_cols
	return maxi(1, int(floor(size.x / _cell_size().x)))


func _get_minimum_size() -> Vector2:
	var n := shown_count()
	if n <= 0:
		return Vector2.ZERO
	var cs := _cell_size()
	if fit_cols > 0:
		return Vector2(0, ceilf(float(n) / fit_cols) * cs.y)
	var cols := maxi(1, int(floor(size.x / cs.x)))
	return Vector2(cs.x, ceilf(float(n) / cols) * cs.y)


## The width the fit cells fill: the grid's, or its scroll view's less the scroll bar and its gap.
func fit_width() -> float:
	if fit_scroll == null or not is_instance_valid(fit_scroll):
		return size.x
	var bar := fit_scroll.get_v_scroll_bar()
	var room := bar.get_combined_minimum_size().x + float(fit_scroll.get_theme_constant("scrollbar_v_separation"))
	return minf(size.x, fit_scroll.size.x - room - fit_inset)


## Re-reads the fit card size for the current size; true when it changed.
func _refit() -> bool:
	if fit_cols <= 0 or size.x <= 0.0:
		return false
	var want := fit_card_size(fit_width(), fit_cols)
	if want.is_equal_approx(_fit_card):
		return false
	_fit_card = want
	card_size_changed.emit(want)
	update_minimum_size()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_refit()
		update_minimum_size()
	elif what == NOTIFICATION_SORT_CHILDREN:
		_refit()
		_layout()


func _layout() -> void:
	var cs := _cell_size()
	var cols := _cols()
	# Full rows fill the width (fit_width) and a short row starts left; fixed cells are centred.
	var inset := 0.0 if fit_cols > 0 else floorf((size.x - mini(cols, shown_count()) * cs.x) / 2.0)
	var i := 0
	for ch in get_children():
		var c := ch as Control
		if c == null or c.top_level:
			continue
		if _parked.has(c):
			fit_child_in_rect(c, Rect2(PARK, cs))
			continue
		fit_child_in_rect(c, Rect2(Vector2(inset + (i % cols) * cs.x, floorf(float(i) / cols) * cs.y), cs))
		i += 1


func _on_child_exiting(n: Node) -> void:
	_parked.erase(n)


func _init() -> void:
	child_exiting_tree.connect(_on_child_exiting)


## The card size that fills `cols` columns in `width` px (cells CardBrowser.CELL_PAD around each card): whole pixels wide,
## GiltCardFace.ASPECT, never under 40 px wide.
static func fit_card_size(width: float, cols: int) -> Vector2:
	var cw := maxf(40.0, floorf(width / maxf(1.0, cols)) - CardBrowser.CELL_PAD * 2.0)
	return Vector2(cw, roundf(cw / GiltCardFace.ASPECT))


## One grid cell: the card CELL_PAD in from its edges with its glow behind it and the footer under it. set_card_size()
## re-lays it out (a fit grid resizes every cell).
##
## A CardWidget paints its face and overlays on internal 0 x 0 Controls at its top-left corner, and Godot culls a Control's
## canvas item by the Control's own rect, so a card would vanish as soon as its top-left corner left the scroll view. Each
## cell stretches those canvas items over the whole card (anchors, no offset: the drawing does not move), so a card is drawn
## until it has wholly left the view.
class Cell extends Control:
	var widget: CardWidget
	var glow: CardBrowser.SelGlow
	var footer: Control
	var footer_h := 0
	var _card := Vector2.ZERO

	## Sizes the card to `cs` and places the glow, card and footer.
	func set_card_size(cs: Vector2) -> void:
		if cs.is_equal_approx(_card):
			return
		_card = cs
		var pad := float(CardBrowser.CELL_PAD)
		if glow != null:
			glow.position = Vector2(pad, pad)
			glow.size = cs
		if widget != null:
			if widget.lift_k != 1.0 or widget.lift_offset != Vector2.ZERO:
				widget.lift_k = 1.0
				widget.lift_offset = Vector2.ZERO
			GameUi.resize_card(widget, cs)
			widget.position = Vector2(pad, pad)
			_cull_rects()
		if footer != null:
			footer.position = Vector2(0, pad + cs.y + 4.0)
			footer.size = Vector2(cs.x + pad * 2.0, footer_h - 4.0)
			var pp := footer.get_node_or_null("Pips") as CardPips
			if pp == null:
				pp = footer.get_node_or_null("OwnFoot/Pips") as CardPips
			if pp != null:
				pp.font_px = 14 if cs.x >= 240.0 else CardPips.FONT_PX
			var own := footer.get_node_or_null("OwnFoot") as CardOwnFoot
			if own != null:
				own.relayout()

	## The card size the cell holds.
	func card_size() -> Vector2:
		return _card

	## The card's internal canvas items (face, overlays) span the card: culled only once it is out of view.
	func _cull_rects() -> void:
		if widget == null:
			return
		var own := widget.get_children(false)
		for ch in widget.get_children(true):
			var ci := ch as Control
			if ci != null and not own.has(ci) and ci.position == Vector2.ZERO and ci.anchor_right == 0.0:
				ci.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
