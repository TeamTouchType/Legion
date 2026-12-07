class_name DeckInlineEdit
extends HBoxContainer
## A deck's title or description as shown and edited in the deck panels (owner feedback 7 Dec 2026, DL3 /
## DS1): at rest the text alone (the title in Cinzel, the description in EB Garamond, "Description" in faint
## italic when there is none) with the round pencil button beside it; the pencil opens the editor in place
## (a LineEdit for the title, a DeckDescription for the description) with a confirm (check) and a cancel
## (cross) button instead of the pencil. Enter confirms (Shift+Enter: a new line in the description), Esc
## cancels (the screens route Esc here first). The switch fades in (no fade under Reduce motion).
## B6 (owner, 7 Dec 2026): a click on the text at rest (or on "Description" when there is none) opens the editor
## too, the same as the pencil; hovering the text warms it and lights the pencil (eased over HOVER_TIME).
## Owner (7 Dec 2026): while editing, a mouse press anywhere outside the editor and its buttons confirms, as the
## check does (a text `on_confirm` refuses keeps the editor open); the press still reaches what it hit.
##
## Display only: it never saves. `on_confirm` (optional, text -> bool) decides whether a confirmed text is
## taken (false: the editor stays open, e.g. a taken deck name); then `confirmed(text)` is emitted.
## `edited(text)` reports every keystroke while editing, `cancelled` a cancel, `editing_changed` both ways.

signal confirmed(text: String)
signal cancelled
signal edited(text: String)
signal editing_changed(on: bool)

## Button size and icon size (the Gilt round button).
const BTN := 30.0
const BTN_ICON := 14.0
## Seconds of the fade between rest and editing.
const FADE := 0.16
## Seconds of the text's hover warm-up (B6).
const HOVER_TIME := 0.14

## "title" or "description".
var kind := "title"
## The text at rest (what was last set or confirmed).
var value := ""
## Text shown at rest when `value` is empty ("" = nothing).
var placeholder := ""
## Called with the text on confirm; returning false keeps the editor open. Unset: every text is taken.
var on_confirm: Callable
var read_only := false

## The rest-state text.
var label: Label
## The editor: a LineEdit (title) or a DeckDescription (description).
var input: Control
## What shows while editing: the LineEdit, or the description's ink well holding its box.
var _editor: Control
var _edit_btn: GiltRoundButton
var _ok_btn: GiltRoundButton
var _cancel_btn: GiltRoundButton
var _buttons: HBoxContainer
var _editing := false
var _upper := false
var _rest_color := Gilt.IVORY
var _err := false
var _fade_tw: Tween
## How warm the text at rest is: 0 at rest, 1 hovered (B6).
var _text_hover := 0.0
var _hover_tw: Tween


