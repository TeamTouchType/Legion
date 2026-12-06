class_name GiltButton
extends BaseButton
## The Gilt button family, drawn entirely here (no theme styleboxes):
## - "primary": the gold name-banner art behind a Cinzel label (Continue Series, Host Lobby, Go to Battle).
## - "secondary": a dark box with a thin gold line, Cinzel label, optional Lucide icon (Cancel, View Art).
## - "danger": a secondary in ember red (Delete).
## - "segment": a toggle tile of a segmented choice; the active tile is warm gold with a soft glow.
## - "ghost": icon and italic label with no box (View full list, Hide).
## Hover brightens, press dips, disabled fades. Clicks sound through Sfx's shared BaseButton hook.

signal hover_changed(on: bool)

const KINDS := ["primary", "secondary", "danger", "segment", "ghost"]

var kind := "secondary":
	set(v):
		kind = v
		_refit()
var text := "":
	set(v):
		text = v
		_refit()
var icon_name := "":
	set(v):
		icon_name = v
		_refit()
var font_size := 14:
	set(v):
		font_size = v
		_refit()
## Letter spacing (px). Defaults per kind are applied by the constructor.
var track := 3.0:
	set(v):
		track = v
		_refit()
## Horizontal padding each side (secondary/segment).
var pad_x := 28.0:
	set(v):
		pad_x = v
		_refit()
var height := 48.0:
	set(v):
		height = v
		_refit()
## Upper-case the label (the designs set every button label in capitals).
var caps := true:
	set(v):
		caps = v
		_refit()
## Label colour override (alpha 0 = per kind).
var text_color := Color(0, 0, 0, 0):
	set(v):
		text_color = v
		queue_redraw()
## Smallest width (px) the button keeps whatever its label (a fixed-width primary, equal tiles).
var min_width := 0.0:
	set(v):
		min_width = v
		_refit()
var hover := false
var _down := false
var _hover_k := 0.0
var _tw: Tween


func _init(p_text: String = "", p_kind: String = "secondary", p_icon: String = "", p_size: int = -1) -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	kind = p_kind
	match p_kind:
		"primary":
			font_size = 18
			track = 4.0
			height = 57.0
			pad_x = 48.0
		"segment":
			font_size = 14
			track = 2.5
			height = 40.0
			pad_x = 20.0
			toggle_mode = true
		"ghost":
			font_size = 15
			track = 1.0
			height = 28.0
			pad_x = 0.0
			caps = false
		_:
			font_size = 14
			track = 3.0
			height = 48.0
			pad_x = 28.0
	if p_size > 0:
		font_size = p_size
	text = p_text
	icon_name = p_icon
	mouse_entered.connect(func(): _set_hover(true))
	mouse_exited.connect(func(): _set_hover(false); _down = false; queue_redraw())
	button_down.connect(func(): _down = true; queue_redraw())
	button_up.connect(func(): _down = false; queue_redraw())
	toggled.connect(func(_on): queue_redraw())


## Convenience: a segment tile, `active` pressed.
static func segment(p_text: String, active: bool = false) -> GiltButton:
	var b := GiltButton.new(p_text, "segment")
	b.button_pressed = active
	return b


func _set_hover(on: bool) -> void:
	hover = on
	hover_changed.emit(on)
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(k): _hover_k = k; queue_redraw(), _hover_k, 1.0 if on else 0.0,
		UIStyle.dur(0.12 if on else 0.18))


func _font() -> Font:
	if kind == "ghost":
		return Gilt.label_font(track)
	return Gilt.heading_font(track)


func _shown_text() -> String:
	return text.to_upper() if caps else text


func _icon_px() -> float:
	return 16.0 if kind != "ghost" else 14.0


