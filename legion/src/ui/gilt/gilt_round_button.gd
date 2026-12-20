class_name GiltRoundButton
extends GiltPress
## Round (or square) icon button: dark fill #0D0B0Acc, thin gold line, a Lucide icon in parchment that
## warms to gold on hover. The modal close button, the field's rules/menu buttons, "+ New deck".

var icon_name := "x"
var px := 36.0
var icon_px := 16.0
var square := false
var icon_color := Gilt.PARCH


func _init(p_icon: String = "x", p_px: float = 36.0, p_icon_px: float = 16.0) -> void:
	super()
	icon_name = p_icon
	px = p_px
	icon_px = p_icon_px
	custom_minimum_size = Vector2(px, px)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var hot := is_lit() or (toggle_mode and button_pressed)
	var edge := Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.85), 1.0 if hot else 0.0)
	var rad := 3.0 if square else size.y / 2.0
	GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8), edge, rad)
	var ic := Gilt.icon(icon_name)
	if ic != null:
		var col := icon_color.lerp(Gilt.GOLD_L, 1.0 if hot else 0.0)
		if disabled:
			col.a *= 0.4
		draw_texture_rect(ic, Rect2(r.get_center() - Vector2(icon_px, icon_px) / 2.0, Vector2(icon_px, icon_px)), false, col)
