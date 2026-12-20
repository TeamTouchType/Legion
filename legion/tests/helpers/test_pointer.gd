extends RefCounted
## The pointer belongs to the whole test run: without a display it stays where the last mouse event given to Input left it,
## and a screen built by a later suite finds it over one of its cards. A suite that gives Input mouse events parks it in
## after_test. (An event pushed into a viewport does not move it.)
## Use with `const TestPointer := preload("res://tests/helpers/test_pointer.gd")`.


## Moves the pointer to `at`, in window pixels.
static func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Puts the pointer where a fresh run has it: the window's top-left corner.
static func park() -> void:
	move(Vector2.ZERO)
