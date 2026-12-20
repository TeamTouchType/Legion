extends GdUnitTestSuite
## The gem shop screens (owner, 10 Dec 2026, batch b, #35; GemShopScreen, GemPurchaseOverlay) and the menu side of #19:
## the main menu's gem count opens the shop; the shop shows the data's packs under the game's top bar; a pack awards its
## gems at once and opens the success screen, which counts the amount and the balance up and closes on a click (never
## on the click that bought it); Back and Esc leave. Versus Bot shows the owner's no-gems warning while "Choose the
## bot's deck" is on.

const PATH := "user://test_gem_shop_screen.cfg"

var _saved_reduce := false


func before_test() -> void:
	PlayerProfile.path_override = PATH
	_wipe()
	_saved_reduce = UIStyle.reduce_motion


func after_test() -> void:
	UIStyle.reduce_motion = _saved_reduce
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _shop() -> GemShopScreen:
	var s: GemShopScreen = auto_free(GemShopScreen.new())
	add_child(s)
	return s


func _release(target: Control) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = Vector2(10, 10)
	target._gui_input(e)


func test_the_shop_shows_the_packs_under_the_games_top_bar() -> void:
	# Arrange / Act
	var s := _shop()
	await await_idle_frame()
	# Assert: the bar (back crumb, title, live gem count and menu button) and three packs from the data
	assert_str(s.header.back_button.text.to_upper()).is_equal("MAIN MENU")
	assert_object(s.header.title_box.find_child("TitleLabel", true, false)).is_not_null()
	assert_str((s.header.title_box.find_child("TitleLabel", true, false) as Label).text).is_equal("GEM SHOP")
	assert_object(s.header.find_child("Gems", true, false)).is_not_null()
	assert_object(s.header.cog).is_not_null()
	assert_int(s.cards.size()).is_equal(3)
	assert_array(s.cards.map(func(c): return int(c.pack["gems"]))).is_equal([1000, 5000, 10000])
	# The featured pack is the taller one, centred in the row
	assert_float(s.cards[1].size.y).is_greater(s.cards[0].size.y)
	var mid := s.cards[1].position.x + s.cards[1].size.x / 2.0
	assert_float(mid).is_equal_approx(StageLayout.STAGE.x / 2.0, 0.5)
	assert_str(s.cards[1].amount.text).is_equal("5,000")


func test_buying_a_pack_awards_the_gems_and_opens_the_success_screen() -> void:
	# Arrange
	GemBank.add(36)
	var s := _shop()
	await await_idle_frame()
	# Act: the 5,000 pack is clicked
	s.cards[1].pressed.emit()
	# Assert: paid at once (the real total), the success screen over the shop counting from 0
	assert_int(GemBank.total()).is_equal(5036)
	assert_bool(s.overlay_open()).is_true()
	var o := s.overlay
	assert_int(o.gems).is_equal(5000)
	assert_int(o.before).is_equal(36)
	assert_int(o.total).is_equal(5036)
	assert_int(o.shown).is_less(5000)
	# A second click while it shows buys nothing more
	assert_object(s.buy(0)).is_null()
	assert_int(GemBank.total()).is_equal(5036)
	# The count lands: "+5,000" and the balance 5,036
	await get_tree().create_timer(UIStyle.dur(GemPurchaseOverlay.COUNT_AT + GemPurchaseOverlay.COUNT_S) + 0.2).timeout
	assert_str(o.amount.text).is_equal("+5,000")
	assert_str(o.balance_label.text).is_equal("5,036")
	assert_str(o.added.text).is_equal("GEMS ADDED")


func test_the_buying_click_never_closes_it_and_a_later_click_does() -> void:
	# Arrange
	var s := _shop()
	await await_idle_frame()
	var o := s.buy(0)
	var done := [0]
	o.finished.connect(func(): done[0] += 1)
	# Act 1: a release right away (the end of the click that bought it)
	_release(o)
	# Assert 1: still open
	assert_bool(o.closing).is_false()
	# Act 2: after the guard, a click anywhere
	await get_tree().create_timer(GemPurchaseOverlay.GUARD_S + 0.05).timeout
	_release(o)
	# Assert 2: it fades out, says so and frees itself; the shop stays
	assert_bool(o.closing).is_true()
	await get_tree().create_timer(UIStyle.dur(GemPurchaseOverlay.FADE_OUT_S) + 0.2).timeout
	assert_int(done[0]).is_equal(1)
	assert_bool(is_instance_valid(o)).is_false()
	assert_bool(s.overlay_open()).is_false()
	assert_int(GemBank.total()).is_equal(1000)


