class_name GiltNavItem
extends BaseButton
## A menu item of the Gilt menus: Cinzel title (20 px, 3 px tracking; the main menu uses 26 px) with an
## optional italic sub line under it ("Draft a fresh deck · Best of 5"). Active / hovered: a gold wash
## fading to the right and a 2 px gold bar on the left edge; the title turns pale gold. With `grow_wash`
## (the main menu's items, owner B13, 7 Dec 2026) the hover wash grows from the left edge to full width
## over WASH_GROW and shrinks back the same way when the pointer leaves.

## The grown wash's ease (s), in and out (0.3 s was too quick, owner 7 Dec 2026).
const WASH_GROW := 0.45
## The growing wash's soft leading edge (px).
const WASH_FEATHER := 56.0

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
## The hover wash grows from width 0 (B13) instead of fading in.
var grow_wash := false
## The grown wash's width 0..1 (eased).
var _wash_k := 0.0
var _wash_tw: Tween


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
	if not grow_wash:
		return
	if _wash_tw != null and _wash_tw.is_valid():
		_wash_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		_wash_k = to
		queue_redraw()
		return
	# The full sweep takes WASH_GROW; a reversal midway takes its share of it.
	var d := WASH_GROW * absf(to - _wash_k)
	_wash_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_wash_tw.tween_method(func(k): _wash_k = k; queue_redraw(), _wash_k, to, UIStyle.dur(maxf(d, 0.01)))


## The hover wash's drawn width as a share of the item (1 while active; B13).
func wash_width_k() -> float:
	if active:
		return 1.0
	return _wash_k if grow_wash else (1.0 if _hover_k > 0.0 else 0.0)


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
	# The grown wash keeps its full strength and grows in width instead (B13).
	var wk := (1.0 if active else 0.7) if grow_wash else k
	var ww := size.x * wash_width_k()
	if wk > 0.0 and ww > 0.5:
		var c0 := Color(0.831, 0.686, 0.416, 0.15 * wk)
		var c1 := Color(0.831, 0.686, 0.416, 0.0)
		if not grow_wash or ww >= size.x - 0.5:
			draw_polygon(PackedVector2Array([r.position, Vector2(ww, 0), Vector2(ww, r.end.y), Vector2(0, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
		else:
			# B13: the full wash revealed from the left edge up to ww, its leading edge feathered.
			var fx := maxf(0.0, ww - WASH_FEATHER)
			var cf := Color(c0, c0.a * (1.0 - fx / size.x))
			if fx > 0.0:
				draw_polygon(PackedVector2Array([r.position, Vector2(fx, 0), Vector2(fx, r.end.y), Vector2(0, r.end.y)]),
					PackedColorArray([c0, cf, cf, c0]))
			draw_polygon(PackedVector2Array([Vector2(fx, 0), Vector2(ww, 0), Vector2(ww, r.end.y), Vector2(fx, r.end.y)]),
				PackedColorArray([cf, c1, c1, cf]))
	if k > 0.0:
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
