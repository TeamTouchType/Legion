extends GdUnitTestSuite
## A smooth scroll glides to the exact place asked for at every frame rate, its "more below" shadow goes there, and it
## does no work per frame once it rests.

const FPS := [30.0, 60.0, 120.0, 144.0, 240.0]
const VIEW := Vector2(300, 400)
const CONTENT_H := 3000.0

var _rm: bool


func before_test() -> void:
	_rm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.reduce_motion = _rm


func _content() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(100, CONTENT_H)
	return c


func _scroll() -> SmoothScroll:
	var sc: SmoothScroll = auto_free(SmoothScroll.new())
	sc.size = VIEW
	sc.add_child(_content())
	add_child(sc)
	return sc


## Runs `sc` for `secs` at `fps`, without the engine's own frames.
func _run(sc: SmoothScroll, fps: float, secs: float = 3.0) -> void:
	for i in int(secs * fps):
		sc._process(1.0 / fps)


func test_a_glide_ends_on_its_target_at_every_frame_rate() -> void:
	for fps in FPS:
		# Arrange
		var sc := _scroll()
		await await_idle_frame()
		sc.set_process(false)
		var bottom := int(CONTENT_H - VIEW.y)
		# Act
		sc.scroll_to(CONTENT_H)
		_run(sc, fps)
		# Assert
		assert_int(sc.scroll_vertical).override_failure_message("%d fps rests at %d of %d" % [fps, sc.scroll_vertical, bottom]).is_equal(bottom)


func test_a_glide_back_up_ends_at_the_top() -> void:
	var sc := _scroll()
	await await_idle_frame()
	sc.set_process(false)
	sc.scroll_vertical = 2000
	sc.scroll_to(0.0)
	_run(sc, 240.0)
	assert_int(sc.scroll_vertical).is_equal(0)


func test_the_shadow_of_more_below_goes_at_the_end() -> void:
	# Arrange
	var area: ScrollArea = auto_free(ScrollArea.new())
	area.size = VIEW
	area.set_content(_content())
	add_child(area)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(area._bot.shown).is_true()
	area.scroll.set_process(false)
	# Act: a 240 Hz display
	area.scroll.scroll_to(CONTENT_H)
	_run(area.scroll, 240.0)
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	assert_bool(area._bot.shown).is_false()


func test_the_scroll_bar_takes_over_from_a_glide() -> void:
	var sc := _scroll()
	await await_idle_frame()
	sc.set_process(false)
	sc.scroll_to(1500.0)
	_run(sc, 60.0, 0.1)
	sc.scroll_vertical = 40   # dragged
	_run(sc, 60.0)
	assert_int(sc.scroll_vertical).is_equal(40)


func test_a_resting_scroll_does_no_work_per_frame() -> void:
	var sc := _scroll()
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(sc.is_processing()).is_false()
	# It wakes for a new target and for a drag, and rests again.
	sc.scroll_to(200.0)
	assert_bool(sc.is_processing()).is_true()
	await get_tree().create_timer(1.2).timeout
	assert_int(sc.scroll_vertical).is_equal(200)
	assert_bool(sc.is_processing()).is_false()
