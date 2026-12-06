extends GdUnitTestSuite
## Gilt menu redesign (owner, 5 Dec 2026; design/ui-redesign-2026-12-05.md): the main menu's tree, the
## Continue banner and Current Series panel, the sub lines that carry real data, the series pickers of
## the play panels, the LAN fields and the confirm dialog's layout. Uses its own saves directory and
## never presses anything that writes a settings file.

const SAVES := "user://test_saves_menu_gilt"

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


func _save_series() -> String:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Ana", "Bot"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)
	return s.save_id


func _menu() -> MainMenu:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	var mm := MainMenu.new(SessionOptions.new())
	host.add_child(mm)
	return mm


# ---------------------------------------------------------------- tree

func test_menu_tree_keeps_every_destination() -> void:
	var targets := []
	for level in MainMenu.MENU:
		for it in MainMenu.MENU[level]:
			targets.append(String(it[1]))
	for t in ["resume", "@play", "@decks", "cards", "@options", "quit", "tutorial", "host_online", "join_online",
			"bot", "hotseat", "host_lan", "join_lan", "builder", "stats", "settings", "customisation", "credits"]:
		assert_array(targets).contains([t])
	# Play is one level now (no Play online / Play local sub-levels).
	assert_bool(MainMenu.MENU.has("online")).is_false()
	assert_bool(MainMenu.MENU.has("local")).is_false()


func test_continue_banner_and_series_panel_only_with_a_saved_series() -> void:
	var mm := _menu()
	assert_object(mm.continue_button).is_null()
	assert_object(mm.series_panel).is_null()
	_save_series()
	var mm2 := _menu()
	assert_object(mm2.continue_button).is_not_null()
	assert_object(mm2.series_panel).is_not_null()
	assert_int(int(mm2.series_panel.save["best_of"])).is_equal(5)


func test_continue_resumes_the_newest_saved_series() -> void:
	var id := _save_series()
	var mm := _menu()
	var got := []
	mm.resume_requested.connect(func(i, mode): got.append([i, mode]))
	mm.continue_button.pressed.emit()
	assert_array(got).is_equal([[id, "bot"]])


func test_series_panel_lists_the_saves_and_hides_the_showcase() -> void:
	_save_series()
	var mm := _menu()
	mm.series_panel.pressed.emit()
	assert_str(mm._menu_leaf).is_equal("saves")
	assert_bool(mm._showcase.visible).is_false()
	assert_object(mm._menu_center.find_child("SavedSeries", true, false)).is_not_null()
	mm.step_back()
	assert_str(mm._menu_leaf).is_equal("")
	assert_bool(mm._showcase.visible).is_true()


func test_collection_opens_the_card_list() -> void:
	var mm := _menu()
	var fired := [false]
	mm.card_list_requested.connect(func(): fired[0] = true)
	mm.pick("cards")
	assert_bool(fired[0]).is_true()


func test_gear_opens_options_settings() -> void:
	var mm := _menu()
	mm.open_settings()
	assert_array(mm._menu_path).is_equal(["root", "options"])
	assert_str(mm._menu_leaf).is_equal("settings")
	assert_object(mm.find_child("SettingsForm", true, false)).is_not_null()
	assert_bool(mm.side_nav.items[0].active).is_true()


# ---------------------------------------------------------------- sub lines (real data only)

func test_sub_lines_carry_real_data() -> void:
	var opts := SessionOptions.new()
	opts.series["best_of"] = 5
	opts.series["deck_mode"] = "draft"
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	assert_str(mm.root_sub("@play")).is_equal("Best of 5  ·  Draft")
	CardDB.ensure_loaded()
	var total := CardDB.collectible().size()
	assert_str(mm.root_sub("cards")).is_equal("%d / %d cards" % [mini(PlayerProfile.COLLECTED, total), total])
	assert_str(mm.root_sub("@options")).is_equal("")
	assert_str(mm.root_sub("quit")).is_equal("")
	assert_str(MainMenu.best_of_text(1)).is_equal("Single game")


# ---------------------------------------------------------------- play panels

