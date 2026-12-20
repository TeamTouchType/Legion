extends GdUnitTestSuite
## Final L-batch review (design/review-final-2026-11-05.md) and the Gilt redesign (5 Dec 2026): every
## Options section opens at its design rect (settings.png / customisation.png), all one width, so
## switching between them never shifts the panel sideways; the Credits scroll fills its panel.


func test_every_options_leaf_opens_at_its_design_rect() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	for t in ["settings", "customisation", "credits"]:
		var p: MenuLeaf = auto_free(UiProbe.leaf_panel(mm, t))
		var want: Rect2 = MenuLeaf.PANELS[t][1]
		assert_float(p.panel_size.x).override_failure_message(t).is_equal(920.0)
		assert_float(p.panel_pos.x).override_failure_message(t).is_equal(want.position.x)
		# Customisation fits its table rows (never taller than the design).
		assert_float(p.panel_size.y).override_failure_message(t).is_less_equal(want.size.y)
	var s: MenuLeaf = auto_free(UiProbe.leaf_panel(mm, "settings"))
	# Settings fits its rows (design review 1 m10, 9 Dec 2026, batch 4): the design's width, centred on the design
	# rect's middle, never taller than it.
	assert_float(s.panel_size.x).is_equal(920.0)
	assert_float(s.panel_pos.x).is_equal(620.0)
	assert_float(s.panel_size.y).is_less_equal(680.0)
	# Owner, 10 Dec 2026 (b) #21: Settings is centred on the screen it opens over (MenuLeaf.centre), so its middle
	# is the 1600x1000 frame's middle (was the design rect's middle, 160 + 680 / 2 = 500: the same height).
	assert_bool(s.centred).is_true()
	assert_float(s.panel.position.y + s.panel_size.y * 0.5).is_equal_approx(500.0, 1.0)


func test_credits_scroll_fills_the_panel() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var p: Control = auto_free(UiProbe.leaf_panel(mm, "credits"))
	var sa := p.find_child("Credits", true, false) as Control
	assert_object(sa).is_not_null()
	assert_int(sa.size_flags_vertical).is_equal(Control.SIZE_EXPAND_FILL)
