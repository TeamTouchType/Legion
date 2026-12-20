extends GdUnitTestSuite
## Suites do not leave the pointer behind: each one that gives Input mouse events parks it (tests/helpers/test_pointer.gd).
## Otherwise a later suite's screen starts with a card hovered, and passes or fails by the order the suites ran in.

const SourceScan := preload("res://tests/helpers/source_scan.gd")
const TestPointer := preload("res://tests/helpers/test_pointer.gd")


func test_every_suite_that_moves_the_pointer_parks_it() -> void:
	var left := []
	for path in SourceScan.scripts("res://tests"):
		var code: String = SourceScan.code(path)
		var moves: bool = code.contains("TestPointer.move(") or (code.contains("InputEventMouse") and code.contains("parse_input_event"))
		if String(path).ends_with("_test.gd") and moves and not code.contains("TestPointer.park("):
			left.append(path)
	assert_array(left).is_empty()


func test_a_parked_pointer_is_where_a_fresh_run_has_it() -> void:
	TestPointer.move(Vector2(300, 200))
	assert_bool(get_viewport().get_mouse_position().is_zero_approx()).is_false()
	TestPointer.park()
	assert_bool(get_viewport().get_mouse_position().is_zero_approx()).is_true()
