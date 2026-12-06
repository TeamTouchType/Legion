class_name OppHandFan
extends Control
## The opponent's hand on the Gilt field (fieldlib `oppHand`): a row of tiny card backs (26 x 36, each
## overlapping the one before by 14 px) with a thin gold line and a soft shadow, right-aligned in the AP
## row of the opponent's plate. The backs are the count (show, don't tell); only a hand larger than
## GameBoardView.OPP_HAND_MAX adds its number beside the fan. Static: redrawn when the count changes.

const BACK := Vector2(26, 36)
const STEP := 12.0
const RADIUS := 2.0

## Cards in the hand (-1 before the first view).
var count: int = -1
## The number shown left of a hand larger than the fan.
var count_label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	count_label = Gilt.eyebrow("", 13, Gilt.PARCH, 1.0)
	count_label.name = "Count"
	count_label.visible = false
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(count_label)


## Shows `n` cards (`have` false: no match, nothing shown).
func set_count(n: int, have: bool = true) -> void:
	visible = have
	if n == count:
		return
	count = n
	var extra := n > GameBoardView.OPP_HAND_MAX
	count_label.visible = extra
	count_label.text = str(n)
	queue_redraw()
	_place_label()


## Width (px) of the fan for `n` backs.
static func fan_width(n: int) -> float:
	var shown := mini(n, GameBoardView.OPP_HAND_MAX)
	return 0.0 if shown <= 0 else BACK.x + STEP * float(shown - 1)


func _place_label() -> void:
	var w := fan_width(count)
	count_label.size = Vector2(40, size.y)
	count_label.position = Vector2(size.x - w - 46.0, 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_label()


func _draw() -> void:
	var shown := mini(maxi(count, 0), GameBoardView.OPP_HAND_MAX)
	if shown <= 0:
		return
	var t := CardBack.texture()
	var x0 := size.x - fan_width(shown)
	var y := (size.y - BACK.y) / 2.0
	for i in shown:
		var r := Rect2(Vector2(x0 + STEP * float(i), y), BACK)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.67), 4.0, 0.0, RADIUS)
		GiltDraw.box(self, r, Color("0f0c0b"), Color.TRANSPARENT, RADIUS)
		if t != null:
			GiltDraw.tex_cover(self, t, r.grow(-1.0), CardBack.style().get("tint", Color.WHITE))
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(0.831, 0.686, 0.416, 0.6), RADIUS)
