class_name GiltMedallion
extends Control
## The series medallion (deck select / rewards): a dark disc with a gold ring, "BEST OF" in italic and the
## series length in large Cinzel; small diamonds left and right on the ring (the "best of" frame) and,
## below, one pip per win needed.

var best_of := 3
var px := 136.0
var side_diamonds := true


func _init(p_best_of: int = 3, p_px: float = 136.0, p_side: bool = true) -> void:
	best_of = p_best_of
	px = p_px
	side_diamonds = p_side
	custom_minimum_size = Vector2(px + 20.0, px + 4.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Vector2(size.x / 2.0, px / 2.0 + 2.0)
	var r := px / 2.0
	for i in 4:
		draw_circle(c, r + 2.0 + i * 3.0, Color(0, 0, 0, 0.12))
	draw_circle(c, r, Color("0d0b0a"))
	draw_arc(c, r - 0.75, 0, TAU, 96, Color(Gilt.GOLD, 0.85), 1.5, true)
	draw_arc(c, r - 8.0, 0, TAU, 96, Color(Gilt.GOLD, 0.18), 1.0, true)
	if side_diamonds:
		GiltDraw.diamond(self, c + Vector2(-r - 1.0, 0), 9.0)
		GiltDraw.diamond(self, c + Vector2(r + 1.0, 0), 9.0)
		GiltDraw.diamond(self, c + Vector2(0, r + 1.0), 8.0)
	var lf := Gilt.label_font(4.0)
	draw_string(lf, Vector2(c.x - 60, c.y - r * 0.38), "BEST OF", HORIZONTAL_ALIGNMENT_CENTER, 120 + 4, 12, Gilt.MUTED)
	var hf := Gilt.heading_font(0.0, 700)
	var fs := int(px * 0.4)
	var s := str(best_of)
	var a := hf.get_ascent(fs)
	draw_string(hf, Vector2(c.x - 60, c.y + a * 0.62), s, HORIZONTAL_ALIGNMENT_CENTER, 120, fs, Gilt.IVORY)
