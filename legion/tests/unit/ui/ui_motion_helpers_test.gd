extends GdUnitTestSuite
## The motion helpers of UIStyle (fade, count_to, pop), the Toast, the fixed stage, and the nodes that switch their
## per-frame work off.

var _rm: bool


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm


func _control() -> Control:
	var c: Control = auto_free(Control.new())
	c.size = Vector2(100, 40)
	add_child(c)
	return c


func test_count_to_ends_on_the_number_and_a_second_count_replaces_the_first() -> void:
	var c := _control()
	var shown := []
	var show := func(n: int): shown.append(n)
	var first := UIStyle.count_to(c, null, show, 0, 500, 5.0)
	var second := UIStyle.count_to(c, first, show, 0, 120, 0.1)
	assert_bool(first.is_valid()).is_false()
	await second.finished
	assert_int(shown.back()).is_equal(120)


func test_count_to_under_reduced_motion_shows_the_number_at_once() -> void:
	UIStyle.reduce_motion = true
	var shown := []
	assert_object(UIStyle.count_to(_control(), null, func(n: int): shown.append(n), 0, 500, 5.0)).is_null()
	assert_array(shown).is_equal([500])


func test_fade_free_frees_the_node_at_once_under_reduced_motion_and_after_its_fade_otherwise() -> void:
	var c := Control.new()
	add_child(c)
	UIStyle.fade_free(c, 0.05)
	assert_bool(c.is_queued_for_deletion()).is_false()
	await get_tree().create_timer(0.2).timeout
	assert_bool(is_instance_valid(c)).is_false()
	UIStyle.reduce_motion = true
	var d := Control.new()
	add_child(d)
	UIStyle.fade_free(d, 5.0)
	assert_bool(d.is_queued_for_deletion()).is_true()


func test_two_pops_in_a_row_end_at_the_controls_own_size() -> void:
	var c := _control()
	UIStyle.pop(c)
	await get_tree().create_timer(0.08).timeout
	UIStyle.pop(c, 0.96, 0.16)
	await get_tree().create_timer(0.35).timeout
	assert_vector(c.scale).is_equal(Vector2.ONE)


func test_a_repeated_message_stays_its_full_time() -> void:
	var t: Toast = auto_free(Toast.new())
	add_child(t)
	t.fade_in = 0.0
	t.fade_out = 0.02
	t.say("Saved.", 0.3)
	await get_tree().create_timer(0.2).timeout
	t.say("Saved.", 0.3)
	await get_tree().create_timer(0.2).timeout
	assert_bool(t.visible).is_true()
	await get_tree().create_timer(0.3).timeout
	assert_bool(t.visible).is_false()


func test_a_message_goes_under_reduced_motion_too() -> void:
	UIStyle.reduce_motion = true
	var t: Toast = auto_free(Toast.new())
	add_child(t)
	t.say("Saved.", 0.1)
	assert_float(t.modulate.a).is_equal(1.0)
	await get_tree().create_timer(0.25).timeout
	assert_bool(t.visible).is_false()


func test_the_stage_fits_the_shorter_side_and_is_centred() -> void:
	var stage: Control = auto_free(Control.new())
	assert_float(StageLayout.place(stage, Vector2(3200, 1000))).is_equal(1.0)
	assert_vector(stage.position).is_equal(Vector2(800, 0))
	assert_float(StageLayout.fit(Vector2(800, 1000))).is_equal(0.5)
	# Before the first layout the window may have a width and no height.
	assert_float(StageLayout.fit(Vector2(1600, 0))).is_equal(1.0)


func test_finished_dots_and_chosen_tiles_do_no_work_per_frame() -> void:
	var done: WaitPlate.StatusDot = auto_free(WaitPlate.StatusDot.new(true))
	var waiting: WaitPlate.StatusDot = auto_free(WaitPlate.StatusDot.new(false))
	var tile: DeckModePicker.Tile = auto_free(DeckModePicker.Tile.new("Draft", "", "draft"))
	for n in [done, waiting, tile]:
		add_child(n)
	assert_bool(done.is_processing()).is_false()
	assert_bool(waiting.is_processing()).is_true()
	assert_bool(tile.is_processing()).is_false()
	tile.pending = true
	assert_bool(tile.is_processing()).is_true()
