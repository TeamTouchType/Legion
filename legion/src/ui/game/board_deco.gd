class_name BoardDeco
extends Control
## Table decoration: the active player's underglow (the Gilt field draws no centre line).

## Y of the dividing line between the sides.
var mid_y: float = 0.0
## Left edge of the deco.
var x0: float = 0.0
## Right edge of the deco.
var x1: float = 0.0
## Side whose edge glows (-1 none).
var glow_side: int = -1
## Top edge of the field.
var top_edge: float = 0.0
## Bottom edge of the field.
var bottom_edge: float = 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	# UI redesign (owner, 5 Dec 2026, field.png): the open table has no centre line or side band; the zones
	# alone draw the field. Only the active side's soft underglow is kept (off by default, glow_side -1).
	if glow_side >= 0:
		var y := top_edge if glow_side == 0 else bottom_edge
		var dir := -1.0 if glow_side == 0 else 1.0
		var gc := Color(Gilt.GOLD, 0.0)
		var gs := Color(Gilt.GOLD, 0.16)
		draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x1, y), Vector2(x1, y + dir * 22.0), Vector2(x0, y + dir * 22.0)]), PackedColorArray([gs, gs, gc, gc]))
