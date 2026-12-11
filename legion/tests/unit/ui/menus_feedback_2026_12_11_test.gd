extends GdUnitTestSuite
## Owner feedback of 11 Dec 2026, group C (design/owner-feedback-2026-12-11.md):
##   #1  every top bar showing the gems opens the gem shop over its own screen, which closes back to it; the counts
##       follow a purchase.
##   #4  every menu screen's menu (the burger) offers Quit to desktop; the deck builder asks about unsaved changes first.
##   #15 Saved games: dropping a series or the campaign run says Abandon (button, question, confirm), never Delete.
##   #17 the gem shop has the modals' round close (x).
## (#6, New Deck on the deck stage: tests/integration/ui/ui_lobby_new_deck_test.gd.)
## Uses its own saves directory and profile; never writes the player's files.

const SAVES := "user://test_saves_c_1211"
const PROFILE := "user://test_profile_c_1211.cfg"

var _saved_dir := ""
var _saved_reduce := false


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	_saved_reduce = UIStyle.reduce_motion
	UIStyle.reduce_motion = true   # the fades finish at once
	_wipe()


func after_test() -> void:
	UIStyle.reduce_motion = _saved_reduce
	_wipe()
	SeriesStore.DIR = _saved_dir
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])
	CampaignRun.delete_save()
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


## Where a screen goes, as under Main: a screen added to it is the farthest Control of its branch (Main, the running
## scene, holds the screens in the game; GiltTopBar.screen_of). Add screens with _show.
func _root() -> Node:
	var host := Node.new()
	add_child(host)
	auto_free(host)
	return host


## Adds screen `scr` (1600 x 1000, the game's theme) as Main would; returns it.
func _show(scr: Control) -> Control:
	scr.theme = UIStyle.make_theme()
	_root().add_child(scr)
	scr.size = Vector2(1600, 1000)
	return scr


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _gems_of(n: Node) -> GiltTopBar.GemCount:
	return n.find_child("Gems", true, false) as GiltTopBar.GemCount


func _shops(n: Node) -> Array:
	return n.find_children("*", "GemShopScreen", true, false).filter(func(s): return not s.is_queued_for_deletion())


# ---------------------------------------------------------------- #1: the gems open the shop over their screen

