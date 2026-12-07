class_name CategoryBanner
extends Control
## A card category of "Draft a card" (reward-screen.png): a tall pointed pennant (140 x 400, the cloth cut
## to a point over its last 50 px) of dark leather washed from the top in the category's colour, a thin
## gold edge and inner trim, the category's round icon chip, its name in Cinzel over a short rule in its
## colour, a fan of three card backs and the number of cards offered. Hover (or keyboard focus) eases in a soft
## glow in the category's colour where the drop shadow was (B31, owner 7 Dec 2026, second list; GiltBanner's
## shadow-to-tint glow), and eases it out again. The chosen banner has a pale gold edge, a stronger wash, the
## glow at full strength and a diamond at its foot. Click picks it; a double click (or Enter) drafts it at once.
## A banner that cannot be drafted (`enabled` false) takes no hover.

signal picked
signal activated

const W := 140.0
const H := 400.0
const POINT := 50.0
## Category wash colours (the design's per-banner gradient stop) and icon colours.
const TINT := {"unit": Color("c9a25a"), "spell": Color("4fa36a"), "trap": Color("d0483c"), "power": Color("4fa3e0"),
	"extra": Color("7a8cf0")}
const ICON := {"unit": "swords", "spell": "sparkles", "trap": "triangle-alert", "power": "crown", "extra": "git-merge"}
const ICON_COL := {"unit": Color("d9b26a"), "spell": Color("4fbf73"), "trap": Color("e0503f"), "power": Color("5aaff0"),
	"extra": Color("8796f5")}

## B31: the hover glow: its strength at full hover (the chosen banner's is stronger), its reach past the cloth (px)
## in GLOW_STEPS soft layers, and the ease in / out (s).
const GLOW_A := 0.5
const GLOW_CHOSEN_A := 0.7
const GLOW_REACH := 18.0
const GLOW_STEPS := 9
const HOVER_IN := 0.2
const HOVER_OUT := 0.28

var key := ""
var title := ""
var offers := 3
var selected := false:
	set(v):
		selected = v
		queue_redraw()
## False for a banner the player cannot draft now: no hover, no glow.
var enabled := true
var _hover := 0.0
var _mouse_in := false
var _tw: Tween
var _last_click := 0


func _init(p_key: String = "unit", p_title: String = "Unit", p_offers: int = 3) -> void:
	key = p_key
	title = p_title
	offers = p_offers
	name = "Banner_" + key
	custom_minimum_size = Vector2(W, H)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(func():
		_mouse_in = true
		if enabled:
			_ease(1.0)
			Sfx.hover_item())
	mouse_exited.connect(func():
		_mouse_in = false
		if not has_focus():
			_ease(0.0))
	focus_entered.connect(func():
		if enabled:
			_ease(1.0))
	focus_exited.connect(func():
		if not _mouse_in:
			_ease(0.0))


## The hover's strength now: 0 at rest, 1 hovered (eased between).
func hover_amount() -> float:
	return _hover


## B31: the glow's colour now: the category's colour at its strength (clear at rest and when not enabled).
func glow_color() -> Color:
	var tint: Color = TINT.get(key, Gilt.GOLD)
	var a := GLOW_CHOSEN_A if selected else GLOW_A * _hover
	return Color(tint, a if enabled or selected else 0.0)


