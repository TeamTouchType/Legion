class_name GiltTab
extends GiltPress
## A top-bar tab (COLLECTION · DECKS): Cinzel 16 with 4 px tracking, muted when idle, pale gold when
## active with a small diamond centred under it.

var text := ""
var active := false:
	set(v):
		active = v
		queue_redraw()


func _init(p_text: String = "", p_active: bool = false) -> void:
	super()
	text = p_text.to_upper()
	active = p_active
	var f := Gilt.heading_font(4.0)
	custom_minimum_size = Vector2(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, 40)


func _draw() -> void:
	var f := Gilt.heading_font(4.0)
	var col := Gilt.GOLD_L if active else Gilt.MUTED.lerp(Gilt.PARCH, hover_k)
	var asc := f.get_ascent(16)
	var y := (size.y - (asc + f.get_descent(16))) / 2.0 + asc - 3.0
	GiltDraw.text(self, f, Vector2(0, y), text, 16, col, 0.6 if active else 0.0)
	if active:
		GiltDraw.diamond(self, Vector2(size.x / 2.0 - 2.5, size.y - 3.0), 6.0)
