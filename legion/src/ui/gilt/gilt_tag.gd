class_name GiltTag
extends Control
## Pill tag (giltlib `tag`): 24 px, dark fill, thin gold line, optional icon (Lucide name or a texture),
## Cormorant italic label: "Unit", "3 AP", "Mage", "Light". `accent` tints the icon (type colour).

var text := ""
var icon_name := ""
var icon_texture: Texture2D
var accent := Gilt.GOLD
var font_size := 13
var label_color := Gilt.PARCH
var edge := Gilt.LINE


func _init(p_text: String = "", p_icon: String = "", p_accent: Color = Gilt.GOLD, p_tex: Texture2D = null) -> void:
	text = p_text
	icon_name = p_icon
	accent = p_accent
	icon_texture = p_tex
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refit()


func _has_icon() -> bool:
	return icon_texture != null or (icon_name != "" and Gilt.icon(icon_name) != null)


func _refit() -> void:
	var f := Gilt.label_font(1.0)
	var w := 20.0 + f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if _has_icon():
		w += 13.0 + 6.0
	custom_minimum_size = Vector2(ceilf(w), 24)
	update_minimum_size()
	queue_redraw()


func set_text(t: String) -> void:
	text = t
	_refit()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8), edge, size.y / 2.0)
	var x := 10.0
	if _has_icon():
		var t := icon_texture if icon_texture != null else Gilt.icon(icon_name)
		var ir := Rect2(Vector2(x, (size.y - 13.0) / 2.0), Vector2(13, 13))
		if icon_texture != null:
			GiltDraw.tex_fit(self, t, ir)
		else:
			draw_texture_rect(t, ir, false, accent)
		x += 19.0
	var f := Gilt.label_font(1.0)
	var asc := f.get_ascent(font_size)
	var y := (size.y - (asc + f.get_descent(font_size))) / 2.0 + asc
	draw_string(f, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, label_color)
