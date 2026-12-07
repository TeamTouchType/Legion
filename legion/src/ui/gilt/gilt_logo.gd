class_name GiltLogo
extends Control
## The LEGION wordmark: Cinzel 700 with wide tracking, a pale-gold to bronze vertical gradient and a soft
## drop shadow (main menu 112 px / sub-screens 72 px / page corners 34 px). The logo block adds the
## tagline "RISE OF THE ORDER" under the wordmark, stretched to its width (owner M1, 6 Dec 2026), and the
## Gilt Rule below that. Page titles ("PLAY", "HOST GAME") use the same gilded fill at weight 600.

## The tagline under the wordmark (owner M1, 6 Dec 2026; was "A ROGUELIKE CARD SERIES" above it).
const TAGLINE := "RISE OF THE ORDER"

const SHADER := "res://assets/shaders/gilt_text_gradient.gdshader"

var text := "LEGION"
var font_size := 112
var track := 14.0
var weight := 700
var _fill: Label


## `p_grad` overrides the three gradient stops (top light, middle, bottom dark); `p_mid` is the
## middle stop's place from the bottom (the page titles' 65 %).
func _init(p_size: int = 112, p_track: float = 14.0, p_text: String = "LEGION", p_weight: int = 700,
		p_grad: Array = []) -> void:
	font_size = p_size
	track = p_track
	text = p_text
	weight = p_weight
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad: Array = p_grad if p_grad.size() == 3 else Gilt.LOGO_GRAD
	var f := Gilt.heading_font(track, weight)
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
	m.set_shader_parameter("c0", grad[0])
	m.set_shader_parameter("c1", grad[1])
	m.set_shader_parameter("c2", grad[2])
	_fill.material = m
	add_child(_fill)
	var sz := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	custom_minimum_size = Vector2(sz.x, font_size * 1.0)
	size = custom_minimum_size


## Width of the inked wordmark: the label's advance less the tracking after the last letter.
func ink_width() -> float:
	return size.x - track


## The logo block of a menu screen (main menu Title Block, the side nav): the wordmark, the tagline
## stretched to the wordmark's width (`eyebrow_px` its size) and the Gilt Rule under them. Owner MM3
## (7 Dec 2026): the rule is symmetrical, fading out to both ends, its diamond centred under the wordmark:
## it spans the wordmark's inked width (`rule_w` <= 0) or `rule_w` centred under it.
## `eyebrow_track` is kept for callers; the tagline's spacing follows the wordmark's width.
static func block(logo_px: int = 72, eyebrow_px: int = 14, rule_w: float = 360.0, _eyebrow_track: float = 6.0,
		logo_track: float = 10.0, gap: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.name = "LogoBlock"
	var logo := GiltLogo.new(logo_px, logo_track)
	logo.name = "Logo"
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# The tagline tucks under the capitals (the wordmark's box runs below its baseline).
	logo.custom_minimum_size.y = roundf(logo_px * 0.86)
	v.add_child(logo)
	var tag := GiltTagline.new(TAGLINE, eyebrow_px, logo.ink_width(), Gilt.GOLD)
	tag.name = "Tagline"
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(tag)
	var r := GiltRule.new(true, true)
	r.name = "Rule"
	var w := logo.ink_width() if rule_w <= 0.0 else rule_w
	r.custom_minimum_size = Vector2(w, 10)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var m := MarginContainer.new()
	m.name = "RuleRow"
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	m.add_theme_constant_override("margin_left", maxi(0, roundi((logo.ink_width() - w) / 2.0)))
	m.add_child(r)
	v.add_child(m)
	return v
