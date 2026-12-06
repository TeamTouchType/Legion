class_name GiltCheck
extends BaseButton
## Gilt checkbox: a 20 px dark box with a gold line and, when ticked, a gold gradient diamond; the label in
## EB Garamond 16 beside it (12 px gap). A toggle BaseButton: read/set `button_pressed`, listen to `toggled`.

var text := "":
	set(v):
		text = v
		_refit()
var font_size := 16:
	set(v):
		font_size = v
		_refit()
var _hover := false


func _init(p_text: String = "", on: bool = false) -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	text = p_text
	button_pressed = on
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	toggled.connect(func(_on): queue_redraw())


func _refit() -> void:
	var w := 20.0
	if text != "":
		w += 12.0 + Gilt.body_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	custom_minimum_size = Vector2(ceilf(w), maxf(24.0, font_size + 8.0))
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var a := 0.45 if disabled else 1.0
	var bx := Rect2(Vector2(0, (size.y - 20.0) / 2.0), Vector2(20, 20))
	var edge := Color(0.788, 0.631, 0.369, 0.6).lerp(Color(Gilt.GOLD_HI, 0.9), 1.0 if _hover else 0.0)
	edge.a *= a
	GiltDraw.box(self, bx, Color(Gilt.INK, Gilt.INK.a * a), edge, 2.0)
	if button_pressed:
		GiltDraw.diamond(self, bx.get_center(), 10.0, 10.0, a)
	if text != "":
		var f := Gilt.body_font()
		var asc := f.get_ascent(font_size)
		var y := (size.y - (asc + f.get_descent(font_size))) / 2.0 + asc
		var col := Gilt.PARCH.lerp(Gilt.IVORY, 1.0 if _hover else 0.0)
		col.a *= a
		draw_string(f, Vector2(32, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
