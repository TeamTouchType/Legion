class_name ToastLabel
extends Label
## The short message over the board or the map: a dark plate with a thin gold line and a small pointer toward the card it
## is about. While shown with an `anchor` it asks `follow` every frame to place it again, so it keeps up with the card.

## The pointer's length (px) and the fade-in (s).
const POINTER := 7.0
const FADE := 0.12

## {"uid", "at"} of the card the toast is about, or {}.
var anchor: Dictionary = {}
## 1: pointing down (the toast is above its card), -1: pointing up, 0: no pointer.
var pointer: int = 0
## Pointer position along the toast (local x).
var pointer_x: float = 0.0
## Places the toast again.
var follow: Callable


func _process(_d: float) -> void:
	if visible and not anchor.is_empty() and follow.is_valid():
		follow.call()


func _draw() -> void:
	if pointer == 0:
		return
	var y := size.y if pointer == 1 else 0.0
	var tip := Vector2(pointer_x, y + POINTER * pointer)
	var base := y - 1.5 * pointer             # over the plate's border, so the pointer joins it
	var pts := PackedVector2Array([Vector2(pointer_x - 7.0, base), Vector2(pointer_x + 7.0, base), tip])
	draw_colored_polygon(pts, Color(0.06, 0.05, 0.045, 0.94))
	draw_polyline(PackedVector2Array([pts[0], tip, pts[1]]), Color(UIStyle.GOLD, 0.7), 1.0, true)
