extends GdUnitTestSuite
## The deck builder's message at the bottom goes by itself, under Reduced motion too.

const FastWait := preload("res://tests/helpers/fast_wait.gd")

var _motion := false


func before_test() -> void:
	_motion = UIStyle.reduce_motion


func after_test() -> void:
	UIStyle.reduce_motion = _motion


func _says(calm: bool) -> Control:
	UIStyle.reduce_motion = calm
	var db: DeckBuilder = auto_free(DeckBuilder.new())
	db.size = Vector2(1600, 1000)
	add_child(db)
	db._say("All 3 copies you own are in the deck.")
	var toast := db.find_child("Toast", false, false) as Control
	assert_bool(toast.visible and toast.modulate.a == 1.0).is_true()
	return toast


func test_the_message_goes_under_reduced_motion() -> void:
	var toast := _says(true)
	await FastWait.settle(3.5)
	assert_bool(toast.visible).is_true()
	await FastWait.settle(1.5)
	assert_bool(toast.visible).is_false()


func test_the_message_fades_away_with_motion() -> void:
	var toast := _says(false)
	await FastWait.settle(3.5)
	assert_float(toast.modulate.a).is_equal(1.0)
	await FastWait.settle(1.8)
	assert_bool(toast.visible and toast.modulate.a > 0.0).is_false()
