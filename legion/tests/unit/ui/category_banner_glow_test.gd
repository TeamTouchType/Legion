extends GdUnitTestSuite
## B31 (owner, 7 Dec 2026, second list): a Draft a card category banner's hover (and keyboard focus) gives it a
## glow in its category's colour, eased in and out; at rest it has none. The chosen banner glows stronger.
## Story: design/ui-feedback-2026-12-07b.md B31.


func before_test() -> void:
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false


func _banner(key: String) -> CategoryBanner:
	var b: CategoryBanner = auto_free(CategoryBanner.new(key, key.capitalize(), 3))
	add_child(b)
	return b


func test_b31_no_glow_at_rest() -> void:
	var b := _banner("spell")
	assert_float(b.glow_color().a).is_equal(0.0)


func test_b31_hover_glows_in_the_category_colour_and_leaving_clears_it() -> void:
	for key in ["unit", "spell", "trap", "power", "extra"]:
		# Arrange
		var b := _banner(key)
		var tint: Color = CategoryBanner.TINT[key]
		# Act
		b.mouse_entered.emit()
		# Assert
		var g := b.glow_color()
		assert_float(g.a).is_equal_approx(CategoryBanner.GLOW_A, 0.001)
		assert_bool(Color(g, 1.0).is_equal_approx(Color(tint, 1.0))).is_true()
		b.mouse_exited.emit()
		assert_float(b.glow_color().a).is_equal(0.0)


func test_b31_keyboard_focus_glows_as_the_hover_does() -> void:
	var b := _banner("trap")
	b.grab_focus()
	assert_float(b.hover_amount()).is_equal(1.0)
	assert_float(b.glow_color().a).is_greater(0.0)
	b.release_focus()
	assert_float(b.glow_color().a).is_equal(0.0)


func test_b31_the_chosen_banner_glows_stronger_than_a_hovered_one() -> void:
	var b := _banner("power")
	b.mouse_entered.emit()
	var hovered := b.glow_color().a
	b.selected = true
	assert_float(b.glow_color().a).is_greater(hovered)


func test_b31_a_disabled_banner_takes_no_hover() -> void:
	var b := _banner("unit")
	b.enabled = false
	b.mouse_entered.emit()
	assert_float(b.hover_amount()).is_equal(0.0)
	assert_float(b.glow_color().a).is_equal(0.0)


func test_b31_the_glow_eases_in_over_time_with_motion_on() -> void:
	# Arrange: motion on; the glow is not there at once.
	UIStyle.reduce_motion = false
	var b := _banner("spell")
	# Act
	b.mouse_entered.emit()
	# Assert: not at once; full once the ease is over, then eased out again.
	assert_float(b.hover_amount()).is_less(1.0)
	await b._tw.finished
	assert_float(b.hover_amount()).is_equal_approx(1.0, 0.001)
	b.mouse_exited.emit()
	assert_float(b.hover_amount()).is_greater(0.0)
	await b._tw.finished
	assert_float(b.hover_amount()).is_equal_approx(0.0, 0.001)
