extends GdUnitTestSuite
## Owner, 14 Dec 2026, #11: "On the main menu remove the burger menu top left, and add settings to the list of main
## options above quit". The front page has no menu (burger) button; its list reads Continue, Play, Collection,
## Settings, Quit; Settings opens the same centred Settings section the menu did (Credits at its foot), Esc closes it;
## Quit is still the last item. The pages below keep their menu button. Uses its own saves directory and never
## presses anything that writes a settings file or quits.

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


func _item(mm: MainMenu, label: String) -> MenuItem:
	for it in mm.menu_items():
		if it.label_text == label:
			return it
	return null


func test_root_items_put_settings_just_above_quit() -> void:
	var labels := MainMenu.ROOT_ITEMS.map(func(it): return String(it[0]))
	assert_array(labels).is_equal(["Continue", "Play", "Collection", "Settings", "Quit"])
	var targets := MainMenu.ROOT_ITEMS.map(func(it): return String(it[1]))
	assert_str(String(targets[3])).is_equal("settings")
	assert_str(String(targets[4])).is_equal("quit")


func test_the_front_page_list_shows_settings_above_quit() -> void:
	# Act
	var mm := _menu()
	var labels := mm.menu_items().map(func(it): return it.label_text)
	# Assert: Settings second to last, Quit last (whatever comes first: Tutorial, Continue)
	assert_int(labels.size()).is_greater_equal(4)
	assert_str(String(labels[labels.size() - 2])).is_equal("Settings")
	assert_str(String(labels[labels.size() - 1])).is_equal("Quit")


func test_the_front_page_has_no_menu_button() -> void:
	# Act
	var mm := _menu()
	# Assert: no visible menu (burger) button anywhere on the front page's top bar
	var shown := mm.top_bar.find_children("*", "", true, false).filter(func(c): return c is MenuCog and (c as Control).is_visible_in_tree())
	assert_int(shown.size()).is_equal(0)
	# The gems stay, still opening the shop.
	var gems := mm.top_bar.find_child("Gems", true, false) as Control
	assert_bool(gems.is_visible_in_tree()).is_true()


func test_the_pages_keep_their_menu_button() -> void:
	var mm := _menu()
	mm.open_page("play")
	assert_bool(mm.page_view.cog.is_visible_in_tree()).is_true()
	mm.toggle_cog_menu(mm.page_view.cog)
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).is_equal(["settings", "main_menu", "quit"])
	mm.toggle_cog_menu(mm.page_view.cog)


func test_settings_item_opens_the_centred_settings_section_with_credits_and_esc_closes_it() -> void:
	# Arrange
	var mm := _menu()
	var item := _item(mm, "Settings")
	assert_object(item).is_not_null()
	# Act 1: the item
	item.pressed.emit()
	# Assert 1: the same section the menu opened, centred over the dimmed menu
	assert_str(mm._menu_leaf).is_equal("settings")
	assert_object(mm.find_child("SettingsForm", true, false)).is_not_null()
	assert_bool(mm._scrim.visible).is_true()
	assert_str(mm.page).is_equal("")
	# Act 2: Credits at its foot
	var credits := mm.find_child(MenuCog.CREDITS_BUTTON, true, false) as GiltButton
	assert_object(credits).is_not_null()
	credits.pressed.emit()
	assert_str(mm._menu_leaf).is_equal("credits")
	# Act 3: Esc twice: back to Settings, then the menu clear
	mm.step_back()
	assert_str(mm._menu_leaf).is_equal("settings")
	mm.step_back()
	assert_str(mm._menu_leaf).is_equal("")
	assert_int(mm._menu_center.get_child_count()).is_equal(0)


func test_quit_is_still_on_the_front_page() -> void:
	var mm := _menu()
	var quit := _item(mm, "Quit")
	assert_object(quit).is_not_null()
	assert_bool(quit.is_visible_in_tree()).is_true()
