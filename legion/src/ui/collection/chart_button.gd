class_name ChartButton
extends GiltRoundButton
## The composition button of a deck: a round Gilt button drawing a small bar chart, lit while
## the composition shows.


func _init() -> void:
	super("", 30.0, 14.0)
	toggle_mode = true


func _draw() -> void:
	super()
	var hot := is_lit() or button_pressed
	var col := Gilt.GOLD.lerp(Gilt.GOLD_L, 1.0 if hot else 0.0)
	var c := size / 2.0
	var base := c.y + 6.0
	for b in [[-5.0, 6.0], [0.0, 11.0], [5.0, 8.0]]:
		draw_rect(Rect2(c.x + float(b[0]) - 1.5, base - float(b[1]), 3.0, float(b[1])), col)
	draw_line(Vector2(c.x - 8.0, base + 0.5), Vector2(c.x + 8.0, base + 0.5), Color(col, 0.7), 1.0)
