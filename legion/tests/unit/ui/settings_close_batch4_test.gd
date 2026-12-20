extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "settings bottom close button should be removed". The Settings section (the main
## menu's, and the cog's over any other screen) closes from its head's round close button, as the in-game Settings
## plate does; Defaults stays, alone in the footer, centred.


func test_settings_has_no_footer_close_and_keeps_the_head_close() -> void:
	var leaf: MenuLeaf = auto_free(MenuCog.build_section("settings", null))
	assert_object(leaf.footer.find_child("Close", false, false)).is_null()
	assert_bool(leaf.close_button.visible).is_true()
	assert_object(leaf.footer.find_child("Defaults", false, false)).is_not_null()


func test_settings_footer_centres_defaults_and_credits() -> void:
	# Group N (owner, 11 Dec 2026): Credits joined Defaults at the foot; the pair stays centred.
	var leaf: MenuLeaf = auto_free(MenuCog.build_section("settings", null))
	assert_int(leaf.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	assert_array(leaf.footer.get_children().map(func(c): return String(c.name))).is_equal(["Defaults", MenuCog.CREDITS_BUTTON])


func test_the_head_close_still_asks_the_menu_to_close() -> void:
	var leaf: MenuLeaf = auto_free(MenuCog.build_section("settings", null))
	var asked := [false]
	leaf.close_requested.connect(func(): asked[0] = true)
	leaf.close_button.pressed.emit()
	assert_bool(asked[0]).is_true()


func test_the_main_menus_settings_panel_has_no_footer_close() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var leaf: MenuLeaf = auto_free(UiProbe.leaf_panel(mm, "settings"))
	assert_object(leaf.footer.find_child("Close", false, false)).is_null()
	assert_bool(leaf.close_button.visible).is_true()
