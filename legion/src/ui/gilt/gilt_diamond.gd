class_name GiltDiamond
extends Control
## A single gold gradient diamond filling its rect (ornaments, list bullets, pips).
## `filled` false draws the empty pip (dark fill, dim gold edge).

@export var filled := true:
	set(v):
		filled = v
		queue_redraw()


func _init(px: float = 9.0, p_filled: bool = true) -> void:
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	filled = p_filled
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size / 2.0
	if filled:
		GiltDraw.diamond(self, c, size.x, size.y)
	else:
		var dark := Color("2a221a")
		GiltDraw.diamond(self, c, size.x, size.y, 1.0, [dark, dark, dark], Gilt.GOLD_D)
