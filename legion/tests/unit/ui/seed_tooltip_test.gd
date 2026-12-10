extends GdUnitTestSuite
## Owner (10 Dec 2026): "there should be a tooltip on the seed/seed icon that says 'seed'": the run's seed line in
## the campaign map's cog menu and in the in-game menu shows "Seed" on hover (and stays a line, not a choice).


func test_the_map_menus_seed_line_says_seed_on_hover() -> void:
	# Arrange
	var dd: GiltDropdown = auto_free(GiltDropdown.new(CampaignMapScreen.menu_items("ABCD1234")))
	# Act
	var row: GiltDropdown.Row = dd.rows.filter(func(r): return r.id == "seed")[0]
	# Assert
	assert_str(row.tooltip_text).is_equal("Seed")
	assert_int(row.mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)   # hoverable for the tooltip
	assert_bool(row.disabled).is_true()                                 # still not a choice
	assert_int(row.focus_mode).is_equal(Control.FOCUS_NONE)


func test_the_in_game_menus_seed_line_says_seed_on_hover() -> void:
	var row := GiltDropdown.Row.new("", "seed", "shuffle", false)
	row.set_tip("Seed")
	auto_free(row)
	assert_str(row.tooltip_text).is_equal("Seed")
	assert_bool(row.disabled).is_true()
	var src := FileAccess.get_file_as_string("res://src/ui/game/game_menu.gd")
	assert_bool(src.contains('seed_row.set_tip("Seed")')).is_true()
