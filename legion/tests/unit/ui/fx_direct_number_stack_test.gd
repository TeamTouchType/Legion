extends GdUnitTestSuite
## Owner (10 Dec 2026): "after you attack direct it doesn't start the next animation until after the damage
## number has gone, we should consider that animation ended as soon as the unit returns to its place, we can
## stack the damage numbers that's fine". The pure rules: where a direct attack ends, and how damage numbers
## on screen together stack.

const FS := 84
const MID := 500.0

var _fast := false
var _reduced := false


func before_test() -> void:
	_fast = UIStyle.fast_anim
	_reduced = UIStyle.reduce_motion
	UIStyle.fast_anim = false
	UIStyle.reduce_motion = false


func after_test() -> void:
	UIStyle.fast_anim = _fast
	UIStyle.reduce_motion = _reduced


func test_direct_attack_ends_when_the_attacker_is_back() -> void:
	assert_float(FxStrike.direct_back_at()).is_equal_approx(
		FxStrike.DIRECT_WIND + FxStrike.DIRECT_LUNGE + FxStrike.DIRECT_HOLD + FxStrike.DIRECT_RETURN, 0.0001)
	UIStyle.reduce_motion = true
	assert_float(FxStrike.direct_back_at()).is_equal(FxStrike.DIRECT_GLOW)


func test_free_slot_is_the_lowest_unused() -> void:
	assert_int(FxStrike.free_slot([])).is_equal(0)
	assert_int(FxStrike.free_slot([0])).is_equal(1)
	assert_int(FxStrike.free_slot([0, 2])).is_equal(1)
	assert_int(FxStrike.free_slot([1])).is_equal(0)


func test_first_number_keeps_its_place() -> void:
	assert_vector(FxStrike.stack_offset(0, FS, 100.0, MID, false)).is_equal(Vector2.ZERO)
	assert_vector(FxStrike.stack_offset(0, FS, 900.0, MID, false)).is_equal(Vector2.ZERO)


func test_top_numbers_stack_downward_by_one_glyph_height() -> void:
	var step := float(FS) * FxStrike.NUMBER_STEP
	assert_vector(FxStrike.stack_offset(1, FS, 100.0, MID, false)).is_equal(Vector2(0.0, step))
	assert_vector(FxStrike.stack_offset(2, FS, 100.0, MID, false)).is_equal(Vector2(0.0, step * 2.0))


func test_bottom_numbers_stack_upward_clear_of_the_rise() -> void:
	# Growing up, the number below drifts up NUMBER_RISE toward the new one: the step clears it.
	var step := float(FS) * FxStrike.NUMBER_STEP + FxStrike.NUMBER_RISE
	assert_vector(FxStrike.stack_offset(1, FS, 900.0, MID, false)).is_equal(Vector2(0.0, -step))
	# Reduced motion: numbers never drift, so one glyph height is enough.
	assert_vector(FxStrike.stack_offset(1, FS, 900.0, MID, true)).is_equal(Vector2(0.0, -float(FS) * FxStrike.NUMBER_STEP))
