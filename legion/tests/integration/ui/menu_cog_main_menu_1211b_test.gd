extends GdUnitTestSuite
## Owner feedback of 11 Dec 2026, group N (design/owner-feedback-2026-12-11.md): "in the menu popover we have on the
## main menus, instead of credits we should have a return to menu button, and the credits button should be added to
## the bottom of the settings modal". Through the real Main scene:
##   - every menu screen's menu reads Settings, Main menu, Quit to desktop (no Credits); the main menu's front page
##     leaves Main menu out (the player is there);
##   - Main menu goes to the main menu's front page from a sub-screen, a menu page and the campaign map (run kept);
##   - the deck builder asks its unsaved-changes question first;
##   - Settings' foot has Credits, which opens Credits in Settings' place; closing Credits brings Settings back.

const PROFILE := "user://test_profile_n_1211b.cfg"

var main: Node
var _saved_reduce := false


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_menu_cog_n_1211b"
	PlayerProgress.persist = false
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CampaignRun.delete_save()
	_saved_reduce = UIStyle.reduce_motion
	UIStyle.reduce_motion = true   # panels open and close at once
	main = auto_free(load("res://main.tscn").instantiate())
	add_child(main)
	await await_idle_frame()


func after_test() -> void:
	UIStyle.reduce_motion = _saved_reduce
	CampaignRun.delete_save()
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _settle() -> bool:
	var t := 0
	while UiProbe.fading(main) and t < 400:
		await await_millis(10)
		t += 1
	await await_idle_frame()
	return not UiProbe.fading(main)


## Shows screen `fn` (a Main builder) and waits for its fade.
func _go_to(fn: Callable) -> void:
	main.go(fn, true)
	await _settle()


## The cog of the shown screen's top bar, wired to this Main (the game's current scene is the test runner here).
func _cog_of(scr: Node) -> MenuCog:
	var cog := (scr.find_children("*", "MenuCog", true, false)[0]) as MenuCog
	cog.menu_action = main.return_to_menu
	return cog


func _row(dd: GiltDropdown, id: String) -> GiltDropdown.Row:
	for r in dd.rows:
		if r.id == id:
			return r
	return null


# ---------------------------------------------------------------- the rows

func test_a_sub_screens_menu_reads_settings_main_menu_quit() -> void:
	# Arrange
	await _go_to(main._show_card_list)
	var cog := _cog_of(main.menu)
	# Act
	cog.toggle_menu()
	# Assert: Credits is gone; Main menu wears the in-game menu's log-out icon
	assert_array(cog.dropdown.rows.map(func(r): return r.label)).is_equal(["Settings", "Main menu", "Quit to desktop"])
	assert_str(String(MenuCog.MAIN_MENU_ITEM[2])).is_equal("log-out")
	cog.dropdown.close()


func test_main_menu_row_is_hidden_on_the_front_page_and_shown_on_its_pages() -> void:
	# Arrange
	var mm := main.menu as MainMenu
	# Act 1: the front page's menu
	mm.toggle_cog_menu()
	# Assert 1
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).is_equal(["settings", "quit"])
	mm.toggle_cog_menu()
	# Act 2: a page's menu
	mm.open_page("solo")
	mm.toggle_cog_menu(mm.page_view.cog)
	# Assert 2
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).is_equal(["settings", "main_menu", "quit"])
	# Act 3: Main menu
	_row(mm.cog_menu, "main_menu").pressed.emit()
	# Assert 3: the front page, straight from two pages down
	assert_str(mm.page).is_equal("")
	assert_bool(mm.cog_menu_open()).is_false()
	assert_object(main.menu).is_same(mm)


# ---------------------------------------------------------------- Main menu from a sub-screen

func test_main_menu_from_the_card_list_goes_to_the_main_menus_front_page() -> void:
	# Arrange
	await _go_to(main._show_card_list)
	var cog := _cog_of(main.menu)
	cog.toggle_menu()
	# Act
	_row(cog.dropdown, "main_menu").pressed.emit()
	assert_bool(UiProbe.fading_quick(main)).is_true()   # the collection's quick fade, as its Back
	assert_bool(await _settle()).is_true()
	# Assert
	assert_object(main.menu).is_instanceof(MainMenu)
	assert_str((main.menu as MainMenu).page).is_equal("")


