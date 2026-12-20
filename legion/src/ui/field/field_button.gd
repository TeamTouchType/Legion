class_name FieldButton
extends RefCounted
## Gilt looks for plain Godot Buttons on the match screen (owner 5 Dec 2026). The kit's GiltButton is a
## BaseButton drawn by hand; the match screen's buttons stay `Button`s (their text, signals and metas are
## read all over the screen and its tests), styled here to the same recipes:
## - "primary": the gold name-banner art (card part name_bg) behind an ivory Cinzel label with the soft
##   drop shadow (field.png GO TO BATTLE). MM7 (owner, 7 Dec 2026), as the Gilt line button: at rest a
##   muted bronze art with its glow pulled in and a quieter label; hovering eases to the full gold art and
##   the ivory label over GiltButton.HOVER_IN (back over HOVER_OUT). The art is GiltButton.LineArt (the
##   canvas_ui_line_button shader) behind the Button; LineHover drives it.
## - "secondary": the dark box with a thin gold line (GiltTheme's Button, restated so it survives a local
##   theme), Cinzel parchment label.
## - "danger": the secondary in ember red.
## - "ghost": no box, italic Cormorant label (Skip, Hide).
## B17 (owner, 7 Dec 2026, second list): a primary button can pulse (set_pulse, the turn panel's "Go to ..."
## phase button while nothing else is left to do): no box around it; its two hairlines above and below and
## their diamonds breathe in glow and brightness (LinePulse). Reduce motion: a steady bright glow.
## Cinzel has no lower case: "Summon" reads as capitals without changing the text.


## A primary banner button.
static func primary(text: String, px: int = 16) -> Button:
	return style(_new(text), "primary", px)


## A secondary box button.
static func secondary(text: String, px: int = 13) -> Button:
	return style(_new(text), "secondary", px)


## A danger (ember) box button.
static func danger(text: String, px: int = 13) -> Button:
	return style(_new(text), "danger", px)


## A ghost (text-only) button.
static func ghost(text: String, px: int = 14) -> Button:
	return style(_new(text), "ghost", px)


## B17: starts or stops the breathing glow of primary button `b`'s two lines (LinePulse, made on first use).
static func set_pulse(b: Button, on: bool) -> void:
	var p := b.get_node_or_null(^"LinePulse") as LinePulse
	if p == null:
		if not on:
			return
		p = LinePulse.new()
		b.add_child(p, false, Node.INTERNAL_MODE_BACK)
		p.set_warn(warning(b))
	p.set_on(on)


## Owner, 11 Dec 2026: a primary button in warning shows its two hairlines, their diamonds and their glow (the pulse
## too) in red instead of gold, with no extra border ("This button should not have the red border but instead the top
## and bottom glow should be red when it's a warning").
## Owner, 14 Dec 2026 (#22): "the red glow should be more red, looks too white still": a deeper, saturated red.
const WARN_GLOW := Color(1.0, 0.12, 0.06)


## Turns primary button `b`'s warning look on or off.
static func set_warning(b: Button, on: bool) -> void:
	b.set_meta(&"field_warning", on)
	var lh := b.get_node_or_null(^"LineHover") as LineHover
	if lh != null:
		lh.art.set_warn(on)
	var p := b.get_node_or_null(^"LinePulse") as LinePulse
	if p != null:
		p.set_warn(on)


## True while primary button `b` shows its warning look.
static func warning(b: Button) -> bool:
	return bool(b.get_meta(&"field_warning", false))


## B17: true while primary button `b`'s lines pulse.
static func pulsing(b: Button) -> bool:
	var p := b.get_node_or_null(^"LinePulse") as LinePulse
	return p != null and p.on


