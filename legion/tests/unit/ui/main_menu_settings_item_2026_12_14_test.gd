extends GdUnitTestSuite
## Owner, 14 Dec 2026, #11, as changed on 18 Dec 2026, #1 (main_menu_burger_2026_12_18_test.gd: the front page has its
## burger again, with Settings and Quit in it): the pages keep their menu button, and Settings opens as a centred section
## with Credits at its foot; Esc closes it. Uses its own saves directory and never presses anything that writes a
## settings file or quits.

const SAVES := "user://test_saves_menu_settings_1214"

var _saved_dir := ""


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	_wipe()


func after_test() -> void:
	_wipe()
	SeriesStore.DIR = _saved_dir


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])
	CampaignRun.delete_save()


func _menu() -> MainMenu:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	var mm := MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	return mm


func test_the_pages_keep_their_menu_button() -> void:
	var mm := _menu()
	mm.open_page("play")
	assert_bool(mm.page_view.cog.is_visible_in_tree()).is_true()
	mm.toggle_cog_menu(mm.page_view.cog)
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).is_equal(["settings", "main_menu", "quit"])
	mm.toggle_cog_menu(mm.page_view.cog)


func test_settings_opens_the_centred_settings_section_with_credits_and_esc_closes_it() -> void:
	# Arrange
	var mm := _menu()
	# Act 1: Settings
	mm.pick("settings")
	# Assert 1: the same section the menu opened, centred over the dimmed menu
	assert_str(UiProbe.menu_leaf(mm)).is_equal("settings")
	assert_object(mm.find_child("SettingsForm", true, false)).is_not_null()
	assert_bool(mm._scrim.visible).is_true()
	assert_str(mm.page).is_equal("")
	# Act 2: Credits at its foot
	var credits := mm.find_child(MenuCog.CREDITS_BUTTON, true, false) as GiltButton
	assert_object(credits).is_not_null()
	credits.pressed.emit()
	assert_str(UiProbe.menu_leaf(mm)).is_equal("credits")
	# Act 3: Esc twice: back to Settings, then the menu clear
	mm.step_back()
	assert_str(UiProbe.menu_leaf(mm)).is_equal("settings")
	mm.step_back()
	assert_str(UiProbe.menu_leaf(mm)).is_equal("")
	assert_int(UiProbe.menu_center(mm).get_child_count()).is_equal(0)