func _refit() -> void:
	var f := _font()
	var w := f.get_string_size(_shown_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if icon_name != "":
		w += _icon_px() + (10.0 if text != "" else 0.0)
	custom_minimum_size = Vector2(maxf(min_width, ceilf(w + pad_x * 2.0)), height)
	update_minimum_size()
	queue_redraw()


func _label_color() -> Color:
	if text_color.a > 0.0:
		return text_color
	var on := button_pressed and toggle_mode
	match kind:
		"primary":
			return Gilt.IVORY.lerp(Gilt.GOLD_L, _hover_k * 0.6)
		"segment":
			return Gilt.GOLD_L if on else Gilt.MUTED.lerp(Gilt.PARCH, _hover_k)
		"danger":
			return Color("e8564a").lerp(Color("ff8a7a"), _hover_k)
		"ghost":
			return Gilt.PARCH.lerp(Gilt.GOLD_L, _hover_k)
	return Gilt.PARCH.lerp(Gilt.GOLD_L, _hover_k)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var a := 0.42 if disabled else 1.0
	var on := button_pressed and toggle_mode
	match kind:
		"primary":
			var t := Gilt.part("name_bg")
			if t != null:
				var m := 1.0 + 0.18 * _hover_k - (0.12 if _down else 0.0)
				GiltDraw.tex(self, t, r, Color(m, m, m, a))
		"segment":
			if on:
				GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.25 * a), 12.0, 0.0, 3.0)
				GiltDraw.box(self, r, Color("2a1f12"), Color.TRANSPARENT, 3.0)
				_gold_wash(r, 0.2, 0.08, a)
				GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD_HI, a), 3.0)
			else:
				GiltDraw.box(self, r, Color(Gilt.INK, Gilt.INK.a * a), Color.TRANSPARENT, 3.0)
				if _hover_k > 0.0:
					_gold_wash(r, 0.1 * _hover_k, 0.03 * _hover_k, a)
				GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.LINE, Gilt.LINE.a * a).lerp(Color(Gilt.GOLD, 0.7 * a), _hover_k), 3.0)
		"secondary", "danger":
			var edge := Gilt.LINE if kind == "secondary" else Color(0.91, 0.34, 0.29, 0.55)
			var edge_hi := Color(Gilt.GOLD_HI, 0.85) if kind == "secondary" else Color(1.0, 0.54, 0.48, 0.9)
			GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8 * a), Color.TRANSPARENT, 3.0)
			if _hover_k > 0.0 or _down:
				_gold_wash(r, 0.12 * _hover_k + (0.06 if _down else 0.0), 0.02, a,
					Color(0.91, 0.34, 0.29) if kind == "danger" else Gilt.GOLD)
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(edge, edge.a * a).lerp(Color(edge_hi, edge_hi.a * a), _hover_k), 3.0)
	_draw_label(r, a)


## Left-to-right gold wash over a box (the design's linear-gradient(90deg, #D4AF6A33, #D4AF6A14)).
func _gold_wash(r: Rect2, a0: float, a1: float, a: float, col: Color = Gilt.GOLD) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var c0 := Color(col, a0 * a)
	var c1 := Color(col, a1 * a)
	draw_polygon(pts, PackedColorArray([c0, c1, c1, c0]))


func _draw_label(r: Rect2, a: float) -> void:
	var f := _font()
	var s := _shown_text()
	var col := _label_color()
	col.a *= a
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var ipx := _icon_px() if icon_name != "" else 0.0
	var gap := 10.0 if icon_name != "" and s != "" else 0.0
	var total := tw + ipx + gap
	var x := (r.size.x - total) / 2.0 if kind != "ghost" else 0.0
	var dy := 1.0 if kind == "primary" else 0.0   # the banner art's band sits a hair low (design pad-top 2px)
	if icon_name != "":
		var ic := Gilt.icon(icon_name)
		if ic != null:
			var icol := Gilt.GOLD if kind != "danger" else Color("e8564a")
			icol = icol.lerp(Gilt.GOLD_L, _hover_k * 0.5)
			icol.a *= a
			draw_texture_rect(ic, Rect2(Vector2(x, (r.size.y - ipx) / 2.0 + dy), Vector2(ipx, ipx)), false, icol)
		x += ipx + gap
	if s == "":
		return
	var asc := f.get_ascent(font_size)
	var desc := f.get_descent(font_size)
	var y := (r.size.y - (asc + desc)) / 2.0 + asc + dy
	var sh := 0.85 if kind == "primary" else 0.0
	# Tracking adds space after the last glyph too: nudge right by half of it so the label looks centred.
	GiltDraw.text(self, f, Vector2(x + (track / 2.0 if kind != "ghost" else 0.0), y), s, font_size, col, sh * a)