func test_main_menu_from_the_deck_builder_asks_about_unsaved_changes_first() -> void:
	# Arrange: a builder with an edit not saved
	await _go_to(func(): main._open_deck_builder())
	var db := main.menu as DeckBuilder
	db.counts = {36: 1}
	db.dirty = true
	var cog := _cog_of(db)
	# Act 1: Main menu
	cog.choose("main_menu")
	await await_idle_frame()
	# Assert 1: the question; nothing moved
	var dlg := db.find_child("ConfirmDialog", true, false) as ConfirmDialog
	assert_object(dlg).is_not_null()
	assert_bool(UiProbe.fading(main)).is_false()
	# Act 2: Cancel keeps the builder
	dlg.press("Cancel")
	await _settle()
	assert_object(main.menu).is_same(db)
	# Act 3: again, Discard
	cog.choose("main_menu")
	await await_idle_frame()
	(db.find_child("ConfirmDialog", true, false) as ConfirmDialog).press("Discard")
	assert_bool(await _settle()).is_true()
	# Assert 3
	assert_object(main.menu).is_instanceof(MainMenu)


func test_main_menu_from_the_campaign_map_keeps_the_run() -> void:
	# Arrange: a run on its map
	var run := CampaignRun.create("NMENU123")
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.upgrades = [[], [], [], [], []]
	await _go_to(func(): main.campaign_flow.show_map(run))
	assert_object(main.menu).is_instanceof(CampaignMapScreen)
	# Act: Main's way back from the map
	main.return_to_menu()
	assert_bool(await _settle()).is_true()
	# Assert: the main menu, the run still saved (Continue offers it)
	assert_object(main.menu).is_instanceof(MainMenu)
	assert_object(CampaignRun.load_saved()).is_not_null()


# ---------------------------------------------------------------- Credits at Settings' foot

func test_settings_credits_opens_credits_on_the_main_menu_and_closing_returns_to_settings() -> void:
	# Arrange
	var mm := main.menu as MainMenu
	mm.pick("settings")
	var btn := mm.find_child(MenuCog.CREDITS_BUTTON, true, false) as GiltButton
	assert_object(btn).is_not_null()
	# Act 1
	btn.pressed.emit()
	# Assert 1: Credits in Settings' place, over the dimmed menu
	assert_str(UiProbe.menu_leaf(mm)).is_equal("credits")
	assert_object(UiProbe.menu_center(mm).find_child("Leaf_credits", true, false)).is_not_null()
	assert_bool(mm._scrim.visible).is_true()
	# Act 2: its close (the x, Esc)
	mm.step_back()
	# Assert 2: Settings again; a second close leaves the menu clear
	assert_str(UiProbe.menu_leaf(mm)).is_equal("settings")
	mm.step_back()
	assert_str(UiProbe.menu_leaf(mm)).is_equal("")


func test_settings_credits_opens_credits_over_a_sub_screen_and_esc_returns_to_settings() -> void:
	# Arrange: Settings from the card list's menu
	await _go_to(main._show_card_list)
	var cog := _cog_of(main.menu)
	cog.toggle_menu()
	_row(cog.dropdown, "settings").pressed.emit()
	var host := cog.section
	var btn := host.find_child(MenuCog.CREDITS_BUTTON, true, false) as GiltButton
	assert_object(btn).is_not_null()
	# Act 1
	btn.pressed.emit()
	await await_idle_frame()
	# Assert 1: the same dimmed host now shows Credits
	assert_object(cog.section).is_same(host)
	assert_str(host.section_id).is_equal("credits")
	assert_str(String(host.panel.name)).is_equal("Leaf_credits")
	# Act 2: Esc
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	host._input(esc)
	await await_idle_frame()
	# Assert 2: back to Settings, the host still open; its x then closes it
	assert_str(host.section_id).is_equal("settings")
	assert_bool(cog.section_open()).is_true()
	(host.panel as MenuLeaf).close_button.pressed.emit()
	assert_bool(cog.section_open()).is_false()


func test_main_menu_over_a_series_asks_the_in_game_menus_question() -> void:
	# Arrange: a series against the bot (the lobby's deck builder opens over such a game screen)
	main._start_bot({"seed": 5, "best_of": 3, "deck_mode": "starter"})
	await await_idle_frame()
	assert_object(main.screen).is_not_null()
	# Act
	main.return_to_menu()
	await await_idle_frame()
	# Assert: the in-game menu's leave question; the series stays
	assert_object((main.screen.leave as GameLeave).dialog()).is_not_null()
	assert_object(main.screen).is_not_null()
	assert_bool(UiProbe.fading(main)).is_false()