static func _new(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


## Styles `b` as `kind` ("primary", "secondary", "danger", "ghost") with a `px` label. Returns `b`.
static func style(b: Button, kind: String, px: int = 14) -> Button:
	var st := styles(kind)
	for k in st:
		b.add_theme_stylebox_override(k, st[k])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", px)
	match kind:
		"primary":
			b.add_theme_font_override("font", Gilt.heading_font(4.0, 600))
			_colors(b, Gilt.IVORY, Gilt.GOLD_L, Color(Gilt.IVORY, 0.45))
			b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
			b.add_theme_constant_override("shadow_offset_x", 0)
			b.add_theme_constant_override("shadow_offset_y", 2)
			if b.get_node_or_null(^"LineHover") == null:
				b.add_child(LineHover.new(b), false, Node.INTERNAL_MODE_FRONT)
		"danger":
			b.add_theme_font_override("font", Gilt.heading_font(2.5, 600))
			_colors(b, Color("e8564a"), Color("ff8a7a"), Color(Color("e8564a"), 0.4))
		"ghost":
			b.add_theme_font_override("font", Gilt.label_font(1.0))
			_colors(b, Gilt.MUTED, Gilt.GOLD_L, Gilt.DIM)
		_:
			b.add_theme_font_override("font", Gilt.heading_font(2.5, 600))
			_colors(b, Gilt.PARCH, Gilt.GOLD_L, Gilt.DIM)
	b.set_meta(&"gilt_kind", kind)
	return b


static func _colors(b: Button, base: Color, hot: Color, off: Color) -> void:
	b.add_theme_color_override("font_color", base)
	b.add_theme_color_override("font_focus_color", base)
	b.add_theme_color_override("font_hover_color", hot)
	b.add_theme_color_override("font_pressed_color", hot)
	b.add_theme_color_override("font_hover_pressed_color", hot)
	b.add_theme_color_override("font_disabled_color", off)


## The state boxes {normal, hover, pressed, hover_pressed, disabled} of `kind`.
static func styles(kind: String) -> Dictionary:
	match kind:
		"primary":
			# MM7: the art is drawn by LineHover's LineArt (eased rest -> hover); the boxes only pad.
			var out := {}
			for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var sb := StyleBoxEmpty.new()
				sb.content_margin_left = 28
				sb.content_margin_right = 28
				sb.content_margin_top = 4
				sb.content_margin_bottom = 2
				out[k] = sb
			return out
		"ghost":
			var e := {}
			for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var sb := StyleBoxEmpty.new()
				sb.content_margin_left = 6
				sb.content_margin_right = 6
				e[k] = sb
			return e
	var is_danger := kind == "danger"
	var line := Color(0.91, 0.34, 0.29, 0.55) if is_danger else Gilt.LINE
	var hot := Color(1.0, 0.54, 0.48, 0.9) if is_danger else Color(Gilt.GOLD_HI, 0.85)
	return {
		"normal": _box(Color(0.051, 0.043, 0.039, 0.85), line),
		"hover": _box(Color(0.12, 0.095, 0.06, 0.92), hot),
		"pressed": _box(Color(0.165, 0.122, 0.071, 0.95), hot),
		"hover_pressed": _box(Color(0.165, 0.122, 0.071, 0.95), hot),
		"disabled": _box(Color(0.051, 0.043, 0.039, 0.5), Color(line, line.a * 0.45)),
	}


static func _box(fill: Color, line: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## A square tool button of the field's top tools (field.png: 38 px, fill #100D0Be6, thin gold line, a
## 17 px Lucide icon in parchment that warms to gold on hover).
static func tool(icon_name: String, px: float = FieldGeo.TOOL) -> Button:
	var b := _new("")
	var st := styles("secondary")
	for k in st:
		var sb: StyleBoxFlat = st[k]
		if k == "normal":
			sb.bg_color = Color(0.063, 0.051, 0.043, 0.9)
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.icon = Gilt.icon_tex(icon_name, 17, Color.WHITE)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override("icon_normal_color", Gilt.PARCH)
	b.add_theme_color_override("icon_focus_color", Gilt.PARCH)
	b.add_theme_color_override("icon_hover_color", Gilt.GOLD_L)
	b.add_theme_color_override("icon_pressed_color", Gilt.GOLD_L)
	b.add_theme_color_override("icon_hover_pressed_color", Gilt.GOLD_L)
	b.add_theme_color_override("icon_disabled_color", Gilt.DIM)
	b.custom_minimum_size = Vector2(px, px)
	b.set_meta(&"gilt_kind", "tool")
	return b


## Owner, 11 Dec 2026 (#24): a round tool of the match's top strip ("each one in the top bar has a round container with
## the dark background and light border like we use elsewhere"): GiltRoundButton's circle (the dark #0D0B0Acc fill, the
## thin gold line that warms on hover, the 17 px Lucide icon in parchment warming to gold), kept a Button with tool()'s
## stylebox states so GameMenu.hold_lit (lit while its popup is open) and the corner badges work as before.
static func round_tool(icon_name: String, px: float = FieldGeo.TOOL) -> Button:
	var b := tool(icon_name, px)
	var fill := Color(0.051, 0.043, 0.039, 0.8)
	var hot := Color(Gilt.GOLD_HI, 0.85)
	var looks := {"normal": [fill, Gilt.LINE], "hover": [fill, hot], "pressed": [Color(0.12, 0.095, 0.06, 0.9), hot],
		"hover_pressed": [Color(0.12, 0.095, 0.06, 0.9), hot], "disabled": [Color(fill, 0.5), Color(Gilt.LINE, 0.18)]}
	for k in looks:
		var sb := _box(looks[k][0], looks[k][1])
		sb.set_corner_radius_all(int(ceilf(px / 2.0)))
		sb.corner_detail = 16
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		b.add_theme_stylebox_override(k, sb)
	b.set_meta(&"gilt_round", true)
	return b


## MM7 (owner, 7 Dec 2026): the eased rest / hover of a primary (line) button, as GiltButton's: it owns the
## button's art layer (GiltButton.LineArt, behind the button) and tweens a 0..1 hover state over
## GiltButton.HOVER_IN (in) and HOVER_OUT (out), feeding the art shader and the label colour (a quieter
## parchment at rest, the ivory once hovered). Pressing dips the art; disabled fades it. Under reduced
## motion UIStyle.dur shortens the ease.
class LineHover extends Node:
	var button: Button
	var art: GiltButton.LineArt
	## 0 at rest .. 1 hovered.
	var k: float = 0.0
	var _hover := false
	var _down := false
	var _tw: Tween

	func _init(b: Button) -> void:
		name = "LineHover"
		button = b
		art = GiltButton.LineArt.new()
		b.add_child(art, false, Node.INTERNAL_MODE_FRONT)
		b.mouse_entered.connect(func(): _set_hover(true))
		b.mouse_exited.connect(func():
			_down = false
			_set_hover(false))
		b.button_down.connect(func():
			_down = true
			_sync())
		b.button_up.connect(func():
			_down = false
			_sync())
		b.draw.connect(_sync)       # a disabled change redraws the button
		_sync()

	func _set_hover(on: bool) -> void:
		_hover = on
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if not is_inside_tree():
			k = 1.0 if on else 0.0
			_sync()
			return
		_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tw.tween_method(func(v: float):
			k = v
			_sync(), k, 1.0 if on else 0.0, UIStyle.dur(GiltButton.HOVER_IN if on else GiltButton.HOVER_OUT))

	## The art's and the label's look for the current hover, press and disabled state.
	func _sync() -> void:
		if not is_instance_valid(button) or not is_instance_valid(art):
			return
		var off := button.disabled
		var hk := 0.0 if off else k
		art.set_state(hk, 1.0 + 0.06 * hk - (0.12 if _down and not off else 0.0), 0.42 if off else 1.0)
		var col := GiltButton.line_label_color(hk)
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			if button.get_theme_color(c) != col:
				button.add_theme_color_override(c, col)


## B17 (owner, 7 Dec 2026): the breathing glow of a primary button's two hairlines and their diamonds. It
## draws the same name_bg art through canvas_ui_line_pulse (additive: only the gold lights up, with a soft
## bloom; the smoky band adds nothing, so no box shows) behind the label and over LineArt. The glow breathes
## between MIN_GLOW and MAX_GLOW over PERIOD seconds (a slow sine); under reduce motion it holds STEADY_GLOW
## and nothing redraws. Click-through.
class LinePulse extends Control:
	const SHADER := "res://assets/shaders/canvas_ui_line_pulse.gdshader"
	## Seconds of one breath, and the glow at its low and high points.
	const PERIOD := 2.2
	const MIN_GLOW := 0.12
	const MAX_GLOW := 1.0
	## The glow held under reduce motion (steady and bright).
	const STEADY_GLOW := 0.8
	## Screen px of the bloom's inner ring.
	const BLOOM_PX := 3.0
	## Seconds the glow takes to come in or go.
	const FADE_S := 0.25
	var on := false
	var _mat: ShaderMaterial
	## 0..1 presence (eased in and out on set_on).
	var _k := 0.0
	var _t0 := 0

	func _init() -> void:
		name = "LinePulse"
		show_behind_parent = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mat = ShaderMaterial.new()
		_mat.shader = load(SHADER)
		material = _mat
		_mat.set_shader_parameter("glow", 0.0)
		visible = false
		set_process(false)
		resized.connect(_fit)

	## Starts (eased in, the breath starting at its low point) or stops (eased out) the glow.
	func set_on(v: bool) -> void:
		if v == on:
			return
		on = v
		if on:
			_t0 = Time.get_ticks_msec()
			visible = true
		if not is_inside_tree() or UIStyle.reduce_motion:
			_k = 1.0 if on else 0.0
			visible = on
		set_process(is_inside_tree() and (not UIStyle.reduce_motion or (_k > 0.0 and _k < 1.0)))
		_sync()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_READY:
			set_process(on and not UIStyle.reduce_motion)
			_fit()
			_sync()

	func _process(delta: float) -> void:
		var target := 1.0 if on else 0.0
		_k = move_toward(_k, target, delta / maxf(UIStyle.dur(FADE_S), 0.001))
		if not on and _k <= 0.0:
			visible = false
			set_process(false)
		_sync()

	## The glow now: presence times the breath (steady under reduce motion).
	func glow() -> float:
		if UIStyle.reduce_motion:
			return STEADY_GLOW * _k
		return lerpf(MIN_GLOW, MAX_GLOW, LinePulse.breath(float(Time.get_ticks_msec() - _t0) / 1000.0)) * _k

	## 0..1 of the breath `t` seconds after it started (0 at the start, a slow sine).
	static func breath(t: float) -> float:
		return 0.5 - 0.5 * cos(t / PERIOD * TAU)

	## The shader's current value of `param` (tests).
	func param(p: String) -> Variant:
		return _mat.get_shader_parameter(p)

	## The glow in red (a warning) or the gold it was made with.
	func set_warn(warn_on: bool) -> void:
		# A pulse made for a button already in warning has no tint set yet (the shader's default gold): nothing to
		# remember then, and turning the warning off restores the default (null clears the parameter).
		var now: Variant = _mat.get_shader_parameter("tint")
		if not has_meta(&"gold_tint") and now != null and now != WARN_GLOW:
			set_meta(&"gold_tint", now)
		var gold: Variant = get_meta(&"gold_tint") if has_meta(&"gold_tint") else null
		_mat.set_shader_parameter("tint", WARN_GLOW if warn_on else gold)

	func _sync() -> void:
		_mat.set_shader_parameter("glow", glow())

	func _fit() -> void:
		if size.x > 0.0 and size.y > 0.0:
			_mat.set_shader_parameter("spread", Vector2(BLOOM_PX / size.x, BLOOM_PX / size.y))

	func _draw() -> void:
		var t := Gilt.part("name_bg")
		if t != null:
			GiltDraw.tex(self, t, Rect2(Vector2.ZERO, size))
