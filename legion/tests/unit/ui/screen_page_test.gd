extends GdUnitTestSuite
## ScreenPage: Back and Esc leave a page once, Esc belongs to whatever is open over the page first, and the page's own
## tweens end with it.


class Page extends ScreenPage:
	## Something inside the page that Esc closes before it means Back.
	var editing := false

	func step_back() -> bool:
		var was := editing
		editing = false
		return was


func _page() -> Page:
	var p: Page = auto_free(Page.new())
	p.size = Vector2(1600, 1000)
	add_child(p)
	p.add_top_bar("Main menu", "Cards")
	return p


func _esc(p: Page) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	p._input(e)


func test_back_and_esc_leave_the_page_once() -> void:
	var p := _page()
	var left := [0]
	p.closed.connect(func(): left[0] += 1)
	p.header.back_pressed.emit()
	_esc(p)
	p.back()
	assert_int(left[0]).is_equal(1)
	assert_bool(p.is_leaving()).is_true()


func test_esc_steps_back_inside_the_page_first() -> void:
	var p := _page()
	p.editing = true
	_esc(p)
	assert_bool(p.is_leaving()).is_false()
	_esc(p)
	assert_bool(p.is_leaving()).is_true()


func test_the_menu_and_its_sections_take_esc_before_the_page() -> void:
	var p := _page()
	assert_bool(p.popup_open()).is_false()
	p.header.cog.toggle_menu()
	assert_bool(p.popup_open()).is_true()
	_esc(p)
	assert_bool(p.is_leaving()).is_false()
	p.header.cog.dropdown.close()
	assert_bool(p.popup_open()).is_false()
	p.header.cog.open_section("settings")
	assert_bool(p.popup_open()).is_true()
	p.header.cog.section.close()


func test_a_modal_and_a_question_take_esc_before_the_page() -> void:
	var p := _page()
	var m := GiltModal.new("", "Deck", Vector2(400, 300)).open(p)
	assert_bool(p.popup_open()).is_true()
	m.close()
	assert_bool(p.popup_open()).is_false()
	var d := ConfirmDialog.open(p, "Leave?", "", "Leave", func(): pass)
	assert_bool(p.popup_open()).is_true()
	d.close(false)
	await await_idle_frame()
	assert_bool(p.popup_open()).is_false()


func test_leaving_stops_the_pages_own_tweens() -> void:
	var p := _page()
	var n: Control = auto_free(Control.new())
	var tw := p.own_tween()
	tw.tween_property(n, "modulate:a", 0.0, 5.0)
	p.leave()
	assert_bool(tw.is_valid()).is_false()