func _ease(to: float) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if UIStyle.reduce_motion or not is_inside_tree():
		_hover = to
		queue_redraw()
		return
	_tw = create_tween()
	_tw.tween_method(func(k): _hover = k; queue_redraw(), _hover, to, UIStyle.dur(HOVER_IN if to > _hover else HOVER_OUT)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if mb.double_click or (selected and Time.get_ticks_msec() - _last_click < 400):
			activated.emit()
			return
		_last_click = Time.get_ticks_msec()
		picked.emit()
	elif has_focus() and event.is_action_pressed("ui_accept"):
		accept_event()
		activated.emit()


func _has_point(p: Vector2) -> bool:
	if p.x < 0.0 or p.x > size.x or p.y < 0.0:
		return false
	if p.y <= H - POINT:
		return true
	# The pointed foot: inside the V.
	var t := (p.y - (H - POINT)) / POINT
	return p.y <= H and absf(p.x - W / 2.0) <= (1.0 - t) * W / 2.0


func _cloth(inset: float) -> PackedVector2Array:
	var k := inset
	var py := H - POINT - k * 0.35
	return PackedVector2Array([Vector2(k, k), Vector2(W - k, k), Vector2(W - k, py), Vector2(W / 2.0, H - k * 1.25),
		Vector2(k, py)])


func _draw() -> void:
	var tint: Color = TINT.get(key, Gilt.GOLD)
	var on := selected
	var lit := 1.0 if on else _hover
	var pts := _cloth(0.0)
	_shadow(pts, 1.0 if on else _hover)
	draw_colored_polygon(pts, Color("14100d"))
	# Leather grain (luminosity 25%).
	var lt := Gilt.leather()
	if lt != null:
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append(Vector2(0.3, 0.2) + p / Vector2(W * 4.0, H * 2.2))
		draw_colored_polygon(pts, Color(1, 1, 1, 0.16), uvs, lt)
	# The category wash from the top: 22 % (40 % chosen) to clear at 75 % of the height.
	var a0 := 0.22 + 0.18 * (1.0 if on else 0.0) + 0.06 * _hover * (0.0 if on else 1.0)
	var stop := (H) * 0.75
	var wash := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, stop), Vector2(0, stop)])
	draw_polygon(wash, PackedColorArray([Color(tint, a0), Color(tint, a0), Color(tint, 0.0), Color(tint, 0.0)]))
	# Edge and inner trim.
	var edge := Color("f3dda4") if on else Color(0.788, 0.631, 0.369, 0.6 + 0.3 * _hover)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, edge, 1.5 if on else 1.0, true)
	var inner := _cloth(7.0)
	var ic := inner.duplicate()
	ic.append(inner[0])
	draw_polyline(ic, Color(0.788, 0.631, 0.369, 0.2), 1.0, true)
	# Icon chip (56 px, the type ring) at y 34.
	var cc := Vector2(W / 2.0, 34.0 + 28.0)
	GiltDraw.tex(self, Gilt.part("type_ring"), Rect2(cc - Vector2(28, 28), Vector2(56, 56)))
	var icon := Gilt.icon(String(ICON.get(key, "layers")))
	if icon != null:
		draw_texture_rect(icon, Rect2(cc - Vector2(14, 14), Vector2(28, 28)), false, ICON_COL.get(key, Gilt.GOLD))
	# Name and its short rule.
	var hf := Gilt.heading_font(2.5 if title.length() < 9 else 1.5)
	var fs := 16 if title.length() < 9 else 14
	var ty := 34.0 + 56.0 + 14.0
	var name_col := Gilt.GOLD_L if on else Gilt.IVORY.lerp(Gilt.GOLD_L, _hover * 0.6)
	GiltDraw.text_centered(self, hf, Rect2(0, ty, W, 22), title.to_upper(), fs, name_col)
	var ry := ty + 22.0 + 14.0
	draw_line(Vector2(W / 2.0 - 20.0, ry), Vector2(W / 2.0 + 20.0, ry), tint, 1.0, true)
	# The fan of three card backs (80 x 76 box at x 30, y 226).
	_fan(Vector2(30, 226))
	# Offers count and, chosen, the foot diamond.
	var lf := Gilt.label_font(1.5)
	var oc := Gilt.GOLD_L if on else Gilt.DIM.lerp(Gilt.MUTED, _hover)
	GiltDraw.text_centered(self, lf, Rect2(0, 318, W, 18), "%d offers" % offers, 13, oc, 0.0)
	if on:
		GiltDraw.diamond(self, Vector2(W / 2.0, 362.0), 16.0)


## The drop shadow at rest turning into the glow in the category's colour as `k` (the hover, 1 chosen) rises
## (B31): GLOW_STEPS layers grown out from the cloth, fainter outwards.
func _shadow(pts: PackedVector2Array, k: float) -> void:
	var dark := 0.35 * (1.0 - k)
	if dark > 0.0:
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0, 8.0 * (1.0 - k)))
		draw_colored_polygon(sh, Color(0, 0, 0, dark))
	var glow := glow_color()
	if glow.a <= 0.0:
		return
	for i in range(GLOW_STEPS, 0, -1):
		var grow := GLOW_REACH * float(i) / GLOW_STEPS
		for poly in Geometry2D.offset_polygon(pts, grow, Geometry2D.JOIN_ROUND):
			draw_colored_polygon(poly, Color(glow, glow.a / GLOW_STEPS))


## Three card backs fanned (-12, 0, +12 degrees) in the 80 x 76 box at `o`.
func _fan(o: Vector2) -> void:
	var specs := [[Vector2(10, 18), 12.0], [Vector2(26, 8), 0.0], [Vector2(42, 18), -12.0]]
	var t := CardBack.texture()
	for s in specs:
		var at: Vector2 = o + (s[0] as Vector2)
		var rot := deg_to_rad(float(s[1]))
		draw_set_transform(at, rot, Vector2.ONE)
		var r := Rect2(Vector2.ZERO, Vector2(40, 56))
		GiltDraw.box(self, Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.45), Color.TRANSPARENT, 3.0)
		GiltDraw.box(self, r, Color("0f0c0b"), Color.TRANSPARENT, 3.0)
		if t != null:
			GiltDraw.tex_cover(self, t, r.grow(-1.0), CardBack.style().get("tint", Color.WHITE))
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.6), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
