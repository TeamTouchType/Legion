class_name GiltTagline
extends Control
## A line of small italic capitals spread to an exact width (owner feedback M1, 6 Dec 2026: "Rise of the
## Order" set below the LEGION wordmark and stretched to the wordmark's width). The first glyph starts at
## x 0 and the last one ends at `width`: the spare space is shared equally between the letters, so the
## tracking follows the width rather than a fixed letter spacing.
##
##   var t := GiltTagline.new("RISE OF THE ORDER", 18, 528.0)

var text := "":
	set(v):
		text = v
		queue_redraw()
## Font size (px) of the Cormorant Garamond semibold italic face.
var font_size := 17:
	set(v):
		font_size = v
		_refit()
## The width the line spans, first glyph to last.
var width := 360.0:
	set(v):
		width = v
		_refit()
var color := Gilt.GOLD:
	set(v):
		color = v
		queue_redraw()


func _init(p_text: String = "", p_size: int = 17, p_width: float = 360.0, p_color: Color = Gilt.GOLD) -> void:
	text = p_text
	font_size = p_size
	width = p_width
	color = p_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refit()


func _font() -> Font:
	return Gilt.label_font(0.0)


func _refit() -> void:
	custom_minimum_size = Vector2(width, ceilf(_font().get_height(font_size)))
	update_minimum_size()
	queue_redraw()


## The x of every glyph of the line so it spans `width` exactly (spare space shared between the gaps).
func glyph_xs() -> PackedFloat32Array:
	var f := _font()
	var xs := PackedFloat32Array()
	var n := text.length()
	if n == 0:
		return xs
	var adv := 0.0
	for i in n:
		adv += f.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var gap := (width - adv) / float(maxi(1, n - 1))
	var x := 0.0
	for i in n:
		xs.append(x)
		x += f.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + gap
	return xs


func _draw() -> void:
	var f := _font()
	var xs := glyph_xs()
	var y := f.get_ascent(font_size)
	for i in xs.size():
		draw_string(f, Vector2(xs[i], y), text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
