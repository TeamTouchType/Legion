class_name GiltButton
extends BaseButton
## The Gilt button family, drawn entirely here (no theme styleboxes):
## - "primary": the Gilt line button: the name-banner art (a smoky band between two gold hairlines with
##   glowing diamonds) behind a Cinzel label (Continue Series, Start Battle, Go to Battle). Owner MM7
##   (7 Dec 2026): at rest a muted bronze with the glow pulled in; hovering eases to the full gold art
##   (the look it had before) over HOVER_IN; LineArt draws the art through canvas_ui_line_button.
##   Owner B10: the label rests in warm ivory (REST_LABEL) and eases to almost white (HOVER_LABEL).
## - "secondary": a dark box with a thin gold line, Cinzel label, optional Lucide icon (Cancel, View Art).
## - "danger": a secondary in ember red (Delete).
## - "segment": a toggle tile of a segmented choice; the active tile is warm gold with a soft glow.
## - "ghost": icon and italic label with no box (View full list, Hide).
## Hover brightens, press dips, disabled fades. Clicks sound through Sfx's shared BaseButton hook.

signal hover_changed(on: bool)

const KINDS := ["primary", "secondary", "danger", "segment", "ghost"]
## The line button's rest -> hover ease and its way back (owner MM7: a smooth transition).
const HOVER_IN := 0.22
const HOVER_OUT := 0.28
## The line button's label at rest (owner B10, 7 Dec 2026: the hover colour MM7 had, ivory warmed 20 %
## toward pale gold) and hovered (almost white). field_button.gd's line buttons use the same pair.
const REST_LABEL := Color(0.9404, 0.8918, 0.7875)
const HOVER_LABEL := Color(0.988, 0.973, 0.933)
const LINE_SHADER := "res://assets/shaders/canvas_ui_line_button.gdshader"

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
## Secondary only: an accent for the border, the hover wash and the icon (alpha 0 = the house gold). The Card
## Details modal's Transformations button wears the transform pink (owner, 10 Dec 2026 (b)).
var accent := Color(0, 0, 0, 0):
	set(v):
		accent = v
		queue_redraw()
## Secondary / danger: the box's corner radius (px; height / 2 makes a pill). The deck builder's undo toast sets
## its Undo button's ends round, concentric with the toast's (owner, 10 Dec 2026 (b) #47).
var corner := 3.0:
	set(v):
		corner = v
		queue_redraw()
## Smallest width (px) the button keeps whatever its label (a fixed-width primary, equal tiles).
var min_width := 0.0:
	set(v):
		min_width = v
		_refit()
## The icon's size (px); 0 = per kind (16, a ghost's 14). The menus' back crumbs set it with their larger
## label (owner, 9 Dec 2026, batch 4).
var icon_px := 0.0:
	set(v):
		icon_px = v
		_refit()
var hover := false
## Primary only: the art layer (drawn behind the label; null for the other kinds).
var line_art: LineArt
var _down := false
var _hover_k := 0.0
var _tw: Tween
## Extra click and hover area around the button, px each side (x, y): the button looks the same size but
## takes the pointer from further out (owner B11, 7 Dec 2026). The parent must not clip its children.
var hit_margin := Vector2.ZERO


func _has_point(p: Vector2) -> bool:
	return Rect2(-hit_margin, size + hit_margin * 2.0).has_point(p)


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
	var d := (HOVER_IN if on else HOVER_OUT) if kind == "primary" else (0.12 if on else 0.18)
	_tw.tween_method(func(k): _hover_k = k; queue_redraw(), _hover_k, 1.0 if on else 0.0, UIStyle.dur(d))
	if kind == "primary":
		_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The line button's label colour at hover state `k` (0 rest .. 1 hovered; owner B10).
static func line_label_color(k: float) -> Color:
	return REST_LABEL.lerp(HOVER_LABEL, clampf(k, 0.0, 1.0))


## 0 at rest .. 1 hovered (the eased hover state the button draws).
func hover_k() -> float:
	return _hover_k


func _font() -> Font:
	if kind == "ghost":
		return Gilt.label_font(track)
	return Gilt.heading_font(track)


func _shown_text() -> String:
	return text.to_upper() if caps else text


func _icon_px() -> float:
	if icon_px > 0.0:
		return icon_px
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
			# B10: warm ivory at rest, almost white once hovered.
			return GiltButton.line_label_color(_hover_k)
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
			_sync_line_art(a)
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
			var tinted := kind == "secondary" and accent.a > 0.0
			if tinted:
				edge = Color(accent, 0.7)
				edge_hi = Color(accent.lightened(0.25), 1.0)
			GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8 * a), Color.TRANSPARENT, corner)
			if _hover_k > 0.0 or _down:
				var wash := Color(0.91, 0.34, 0.29) if kind == "danger" else (Color(accent, 1.0) if tinted else Gilt.GOLD)
				var a0 := 0.12 * _hover_k + (0.06 if _down else 0.0)
				if corner > 3.5:
					# A rounded box takes the wash as one even tint (the gradient's quad would show past its ends).
					GiltDraw.box(self, r, Color(wash, (a0 + 0.02) * 0.5 * a), Color.TRANSPARENT, corner)
				else:
					_gold_wash(r, a0, 0.02, a, wash)
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(edge, edge.a * a).lerp(Color(edge_hi, edge_hi.a * a), _hover_k), corner)
	_draw_label(r, a)


## Primary: makes sure the art layer exists and hands it the hover, press and disabled state.
func _sync_line_art(a: float) -> void:
	if line_art == null:
		line_art = LineArt.new()
		add_child(line_art, false, Node.INTERNAL_MODE_FRONT)
	line_art.set_state(_hover_k, 1.0 + 0.06 * _hover_k - (0.12 if _down else 0.0), a)


func _notification(what: int) -> void:
	# A kind change away from primary drops the art layer.
	if what == NOTIFICATION_DRAW and kind != "primary" and line_art != null:
		line_art.queue_free()
		line_art = null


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
			if kind == "secondary" and accent.a > 0.0:
				icol = Color(accent, 1.0).lerp(accent.lightened(0.3), _hover_k * 0.5)
			else:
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


## The line button's art (card part name_bg) behind the button's own drawing (show_behind_parent), through
## the canvas_ui_line_button shader: rest look at hover 0, the painted art at 1 (owner MM7).
class LineArt extends Control:
	var _mat: ShaderMaterial

	func _init() -> void:
		name = "LineArt"
		show_behind_parent = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mat = ShaderMaterial.new()
		_mat.shader = load(GiltButton.LINE_SHADER)
		material = _mat

	## `hover` 0..1, `bright` the press dip / hover lift, `alpha` the disabled fade.
	func set_state(hover: float, bright: float, alpha: float) -> void:
		_mat.set_shader_parameter("hover", hover)
		_mat.set_shader_parameter("bright", bright)
		_mat.set_shader_parameter("alpha", alpha)

	## Red lines and glow instead of gold while `on` (a warning; canvas_ui_line_button `warn`).
	func set_warn(on: bool) -> void:
		_mat.set_shader_parameter("warn", 1.0 if on else 0.0)

	## The shader's current value of `param` (tests).
	func param(p: String) -> Variant:
		return _mat.get_shader_parameter(p)

	func _draw() -> void:
		var t := Gilt.part("name_bg")
		if t != null:
			GiltDraw.tex(self, t, Rect2(Vector2.ZERO, size))
