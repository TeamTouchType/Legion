extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: through the real Main scene, the moves into the collection from the main menu and
## between its Decks and Cards pages take ScreenFader's quick fade; leaving it for the menu does too.

var main: Node


func after() -> void:
	PlayerProgress.persist = true   # its default, for the suites after this one


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_collection_fade"
	PlayerProgress.persist = false
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func _settle() -> bool:
	var t := 0
	while UiProbe.fading(main) and t < 400:
		await await_millis(10)
		t += 1
	return not UiProbe.fading(main)


func test_menu_to_decks_to_cards_and_back_take_the_quick_fade() -> void:
	# Arrange: the main menu.
	main.show_menu()
	await await_idle_frame()
	# Act / Assert: the menu's Collection item (the Decks page).
	(main.menu as MainMenu).decks_requested.emit()
	assert_bool(UiProbe.fading_quick(main)).is_true()
	assert_bool(await _settle()).is_true()
	assert_object(main.menu).is_instanceof(DeckListScreen)
	# Decks -> Cards (the top bar's tab).
	(main.menu as DeckListScreen).collection_requested.emit()
	assert_bool(UiProbe.fading_quick(main)).is_true()
	assert_bool(await _settle()).is_true()
	assert_object(main.menu).is_instanceof(CardListScreen)
	# Cards -> Decks.
	(main.menu as CardListScreen).decks_requested.emit()
	assert_bool(UiProbe.fading_quick(main)).is_true()
	assert_bool(await _settle()).is_true()
	assert_object(main.menu).is_instanceof(DeckListScreen)
	# Back to the menu.
	(main.menu as DeckListScreen).closed.emit()
	assert_bool(UiProbe.fading_quick(main)).is_true()
	assert_bool(await _settle()).is_true()
	assert_object(main.menu).is_instanceof(MainMenu)
