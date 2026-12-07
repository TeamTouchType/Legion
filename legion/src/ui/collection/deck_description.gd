class_name DeckDescription
extends TextEdit
## The text box a deck's description is typed in (owner feedback 6 Dec 2026, D12; 7 Dec 2026, DL3 / DS1):
## the Gilt ink well (frame(): a thin gold line, a soft glow) around EB Garamond, word-wrapped, at most
## DeckStore.MAX_DESCRIPTION characters, the placeholder "Description". It grows with its text from one line
## up to `max_lines`, then scrolls. Read only: no box line, never focusable.
##
## It is the editing half of a DeckInlineEdit (the edit button opens it; confirm / cancel close it): it never
## saves anything itself. Emits `edited(text)` on every change and `submitted` on Enter (Shift+Enter is a new
## line).

signal edited(text: String)
signal submitted

const FONT_SIZE := 15
const PLACEHOLDER := "Description"

## Lines shown before the box scrolls.
var max_lines := 4
## The text as last set or seen: TextEdit reports changes deferred, so a change is anything else.
var _last := ""


func _init() -> void:
	name = "Description"
	wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll_fit_content_height = false
	context_menu_enabled = false
	shortcut_keys_enabled = true
	caret_blink = true
	placeholder_text = PLACEHOLDER
	mouse_default_cursor_shape = Control.CURSOR_IBEAM
	theme = CollectionUi.scroll_theme()   # the thin gold scroll bar of the collection screens
	# No box of its own and no top / bottom margin: the text is clipped at the box's own edges, so a line
	# scrolled out never peeks in. The ink well around it is frame() (DeckInlineEdit holds the box in it).
	var n := StyleBoxEmpty.new()
	n.content_margin_left = 0
	n.content_margin_right = 0
	add_theme_stylebox_override("normal", n)
	add_theme_stylebox_override("focus", n)
	add_theme_stylebox_override("read_only", n)
	add_theme_font_override("font", Gilt.body_font())
	add_theme_font_size_override("font_size", FONT_SIZE)
	add_theme_color_override("font_color", Gilt.PARCH)
	add_theme_color_override("font_readonly_color", Gilt.MUTED)
	add_theme_color_override("font_placeholder_color", Color(Gilt.DIM, 0.9))
	add_theme_color_override("caret_color", Gilt.GOLD_L)
	add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
	add_theme_color_override("current_line_color", Color.TRANSPARENT)
	add_theme_constant_override("line_spacing", 2)
	text_changed.connect(_on_changed)
	resized.connect(fit)


func _ready() -> void:
	fit()


## Shows `t` without emitting anything (a deck was selected or loaded, an edit was cancelled).
func set_value(t: String, read_only: bool = false) -> void:
	text = DeckStore.clean_description(t)
	_last = text
	editable = not read_only
	focus_mode = Control.FOCUS_NONE if read_only else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW if read_only else Control.CURSOR_IBEAM
	fit()


## The ink well a DeckDescription sits in while it is edited: ink fill, a gold line and a soft glow, the
## text's padding.
static func frame() -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "DescriptionFrame"
	var f := CollectionUi.box_style(true, Color(0.043, 0.035, 0.031, 0.82))
	f.content_margin_left = 12
	f.content_margin_right = 10
	f.content_margin_top = 6
	f.content_margin_bottom = 6
	f.shadow_color = Color(0.831, 0.686, 0.416, 0.12)
	f.shadow_size = 6
	p.add_theme_stylebox_override("panel", f)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## Sizes the box to its text: one line empty, up to `max_lines`, then it scrolls.
func fit() -> void:
	var sb := get_theme_stylebox("read_only" if not editable else "normal")
	var pad := sb.content_margin_top + sb.content_margin_bottom if sb != null else 14.0
	var lines := clampi(get_total_visible_line_count() if text != "" else 1, 1, max_lines)
	var h := ceilf(lines * get_line_height() + pad + 3.0)
	if not is_equal_approx(custom_minimum_size.y, h):
		custom_minimum_size.y = h


## Puts the caret after the last character (scrolled so the top line shows whole).
func caret_to_end() -> void:
	set_caret_line(get_line_count() - 1)
	set_caret_column(get_line(get_line_count() - 1).length())
	_snap_scroll.call_deferred()


## Once the box has laid out and followed the caret: the last `max_lines` lines exactly (no half line at
## the top).
func _snap_scroll() -> void:
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if is_inside_tree() and get_caret_line() == get_line_count() - 1:
		scroll_vertical = maxf(0.0, float(get_total_visible_line_count() - max_lines))


func _on_changed() -> void:
	if text == _last:
		return
	if text.length() > DeckStore.MAX_DESCRIPTION:
		var col := get_caret_column()
		var line := get_caret_line()
		text = text.left(DeckStore.MAX_DESCRIPTION)
		set_caret_line(mini(line, get_line_count() - 1))
		set_caret_column(mini(col, get_line(get_caret_line()).length()))
	_last = text
	edited.emit(text)
	fit.call_deferred()


func _gui_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or not editable:
		return
	if (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER) and not ke.shift_pressed:
		accept_event()
		submitted.emit()
