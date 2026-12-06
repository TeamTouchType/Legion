class_name GiltToggleChip
extends BaseButton
## A filter toggle drawn as a type ring (style "type") or a cost gem (style "cost"); see GiltChips.

var style := "type"
var type_name := ""
var label := ""
var _hover := false


func _init(w: float = 36.0, h: float = 36.0) -> void:
	toggle_mode = true
	custom_minimum_size = Vector2(w, h)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggled.connect(func(_on): queue_redraw())
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var on := button_pressed
	var a := 1.0 if on else (0.75 if _hover else (0.55 if style == "type" else 0.5))
	if style == "type":
		if on:
			var col := Gilt.type_color(type_name)
			for i in 4:
				draw_circle(r.get_center(), size.x / 2.0 + 1.0 + i * 2.5, Color(col, 0.13 - i * 0.025))
		GiltDraw.tex(self, Gilt.part("type_ring"), r, Color(1, 1, 1, a))
		var it := Gilt.type_icon(type_name)
		var isz := size.x * 0.56
		GiltDraw.tex_fit(self, it, Rect2(r.get_center() - Vector2(isz, isz) / 2.0, Vector2(isz, isz)), Color(1, 1, 1, a))
	else:
		GiltDraw.tex(self, Gilt.part("cost_gem"), r, Color(1, 1, 1, a))
		var f := Gilt.heading_font(0.0, 700)
		var fs := 16 if label.length() < 2 else 12
		GiltDraw.text_centered(self, f, Rect2(0, -0.5, size.x, size.y), label, fs, Color(0.169, 0.102, 0.016, a), 0.0)
