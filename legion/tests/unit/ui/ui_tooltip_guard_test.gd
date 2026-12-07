extends GdUnitTestSuite
## O9 follow-up (7 Dec 2026): a tooltip never sits under the pointer, so the first click after a tooltip
## appears always reaches the control under it, on every screen (TooltipGuard + the project's tooltip offset).

const VIEW := Rect2(0, 0, 1600, 1000)

var _old_offset: Variant


func before_test() -> void:
	_old_offset = ProjectSettings.get_setting("display/mouse_cursor/tooltip_position_offset")


func after_test() -> void:
	ProjectSettings.set_setting("display/mouse_cursor/tooltip_position_offset", _old_offset)


func test_project_tooltip_offset_clears_the_themed_shadow() -> void:
	# The Gilt / UIStyle TooltipPanel shadow (10 px) grows the window toward the pointer: the offset must beat it.
	var off: Vector2 = ProjectSettings.get_setting("display/mouse_cursor/tooltip_position_offset")
	var tip := UIStyle.make_theme().get_stylebox("panel", "TooltipPanel") as StyleBoxFlat   # GiltTheme.apply
	var grow := float(tip.shadow_size) if tip != null else 0.0
	assert_float(off.x).is_greater(grow)
	assert_float(off.y).is_greater(grow)


func test_clear_position_leaves_a_window_already_clear_of_the_pointer() -> void:
	assert_vector(Vector2(TooltipGuard.clear_position(Rect2(420, 450, 90, 50), Vector2(400, 430), VIEW))).is_equal(Vector2(420, 450))


func test_clear_position_moves_a_window_off_the_pointer() -> void:
	var p := Vector2(400, 430)
	var at := Vector2(TooltipGuard.clear_position(Rect2(400, 430, 90, 50), p, VIEW))
	assert_bool(Rect2(at, Vector2(90, 50)).grow(1.0).has_point(p)).is_false()


func test_clear_position_flips_at_the_screen_corner() -> void:
	var p := Vector2(1590, 990)
	var at := Vector2(TooltipGuard.clear_position(Rect2(1500, 940, 200, 80), p, VIEW))
	assert_bool(Rect2(at, Vector2(200, 80)).grow(1.0).has_point(p)).is_false()
	assert_bool(VIEW.encloses(Rect2(at, Vector2(200, 80)))).is_true()


## The bug itself, on a plain themed Button (any screen): the pointer rests until the tooltip shows, then
## one click. With Godot's default 10 px offset (the old setting) the guard alone must keep the click.
func test_first_click_after_a_tooltip_reaches_the_button() -> void:
	# Arrange
	ProjectSettings.set_setting("display/mouse_cursor/tooltip_position_offset", Vector2(10, 10))
	TooltipGuard.install()
	var host: Control = auto_free(Control.new())
	host.theme = UIStyle.make_theme()
	host.size = Vector2(1600, 1000)
	add_child(host)
	var b := Button.new()
	b.text = "Press"
	b.tooltip_text = "A tooltip"
	b.position = Vector2(300, 400)
	b.size = Vector2(200, 60)
	host.add_child(b)
	var hits := [0]
	b.pressed.connect(func(): hits[0] += 1)
	await await_idle_frame()
	var pos := b.get_global_rect().get_center()
	_push(pos, 0, false)
	await await_millis(int(ProjectSettings.get_setting("gui/timers/tooltip_delay_sec", 0.5) * 1000.0) + 500)
	# Act
	_push(pos, MOUSE_BUTTON_LEFT, true)
	await await_idle_frame()
	_push(pos, MOUSE_BUTTON_LEFT, false)
	await await_idle_frame()
	# Assert
	assert_int(hits[0]).is_equal(1)


func _push(pos: Vector2, button: int, pressed: bool) -> void:
	var ev: InputEvent
	if button == 0:
		var mm := InputEventMouseMotion.new()
		mm.position = pos
		mm.global_position = pos
		mm.relative = Vector2(2, 0)
		ev = mm
	else:
		var mb := InputEventMouseButton.new()
		mb.position = pos
		mb.global_position = pos
		mb.button_index = button
		mb.pressed = pressed
		ev = mb
	get_viewport().push_input(ev, true)
