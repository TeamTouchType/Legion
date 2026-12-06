class_name GiltLogo
extends Control
## The LEGION wordmark: Cinzel 700 with wide tracking, a pale-gold to bronze vertical gradient and a soft
## drop shadow (main menu 112 px / sub-screens 72 px), optionally with the italic eyebrow above it and the
## Gilt Rule below it ("A ROGUELIKE CARD SERIES", the logo block of every menu screen).

const SHADER := "res://assets/shaders/gilt_text_gradient.gdshader"

var text := "LEGION"
var font_size := 112
var track := 14.0
var _fill: Label


func _init(p_size: int = 112, p_track: float = 14.0, p_text: String = "LEGION") -> void:
	font_size = p_size
	track = p_track
	text = p_text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := Gilt.heading_font(track, 700)
	# Shadow layer (drop-shadow 0 4px 9px #000000cc): blurred by stacking offset copies.
	for i in 3:
		var sh := Gilt._label(text, font_size, Color(0, 0, 0, 0.32 - i * 0.08), f)
		sh.position = Vector2(0, 4 + i)
		sh.add_theme_constant_override("outline_size", 4 + i * 6)
		sh.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.18 - i * 0.05))
		add_child(sh)
	_fill = Gilt._label(text, font_size, Color.WHITE, f)
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	var asc := f.get_ascent(font_size)
	var cap := font_size * 0.70   # Cinzel cap height
	m.set_shader_parameter("top", asc - cap)
	m.set_shader_parameter("height", cap)
	m.set_shader_parameter("c0", Gilt.LOGO_GRAD[0])
	m.set_shader_parameter("c1", Gilt.LOGO_GRAD[1])
	m.set_shader_parameter("c2", Gilt.LOGO_GRAD[2])
	_fill.material = m
	add_child(_fill)
	var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	custom_minimum_size = Vector2(sz.x, font_size * 1.0)
	size = custom_minimum_size


## The logo block of a menu screen: eyebrow, wordmark, rule (giltlib sideNav / main menu Title Block).
static func block(logo_px: int = 72, eyebrow_px: int = 14, rule_w: float = 360.0, eyebrow_track: float = 6.0,
		logo_track: float = 10.0, gap: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.name = "LogoBlock"
	var eb := Gilt.eyebrow("A ROGUELIKE CARD SERIES", eyebrow_px, Gilt.GOLD, eyebrow_track)
	eb.name = "Eyebrow"
	v.add_child(eb)
	var logo := GiltLogo.new(logo_px, logo_track)
	logo.name = "Logo"
	v.add_child(logo)
	var r := GiltRule.new(false, true)
	r.custom_minimum_size = Vector2(rule_w, 10)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(r)
	return v
