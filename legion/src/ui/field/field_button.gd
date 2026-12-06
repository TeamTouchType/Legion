class_name FieldButton
extends RefCounted
## Gilt looks for plain Godot Buttons on the match screen (owner 5 Dec 2026). The kit's GiltButton is a
## BaseButton drawn by hand; the match screen's buttons stay `Button`s (their text, signals and metas are
## read all over the screen and its tests), styled here to the same recipes:
## - "primary": the gold name-banner art (card part name_bg) behind an ivory Cinzel label with the soft
##   drop shadow (field.png GO TO BATTLE).
## - "secondary": the dark box with a thin gold line (GiltTheme's Button, restated so it survives a local
##   theme), Cinzel parchment label.
## - "danger": the secondary in ember red.
## - "ghost": no box, italic Cormorant label (Skip, Hide).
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
			var t := Gilt.part("name_bg")
			var out := {}
			for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var sb := StyleBoxTexture.new()
				sb.texture = t
				sb.content_margin_left = 28
				sb.content_margin_right = 28
				sb.content_margin_top = 4
				sb.content_margin_bottom = 2
				match k:
					"hover": sb.modulate_color = Color(1.16, 1.12, 1.04)
					"pressed", "hover_pressed": sb.modulate_color = Color(0.86, 0.84, 0.8)
					"disabled": sb.modulate_color = Color(1, 1, 1, 0.42)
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
	var danger := kind == "danger"
	var line := Color(0.91, 0.34, 0.29, 0.55) if danger else Gilt.LINE
	var hot := Color(1.0, 0.54, 0.48, 0.9) if danger else Color(Gilt.GOLD_HI, 0.85)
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
