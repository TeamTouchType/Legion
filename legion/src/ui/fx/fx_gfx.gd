class_name FxGfx
extends RefCounted
## Materials, textures and colours the effects share.

const DISSOLVE_SHADER := "res://assets/shaders/dissolve.gdshader"
## Warm gold embers: the second tone of a blast and of a sacrifice.
const GOLD_EMBER := Color("ffd27a")

static var _additive: CanvasItemMaterial


## The additive material (light adds to what is under it). One shared instance: never change it.
static func additive() -> CanvasItemMaterial:
	if _additive == null:
		_additive = CanvasItemMaterial.new()
		_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive


## A card's own dissolve material with a glowing `edge` (`width` of it, the shader's default when negative). Drive it
## with set_dissolve.
static func dissolve(edge: Color, width: float = -1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(DISSOLVE_SHADER)
	mat.set_shader_parameter("edge_color", edge)
	if width >= 0.0:
		mat.set_shader_parameter("edge_width", width)
	return mat


## How much of the card is gone (0..1); as a tween step: set_dissolve.bind(mat).
static func set_dissolve(v: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("dissolve", v)


## A soft round white dot, tinted by whoever draws it (glows, smoke, goo).
static func soft_dot() -> GradientTexture2D:
	return RadialTexture.of([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)], [0.0, 0.45, 1.0], 64)
