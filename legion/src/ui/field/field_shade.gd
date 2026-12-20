class_name FieldShade
extends Control
## The darkening over the table art of the Gilt field (field.png root background): an ink veil (VEIL_A), a soft
## elliptical vignette (owner 7 Dec: centred on the board block, reaching VIGNETTE_PAD past it; clear to 35 %
## then ink at RIM_A at the rim) and the Rail Shade under the sidebar (a left-to-right ink gradient to #0B0908d9). One shader
## quad and one gradient quad; static (redrawn only on resize). Click-through, never moved by a camera shake.

const INK := Color(0.043, 0.035, 0.031)
## D15 (owner, 7 Dec 2026, third list: "the darkening effect on the in game background is too aggressive"): the
## veil 0.4 -> 0.22 and the vignette's rim 0.878 -> 0.55. The zones keep their own ink fill, so the field's
## text stays readable.
const VEIL_A := 0.22
const RIM_A := 0.55
const RAIL_A := 0.851

## Left edge of the rail shade (window px); it runs to the window's right edge.
var rail_x: float = FieldGeo.RAIL_X
## The board block on screen (owner 7 Dec, O33): the vignette is centred on it, reaching VIGNETTE_PAD px past
## its sides before it darkens fully. Empty: the design's frame-relative vignette.
var focus: Rect2 = Rect2():
	set(v):
		focus = v
		_apply_focus()
const VIGNETTE_PAD := Vector2(420.0, 260.0)

static var _shader: Shader


func _init() -> void:
	name = "FieldShade"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _vignette_shader()
	mat.set_shader_parameter("ink", Vector3(INK.r, INK.g, INK.b))
	mat.set_shader_parameter("veil", VEIL_A)
	mat.set_shader_parameter("rim", RIM_A)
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
	_apply_focus()
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## The vignette's centre and radii (shader UV) for `focus` on a shade `size` big.
static func vignette_uv(focus_rect: Rect2, shade_size: Vector2) -> Dictionary:
	if focus_rect.size.x <= 0.0 or shade_size.x <= 0.0 or shade_size.y <= 0.0:
		return {"centre": Vector2(0.4, 0.45), "radii": Vector2(0.6, 0.65)}
	var radii := focus_rect.size / 2.0 + VIGNETTE_PAD
	return {"centre": focus_rect.get_center() / shade_size, "radii": radii / shade_size}


func _apply_focus() -> void:
	var m := material as ShaderMaterial
	if m == null:
		return
	var uv := vignette_uv(focus, size)
	m.set_shader_parameter("centre", uv["centre"])
	m.set_shader_parameter("radii", uv["radii"])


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
