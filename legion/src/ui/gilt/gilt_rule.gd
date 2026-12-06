class_name GiltRule
extends Control
## The Gilt Rule: a faded gold hairline with a gradient diamond in the middle (giltlib `rule`).
## Default 10 px tall, fills its width. `fade_l`/`fade_r` fade the outer ends to transparent;
## `plain` drops the diamond (a section divider line), `line_alpha` scales the line.

@export var fade_l := true
@export var fade_r := true
@export var diamond_px := 9.0
@export var plain := false
@export var line_color := Color(0.831, 0.686, 0.416, 0.8)


func _init(p_fade_l: bool = true, p_fade_r: bool = true, p_diamond: float = 9.0) -> void:
	fade_l = p_fade_l
	fade_r = p_fade_r
	diamond_px = p_diamond
	custom_minimum_size = Vector2(0, 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if plain:
		var y := size.y / 2.0
		GiltDraw.hline(self, Vector2(0, y), Vector2(size.x, y), Color(line_color, 0.0) if fade_l else line_color,
			Color(line_color, 0.0) if fade_r else line_color)
		return
	GiltDraw.rule(self, r, fade_l, fade_r, diamond_px, 6.0, line_color)
