class_name FieldShade
extends Control
## The darkening over the table art of the Gilt field (field.png root background): a 40 % ink veil, a soft
## elliptical vignette (60 % x 65 % of the frame, centred at 40 % / 45 %, clear to 35 % then ink #0B0908e0
## at the rim) and the Rail Shade under the sidebar (a left-to-right ink gradient to #0B0908d9). One shader
## quad and one gradient quad; static (redrawn only on resize). Click-through, never moved by a camera shake.

const INK := Color(0.043, 0.035, 0.031)
const VEIL_A := 0.4
const RIM_A := 0.878
const RAIL_A := 0.851

## Left edge of the rail shade (window px); its width is FieldGeo.RAIL_W.
var rail_x: float = FieldGeo.RAIL_X

static var _shader: Shader


func _init() -> void:
	name = "FieldShade"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _vignette_shader()
	material = mat


static func _vignette_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type canvas_item;
uniform vec3 ink = vec3(0.043, 0.035, 0.031);
uniform float veil = 0.4;
uniform float rim = 0.878;
uniform vec2 centre = vec2(0.4, 0.45);
uniform vec2 radii = vec2(0.6, 0.65);
void fragment() {
	vec2 d = (UV - centre) / radii;
	float r = length(d);
	float v = smoothstep(0.35, 1.0, r) * rim;
	float a = 1.0 - (1.0 - veil) * (1.0 - v);
	COLOR = vec4(ink, a * COLOR.a);
}
"""
	return _shader


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## The rail shade, drawn by a child so the vignette shader does not apply to it.
class Rail extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var clear := Color(FieldShade.INK, 0.0)
		var dark := Color(FieldShade.INK, FieldShade.RAIL_A)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
			PackedColorArray([clear, dark, dark, clear]))


var _rail: Rail


func _ready() -> void:
	_rail = Rail.new()
	_rail.use_parent_material = false
	add_child(_rail)
	resized.connect(_place_rail)
	_place_rail()


func _place_rail() -> void:
	if _rail == null:
		return
	_rail.position = Vector2(rail_x, 0)
	_rail.size = Vector2(maxf(0.0, size.x - rail_x), size.y)
	_rail.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW and _rail != null:
		_place_rail()
