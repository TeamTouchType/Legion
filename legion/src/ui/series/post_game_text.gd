class_name PostGameText
extends Control
## One line of text drawn the way the post-game design's CSS draws it (victory.html, 9 Dec 2026): a fill that is
## either flat or a vertical three-stop gradient over a given box (CSS `background-clip: text` over the element's
## box; the kit's gilt_text_gradient shader), under any number of soft drop shadows (CSS `filter: drop-shadow`,
## drawn as stacked glyph outlines like TitleText's soft layers). The line sits at the top of the rect and is
## aligned left, centred or right in its width; tracking comes with the font (Gilt.font).

const SHADER := "res://assets/shaders/gilt_text_gradient.gdshader"
## Soft layers: one stacked outline per this many px of blur, at most MAX_LAYERS.
const BLUR_STEP_PX := 2.0
const MAX_LAYERS := 9
## A Gaussian blur (CSS) leaves about half the shadow's alpha at the glyph's edge and fades out from there; the
## stacked outlines total this share of the shadow colour's alpha where they all overlap.
const SOFT_PEAK := 0.5

enum Align { LEFT, CENTRE, RIGHT }

## The fill's colour when `grad` is empty.
var color := Color.WHITE
## Gradient fill: [top, middle, bottom] colours; `grad_mid` is the middle stop's place from the top (0..1).
var grad: Array = []
var grad_mid := 0.5
## The gradient's box (local y and height; height <= 0: the line's own height).
var grad_top := 0.0
var grad_height := 0.0
## Drop shadows, front first: [{"offset": Vector2, "blur": float px, "color": Color}].
var shadows: Array = []
var align := Align.CENTRE
## Space after the last glyph that alignment counts (CSS letter-spacing adds the tracking after the last letter too,
## so a centred tracked line sits half a track to the left of its ink's centre).
var trail := 0.0
var text := "":
	set(v):
		if v == text:
			return
		text = v
		_shape()

var _font: Font
var _size := 16
var _line := TextLine.new()
var _fill: Control
var _mat: ShaderMaterial


## `font` at `px`, showing `p_text`.
func _init(p_text: String, font: Font, px: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = font
	_size = px
	_fill = Control.new()
	_fill.name = "Fill"
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill.draw.connect(_draw_fill)
	add_child(_fill)
	text = p_text
	_shape()


## The line's natural size (its advance, tracking included, and the font's ascent + descent).
func line_size() -> Vector2:
	return _line.get_size()


## Sizes the rect to the line (used when the caller does not set a width).
func fit() -> void:
	size = line_size()
	custom_minimum_size = size


func _shape() -> void:
	_line.clear()
	if _font != null and text != "":
		_line.add_string(text, _font, _size)
	queue_redraw()
	if _fill != null:
		_fill.queue_redraw()


## Sets up the gradient material from `grad` (call after changing the fill).
func refresh() -> void:
	if grad.size() == 3:
		if _mat == null:
			_mat = ShaderMaterial.new()
			_mat.shader = load(SHADER)
		_mat.set_shader_parameter("c0", grad[0])
		_mat.set_shader_parameter("c1", grad[1])
		_mat.set_shader_parameter("c2", grad[2])
		_mat.set_shader_parameter("mid", grad_mid)
		_mat.set_shader_parameter("top", grad_top)
		_mat.set_shader_parameter("height", grad_height if grad_height > 0.0 else line_size().y)
		_fill.material = _mat
	else:
		_fill.material = null
	queue_redraw()
	_fill.queue_redraw()


func _pos() -> Vector2:
	var w := line_size().x + trail
	match align:
		Align.LEFT:
			return Vector2.ZERO
		Align.RIGHT:
			return Vector2(size.x - w, 0.0)
	return Vector2((size.x - w) / 2.0, 0.0)


## Alpha of one of `layers` stacked layers so that where all of them overlap the total is `alpha`.
static func layer_alpha(alpha: float, layers: int) -> float:
	if layers <= 1:
		return alpha
	return 1.0 - pow(1.0 - clampf(alpha, 0.0, 1.0), 1.0 / float(layers))


func _draw() -> void:
	if text == "":
		return
	var ci := get_canvas_item()
	var p := _pos()
	# Back to front: the last shadow first.
	for i in range(shadows.size() - 1, -1, -1):
		var sh: Dictionary = shadows[i]
		var off: Vector2 = sh.get("offset", Vector2.ZERO)
		var blur := float(sh.get("blur", 0.0))
		var col: Color = sh.get("color", Color.BLACK)
		if blur <= 0.0:
			_line.draw(ci, p + off, col)
			continue
		var n := clampi(ceili(blur / BLUR_STEP_PX), 1, MAX_LAYERS)
		var c := Color(col, layer_alpha(col.a * SOFT_PEAK, n + 1))
		for k in range(n, -1, -1):
			var r := roundi(blur * float(k) / float(n))
			if r > 0:
				_line.draw_outline(ci, p + off, r * 2, c)
			else:
				_line.draw(ci, p + off, c)


func _draw_fill() -> void:
	if text == "":
		return
	_line.draw(_fill.get_canvas_item(), _pos(), Color.WHITE if grad.size() == 3 else color)
