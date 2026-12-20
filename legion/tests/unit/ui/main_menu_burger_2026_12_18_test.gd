extends GdUnitTestSuite
## Owner, 18 Dec 2026, #1: "can you add the menu burger icon to the main screen top right, with settings/quit options".
## The front page shows the burger at the right end of its top bar; its menu is Settings and Quit to desktop, which are
## in the list as well (owner, 19 Dec 2026). Uses its own saves folder; never quits and never writes a setting.

const SAVES := "user://test_saves_menu_burger_1218"

var _saved_dir := ""


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	DirAccess.make_dir_recursive_absolute(SAVES)


func after_test() -> void:
	SeriesStore.DIR = _saved_dir


func _menu() -> MainMenu:
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var mm := MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	return mm


func test_the_front_page_has_the_burger_at_the_top_right() -> void:
	var mm := _menu()
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(mm.cog.is_visible_in_tree()).is_true()
	assert_str(mm.cog.icon_name).is_equal("menu")
	var r := mm.cog.get_global_rect()
	assert_float(r.end.x).is_equal_approx(mm.top_bar.size.x - 48.0, 1.0)
	var gems := mm.top_bar.right_box.find_child("Gems", false, false) as Control
	assert_float(gems.get_global_rect().end.x).is_less(r.position.x)
	# In the same place as on the pages.
	mm.open_page("play")
	await await_idle_frame()
	await await_idle_frame()
	assert_vector(mm.page_view.cog.get_global_rect().position).is_equal_approx(r.position, Vector2.ONE)


func test_its_menu_is_settings_and_quit() -> void:
	var mm := _menu()
	mm.cog.pressed.emit()
	assert_array(mm.cog_menu.rows.map(func(r): return r.label)).is_equal(["Settings", "Quit to desktop"])
	mm.cog_menu.rows[0].pressed.emit()
	assert_str(UiProbe.menu_leaf(mm)).is_equal("settings")
	assert_bool(mm._scrim.visible).is_true()


func test_the_list_has_them_too_at_its_end() -> void:
	var mm := _menu()
	var items := mm.menu_items()
	var labels := items.map(func(it): return it.label_text)
	assert_array(labels.slice(-4)).is_equal(["Play", "Collection", "Settings", "Quit"])
	items[items.size() - 2].pressed.emit()
	assert_str(UiProbe.menu_leaf(mm)).is_equal("settings")
