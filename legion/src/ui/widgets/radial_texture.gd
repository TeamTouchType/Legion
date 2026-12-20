class_name RadialTexture
extends RefCounted
## Round gradient textures (glows, vignettes, pools of light or dark), made once per look and shared: never change a
## texture returned here. Stretch one over any rect with `rect()` or draw_texture_rect.

static var _made := {}


## A round gradient: `colors` at `offsets` (0 = the centre, 1 = `reach` of the texture's width from it; 0.5 = its edge).
static func of(colors: Array[Color], offsets: Array[float], px: int = 256, reach: float = 0.5) -> GradientTexture2D:
	var key := [colors, offsets, px, reach]
	if _made.has(key):
		return _made[key]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5 + reach, 0.5)
	gt.width = px
	gt.height = px
	_made[key] = gt
	return gt


## A click-through rect that stretches `tex` over whatever size it is given.
static func rect(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
