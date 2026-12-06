extends GdUnitTestSuite
## Final L-batch review (design/review-final-2026-11-05.md) and the Gilt redesign (5 Dec 2026): every
## Options section opens at its design rect (settings.png / customisation.png), all one width, so
## switching between them never shifts the panel sideways; the Credits scroll fills its panel.


func test_every_options_leaf_opens_at_its_design_rect() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	for t in MainMenu.OPTIONS_LEAVES:
		var p: MenuLeaf = auto_free(mm._leaf_panel(t))
		var want: Rect2 = MainMenu.LEAF_RECTS[t]
		assert_float(p.panel_size.x).override_failure_message(t).is_equal(MainMenu.OPTIONS_PANEL_W)
		assert_float(p.panel_pos.x).override_failure_message(t).is_equal(want.position.x)
		# Customisation fits its table rows (never taller than the design).
		assert_float(p.panel_size.y).override_failure_message(t).is_less_equal(want.size.y)
	var s: MenuLeaf = auto_free(mm._leaf_panel("settings"))
	assert_vector(s.panel_size).is_equal(Vector2(920, 680))
	assert_vector(s.panel_pos).is_equal(Vector2(620, 160))


func test_credits_scroll_fills_the_panel() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var p: Control = auto_free(mm._leaf_panel("credits"))
	var sa := p.find_child("Credits", true, false) as Control
	assert_object(sa).is_not_null()
	assert_int(sa.size_flags_vertical).is_equal(Control.SIZE_EXPAND_FILL)
