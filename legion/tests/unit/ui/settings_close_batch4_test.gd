extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "settings bottom close button should be removed". The Settings section (the main
## menu's, and the cog's over any other screen) closes from its head's round close button, as the in-game Settings
## plate does; Defaults stays, alone in the footer, centred.


func test_settings_has_no_footer_close_and_keeps_the_head_close() -> void:
	var leaf: MenuLeaf = auto_free(MenuCog.build_section("settings", SessionOptions.new(), null))
	assert_object(leaf.footer.find_child("Close", false, false)).is_null()
	assert_bool(leaf.close_button.visible).is_true()
	assert_object(leaf.footer.find_child("Defaults", false, false)).is_not_null()


func test_settings_defaults_is_the_lone_centred_footer_button() -> void:
	var leaf: MenuLeaf = auto_free(MenuCog.build_section("settings", SessionOptions.new(), null))
	assert_bool(leaf.footer_centred()).is_true()


func test_the_head_close_still_asks_the_menu_to_close() -> void:
	var leaf: MenuLeaf = auto_free(MenuCog.build_section("settings", SessionOptions.new(), null))
	var asked := [false]
	leaf.close_requested.connect(func(): asked[0] = true)
	leaf.close_button.pressed.emit()
	assert_bool(asked[0]).is_true()


func test_the_main_menus_settings_panel_has_no_footer_close() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var leaf: MenuLeaf = auto_free(mm._leaf_panel("settings"))
	assert_object(leaf.footer.find_child("Close", false, false)).is_null()
	assert_bool(leaf.close_button.visible).is_true()
