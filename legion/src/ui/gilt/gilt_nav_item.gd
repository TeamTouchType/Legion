class_name GiltNavItem
extends BaseButton
## A menu item of the Gilt menus: Cinzel title (20 px, 3 px tracking; the main menu uses 26 px) with an
## optional italic sub line under it ("Draft a fresh deck · Best of 5"). Active / hovered: a gold wash
## fading to the right and a 2 px gold bar on the left edge; the title turns pale gold.

var title := ""
var sub := ""
var active := false:
	set(v):
		active = v
		queue_redraw()
var title_px := 20
var title_track := 3.0
var sub_px := 15
var pad_left := 22.0
var pad_y := 12.0
var _hover_k := 0.0
var _tw: Tween


func _init(p_title: String = "", p_sub: String = "", p_active: bool = false, p_title_px: int = 20) -> void:
	title = p_title.to_upper()
	sub = p_sub
	active = p_active
	title_px = p_title_px
	if title_px >= 24:
		title_track = 4.0
		pad_left = 24.0
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_entered.connect(func(): _anim(1.0))
	mouse_exited.connect(func(): _anim(0.0))
	_refit()


func set_sub(t: String) -> void:
	sub = t
	_refit()


func _anim(to: float) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(k): _hover_k = k; queue_redraw(), _hover_k, to, UIStyle.dur(0.14))


func _refit() -> void:
	var h := pad_y * 2.0 + Gilt.heading_font(title_track).get_height(title_px)
	if sub != "":
		h += 2.0 + Gilt.label_font(1.0).get_height(sub_px)
	custom_minimum_size = Vector2(240, ceilf(h))
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var k := maxf(_hover_k * 0.7, 1.0 if active else 0.0)
	if k > 0.0:
		var c0 := Color(0.831, 0.686, 0.416, 0.15 * k)
		var c1 := Color(0.831, 0.686, 0.416, 0.0)
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
			PackedColorArray([c0, c1, c1, c0]))
		GiltDraw.vline(self, Vector2(1, 0), Vector2(1, size.y), Color(0.831, 0.686, 0.416, 0.67 * k),
			Color(0.831, 0.686, 0.416, 0.67 * k), 2.0)
	var hf := Gilt.heading_font(title_track)
	var col := Gilt.IVORY.lerp(Gilt.GOLD_L, maxf(_hover_k, 1.0 if active else 0.0))
	if disabled:
		col = Gilt.DIM
	var y := pad_y + hf.get_ascent(title_px)
	GiltDraw.text(self, hf, Vector2(pad_left, y), title, title_px, col, 0.5)
	if sub != "":
		var lf := Gilt.label_font(1.0)
		var sy := y + hf.get_descent(title_px) + 2.0 + lf.get_ascent(sub_px)
		draw_string(lf, Vector2(pad_left, sy), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, Gilt.MUTED if not disabled else Gilt.DIM)
