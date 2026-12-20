class_name GiltSection
extends HBoxContainer
## Section label with a fading gold line after it (giltlib `sectionLabel`): "DISPLAY ———", "RULES ———".
## Optional right-aligned muted note ("First to win the majority") via `note`.

var title: Label


func _init(text: String, font_size: int = 13, line: bool = true) -> void:
	add_theme_constant_override("separation", 12)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	title = Gilt.eyebrow(text.to_upper(), font_size, Gilt.GOLD, 4.0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(title)
	if line:
		var l := GiltRule.new(false, true)
		l.plain = true
		l.line_color = Color(0.831, 0.686, 0.416, 0.4)
		l.custom_minimum_size = Vector2(0, 1)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(l)