## `p_kind` "title" or "description"; a title is drawn in Cinzel at `font_size` in `color`, upper-cased when
## `upper`; a description in EB Garamond 15, at most `lines` lines at rest (and in the editor before it
## scrolls).
func _init(p_kind: String = "title", font_size: int = 18, color: Color = Gilt.IVORY, upper: bool = false,
		lines: int = 3) -> void:
	kind = p_kind
	_upper = upper
	_rest_color = color
	name = "TitleEdit" if kind == "title" else "DescriptionEdit"
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The label and the editor share one VBox (one shows at a time): its height follows the shown one.
	var box := VBoxContainer.new()
	box.name = "Box"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	if kind == "title":
		label = Gilt.heading("", font_size, color, 2.0 if upper else 1.0)
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.custom_minimum_size.y = 36
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var le := LineEdit.new()
		le.name = "TitleField"
		le.max_length = 40
		le.custom_minimum_size.y = 36
		le.caret_blink = true
		var n := CollectionUi.box_style(true, Color(0.043, 0.035, 0.031, 0.82))
		n.content_margin_left = 10
		n.shadow_color = Color(0.831, 0.686, 0.416, 0.12)
		n.shadow_size = 6
		le.add_theme_stylebox_override("normal", n)
		le.add_theme_stylebox_override("focus", n)
		le.add_theme_stylebox_override("read_only", n)
		le.add_theme_font_override("font", Gilt.heading_font(1.0))
		le.add_theme_font_size_override("font_size", maxi(14, font_size - 3))
		le.add_theme_color_override("font_color", Gilt.IVORY)
		le.add_theme_color_override("font_placeholder_color", Gilt.DIM)
		le.add_theme_color_override("caret_color", Gilt.GOLD_L)
		le.add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
		le.text_changed.connect(func(t: String):
			set_error(false)
			edited.emit(t))
		le.text_submitted.connect(func(_t): confirm())
		input = le
		_editor = le
	else:
		label = Gilt.body("", 15, Gilt.PARCH, true)
		label.max_lines_visible = lines
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_constant_override("line_spacing", 2)
		var d := DeckDescription.new()
		d.max_lines = lines
		d.edited.connect(func(t: String): edited.emit(t))
		d.submitted.connect(confirm)
		input = d
		_editor = DeckDescription.frame()
		_editor.add_child(d)
	label.name = "Text"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# B6: the text takes the pointer: a click opens the editor, hover warms it.
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.gui_input.connect(_on_text_input)
	label.mouse_entered.connect(func(): _hover_text(true))
	label.mouse_exited.connect(func(): _hover_text(false))
	box.add_child(label)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor.visible = false
	box.add_child(_editor)
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.add_theme_constant_override("separation", 6)
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER if kind == "title" else Control.SIZE_SHRINK_BEGIN
	add_child(_buttons)
	_edit_btn = _round("pencil", "Edit", Gilt.GOLD)
	_edit_btn.pressed.connect(begin_edit)
	_ok_btn = _round("check", "Confirm", Gilt.GOLD_L)
	_ok_btn.pressed.connect(confirm)
	_ok_btn.visible = false
	_cancel_btn = _round("x", "Cancel", Gilt.MUTED)
	_cancel_btn.pressed.connect(cancel)
	_cancel_btn.visible = false
	_refresh()


func _round(icon: String, nm: String, col: Color) -> GiltRoundButton:
	var b := GiltRoundButton.new(icon, BTN, BTN_ICON)
	b.name = nm
	b.icon_color = col
	_buttons.add_child(b)
	return b


# ------------------------------------------------------------------ API

## Shows `t` at rest (closing an open editor without emitting anything). `p_read_only`: no pencil.
func set_value(t: String, p_read_only: bool = false) -> void:
	value = t
	read_only = p_read_only
	_set_input_text(t)
	_editing = false
	set_error(false)
	_refresh()


## The text being typed while editing, else the text at rest.
func current_text() -> String:
	return _input_text() if _editing else value


## True while the editor is open.
func is_editing() -> bool:
	return _editing


## Opens the editor on the text at rest, focused with the text selected (the title) or the caret at the end
## (the description).
func begin_edit() -> void:
	if read_only or _editing:
		return
	_editing = true
	_set_input_text(value)
	_refresh()
	_fade_in()
	if input.is_inside_tree():
		input.grab_focus()
		if input is LineEdit:
			(input as LineEdit).select_all()
			(input as LineEdit).caret_column = (input as LineEdit).text.length()
		else:
			(input as DeckDescription).caret_to_end()
	editing_changed.emit(true)


## Takes the typed text (when `on_confirm` accepts it) and closes the editor. True when taken.
func confirm() -> bool:
	if not _editing:
		return false
	var t := _input_text()
	if kind == "title":
		t = t.strip_edges()
	if on_confirm.is_valid() and not bool(on_confirm.call(t)):
		return false
	# on_confirm may already have shown the new value (set_value): keep it.
	if not _editing:
		confirmed.emit(t)
		return true
	value = t
	_editing = false
	_set_input_text(t)
	set_error(false)
	_refresh()
	_fade_in()
	editing_changed.emit(false)
	confirmed.emit(t)
	return true


## Drops the typed text and closes the editor.
func cancel() -> void:
	if not _editing:
		return
	_editing = false
	_set_input_text(value)
	set_error(false)
	_refresh()
	_fade_in()
	editing_changed.emit(false)
	cancelled.emit()


