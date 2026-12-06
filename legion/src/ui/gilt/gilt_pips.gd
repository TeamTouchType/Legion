class_name GiltPips
extends Control
## A row of diamond pips, `filled` of `count` lit (giltlib `pips`): series scores, copies in a deck,
## reward costs. Show, don't tell: the pips replace "2/3" text.

var count := 3:
	set(v):
		count = v
		_resize()
var filled := 0:
	set(v):
		filled = v
		queue_redraw()
var pip_px := 11.0:
	set(v):
		pip_px = v
		_resize()
var gap := 6.0:
	set(v):
		gap = v
		_resize()


func _init(p_count: int = 3, p_filled: int = 0, p_px: float = 11.0, p_gap: float = 6.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	count = p_count
	filled = p_filled
	pip_px = p_px
	gap = p_gap


func _resize() -> void:
	custom_minimum_size = Vector2(maxf(0.0, count * pip_px + maxf(0, count - 1) * gap), pip_px)
	queue_redraw()


func _draw() -> void:
	var y := size.y / 2.0
	var dark := Color("2a221a")
	for i in count:
		var c := Vector2(pip_px / 2.0 + i * (pip_px + gap), y)
		if i < filled:
			GiltDraw.diamond(self, c, pip_px)
		else:
			GiltDraw.diamond(self, c, pip_px, pip_px, 1.0, [dark, dark, dark], Gilt.GOLD_D)
