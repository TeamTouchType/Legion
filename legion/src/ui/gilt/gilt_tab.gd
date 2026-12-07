class_name GiltTab
extends BaseButton
## A top-bar tab (COLLECTION · DECKS): Cinzel 16 with 4 px tracking, muted when idle, pale gold when
## active with a small diamond centred under it.

var text := ""
var active := false:
	set(v):
		active = v
		queue_redraw()
var _hover := false
## Extra click and hover area around the button, px each side (x, y): the button looks the same size but
## takes the pointer from further out (owner B11, 7 Dec 2026). The parent must not clip its children.
var hit_margin := Vector2.ZERO


func _has_point(p: Vector2) -> bool:
	return Rect2(-hit_margin, size + hit_margin * 2.0).has_point(p)


func _init(p_text: String = "", p_active: bool = false) -> void:
	text = p_text.to_upper()
	active = p_active
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f := Gilt.heading_font(4.0)
	custom_minimum_size = Vector2(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 40)
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func _draw() -> void:
	var f := Gilt.heading_font(4.0)
	var col := Gilt.GOLD_L if active else Gilt.MUTED.lerp(Gilt.PARCH, 1.0 if _hover else 0.0)
	var asc := f.get_ascent(16)
	var y := (size.y - (asc + f.get_descent(16))) / 2.0 + asc - 3.0
	GiltDraw.text(self, f, Vector2(0, y), text, 16, col, 0.6 if active else 0.0)
	if active:
		GiltDraw.diamond(self, Vector2(size.x / 2.0 - 2.5, size.y - 3.0), 6.0)