## Marks the title editor with an ember line (a name that cannot be taken).
func set_error(on: bool) -> void:
	_err = on
	if kind != "title" or input == null:
		return
	var sb := (input as LineEdit).get_theme_stylebox("normal") as StyleBoxFlat
	if sb != null:
		sb.border_color = Color(Gilt.BAD, 0.9) if on else Color(Gilt.GOLD_HI, 0.85)


## While editing, a mouse press outside this control (the editor and its buttons) confirms the text. The
## event is not consumed: the press still goes on to whatever it was on.
func _input(event: InputEvent) -> void:
	if not _editing or not is_visible_in_tree():
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return
	var local := make_input_local(mb) as InputEventMouseButton
	if Rect2(Vector2.ZERO, size).has_point(local.position):
		return
	confirm()


## B6: a left click on the text at rest opens the editor (as the pencil does).
func _on_text_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or read_only or _editing:
		return
	label.accept_event()
	_hover_text(false, true)
	begin_edit()


## Warms the text and lights the pencil while the pointer is over the text (`instant`: no ease).
func _hover_text(on: bool, instant: bool = false) -> void:
	var to := 1.0 if on and not read_only and not _editing else 0.0
	if _edit_btn != null:
		_edit_btn._hover = to > 0.0
		_edit_btn.queue_redraw()
	if _hover_tw != null and _hover_tw.is_valid():
		_hover_tw.kill()
	if instant or UIStyle.reduce_motion or not is_inside_tree():
		_set_text_hover(to)
		return
	_hover_tw = create_tween()
	_hover_tw.tween_method(_set_text_hover, _text_hover, to, HOVER_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_text_hover(v: float) -> void:
	_text_hover = v
	_tint()


## How warm the text at rest is (tests: 0 at rest, 1 hovered).
func text_hover() -> float:
	return _text_hover


## The pencil, the check and the cross (tests, screenshots).
func edit_button() -> GiltRoundButton:
	return _edit_btn


func confirm_button() -> GiltRoundButton:
	return _ok_btn


func cancel_button() -> GiltRoundButton:
	return _cancel_btn


# ------------------------------------------------------------------ internals

func _input_text() -> String:
	return (input as LineEdit).text if input is LineEdit else (input as TextEdit).text


func _set_input_text(t: String) -> void:
	if input is LineEdit:
		(input as LineEdit).text = t
	else:
		(input as DeckDescription).set_value(t, read_only)


func _refresh() -> void:
	label.visible = not _editing
	_editor.visible = _editing
	_edit_btn.visible = not _editing and not read_only
	_ok_btn.visible = _editing
	_cancel_btn.visible = _editing
	var shown := value.to_upper() if _upper else value
	label.mouse_default_cursor_shape = Control.CURSOR_ARROW if read_only else Control.CURSOR_POINTING_HAND
	if _editing or read_only:
		_text_hover = 0.0
	if value == "":
		label.text = placeholder.to_upper() if _upper else placeholder
		if kind != "title":
			label.add_theme_font_override("font", Gilt.label_font(0.5))
			label.add_theme_font_size_override("font_size", 16)
	else:
		label.text = shown
		if kind != "title":
			label.add_theme_font_override("font", Gilt.body_font())
			label.add_theme_font_size_override("font_size", 15)
	_tint()


## The text's colour at rest: its own (a placeholder dim, a read-only description muted), warmed toward gold
## while hovered (B6).
func _tint() -> void:
	var base: Color
	if value == "":
		base = Gilt.DIM if kind == "title" else Color(Gilt.DIM, 0.95)
	elif kind == "title":
		base = _rest_color
	else:
		base = Gilt.MUTED if read_only else Gilt.PARCH
	var warm := Gilt.GOLD_L if value != "" else Gilt.MUTED
	label.add_theme_color_override("font_color", base.lerp(warm, 0.55 * _text_hover))


## Fades the side now shown in (and the buttons with it).
func _fade_in() -> void:
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	var shown: Array = [_editor if _editing else label, _buttons]
	if UIStyle.reduce_motion or not is_inside_tree():
		for c in shown:
			(c as CanvasItem).modulate.a = 1.0
		return
	for c in shown:
		(c as CanvasItem).modulate.a = 0.0
	_fade_tw = create_tween().set_parallel(true)
	for c in shown:
		_fade_tw.tween_property(c, "modulate:a", 1.0, FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
