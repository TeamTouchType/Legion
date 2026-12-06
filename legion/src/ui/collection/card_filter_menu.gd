class_name CardFilterMenu
extends BaseButton
## The collection grids' one dropdown filter (card-list.png "All Categories"): a Gilt select whose list
## holds the category, Race and (when the browser lists them) Transformed / Disabled tick boxes in titled
## groups, then a Reset row. It drives the browser's CardBrowser.MultiFilter models (cat_filter,
## race_filter, special_filter), which keep the filter state and API; one control keeps the filter row
## as clean as the design (the design shows a single dropdown; the Race and Transformed / Disabled ticks
## have no control of their own there).
## Closed value: "All Categories" while every group is at its default, the one value when a single value
## is ticked in the single changed group, otherwise "N filters"; a changed filter reads in pale gold.

## The player ticked, unticked or reset something (the models are already updated).
signal changed

const ALL_TEXT := "All Categories"
const RESET_TEXT := "Reset filters"

var popup := PopupMenu.new()
## [[title, MultiFilter], ...] in list order.
var groups: Array = []
## Popup index -> [MultiFilter, value].
var _rows: Dictionary = {}
var _reset_index := -1
var _hover := false
var _open := false


func _init(p_groups: Array = [], w: float = 156.0) -> void:
	groups = p_groups
	custom_minimum_size = Vector2(w, 40)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	name = "FilterMenu"
	GiltPopup.style(popup)
	popup.hide_on_checkable_item_selection = false
	popup.hide_on_item_selection = false
	add_child(popup, false, Node.INTERNAL_MODE_FRONT)
	popup.index_pressed.connect(_on_index)
	popup.popup_hide.connect(func(): _open = false; queue_redraw())
	pressed.connect(_show_popup)
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	_build()


func _build() -> void:
	popup.clear()
	_rows.clear()
	for g in groups:
		var f: CardBrowser.MultiFilter = g[1]
		popup.add_separator(String(g[0]).to_upper())
		for o in f.options:
			popup.add_check_item(String(o[0]))
			_rows[popup.item_count - 1] = [f, String(o[1])]
	popup.add_separator()
	popup.add_item(RESET_TEXT)
	_reset_index = popup.item_count - 1
	sync()


## Re-reads the models (call after any change made in code).
func sync() -> void:
	for i in _rows:
		var r: Array = _rows[i]
		popup.set_item_checked(i, (r[0] as CardBrowser.MultiFilter).values().has(r[1]))
	popup.set_item_disabled(_reset_index, changed_count() == 0)
	queue_redraw()


## Number of groups away from their default ticks.
func changed_count() -> int:
	var n := 0
	for g in groups:
		if not _at_default(g[1]):
			n += 1
	return n


static func _at_default(f: CardBrowser.MultiFilter) -> bool:
	var a := f.values()
	var b := f.defaults.duplicate()
	a.sort()
	b.sort()
	return a == b


## The closed value text.
func value_text() -> String:
	var moved: Array = groups.filter(func(g): return not _at_default(g[1]))
	if moved.is_empty():
		return ALL_TEXT
	if moved.size() == 1:
		var f: CardBrowser.MultiFilter = moved[0][1]
		var vals := f.values()
		if vals.size() == 1:
			return f.label_text()
		if vals.is_empty():
			return f.none_text
	return "%d filters" % moved.size()


## The popup index of value `value` of filter `f` (-1 when absent): tests and dev drivers.
func index_of(f: CardBrowser.MultiFilter, value: String) -> int:
	for i in _rows:
		if _rows[i][0] == f and _rows[i][1] == value:
			return i
	return -1


## The Reset row's popup index.
func reset_index() -> int:
	return _reset_index


func _on_index(i: int) -> void:
	if i == _reset_index:
		for g in groups:
			(g[1] as CardBrowser.MultiFilter).reset()
	elif _rows.has(i):
		var f: CardBrowser.MultiFilter = _rows[i][0]
		var v: String = _rows[i][1]
		var vals := f.values()
		if vals.has(v):
			vals.erase(v)
		else:
			vals.append(v)
		f.set_values(vals)
	else:
		return
	sync()
	changed.emit()


func _show_popup() -> void:
	var k := get_global_transform_with_canvas().get_scale()
	popup.reset_size()
	popup.min_size = Vector2i(int(maxf(size.x, 210.0) * k.x), 0)
	popup.position = Vector2i(get_screen_position() + Vector2(0, (size.y + 4.0) * k.y))
	_open = true
	queue_redraw()
	popup.popup()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var edge := Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.85), 1.0 if (_hover or _open) else 0.0)
	GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.7), edge, 3.0)
	var f: Font = Gilt.label_font(0.5)
	var fs := 15
	var asc := f.get_ascent(fs)
	var y := (size.y - (asc + f.get_descent(fs))) / 2.0 + asc
	var col := Gilt.GOLD_L if changed_count() > 0 else Gilt.PARCH
	draw_string(f, Vector2(14, y), value_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 14.0 - 34.0, fs, col)
	var ic := Gilt.icon("chevron-up" if _open else "chevron-down")
	if ic != null:
		draw_texture_rect(ic, Rect2(Vector2(size.x - 14.0 - 14.0, (size.y - 14.0) / 2.0), Vector2(14, 14)), false, Gilt.GOLD)
