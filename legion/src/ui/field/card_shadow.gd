class_name CardShadow
extends Control
## The soft drop shadow under a card on the Gilt field (field.png: board tokens 0 4px 10px #000000b3, hand
## cards 0 8px 18px #000000cc). Added as a child of a CardWidget with `show_behind_parent`, so it draws
## under the face and follows every lift, FX offset, scale and fade of its card. Static: redrawn only when
## the card's size changes. Click-through.

var blur: float = 10.0
var dy: float = 4.0
var col: Color = Color(0, 0, 0, 0.7)
## Corner radius of the card it sits under; < 0 (the default): the card's own (GiltCardFace.radius_for).
var radius: float = -1.0


func _init(p_blur: float = 10.0, p_dy: float = 4.0, p_col: Color = Color(0, 0, 0, 0.7)) -> void:
	name = "CardShadow"
	blur = p_blur
	dy = p_dy
	col = p_col
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Adds a shadow to card widget `w` (once) and returns it.
static func attach(w: CardWidget, p_blur: float, p_dy: float, p_col: Color) -> CardShadow:
	for ch in w.get_children():
		if ch is CardShadow:
			return ch
	var s := CardShadow.new(p_blur, p_dy, p_col)
	w.add_child(s)
	return s


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var w := get_parent() as CardWidget
	var r := w.card_rect() if w != null else Rect2(Vector2.ZERO, size)
	if w != null and w.view.is_empty():
		return
	var rad := radius if radius >= 0.0 else GiltCardFace.radius_for(minf(r.size.x, r.size.y))
	GiltDraw.shadow(self, r.grow(-1.0), col, blur, dy, maxf(0.0, rad - 1.0))
