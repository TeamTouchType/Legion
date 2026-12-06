class_name GiltBackdrop
extends Control
## Full-rect screen background of the Gilt designs (one shader, assets/shaders/gilt_backdrop.gdshader):
## - "menu": the menu painting in luminosity over warm brown, dark on the left (main menu, options, play).
## - "menu_page": the same painting under an even veil and a centred vignette (the main menu's pages:
##   play.png, online.png, host-game.png, join-game.png).
## - "page": the leather grain over #16110D with a soft vignette (card list, decks, rewards, series pages).
## - "table": a play table image with a dark wash and a vignette left of centre (the field).
## - "plain": flat #0F0C0A with a gentle vignette (draft spoils).

const SHADER := "res://assets/shaders/gilt_backdrop.gdshader"
const MENU_IMAGE := "res://assets/art/menu_background.jpg"
const LEATHER_IMAGE := "res://assets/art/gilt/leather_page.jpg"

var mode := "menu"
var image: Texture2D
var _mat: ShaderMaterial


func _init(p_mode: String = "menu", p_image: Texture2D = null) -> void:
	mode = p_mode
	image = p_image
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	material = _mat
	resized.connect(_fit)
	_apply()


func set_image(t: Texture2D) -> void:
	image = t
	_apply()


func _apply() -> void:
	var m := _mat
	match mode:
		"menu":
			if image == null:
				image = load(MENU_IMAGE)
			m.set_shader_parameter("base_color", Color("2a1d12"))
			m.set_shader_parameter("img_alpha", 0.85)
			m.set_shader_parameter("lin_on", true)
			m.set_shader_parameter("lin_alpha", Vector4(0.969, 0.851, 0.6, 0.702))
			m.set_shader_parameter("lin_pos", Vector4(0.0, 0.34, 0.7, 1.0))
			m.set_shader_parameter("vig_center", Vector2(0.6, 0.5))
			m.set_shader_parameter("vig_size", Vector2(0.75, 0.75))
			m.set_shader_parameter("vig_inner", 0.4)
			m.set_shader_parameter("vig_alpha", 0.902)
			m.set_shader_parameter("flat_dim", 0.0)
		"menu_page":
			if image == null:
				image = load(MENU_IMAGE)
			m.set_shader_parameter("base_color", Color("2a1d12"))
			m.set_shader_parameter("img_alpha", 0.8)
			m.set_shader_parameter("lin_on", false)
			m.set_shader_parameter("flat_dim", 0.651)
			m.set_shader_parameter("vig_center", Vector2(0.5, 0.55))
			m.set_shader_parameter("vig_size", Vector2(0.65, 0.6))
			m.set_shader_parameter("vig_inner", 0.3)
			m.set_shader_parameter("vig_alpha", 0.941)
		"page":
			if image == null:
				image = load(LEATHER_IMAGE)
			m.set_shader_parameter("base_color", Color("16110d"))
			m.set_shader_parameter("img_alpha", 0.22)
			m.set_shader_parameter("lin_on", false)
			m.set_shader_parameter("vig_center", Vector2(0.5, 0.42))
			m.set_shader_parameter("vig_size", Vector2(0.675, 0.675))
			m.set_shader_parameter("vig_inner", 0.3)
			m.set_shader_parameter("vig_alpha", 0.941)
			m.set_shader_parameter("flat_dim", 0.0)
		"table":
			m.set_shader_parameter("base_color", Color("0f0c0a"))
			m.set_shader_parameter("img_alpha", 1.0)
			m.set_shader_parameter("lin_on", false)
			m.set_shader_parameter("flat_dim", 0.4)
			m.set_shader_parameter("vig_center", Vector2(0.4, 0.45))
			m.set_shader_parameter("vig_size", Vector2(0.6, 0.65))
			m.set_shader_parameter("vig_inner", 0.35)
			m.set_shader_parameter("vig_alpha", 0.878)
		_:
			m.set_shader_parameter("base_color", Color("0f0c0a"))
			m.set_shader_parameter("img_alpha", 0.0)
			m.set_shader_parameter("lin_on", false)
			m.set_shader_parameter("vig_center", Vector2(0.5, 0.45))
			m.set_shader_parameter("vig_size", Vector2(0.8, 0.8))
			m.set_shader_parameter("vig_inner", 0.3)
			m.set_shader_parameter("vig_alpha", 0.7)
			m.set_shader_parameter("flat_dim", 0.0)
	m.set_shader_parameter("has_img", image != null)
	if image != null:
		m.set_shader_parameter("img", image)
	# "table" draws the image as is: a luminosity blend over near-black would grey it out.
	m.set_shader_parameter("lum_blend", mode != "table")
	_fit()
	queue_redraw()


## Cover-fit the image's UVs to the control's aspect ratio.
func _fit() -> void:
	if image == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var ts := Vector2(image.get_size())
	var k := maxf(size.x / ts.x, size.y / ts.y)
	var vis := size / (ts * k)   # visible fraction of the image per axis
	_mat.set_shader_parameter("img_scale", vis)
	_mat.set_shader_parameter("img_offset", (Vector2.ONE - vis) / 2.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
