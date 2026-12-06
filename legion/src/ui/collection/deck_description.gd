class_name DeckDescription
extends TextEdit
## A deck's description box (owner feedback 6 Dec 2026, D12): the Gilt ink well with a thin gold line (gold
## when focused), EB Garamond, word-wrapped, at most DeckStore.MAX_DESCRIPTION characters. Empty, it shows
## only a faint pencil (no placeholder words). It grows with its text from one line up to `max_lines`, then
## scrolls. Read only (a structure deck's theme): no box line, no pencil, never focusable.
## Emits `committed(text)` when the player stops typing for a moment, leaves the box, or the box is freed
## with unsaved text; `edited(text)` on every change.

signal committed(text: String)
signal edited(text: String)

## Seconds of no typing before `committed`.
const COMMIT_DELAY := 0.6
const FONT_SIZE := 15

## Lines shown before the box scrolls.
var max_lines := 4
var _commit_timer: Timer
var _pending := false
var _hover := false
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
	mouse_default_cursor_shape = Control.CURSOR_IBEAM
	var n := CollectionUi.box_style(false, Color(0.043, 0.035, 0.031, 0.55))
	n.border_color = Color(0.788, 0.631, 0.369, 0.22)
	n.content_margin_left = 12
	n.content_margin_right = 10
	# A small bottom margin: the line after the last shown one never peeks in under it (its glyphs start a
	# few px into its line box).
	n.content_margin_top = 7
	n.content_margin_bottom = 3
	var f := n.duplicate() as StyleBoxFlat
	f.border_color = Color(Gilt.GOLD_HI, 0.85)
	f.bg_color = Color(0.043, 0.035, 0.031, 0.8)
	var ro := n.duplicate() as StyleBoxFlat
	ro.border_color = Color.TRANSPARENT
	ro.bg_color = Color.TRANSPARENT
	ro.content_margin_left = 0
	add_theme_stylebox_override("normal", n)
	add_theme_stylebox_override("focus", f)
	add_theme_stylebox_override("read_only", ro)
	add_theme_font_override("font", Gilt.body_font())
	add_theme_font_size_override("font_size", FONT_SIZE)
	add_theme_color_override("font_color", Gilt.PARCH)
	add_theme_color_override("font_readonly_color", Gilt.MUTED)
	add_theme_color_override("caret_color", Gilt.GOLD_L)
	add_theme_color_override("selection_color", Color(0.831, 0.686, 0.416, 0.3))
	add_theme_color_override("current_line_color", Color.TRANSPARENT)
	add_theme_constant_override("line_spacing", 2)
	_commit_timer = Timer.new()
	_commit_timer.one_shot = true
	_commit_timer.wait_time = COMMIT_DELAY
	_commit_timer.timeout.connect(commit)
	add_child(_commit_timer, false, Node.INTERNAL_MODE_BACK)
	text_changed.connect(_on_changed)
	focus_exited.connect(commit)
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	resized.connect(fit)


func _ready() -> void:
	fit()


## Shows `t` without emitting anything (a deck was selected or loaded).
func set_value(t: String, read_only: bool = false) -> void:
	text = DeckStore.clean_description(t)
	_last = text
	_pending = false
	_commit_timer.stop()
	editable = not read_only
	focus_mode = Control.FOCUS_NONE if read_only else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW if read_only else Control.CURSOR_IBEAM
	fit()
	queue_redraw()


## Emits `committed` now when there is unsaved text.
func commit() -> void:
	_commit_timer.stop()
	if not _pending:
		return
	_pending = false
	committed.emit(text)


## Sizes the box to its text: one line empty, up to `max_lines`, then it scrolls.
func fit() -> void:
	var sb := get_theme_stylebox("read_only" if not editable else "normal")
	var pad := sb.content_margin_top + sb.content_margin_bottom if sb != null else 14.0
	var lines := clampi(get_total_visible_line_count() if text != "" else 1, 1, max_lines)
	var h := ceilf(lines * get_line_height() + pad + 1.0)
	if not is_equal_approx(custom_minimum_size.y, h):
		custom_minimum_size.y = h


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
	_pending = true
	edited.emit(text)
	if is_inside_tree():
		_commit_timer.start()
	fit.call_deferred()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		commit()


func _draw() -> void:
	# Empty and editable: a faint pencil at the left instead of placeholder words.
	if text != "" or not editable or has_focus():
		return
	var ic := Gilt.icon("pencil")
	if ic != null:
		var a := 0.55 if _hover else 0.32
		var s := 13.0
		var sb := get_theme_stylebox("normal")
		var x := sb.content_margin_left if sb != null else 12.0
		draw_texture_rect(ic, Rect2(x, (size.y - s) / 2.0, s, s), false, Color(Gilt.GOLD, a))
