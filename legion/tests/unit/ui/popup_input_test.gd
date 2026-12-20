extends GdUnitTestSuite
## What popups do with the mouse and the keys: the wheel beside one never closes it, one that is closing takes no second
## click, Up in a menu starts at its last row, and reduced motion opens a dialog without growing it.

var _rm: bool


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm


func _host() -> Control:
	var h: Control = auto_free(Control.new())
	h.size = Vector2(1600, 1000)
	add_child(h)
	return h


## A press of `button` at the host's corner, outside every popup's panel.
func _press(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.position = Vector2(4, 4)
	e.global_position = e.position
	return e


func _wheel(c: Control) -> void:
	for b: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		c._gui_input(_press(b))
		var up := _press(b)
		up.pressed = false
		c._gui_input(up)


func test_the_wheel_outside_does_not_close_a_modal_but_a_click_does() -> void:
	var m := GiltModal.new("", "Deck", Vector2(400, 300))
	m.scrim_closes = true
	m.open(_host())
	_wheel(m)
	assert_bool(m.is_closing()).is_false()
	m._gui_input(_press(MOUSE_BUTTON_LEFT))
	assert_bool(m.is_closing()).is_true()


func test_the_wheel_outside_does_not_close_a_question_but_a_click_does() -> void:
	var d := ConfirmDialog.open(_host(), "Leave?", "", "Leave", func(): pass)
	_wheel(d)
	assert_bool(d.is_queued_for_deletion()).is_false()
	d._gui_input(_press(MOUSE_BUTTON_LEFT))
	assert_bool(d.is_queued_for_deletion()).is_true()


func test_the_wheel_outside_does_not_close_a_menu_but_a_click_does() -> void:
	var dd := GiltDropdown.new([["Settings", "settings", "settings"]]).open_at(_host(), Rect2(800, 300, 40, 40))
	_wheel(dd)
	assert_bool(dd.is_open()).is_true()
	dd._gui_input(_press(MOUSE_BUTTON_RIGHT))
	assert_bool(dd.is_open()).is_false()


func test_the_wheel_does_not_close_the_gem_purchase_screen() -> void:
	UIStyle.reduce_motion = true
	var o := GemPurchaseOverlay.open(_host(), 100, 0, 100)
	await get_tree().create_timer(GemPurchaseOverlay.GUARD_S + 0.1).timeout
	_wheel(o)
	assert_bool(o.closing).is_false()


func test_a_closing_modal_takes_no_second_click() -> void:
	# Arrange: a modal whose footer button saves and closes
	var vp: SubViewport = auto_free(SubViewport.new())
	vp.size = Vector2i(1600, 1000)
	add_child(vp)
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	vp.add_child(host)
	var m := GiltModal.new("", "Profile", Vector2(400, 300))
	var b := GiltButton.new("Save", "primary")
	m.footer.add_child(b)
	var saved := [0]
	b.pressed.connect(func(): saved[0] += 1; m.close())
	m.open(host)
	await await_idle_frame()
	await await_idle_frame()
	# Act: a double click, both halves inside the fade
	for i in 2:
		for down in [true, false]:
			var e := _press(MOUSE_BUTTON_LEFT)
			e.pressed = down
			e.position = b.get_global_rect().get_center()
			e.global_position = e.position
			vp.push_input(e, true)
	# Assert
	assert_int(saved[0]).is_equal(1)


func test_up_in_a_menu_with_nothing_chosen_starts_at_the_last_row() -> void:
	var dd := GiltDropdown.new([["A", "a", "x"], ["B", "b", "x"], ["C", "c", "x"], ["D", "d", "x"]]).open_at(_host(), Rect2(800, 300, 40, 40))
	var up := InputEventAction.new()
	up.action = &"ui_up"
	up.pressed = true
	dd._input(up)
	assert_bool(dd.rows[3].has_focus()).is_true()
	dd._input(up)
	assert_bool(dd.rows[2].has_focus()).is_true()


func test_down_in_a_menu_starts_at_the_first_row_and_skips_plain_lines() -> void:
	var dd := GiltDropdown.new([["Seed", "seed", "", "plain"], ["B", "b", "x"], ["C", "c", "x"]]).open_at(_host(), Rect2(800, 300, 40, 40))
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	dd._input(down)
	assert_bool(dd.rows[1].has_focus()).is_true()


func test_reduced_motion_opens_a_modal_without_growing_it() -> void:
	UIStyle.reduce_motion = true
	var m := GiltModal.new("", "Deck", Vector2(400, 300))
	m.open(_host())
	assert_vector(m.panel.scale).is_equal(Vector2.ONE)
	assert_float(m.modulate.a).is_less(1.0)   # the fade stays


func test_a_seat_taken_while_lit_loses_its_light() -> void:
	# Arrange: the host's pointer is on the open seat
	var seat: GiltSeat = auto_free(GiltSeat.new("Open Seat", "", null, "user-plus", true))
	add_child(seat)
	seat.clickable = true
	seat.mouse_entered.emit()
	await get_tree().create_timer(0.25).timeout
	assert_float(seat.hover_k).is_equal_approx(1.0, 0.001)
	# Act: a friend sits down, then the pointer leaves
	seat.clickable = false
	seat.mouse_exited.emit()
	await get_tree().create_timer(0.3).timeout
	# Assert
	assert_float(seat.hover_k).is_equal(0.0)


func test_statistics_refreshed_while_counting_stop_the_count() -> void:
	var facts := [{"label": "Duels played", "value": "66", "detail": ""}, {"label": "Units summoned", "value": "812", "detail": ""}]
	var d: StatsDialog = auto_free(StatsDialog.make(facts))
	add_child(d)
	var count := d.count_up()
	assert_bool(count.is_valid()).is_true()
	d._fill(facts)
	assert_bool(count.is_valid()).is_false()


func test_the_wheel_does_not_close_the_table_preview() -> void:
	var pv := TablePreview.new().open(_host())
	_wheel(pv)
	assert_bool(pv.is_queued_for_deletion()).is_false()
	pv._gui_input(_press(MOUSE_BUTTON_LEFT))
	assert_bool(pv.is_queued_for_deletion()).is_true()