func test_a_top_bar_with_gems_makes_the_count_clickable() -> void:
	# Arrange / Act
	var bar: GiltTopBar = auto_free(GiltTopBar.new("Main menu", "Cards", true))
	var g := _gems_of(bar)
	# Assert: it looks and acts like a button (was plain before #1)
	assert_bool(g.clickable).is_true()
	assert_int(g.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	assert_int(g.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	# A bar without the gems has none
	var plain: GiltTopBar = auto_free(GiltTopBar.new("Main menu", "Cards", false))
	assert_object(_gems_of(plain)).is_null()


func test_the_deck_list_gems_open_the_shop_over_it_and_back_returns_to_it() -> void:
	# Arrange
	var dl := DeckListScreen.new()
	_show(dl)
	await _frames(1)
	# Act 1: a click on the bar's gems
	var shop := _gems_of(dl.header).activate()
	await _frames(1)
	# Assert 1: the shop shows over the deck list, which stays in place; its crumb names the deck list
	assert_object(shop).is_not_null()
	assert_object(shop.get_parent()).is_same(dl)
	assert_bool(shop.over).is_true()
	assert_int(dl.get_child_count() - 1).is_equal(shop.get_index())   # on top of everything on the page
	assert_str(shop.header.back_button.text.to_upper()).is_equal("DECKS")
	assert_bool(is_instance_valid(dl) and dl.is_inside_tree()).is_true()
	# Act 2: Back
	var closed := [0]
	shop.closed.connect(func(): closed[0] += 1)
	shop.header.back_pressed.emit()
	await _frames(2)
	# Assert 2: closed once, gone, and the deck list is as it was
	assert_int(closed[0]).is_equal(1)
	assert_array(_shops(dl)).is_empty()
	assert_bool(dl.is_inside_tree()).is_true()


func test_the_card_list_history_and_builder_gems_open_the_shop_too() -> void:
	for make in [func(): return CardListScreen.new(), func(): return HistoryScreen.new(), func(): return DeckBuilder.new()]:
		# Arrange
		var scr: Control = make.call()
		_show(scr)
		await _frames(1)
		# Act
		var shop := _gems_of(scr.header).activate()
		# Assert
		assert_object(shop).override_failure_message(scr.name).is_not_null()
		assert_object(shop.get_parent()).override_failure_message(scr.name).is_same(scr)
		shop._on_back()
		await _frames(1)
		assert_array(_shops(scr)).override_failure_message(scr.name).is_empty()


func test_the_customise_card_screen_opens_the_shop_named_after_itself() -> void:
	# Arrange: Customise Card over the card list (as the card list opens it)
	var cl := CardListScreen.new()
	_show(cl)
	await _frames(1)
	var cc := CustomiseCardScreen.open(cl, 36)
	await _frames(1)
	# Act
	var shop := _gems_of(cc.header).activate()
	# Assert: over both, the crumb back to Customise card
	assert_object(shop).is_not_null()
	assert_int(shop.get_index()).is_greater(cc.get_index())
	assert_str(shop.header.back_button.text.to_upper()).is_equal("CUSTOMISE CARD")


func test_a_purchase_in_the_shop_updates_the_screens_gem_count() -> void:
	# Arrange
	var dl := DeckListScreen.new()
	_show(dl)
	await _frames(1)
	var g := _gems_of(dl.header)
	var before := GemBank.total()
	var shop := g.activate()
	# Act: buy the first pack, then close the success screen and the shop
	shop.buy(0)
	await _frames(2)
	# Assert: the gems are the player's and the deck list's count shows the new total
	assert_int(GemBank.total()).is_equal(before + int(shop.cards[0].pack["gems"]))
	assert_str(g.label.text).is_equal(GemBank.text(GemBank.total()))


func test_the_shops_own_count_does_nothing_and_its_menu_opens_inside_it() -> void:
	# Arrange
	var dl := DeckListScreen.new()
	_show(dl)
	await _frames(1)
	var shop := _gems_of(dl.header).activate()
	await _frames(1)
	# Act 1 / Assert 1: the shop's own gems are not a button
	var own := _gems_of(shop.header)
	assert_bool(own.clickable).is_false()
	assert_object(own.activate()).is_null()
	assert_int(_shops(dl).size()).is_equal(1)
	# Act 2: the shop's menu opens its dropdown inside the shop (over it), not under it on the deck list
	shop.header.cog.toggle_menu()
	# Assert 2
	assert_object(shop.header.cog.dropdown.get_parent()).is_same(shop)


func test_the_main_menu_still_opens_the_shop_as_its_own_screen() -> void:
	# Arrange
	var mm := MainMenu.new(SessionOptions.new())
	_show(mm)
	var asked := [0]
	mm.gem_shop_requested.connect(func(): asked[0] += 1)
	# Act
	var shop := _gems_of(mm.top_bar).activate()
	# Assert: Main's route (no overlay over the menu)
	assert_object(shop).is_null()
	assert_int(asked[0]).is_equal(1)
	assert_array(_shops(mm)).is_empty()


# ---------------------------------------------------------------- #17: the shop's close button

func test_the_shop_has_the_modals_round_close_last_in_its_bar() -> void:
	# Arrange
	var s: GemShopScreen = auto_free(GemShopScreen.new())
	_show(s)
	await _frames(1)
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	# Assert 1: the round x after the menu button, named Close
	var x := s.close_button
	assert_object(x).is_not_null()
	assert_str(x.icon_name).is_equal("x")
	assert_str(x.tooltip_text).is_equal("Close")
	assert_object(x.get_parent()).is_same(s.header.right_box)
	assert_int(x.get_index()).is_equal(s.header.right_box.get_child_count() - 1)
	assert_int(x.get_index()).is_greater(s.header.cog.get_index())
	assert_str(String(x.get_meta(Sfx.BUTTON_META))).is_equal("back")
	# Act 2: pressed twice
	x.pressed.emit()
	x.pressed.emit()
	# Assert 2: closed once (Main then shows the menu; over another screen it frees itself)
	assert_int(closed[0]).is_equal(1)


# ---------------------------------------------------------------- #4: Quit to desktop in every menu

func test_every_menu_screens_menu_ends_with_quit_to_desktop() -> void:
	assert_array(MenuCog.MENU_ITEMS.map(func(it): return String(it[1]))).is_equal(["settings", "main_menu", "quit"])
	assert_array(MenuCog.QUIT_ITEM).is_equal(["Quit to desktop", "quit", "x"])
	# The main menu's is the same list (it read "Quit" before #4)
	assert_array(MainMenu.COG_ITEMS.map(func(it): return String(it[0]))).is_equal(["Settings", "Main menu", "Quit to desktop"])
	# The campaign map's already had it, in the same words
	var map_labels := CampaignMapScreen.menu_items("ABCDEFGH").map(func(it): return String(it[0]))
	assert_array(map_labels).contains(["Quit to desktop"])


func test_a_standalone_menu_button_offers_quit_and_quits() -> void:
	# Arrange: the history page's menu button (a GiltTopBar's MenuCog)
	var hs := HistoryScreen.new()
	_show(hs)
	await _frames(1)
	var cog := hs.header.cog
	var quits := [0]
	cog.quit_action = func(): quits[0] += 1
	# Act 1
	cog.toggle_menu()
	# Assert 1: Settings, Main menu, Quit to desktop (group N: Credits moved to Settings' foot)
	assert_array(cog.dropdown.rows.map(func(r): return r.label)).is_equal(["Settings", "Main menu", "Quit to desktop"])
	# Act 2: choose Quit to desktop
	cog.dropdown.rows[2].pressed.emit()
	# Assert 2
	assert_int(quits[0]).is_equal(1)
	assert_bool(cog.section_open()).is_false()


func test_quit_from_the_deck_builder_asks_about_unsaved_changes_first() -> void:
	# Arrange: a builder with an edit not saved
	var db := DeckBuilder.new()
	_show(db)
	await _frames(1)
	db.new_deck()
	db.counts = {36: 1}   # a card in the deck, not saved
	db.dirty = true
	var quits := [0]
	db.header.cog.quit_action = func(): quits[0] += 1
	# Act 1
	db.header.cog.choose("quit")
	# Assert 1: the unsaved-changes question, nothing quit yet
	assert_int(quits[0]).is_equal(0)
	var dlg := db.find_child("ConfirmDialog", true, false) as ConfirmDialog
	assert_object(dlg).is_not_null()
	# Act 2: Discard
	dlg.press("Discard")
	# Assert 2
	assert_int(quits[0]).is_equal(1)


func test_quit_with_nothing_unsaved_quits_at_once() -> void:
	var db := DeckBuilder.new()
	_show(db)
	await _frames(1)
	db.new_deck()
	var quits := [0]
	db.header.cog.quit_action = func(): quits[0] += 1
	db.header.cog.choose("quit")
	assert_int(quits[0]).is_equal(1)
	assert_object(db.find_child("ConfirmDialog", true, false)).is_null()


# ---------------------------------------------------------------- #15: Abandon, never Delete

## Saves a series at a checkpoint; returns its id.
func _save_series() -> String:
	var s := Series.new()
	s.setup({"seed": 1211, "best_of": 3, "deck_mode": "starter", "mode": "bot", "names": ["Ana", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)
	return s.save_id


func test_saved_games_rows_say_abandon() -> void:
	# Arrange
	_save_series()
	CampaignRun.create("WOODMAP1").save()
	var mm := MainMenu.new(SessionOptions.new())
	_show(mm)
	# Act
	mm.pick("saves")
	# Assert: both rows' drop buttons are Abandon (tooltip and the in-game menu's flag), none says Delete
	for row_name in ["SavedSeries", "SavedCampaign"]:
		var row := mm._menu_center.find_child(row_name, true, false)
		assert_object(row).override_failure_message(row_name).is_not_null()
		var b := row.find_child("Abandon", true, false) as GiltButton
		assert_object(b).override_failure_message(row_name).is_not_null()
		assert_str(b.tooltip_text).is_equal("Abandon")
		assert_str(b.icon_name).is_equal(SavedSeriesList.ABANDON_ICON)
		assert_object(row.find_child("Delete", true, false)).is_null()


func test_abandoning_a_saved_series_asks_abandon_series_and_keeps_the_list() -> void:
	# Arrange: a series and the campaign run saved
	var id := _save_series()
	CampaignRun.create("WOODMAP1").save()
	var mm := MainMenu.new(SessionOptions.new())
	_show(mm)
	mm.pick("saves")
	var told := []
	mm.delete_save_requested.connect(func(i: String): told.append(i))
	var row := mm._menu_center.find_child("SavedSeries", true, false)
	# Act 1: its Abandon
	(row.find_child("Abandon", true, false) as GiltButton).pressed.emit()
	# Assert 1: "Abandon series?" with Abandon and Cancel; nothing dropped yet
	var dlg := mm._abandon_confirm
	assert_object(dlg).is_not_null()
	assert_str(dlg.modal.title_label.text).is_equal("Abandon series?")
	assert_object(dlg.button_for("Abandon")).is_not_null()
	assert_object(dlg.button_for("Delete")).is_null()
	assert_object(dlg.button_for("Cancel")).is_not_null()
	assert_bool(FileAccess.file_exists("%s/%s.json" % [SAVES, id])).is_true()
	# Act 2: confirm
	dlg.press("Abandon")
	await _frames(2)
	# Assert 2: the save is gone, Saved games stays open with the run only, Main is told
	assert_bool(FileAccess.file_exists("%s/%s.json" % [SAVES, id])).is_false()
	assert_str(mm._menu_leaf).is_equal("saves")
	assert_object(mm._menu_center.find_child("SavedSeries", true, false)).is_null()
	assert_object(mm._menu_center.find_child("SavedCampaign", true, false)).is_not_null()
	assert_array(told).is_equal([id])


func test_abandoning_the_campaign_run_from_saved_games_confirms_with_abandon() -> void:
	# Arrange
	CampaignRun.create("WOODMAP1").save()
	var mm := MainMenu.new(SessionOptions.new())
	_show(mm)
	mm.pick("saves")
	var row := mm._menu_center.find_child("SavedCampaign", true, false)
	# Act
	(row.find_child("Abandon", true, false) as GiltButton).pressed.emit()
	# Assert
	var dlg := mm._abandon_confirm
	assert_str(dlg.modal.title_label.text).is_equal("Abandon campaign?")
	assert_object(dlg.button_for("Abandon")).is_not_null()
	assert_object(dlg.button_for("Delete")).is_null()


# ---------------------------------------------------------------- #24: the top bars' icons in round containers

func test_an_icon_button_ringed_takes_the_round_containers_size_and_parchment() -> void:
	# Arrange
	var b: GiltIconButton = auto_free(GiltIconButton.new("layers", 20.0))
	assert_bool(b.ringed).is_false()
	assert_vector(b.custom_minimum_size).is_equal(Vector2(28, 28))
	# Act
	b.ringed = true
	# Assert: GiltRoundButton's 36 px circle, the icon still 20 px, parchment at rest
	assert_vector(b.custom_minimum_size).is_equal(Vector2(GiltIconButton.RING_D, GiltIconButton.RING_D))
	assert_float(b.px).is_equal(20.0)
	assert_object(b.color).is_equal(Gilt.PARCH)
	# A colour of its own is kept (the campaign map's gold way back)
	var g: GiltIconButton = auto_free(GiltIconButton.new("gift", 20.0))
	g.color = Gilt.GOLD_L
	g.ringed = true
	assert_object(g.color).is_equal(Gilt.GOLD_L)


func test_every_menu_side_top_bars_icon_buttons_are_ringed() -> void:
	# The menu button of every GiltTopBar and menu page
	var bar: GiltTopBar = auto_free(GiltTopBar.new("Main menu", "Cards", true))
	assert_bool(bar.cog.ringed).is_true()
	var page: MenuPage = auto_free(MenuPage.new("Play"))
	assert_bool(page.cog.ringed).is_true()
	# The series pages' menu button
	var sp: SeriesPage = auto_free(SeriesPage.new())
	add_child(sp)
	assert_bool(sp.cog.ringed).is_true()
	# The post-game cog sits in its own pill (already the round container): no second ring
	# The campaign map's deck, way back and menu buttons
	var run := CampaignRun.create("WOODMAP1")
	var map: CampaignMapScreen = auto_free(CampaignMapScreen.new(run))
	map.peek = true
	map.peek_back = "draft"
	add_child(map)
	for nm in ["DeckButton", "RewardsButton", "MenuButton"]:
		var b := map.top_bar.find_child(nm, true, false) as GiltIconButton
		assert_object(b).override_failure_message(nm).is_not_null()
		assert_bool(b.ringed).override_failure_message(nm).is_true()
