class_name GiltSelect
extends GiltPress
## Gilt dropdown (giltlib Select): a 40 px dark box with a thin gold line, the value in EB Garamond 16 and
## a gold chevron; opens a Gilt-styled PopupMenu under itself.
## add_item / select / selected; item_selected(index) when the player picks another row.

signal item_selected(index: int)

var popup := PopupMenu.new()
var selected := -1
var font_size := 16:
	set(v):
		font_size = v
		queue_redraw()
var _open := false


func _init(w: float = 210.0, h: float = 40.0) -> void:
	super()
	custom_minimum_size = Vector2(w, h)
	GiltPopup.style(popup)
	popup.hide_on_checkable_item_selection = false
	add_child(popup, false, Node.INTERNAL_MODE_FRONT)
	popup.index_pressed.connect(_on_index)
	popup.popup_hide.connect(func(): _open = false; queue_redraw())
	pressed.connect(_show_popup)


func add_item(label: String, id: int = -1) -> void:
	popup.add_radio_check_item(label, id)
	popup.hide_on_checkable_item_selection = true
	if selected < 0:
		select(0)
	queue_redraw()


func item_count() -> int:
	return popup.item_count


func select(idx: int) -> void:
	if idx < 0 or idx >= popup.item_count:
		return
	selected = idx
	for i in popup.item_count:
		if popup.is_item_checkable(i):
			popup.set_item_checked(i, i == idx)
	queue_redraw()


func get_item_text(idx: int) -> String:
	return popup.get_item_text(idx)


func _on_index(idx: int) -> void:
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
	return popup.get_item_text(selected) if selected >= 0 else ""


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var a := 0.45 if disabled else 1.0
	var edge := Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.85), 1.0 if (is_lit() or _open) else 0.0)
	edge.a *= a
	GiltDraw.box(self, r, Color(Gilt.INK, Gilt.INK.a * a), edge, 3.0)
	var f := Gilt.body_font()
	var fs := font_size
	var asc := f.get_ascent(fs)
	var y := (size.y - (asc + f.get_descent(fs))) / 2.0 + asc
	var col := Gilt.PARCH
	col.a *= a
	var ip := 15.0
	draw_string(f, Vector2(14, y), _value_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0 - ip - 6.0, fs, col,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL)
	var ic := Gilt.icon("chevron-up" if _open else "chevron-down")
	if ic != null:
		draw_texture_rect(ic, Rect2(Vector2(size.x - 14.0 - ip, (size.y - ip) / 2.0), Vector2(ip, ip)), false,
			Color(Gilt.GOLD, a))
