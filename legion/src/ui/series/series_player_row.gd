class_name SeriesPlayerRow
extends Container
## One player of "THE SERIES" panel (deck-select.png / reward-screen.png): a dark well with a thin gold
## line, the player's name in Cinzel, under it a live status (a small icon and an italic line: "Choosing a
## deck…" with a turning loader, "Deck ready" with a green check) and the series score at the right.
## The leader's score is gold and its well's line a little brighter; a trailing score is muted. `score_shown`
## false leaves the score out (P6, owner 6 Dec 2026: the pre-series draft).
##
##     var row := SeriesPlayerRow.new("You", 0, true)
##     row.set_status("Choosing a deck…", "loader")
##     row.set_status("Deck ready", "circle-check", Gilt.GOOD, "ReadyTick")

const PAD := Vector4(16, 14, 16, 14)
const ICON_PX := 13.0
## Owner, 8 Dec 2026: the draft page's smaller rows (SeriesPanel.make_compact): less padding, smaller type.
const COMPACT_PAD := Vector4(12, 6, 12, 6)
const COMPACT_NAME_PX := 13
const COMPACT_STATUS_PX := 12
const COMPACT_SCORE_PX := 18

var name_label: Label
var status_label: Label
var score_label: Label
var status_icon: TextureRect
## Brighter outline (the series leader).
var lead := false:
	set(v):
		lead = v
		queue_redraw()
## The series score at the right (false: name and status only).
var score_shown := true:
	set(v):
		score_shown = v
		if score_label != null:
			score_label.visible = v
var _status_box: HBoxContainer
var _spin := false
var _row: HBoxContainer
## The smaller row (COMPACT_*).
var compact := false:
	set(v):
		compact = v
		if name_label != null:
			name_label.add_theme_font_size_override("font_size", COMPACT_NAME_PX if v else 16)
			status_label.add_theme_font_size_override("font_size", COMPACT_STATUS_PX if v else 13)
			score_label.add_theme_font_size_override("font_size", COMPACT_SCORE_PX if v else 26)
		update_minimum_size()
		queue_sort()


## The padding inside the well (PAD, or COMPACT_PAD when compact).
func pad() -> Vector4:
	return COMPACT_PAD if compact else PAD


func _init(p_name: String = "", score: int = 0, score_gold: bool = true) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(col)
	name_label = Gilt.heading(p_name, 16, Gilt.IVORY, 1.5, false)
	name_label.name = "PlayerName"
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	col.add_child(name_label)
	_status_box = HBoxContainer.new()
	_status_box.add_theme_constant_override("separation", 6)
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_box.visible = false
	col.add_child(_status_box)
	status_icon = Gilt.icon_rect("loader", ICON_PX, Gilt.MUTED)
	status_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_icon.pivot_offset = Vector2(ICON_PX, ICON_PX) / 2.0
	_status_box.add_child(status_icon)
	status_label = Gilt.eyebrow("", 13, Gilt.MUTED, 1.0)
	status_label.name = "Status"
	_status_box.add_child(status_label)
	score_label = Gilt.heading(str(score), 26, Gilt.GOLD_L if score_gold else Gilt.MUTED, 2.0, false)
	score_label.name = "Score"
	score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(score_label)
	set_process(false)


## The status line: `text` with Lucide icon `icon` ("" = no icon) in `col`. "loader" turns slowly (still
## under reduce motion). `icon_name` names the icon node (tests find a ready tick by name).
func set_status(text: String, icon: String = "", col: Color = Gilt.MUTED, icon_name: String = "StatusIcon") -> void:
	_status_box.visible = text != ""
	status_label.text = text
	status_label.add_theme_color_override("font_color", col)
	status_icon.visible = icon != ""
	status_icon.name = icon_name
	if icon != "":
		status_icon.texture = Gilt.icon(icon)
		status_icon.modulate = col if col != Gilt.MUTED else Gilt.GOLD
	_spin = icon == "loader" and not UIStyle.reduce_motion
	status_icon.rotation = 0.0
	set_process(_spin)


func _process(delta: float) -> void:
	if _spin and is_visible_in_tree():
		status_icon.rotation = fmod(status_icon.rotation + delta * TAU / 2.4, TAU)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var p := pad()
		fit_child_in_rect(_row, Rect2(Vector2(p.x, p.y), size - Vector2(p.x + p.z, p.y + p.w)))


func _get_minimum_size() -> Vector2:
	var p := pad()
	return _row.get_combined_minimum_size() + Vector2(p.x + p.z, p.y + p.w)


func _draw() -> void:
	var line := Color(0.788, 0.631, 0.369, 0.4 if lead else 0.2)
	GiltDraw.box(self, Rect2(Vector2.ZERO, size), Color(0.043, 0.035, 0.031, 0.6), line, 3.0)
