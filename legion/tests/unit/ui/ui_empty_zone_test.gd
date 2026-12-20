extends "res://tests/helpers/ui_suite.gd"
## An empty board zone draws once and then rests; only a zone that can be picked animates (its glow breathes).

const ZONES := {"board": Vector2(128, 128), "trap": Vector2(128, 85), "power": Vector2(85, 128)}
const IDLE_FRAMES := 6


func _zone(kind: String) -> CardWidget:
	var w: CardWidget = auto_free(CardWidget.new())
	w.auto_hover = false
	w.setup(null, kind)
	w.size = ZONES[kind]
	add_child(w)
	return w


func test_an_idle_empty_zone_does_not_redraw(kind: String, test_parameters := [["board"], ["trap"], ["power"]]) -> void:
	var w := _zone(kind)
	await settle(3)
	var draws := w.face_draws
	await settle(IDLE_FRAMES)
	assert_int(w.face_draws).is_equal(draws)
	assert_bool(w.is_processing()).is_false()


func test_a_zone_that_can_be_picked_animates_until_the_pick_ends() -> void:
	var w := _zone("trap")
	await settle(2)
	w.set_marks(true, false)
	await settle(3)
	assert_bool(w.is_processing()).is_equal(not UIStyle.reduce_motion)
	w.set_marks(false, false)
	await settle(2)
	assert_bool(w.is_processing()).is_false()