func test_reduce_motion_shows_the_end_state_at_once() -> void:
	UIStyle.reduce_motion = true
	var s := _shop()
	await await_idle_frame()
	var o := s.buy(2)
	assert_str(o.amount.text).is_equal("+10,000")
	assert_str(o.balance_label.text).is_equal("10,000")


func test_back_and_escape_leave_the_shop_but_escape_closes_the_success_screen_first() -> void:
	# Arrange
	var s := _shop()
	await await_idle_frame()
	var closed := [0]
	s.closed.connect(func(): closed[0] += 1)
	var o := s.buy(0)
	await get_tree().create_timer(GemPurchaseOverlay.GUARD_S + 0.05).timeout
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	# Act 1: Esc with the success screen up
	o._input(esc)
	s._input(esc)
	# Assert 1: only the success screen closes
	assert_bool(o.closing).is_true()
	assert_int(closed[0]).is_equal(0)
	await get_tree().create_timer(UIStyle.dur(GemPurchaseOverlay.FADE_OUT_S) + 0.2).timeout
	# Act 2: Back
	s.header.back_pressed.emit()
	s.header.back_pressed.emit()
	# Assert 2: closed once
	assert_int(closed[0]).is_equal(1)


func test_the_main_menu_gem_count_opens_the_shop() -> void:
	# Arrange
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	add_child(mm)
	var asked := [0]
	mm.gem_shop_requested.connect(func(): asked[0] += 1)
	var g := mm.top_bar.find_child("Gems", true, false) as GiltTopBar.GemCount
	# Assert 1: it looks clickable
	assert_bool(g.clickable).is_true()
	assert_int(g.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	assert_int(g.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)
	# Act: a click on it
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = g.size / 2.0
	g._gui_input(e)
	# Assert 2
	assert_int(asked[0]).is_equal(1)
	# The pages' gem counts open it too
	mm.pick("@play")
	var pg := mm.page_view.find_child("Gems", true, false) as GiltTopBar.GemCount
	assert_bool(pg.clickable).is_true()
	pg.activate()
	assert_int(asked[0]).is_equal(2)


func test_other_top_bars_gem_counts_open_the_shop_too() -> void:
	# Owner, 11 Dec 2026, #1: every bar showing the gems opens the shop (over its own screen; was plain before).
	var bar: GiltTopBar = auto_free(GiltTopBar.new("Main menu", "Cards", true))
	var g := bar.find_child("Gems", true, false) as GiltTopBar.GemCount
	assert_bool(g.clickable).is_true()
	assert_int(g.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)


func test_versus_bot_warns_that_choosing_the_bots_deck_earns_no_gems() -> void:
	# Arrange: the Versus Bot panel, Custom decks chosen, the bot picking its own deck (SessionOptions writes its test
	# prefs file in automated runs, never the player's)
	var opts := SessionOptions.new()
	opts.set_choose_bot_deck(false)
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	var p: Control = auto_free(UiProbe.leaf_panel(mm, "bot"))
	(p.find_child("DeckMode", true, false) as DeckModePicker).buttons[0].pressed.emit()
	var warn := p.find_child("NoGemsWarning", true, false) as Control
	var check := p.find_child("ChooseBotDeck", true, false) as GiltCheck
	var row := p.find_child("BotDeckRow", true, false) as Control
	# Assert 1: no warning while the bot picks its own deck
	assert_bool(row.visible).is_true()
	assert_bool(warn.visible).is_false()
	assert_str((warn.find_child("Text", true, false) as Label).text).is_equal("You will not earn gems or card progress from this duel")
	# Act 2: the player ticks "Choose the bot's deck"
	check.toggled.emit(true)
	# Assert 2: the owner's warning shows beside the check
	assert_bool(opts.choose_bot_deck).is_true()
	assert_bool(warn.visible).is_true()
	# Act 3: a draft (no bot deck to choose) hides the row; unticking hides the warning
	(p.find_child("DeckMode", true, false) as DeckModePicker).buttons[1].pressed.emit()
	assert_bool(row.visible).is_false()
	(p.find_child("DeckMode", true, false) as DeckModePicker).buttons[0].pressed.emit()
	check.toggled.emit(false)
	assert_bool(warn.visible).is_false()
	opts.set_choose_bot_deck(false)
