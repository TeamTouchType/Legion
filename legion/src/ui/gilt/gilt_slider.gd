class_name GiltSlider
extends Range
## Gilt slider: a 2 px dark track, a dark-to-pale gold fill up to the value and an 18 px gradient diamond
## knob with a soft warm glow (settings volumes). Drag or click anywhere on it; the wheel steps it.

## The mouse let go of the knob (a wheel step is not a drag).
signal drag_ended

var _drag := false
var _hover := false


func _init(w: float = 170.0) -> void:
	custom_minimum_size = Vector2(w, 20)
	min_value = 0.0
	max_value = 1.0
	step = 0.01
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	value_changed.connect(func(_v): queue_redraw())
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


## True while the mouse holds the knob: `value` is then still on its way.
func is_dragging() -> bool:
	return _drag


func _track() -> Rect2:
	return Rect2(Vector2(9, size.y / 2.0 - 1.0), Vector2(maxf(1.0, size.x - 18.0), 2))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
			if mb.pressed:
				_set_from(mb.position.x)
			else:
				drag_ended.emit()
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			value += (max_value - min_value) * 0.05
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			value -= (max_value - min_value) * 0.05
			accept_event()
	elif e is InputEventMouseMotion and _drag:
		_set_from((e as InputEventMouseMotion).position.x)
		accept_event()


func _set_from(x: float) -> void:
	var t := _track()
	value = min_value + clampf((x - t.position.x) / t.size.x, 0.0, 1.0) * (max_value - min_value)


func _draw() -> void:
	var t := _track()
	var k := 0.0 if max_value <= min_value else (value - min_value) / (max_value - min_value)
	draw_rect(t, Color("3a2e22"))
	var fx := t.position.x + t.size.x * k
	if fx > t.position.x:
		GiltDraw.hline(self, Vector2(t.position.x, t.get_center().y), Vector2(fx, t.get_center().y),
			Gilt.GOLD_GRAD[2], Gilt.GOLD_L, 2.0)
	var c := Vector2(fx, size.y / 2.0)
	var glow := 0.55 if (_hover or _drag) else 0.4
	for i in 3:
		draw_circle(c, 7.0 + i * 2.5, Color(0.941, 0.753, 0.416, glow * 0.12))
	GiltDraw.diamond(self, c, 18.0)
