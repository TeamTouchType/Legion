class_name SeriesDial
extends GiltMedallion
## The series dial of the Gilt series pages ("THE SERIES" panel of deck-select.png / reward-screen.png):
## a dark disc with a 2 px gold ring shading from pale gold (top) to bronze (bottom), an optional faint
## inner ring, "BEST OF" in Cormorant italic and the series length in large Cinzel. With `orbit` four
## small gold diamonds sit on the ring (top, right, bottom, left), as on the deck choice.
## Built on GiltMedallion (the kit's medallion) with the exact design values; display only.

## The four ring diamonds and the faint inner ring (the deck-choice dial; the rewards dial has neither).
var orbit := true


func _init(p_best_of: int = 3, p_px: float = 150.0, p_orbit: bool = true) -> void:
	super(p_best_of, p_px, false)
	orbit = p_orbit
	name = "SeriesDial"
	custom_minimum_size = Vector2(px + 24.0, px + 24.0) if orbit else Vector2(px, px)


## Resizes the dial to `p_px` (SeriesPanel.make_compact).
func set_px(p_px: float) -> void:
	px = p_px
	custom_minimum_size = Vector2(px + 24.0, px + 24.0) if orbit else Vector2(px, px)
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := px / 2.0
	# Soft drop shadow under the disc.
	for i in 5:
		draw_circle(c + Vector2(0, 3), r + 1.0 + i * 2.5, Color(0, 0, 0, 0.09))
	draw_circle(c, r, Color(0.043, 0.035, 0.031, 0.94))
	# 2 px ring: pale gold at the top shading to bronze at the bottom (border-image 180deg F3DDA4 -> 8A6230).
	var n := 128
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		# sin() of the mid angle runs -1 at the top to +1 at the bottom (y grows downwards).
		var col := Gilt.GOLD_L.lerp(Color("8a6230"), clampf((sin((a0 + a1) / 2.0) + 1.0) / 2.0, 0.0, 1.0))
		draw_arc(c, r - 1.0, a0, a1 + 0.002, 2, col, 2.0, true)
	if orbit:
		draw_arc(c, r - 10.0, 0, TAU, 96, Color(0.788, 0.631, 0.369, 0.25), 1.0, true)
		for d in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
			GiltDraw.diamond(self, c + d * (r + 1.0), 10.0)
	var lf := Gilt.label_font(3.0)
	var lfs := 12 if px >= 120.0 else 10
	var lw := lf.get_string_size("BEST OF", HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
	# "BEST OF" 38 px below the dial's top at 150 px (32 at 132): its glyph top, so add the ascent.
	var ly := c.y - r + px * 0.253 + lf.get_ascent(lfs)
	draw_string(lf, Vector2(c.x - lw / 2.0 + 1.5, ly), "BEST OF", HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Gilt.MUTED)
	var hf := Gilt.heading_font(0.0, 700)
	var fs := int(round(px * 0.347))
	var s := str(best_of)
	var sw := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ny := c.y - r + px * 0.347 + hf.get_ascent(fs) * 0.98
	draw_string(hf, Vector2(c.x - sw / 2.0, ny + 2.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6))
	draw_string(hf, Vector2(c.x - sw / 2.0, ny), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Gilt.GOLD_L)
