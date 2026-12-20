class_name ListRow
extends Control
## The shell of a row in a list of things (saved games): a dark well with a thin gold line that warms under the pointer.
## `info` is the text column at the left and takes the free width; add what goes right of it (a score, buttons) to `row`.

var row: HBoxContainer
var info: VBoxContainer
var _hover := false


## A row `height` px tall, its content `pad` px in from both ends and `gap` px apart.
func _init(height: float = 84.0, pad: int = 18, gap: int = 18) -> void:
	custom_minimum_size = Vector2(0, height)
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", pad)
	m.add_theme_constant_override("margin_right", pad)
	add_child(m)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	m.add_child(row)
	info = VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)


func _draw() -> void:
	GiltDraw.box(self, Rect2(Vector2.ZERO, size), Gilt.INK_SOFT, Gilt.LINE if _hover else Gilt.LINE_SOFT, 3.0)
