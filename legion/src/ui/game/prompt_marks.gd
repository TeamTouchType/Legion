class_name PromptMarks
extends RefCounted
## The small drawn marks between the cards of a response prompt: the chevron from the triggering card down to the answers,
## and the arrow from one Transform form to the other.


## The small gold chevron from the triggering card down to the choice tiles, between two faint gold hairlines. It breathes
## and nudges toward the tiles (still under Reduce motion).
class TrapChevron extends Control:
	const PERIOD_MS := 1500.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("chevron", true)

	func _ready() -> void:
		set_process(not UIStyle.reduce_motion)

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	## 0..1 phase of the breath now (0 under Reduce motion).
	func phase() -> float:
		if UIStyle.reduce_motion:
			return 0.0
		return 0.5 - 0.5 * cos(float(Time.get_ticks_msec()) / PERIOD_MS * TAU)

	func _draw() -> void:
		var t := phase()
		var h := 7.0
		var cx := size.x / 2.0
		var y := size.y / 2.0 - 2.0 + 2.0 * t
		var pts := PackedVector2Array([Vector2(cx - h, y - h * 0.5), Vector2(cx, y + h * 0.5), Vector2(cx + h, y - h * 0.5)])
		var ly := size.y / 2.0 - 1.0
		var gold := Color(Gilt.GOLD, 0.4)
		GiltDraw.hline(self, Vector2(size.x * 0.12, ly), Vector2(cx - 16.0, ly), Color(gold, 0.0), gold)
		GiltDraw.hline(self, Vector2(cx + 16.0, ly), Vector2(size.x * 0.88, ly), gold, Color(gold, 0.0))
		# A soft gold glow under the line, then the line itself.
		draw_polyline(pts, Color(Gilt.GOLD, 0.16 + 0.14 * t), 6.0, true)
		draw_polyline(pts, Color(Gilt.GOLD_HI, 0.7 + 0.3 * t), 2.0, true)


## The arrow from a Transform prompt's present form to the next, in the top strip's one row of cards.
class FormArrow extends Control:
	## Height of the cards beside it (the arrow sits on their middle, above the captions).
	var card_h := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var col := TransformGlyph.COLOR
		var y := card_h / 2.0 if card_h > 0.0 else size.y * 0.38
		var x0 := 2.0
		var x1 := size.x - 2.0
		draw_line(Vector2(x0, y), Vector2(x1 - 6.0, y), col, 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x1, y), Vector2(x1 - 9.0, y - 6.0), Vector2(x1 - 9.0, y + 6.0)]), col)