func test_series_pickers_edit_the_session_options() -> void:
	var opts := SessionOptions.new()
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	var p: Control = auto_free(mm._leaf_panel("bot"))
	var length := p.find_child("SeriesLength", true, false) as GiltSegments
	var decks := p.find_child("DeckMode", true, false) as GiltSegments
	# Every series length the game supports, data-driven.
	assert_int(length.buttons.size()).is_equal(SessionOptions.BEST_OF_CHOICES.size())
	length.buttons[SessionOptions.BEST_OF_CHOICES.find(5)].pressed.emit()
	assert_int(int(opts.series["best_of"])).is_equal(5)
	# Custom decks / Draft only (owner: no Structure decks option).
	assert_int(decks.buttons.size()).is_equal(2)
	var bot_deck := p.find_child("ChooseBotDeck", true, false) as Control
	assert_bool(bot_deck.visible).is_true()
	decks.buttons[1].pressed.emit()
	assert_str(String(opts.series["deck_mode"])).is_equal("draft")
	# A draft has no deck to choose for the bot.
	assert_bool(bot_deck.visible).is_false()


func test_start_banner_emits_the_session_request() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var fired := [false]
	mm.bot_requested.connect(func(): fired[0] = true)
	var p: Control = auto_free(mm._leaf_panel("bot"))
	(p.find_child("Start", true, false) as BaseButton).pressed.emit()
	assert_bool(fired[0]).is_true()


func test_join_lan_reads_host_and_port() -> void:
	var opts := SessionOptions.new()
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	var got := []
	mm.lan_join_requested.connect(func(h, port): got.append([h, port]))
	var p: Control = auto_free(mm._leaf_panel("join_lan"))
	var addr := p.find_child("Address", true, false) as LineEdit
	addr.text = "192.168.1.20:25000"
	(p.find_child("Start", true, false) as BaseButton).pressed.emit()
	assert_array(got).is_equal([["192.168.1.20", 25000]])
	assert_str(opts.lan_addr).is_equal("192.168.1.20:25000")


func test_host_lan_shows_this_computer_and_hosts_on_the_port() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var got := []
	mm.lan_host_requested.connect(func(port): got.append(port))
	var p: Control = auto_free(mm._leaf_panel("host_lan"))
	var addr := p.find_child("Address", true, false) as LineEdit
	assert_bool(addr.editable).is_false()
	assert_str(addr.text).is_equal(MainMenu.local_address())
	(p.find_child("Port", true, false) as LineEdit).text = "24999"
	(p.find_child("Start", true, false) as BaseButton).pressed.emit()
	assert_array(got).is_equal([24999])


func test_host_game_lists_the_lobby_publicly_when_ticked() -> void:
	var opts := SessionOptions.new()
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	var p: Control = auto_free(mm._leaf_panel("host_online"))
	var pub := p.find_child("PublicLobby", true, false) as BaseButton
	pub.button_pressed = true
	assert_bool(bool(opts.series["public_lobby"])).is_true()
	# The seats: you (host) and an open seat.
	assert_object(p.find_child("YouSeat", true, false)).is_not_null()


# ---------------------------------------------------------------- pieces

func test_series_panel_words_and_pips() -> void:
	assert_str(MenuSeriesPanel.length_words(5)).is_equal("BEST OF FIVE")
	assert_str(MenuSeriesPanel.length_words(1)).is_equal("SINGLE GAME")
	assert_int(MenuSeriesPanel.wins_needed(3)).is_equal(2)
	assert_int(MenuSeriesPanel.wins_needed(7)).is_equal(4)


func test_showcase_picks_the_strongest_distinct_units() -> void:
	CardDB.ensure_loaded()
	var a := MenuCardFan.find_card("The Legendary Swordsman")
	var b := MenuCardFan.find_card("Chaos Witch")
	var c := MenuCardFan.find_card("Myth Wukong")
	var ids := MenuCardFan.strongest([c, b, a, a, b], 3)
	assert_array(ids).is_equal([a, b, c])


func test_confirm_dialog_two_choices_sit_in_the_footer_cancel_first() -> void:
	var d := ConfirmDialog.open(self, "Delete save?", "Sure?", "Delete", func(): pass, "Cancel", "Leave series", "danger")
	var footer := d.modal.footer
	var texts := footer.get_children().map(func(b): return (b as GiltButton).text)
	assert_array(texts).is_equal(["Cancel", "Delete"])
	assert_str(d.modal.eyebrow_label.text).is_equal("LEAVE SERIES")
	d.close(false)


func test_confirm_dialog_three_choices_stack() -> void:
	var d := ConfirmDialog.open_choices(self, "Leave?", "Sure?", [ConfirmDialog.choice("A", func(): pass, "primary"),
		ConfirmDialog.choice("B", func(): pass, "danger"), ConfirmDialog.choice("C")])
	var col := d.find_child("Choices", true, false) as VBoxContainer
	assert_int(col.get_child_count()).is_equal(3)
	assert_float((col.get_child(0) as Control).custom_minimum_size.x).is_equal(ConfirmDialog.STACK_W)
	d.close(false)
