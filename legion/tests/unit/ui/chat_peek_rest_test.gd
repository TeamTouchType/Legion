extends GdUnitTestSuite
## The new-message bubble under the Chat button comes to rest in its place at full size, whenever the pointer lands on it.

const PLACE := Vector2(400, 60)

var peek: GameChat.ChatPeek


func before_test() -> void:
	UIStyle.reduce_motion = false
	peek = auto_free(GameChat.ChatPeek.new())
	add_child(peek)
	peek.place(PLACE.x, 700.0, PLACE.y)


func _show() -> void:
	peek.show_entry({"from": "Ben", "text": "Hello"}, "p1", 1, Color.WHITE)


func test_pointing_at_it_while_it_pops_in_shows_it_full_size() -> void:
	_show()
	assert_float(peek.scale.x).is_less(1.0)
	peek.mouse_entered.emit()
	assert_vector(peek.scale).is_equal(Vector2.ONE)
	assert_float(peek.modulate.a).is_equal(1.0)


func test_pointing_at_it_while_it_fades_puts_it_back_in_its_place() -> void:
	_show()
	peek._hold()
	peek.dismiss(false)
	peek._tw.custom_step(0.3)   # most of the way out: it has risen and faded
	assert_float(peek.position.y).is_less(PLACE.y)
	peek.mouse_entered.emit()
	assert_float(peek.position.y).is_equal(PLACE.y)


func test_after_a_caught_fade_it_leaves_from_its_place_again() -> void:
	_show()
	for i in 3:
		peek.dismiss(false)
		peek._tw.custom_step(0.3)
		peek.mouse_entered.emit()
		peek.mouse_exited.emit()
	peek._tw.custom_step(GameChat.PEEK_HOLD + 1.0)
	assert_bool(peek.visible).is_false()
	assert_float(peek.position.y).is_equal(PLACE.y)
