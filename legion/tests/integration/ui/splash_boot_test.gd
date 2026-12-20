extends GdUnitTestSuite
## The boot splashes through the real Main scene (owner, 11 Dec 2026, group L): a scripted run (the test runner, dev
## drivers) boots straight to the menu; the splashes, when shown, end on the main menu fading in; a Steam invite (or
## anything that shows a screen) during them drops them.

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_splash_boot"
	PlayerProgress.persist = false
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func _splash_child() -> Node:
	return main.find_child("SplashScreens", false, false)


func test_a_scripted_run_boots_straight_to_the_menu() -> void:
	assert_object(main.menu).is_instanceof(MainMenu)
	assert_object(_splash_child()).is_null()


func test_the_splashes_end_on_the_menu() -> void:
	# Arrange
	main._show_splashes()
	var s: SplashScreens = main._splash
	s.set_process(false)
	assert_object(main.menu).is_null()
	# Act: a click on each splash, then the fade to black.
	s.skip()
	s.skip()
	for i in 40:
		s.advance(1.0 / 60.0)
	# Assert: the menu is built under the splash, which fades away over it and is gone.
	assert_object(main.menu).is_instanceof(MainMenu)
	assert_object(main._splash).is_null()
	assert_int(s.get_index()).is_equal(main.get_child_count() - 1)
	assert_bool(s.revealing).is_true()
	for i in 60:
		if s.is_queued_for_deletion():
			break
		s.advance(1.0 / 60.0)
	await await_idle_frame()
	assert_object(_splash_child()).is_null()


func test_showing_a_screen_during_the_splashes_drops_them() -> void:
	# Arrange: as a Steam invite accepted during the splashes does (join_steam_lobby shows the menu first).
	main._show_splashes()
	var s: SplashScreens = main._splash
	# Act
	main.show_menu()
	await await_idle_frame()
	# Assert
	assert_bool(is_instance_valid(s)).is_false()
	assert_object(main._splash).is_null()
	assert_object(main.menu).is_instanceof(MainMenu)
