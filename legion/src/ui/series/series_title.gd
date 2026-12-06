class_name SeriesTitle
extends Control
## The gilded page title of the series pages ("DRAFT A CARD", "CHOOSE YOUR SPOILS"): Cinzel 600 capitals
## filled with the design's vertical gold gradient (#FBEBC0 top, #D9B26A at 65 %, #A87B3E bottom; the kit's
## gilt_text_gradient shader) over the soft drop shadow (0 2px 2px #000000d9). Centred in its rect.

const SHADER := "res://assets/shaders/gilt_text_gradient.gdshader"
const STOPS := [Color("fbebc0"), Color("d9b26a"), Color("a87b3e")]

var text := ""
var font_size := 38
var track := 6.0
var _fill: Label
var _shadow: Label


func _init(p_text: String = "", p_size: int = 38, p_track: float = 6.0) -> void:
	name = "SeriesTitle"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font_size = p_size
	track = p_track
	var f := Gilt.heading_font(track, 600)
	_shadow = Gilt._label("", font_size, Color(0, 0, 0, 0.5), f)
	_shadow.add_theme_constant_override("outline_size", 3)
	_shadow.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.25))
	add_child(_shadow)
	_fill = Gilt._label("", font_size, Color.WHITE, f)
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	var asc := f.get_ascent(font_size)
	var cap := font_size * 0.70
	m.set_shader_parameter("top", asc - cap)
	m.set_shader_parameter("height", cap)
	m.set_shader_parameter("mid", 0.65)
	m.set_shader_parameter("c0", STOPS[0])
	m.set_shader_parameter("c1", STOPS[1])
	m.set_shader_parameter("c2", STOPS[2])
	_fill.material = m
	add_child(_fill)
	set_text(p_text)
	resized.connect(_place)


## Sets the title (`text` keeps the given words; they are drawn in capitals).
func set_text(t: String) -> void:
	text = t
	_fill.text = t
	_shadow.text = t
	_fill.uppercase = true
	_shadow.uppercase = true
	var f := Gilt.heading_font(track, 600)
	var sz := f.get_string_size(t.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	custom_minimum_size = Vector2(ceilf(sz.x), ceilf(f.get_height(font_size)))
	update_minimum_size()
	_place()


func _place() -> void:
	# Both labels fill the rect, centred; tracking adds space after the last glyph, so shift by half of it.
	for l in [_fill, _shadow]:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		(l as Label).size = Vector2(size.x, (l as Label).get_combined_minimum_size().y)
	_fill.position = Vector2(track / 2.0, 0)
	_shadow.position = Vector2(track / 2.0, 2)
