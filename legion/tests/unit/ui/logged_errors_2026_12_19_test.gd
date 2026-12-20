extends "res://tests/helpers/ui_suite.gd"
## Engine errors the suites used to print without failing (the runner now counts them): each of these paths logs none.

const _GAP := 4.0


## A host with `n` items laid out in a row, ready for CardReveal.
func _row_host(n: int) -> Array:
	var host := host_control()
	var box := HBoxContainer.new()
	host.add_child(box)
	var items: Array = []
	for i in n:
		var c := Control.new()
		c.custom_minimum_size = Vector2(60, 80)
		box.add_child(c)
		items.append(c)
	return [host, items]


func test_two_reveals_started_in_one_frame_connect_their_start_once() -> void:
	# Arrange
	UIStyle.reduce_motion = false
	var made := _row_host(5)
	await settle(2)
	var watch := ErrorWatch.begin()
	# Act: a second play replaces the first before the frames pass.
	CardReveal.play(made[0], made[1], Vector2.INF, false)
	CardReveal.play(made[0], made[1], Vector2.INF, false)
	await settle(4)
	CardReveal.cancel(made[0])
	# Assert
	assert_array(watch.end()).is_empty()


func test_a_pulse_made_for_a_button_in_warning_turns_its_warning_off_quietly() -> void:
	# Arrange: no gold tint was ever remembered.
	var pulse := FieldButton.LinePulse.new()
	add_child(pulse)
	auto_free(pulse)
	var watch := ErrorWatch.begin()
	# Act
	pulse.set_warn(false)
	# Assert
	assert_array(watch.end()).is_empty()
