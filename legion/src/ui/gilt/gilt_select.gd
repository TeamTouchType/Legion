class_name GiltSelect
extends BaseButton
## Gilt dropdown (giltlib Select): a 40 px dark box with a thin gold line, the value in EB Garamond 16 and
## a gold chevron; opens a Gilt-styled PopupMenu under itself.
## Single choice (`multi` false): add_item / select / selected / get_selected_id, signal item_selected(index).
## Multiple choice (`multi` true): check items; signal items_changed(checked: Array[int] of ids); the shown
## value is `summary` (set by the owner, e.g. "All Categories" / "2 Categories").
## `italic` uses the Cormorant italic value face (the card list's "All Categories" filter).

signal item_selected(index: int)
signal items_changed(checked_ids: Array)

var popup := PopupMenu.new()
var selected := -1
var multi := false
var italic := false:
	set(v):
		italic = v
		queue_redraw()
var font_size := 16:
	set(v):
		font_size = v
		queue_redraw()
## Text shown in multi mode (or when nothing is selected).
var summary := "":
	set(v):
		summary = v
		queue_redraw()
var placeholder := ""
var _hover := false
var _open := false


func _init(w: float = 210.0, h: float = 40.0) -> void:
	custom_minimum_size = Vector2(w, h)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	GiltPopup.style(popup)
	popup.hide_on_checkable_item_selection = false
	add_child(popup, false, Node.INTERNAL_MODE_FRONT)
	popup.index_pressed.connect(_on_index)
	popup.popup_hide.connect(func(): _open = false; queue_redraw())
	pressed.connect(_show_popup)
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func add_item(label: String, id: int = -1) -> void:
	if multi:
		popup.add_check_item(label, id)
	else:
		popup.add_radio_check_item(label, id)
		popup.hide_on_checkable_item_selection = true
	if not multi and selected < 0:
		select(0)
	queue_redraw()


func add_separator(label: String = "") -> void:
	popup.add_separator(label)


func clear() -> void:
	popup.clear()
	selected = -1
	queue_redraw()


func item_count() -> int:
	return popup.item_count


func select(idx: int) -> void:
	if idx < 0 or idx >= popup.item_count:
		return
	selected = idx
	if not multi:
		for i in popup.item_count:
			if popup.is_item_checkable(i):
				popup.set_item_checked(i, i == idx)
	queue_redraw()


func get_selected_id() -> int:
	return popup.get_item_id(selected) if selected >= 0 else -1


func get_item_text(idx: int) -> String:
	return popup.get_item_text(idx)


func set_checked_id(id: int, on: bool) -> void:
	var i := popup.get_item_index(id)
	if i >= 0:
		popup.set_item_checked(i, on)


func checked_ids() -> Array:
	var out := []
	for i in popup.item_count:
		if popup.is_item_checkable(i) and popup.is_item_checked(i):
			out.append(popup.get_item_id(i))
	return out


func _on_index(idx: int) -> void:
	if multi:
		popup.set_item_checked(idx, not popup.is_item_checked(idx))
		items_changed.emit(checked_ids())
		queue_redraw()
	else:
		select(idx)
		item_selected.emit(idx)


func _show_popup() -> void:
	# As OptionButton does: just under the box, at least as wide as it (screen coordinates handle both
	# embedded and native popup windows).
	var k := get_global_transform_with_canvas().get_scale()
	popup.reset_size()
	popup.min_size = Vector2i(int(size.x * k.x), 0)
	popup.position = Vector2i(get_screen_position() + Vector2(0, (size.y + 4.0) * k.y))
	_open = true
	queue_redraw()
	popup.popup()


func _value_text() -> String:
	if multi or selected < 0:
		return summary if summary != "" else placeholder
	return popup.get_item_text(selected)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var a := 0.45 if disabled else 1.0
	var edge := Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.85), 1.0 if (_hover or _open) else 0.0)
	edge.a *= a
	GiltDraw.box(self, r, Color(Gilt.INK, Gilt.INK.a * a), edge, 3.0)
	var f: Font = Gilt.label_font(0.5) if italic else Gilt.body_font()
	var fs := font_size - (1 if italic else 0)
	var asc := f.get_ascent(fs)
	var y := (size.y - (asc + f.get_descent(fs))) / 2.0 + asc
	var col := Gilt.PARCH
	col.a *= a
	var ip := 15.0 if not italic else 14.0
	draw_string(f, Vector2(14, y), _value_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0 - ip - 6.0, fs, col,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL)
	var ic := Gilt.icon("chevron-up" if _open else "chevron-down")
	if ic != null:
		draw_texture_rect(ic, Rect2(Vector2(size.x - 14.0 - ip, (size.y - ip) / 2.0), Vector2(ip, ip)), false,
			Color(Gilt.GOLD, a))
