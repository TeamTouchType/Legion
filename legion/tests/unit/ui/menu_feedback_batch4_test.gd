extends GdUnitTestSuite
## The owner's main-menu notes of 9 Dec 2026, batch 4 (design/ui-feedback-2026-12-09-menus.md): a modal's lone
## footer button is centred; the campaign panels (centred header, no close, no seed, centred buttons); the
## profile chooser (Profile, Customisation, Statistics) in place of the cog's Customisation and Statistics; the
## bigger back crumbs; the pennants' cards and top-aligned art, Join left of Host, "Practice" over Versus Bot;
## the menu bars' live gem count. Own saves directory and settings file; no Steam.

const SAVES := "user://test_saves_menu_batch4"
const PATH := "user://test_menu_batch4.cfg"

var _saved_dir := ""


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PATH
	SteamBridge.fake_friends = []
	_wipe()


func after_test() -> void:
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
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _host() -> Control:
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	add_child(host)
	auto_free(host)
	return host


func _menu() -> MainMenu:
	var mm := MainMenu.new(SessionOptions.new())
	_host().add_child(mm)
	return mm


func _spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


func _centre_x(c: Control) -> float:
	return c.get_global_rect().get_center().x


# ---------------------------------------------------------------- 1. one button: centred

func test_modal_lone_footer_button_is_centred_and_its_spacer_folds() -> void:
	# Arrange
	var m := GiltModal.new("", "Options", Vector2(460, 240))
	var sp := _spacer()
	m.footer.add_child(sp)
	var ok := GiltButton.new("Done", "primary")
	m.footer.add_child(ok)
	# Act
	m.open(_host())
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	assert_bool(m.footer_centred()).is_true()
	assert_int(m.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	assert_bool(sp.visible).is_false()
	assert_float(_centre_x(ok)).is_equal_approx(_centre_x(m.panel), 1.0)


func test_modal_second_button_restores_the_footer_alignment() -> void:
	# Arrange: a lone button, centred
	var m := GiltModal.new("", "Two", Vector2(460, 240))
	var sp := _spacer()
	m.footer.add_child(sp)
	m.footer.add_child(GiltButton.new("Close"))
	m.open(_host())
	assert_bool(m.footer_centred()).is_true()
	# Act: a second button joins
	m.footer.add_child(GiltButton.new("Defaults"))
	await await_idle_frame()
	await await_idle_frame()
	# Assert: back to the given alignment (the right), the spacer shown again
	assert_bool(m.footer_centred()).is_false()
	assert_int(m.footer.alignment).is_equal(BoxContainer.ALIGNMENT_END)
	assert_bool(sp.visible).is_true()


func test_modal_footer_with_other_content_keeps_its_alignment() -> void:
	# A status line beside the one button (the statistics' sync line) is not a lone button.
	var m := GiltModal.new("", "Stats", Vector2(460, 240))
	m.footer.add_child(Label.new())
	m.footer.add_child(_spacer())
	m.footer.add_child(GiltButton.new("Close"))
	m.open(_host())
	assert_bool(m.footer_centred()).is_false()
	assert_int(m.footer.alignment).is_equal(BoxContainer.ALIGNMENT_END)


func test_confirm_dialog_with_one_choice_centres_it() -> void:
	# Arrange / Act
	var d := ConfirmDialog.open_choices(_host(), "Lobby closed", "", [ConfirmDialog.choice("OK")], "Online")
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	assert_bool(d.modal.footer_centred()).is_true()
	assert_float(_centre_x(d.button_for("OK"))).is_equal_approx(_centre_x(d.modal.panel), 1.0)
	d.close(false)


func test_profile_dialog_save_is_centred() -> void:
	# Arrange / Act
	var mm := _menu()
	var d := mm.open_profile()
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	assert_bool(d.footer_centred()).is_true()
	assert_float(_centre_x(d.save_button)).is_equal_approx(_centre_x(d.panel), 1.0)


func test_campaign_options_done_is_centred() -> void:
	var mm := _menu()
	mm.pick("@campaign")
	var opts := mm.open_campaign_options()
	await await_idle_frame()
	await await_idle_frame()
	var done := opts.find_child("Done", true, false) as GiltButton
	assert_float(_centre_x(done)).is_equal_approx(_centre_x(opts.panel), 1.0)


# ---------------------------------------------------------------- 2. the campaign panels

func test_new_campaign_header_is_centred_without_close_or_seed_and_its_buttons_centred() -> void:
	# Arrange
	var mm := _menu()
	mm.campaign_seed = "ABCDEFGH"   # a seed set in Options is not shown on the panel
	# Act
	mm.pick("@campaign")
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_str(leaf.title_label.text).is_equal("New campaign")
	assert_bool(leaf.close_button.visible).is_false()
	assert_int(leaf.title_label.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_object(leaf.find_child("SeedCode", true, false)).is_null()
	assert_object(leaf.find_child("Seed", true, false)).is_null()
	assert_int(leaf.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	var a := leaf.find_child("Options", true, false) as Control
	var b := leaf.find_child("StartRun", true, false) as Control
	var mid := (a.get_global_rect().position.x + b.get_global_rect().end.x) / 2.0
	# Design review m14: the pair sits PAIR_NUDGE right of its node-bound centre (the ribbon's faded hairlines)
	assert_float(mid).is_equal_approx(_centre_x(leaf.panel) + MainMenu.PAIR_NUDGE, 1.0)


func test_current_campaign_header_is_centred_without_close_or_seed() -> void:
	# Arrange
	var cr := CampaignRun.create("WYRMHAWK")
	cr.save()
	var mm := _menu()
	# Act
	mm.pick("@campaign")
	# Assert
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_str(leaf.title_label.text).is_equal(MainMenu.CAMPAIGN_SAVED_TITLE)
	assert_bool(leaf.close_button.visible).is_false()
	assert_int(leaf.title_label.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_object(leaf.find_child("Seed", true, false)).is_null()
	assert_int(leaf.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)


func test_campaign_panel_without_close_still_goes_back_on_esc() -> void:
	var mm := _menu()
	mm.pick("@solo")
	mm.pick("@campaign")
	mm.step_back()
	assert_str(mm.page).is_equal("solo")


# ---------------------------------------------------------------- 3. the profile chooser

func test_profile_chooser_offers_profile_customisation_and_statistics() -> void:
	var mm := _menu()
	var pm := mm.open_profile_menu()
	assert_array(pm.rows.map(func(r): return r.label)).is_equal(["Profile", "Customisation", "History", "Statistics"])   # owner, 10 Dec 2026 (b) #13: History above Statistics
	assert_str(pm.title_label.text).is_equal(PlayerProfile.display_name())
	assert_bool(pm.close_button.visible).is_false()


func test_profile_chooser_profile_opens_the_profile_dialog() -> void:
	# Arrange
	var mm := _menu()
	var pm := mm.open_profile_menu()
	# Act
	pm.row_for("profile").pressed.emit()
	# Assert: the chooser gives way to the profile dialog
	assert_bool(mm.dialog_open()).is_true()
	assert_object(mm._dialog).is_instanceof(ProfileDialog)
	assert_bool(pm._closing).is_true()


func test_profile_chooser_customisation_and_statistics_open_centred_over_the_dim() -> void:
	for id in ["customisation", "stats"]:
		# Arrange
		var mm := _menu()
		var pm := mm.open_profile_menu()
		# Act
		pm.row_for(id).pressed.emit()
		# Assert
		assert_bool(mm.dialog_open()).override_failure_message(id).is_false()
		assert_str(mm._menu_leaf).is_equal(id)
		assert_bool(mm._scrim.visible).override_failure_message(id).is_true()
		assert_vector(mm._menu_center.position).is_equal(Vector2.ZERO)   # #21: the section centres itself (MenuLeaf.centre)
		# Esc returns to the menu.
		mm.step_back()
		assert_str(mm._menu_leaf).is_equal("")


func test_profile_chooser_esc_closes_it() -> void:
	var mm := _menu()
	var pm := mm.open_profile_menu()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	pm._unhandled_input(esc)
	assert_bool(mm.dialog_open()).is_false()


func test_cogs_no_longer_offer_customisation_or_statistics() -> void:
	var ids := MenuCog.ITEMS.map(func(it): return String(it[1]))
	assert_array(ids).not_contains(["customisation", "stats"])
	# Their panels are still built (the profile chooser opens them).
	var host := _host()
	for id in ["customisation", "stats"]:
		var p: Control = MenuCog.build_section(id, host)
		assert_object(p).override_failure_message(id).is_not_null()
		p.free()


# ---------------------------------------------------------------- 4. back crumbs

func test_back_crumbs_are_bigger() -> void:
	var page: MenuPage = auto_free(MenuPage.new("Play"))
	var bar: GiltTopBar = auto_free(GiltTopBar.new("Main menu", "Collection", false))
	assert_int(page.crumb.font_size).is_equal(GiltTopBar.BACK_PX)
	assert_int(bar.back_button.font_size).is_equal(GiltTopBar.BACK_PX)
	assert_int(GiltTopBar.BACK_PX).is_greater(14)


# ---------------------------------------------------------------- 5-7. the pennants

func test_pennant_art_is_the_named_cards() -> void:
	CardDB.ensure_loaded()
	for n in MainMenu.BANNER_CARDS:
		var id := int(MainMenu.BANNERS[n]["art"])
		assert_str(String(CardDB.get_def(id).get("name", "")).to_lower()) \
			.override_failure_message(n).is_equal(String(MainMenu.BANNER_CARDS[n]).to_lower())
		assert_bool(ResourceLoader.exists(CardArt.path_for(id))).override_failure_message(n).is_true()


func test_pennant_art_is_cut_from_the_top() -> void:
	var b: GiltBanner = auto_free(GiltBanner.new())
	assert_float(b.art_focus.y).is_equal(0.0)


func test_multiplayer_page_has_join_left_of_host() -> void:
	var mm := _menu()
	mm.pick("@online")
	var row := (mm.banners["join"] as Control).get_parent()
	assert_int((mm.banners["join"] as Control).get_index()).is_less(row.get_children().find(mm.banners["host"]))


func test_versus_bot_eyebrow_reads_practice() -> void:
	var mm := _menu()
	mm.pick("@solo")
	assert_str((mm.banners["bot"] as GiltBanner).eyebrow).is_equal("Practice")


# ---------------------------------------------------------------- 8. the gem count

func test_top_bar_counts_the_players_gems_live() -> void:
	# Arrange
	GemBank.set_total(1240)
	var mm := _menu()
	var gems := mm.top_bar.right_box.find_child("Gems", false, false) as GiltTopBar.GemCount
	assert_str(gems.label.text).is_equal("1,240")
	# Act: a claim elsewhere
	GemBank.add(35)
	await await_idle_frame()
	# Assert
	assert_str(gems.label.text).is_equal("1,275")


func test_menu_page_shows_the_gem_count_with_the_gem_art() -> void:
	var page: MenuPage = auto_free(MenuPage.new("Play"))
	var gems := page.account.find_child("Gems", false, false) as GiltTopBar.GemCount
	assert_object(gems).is_not_null()
	assert_object((gems.get_node("Gem") as TextureRect).texture).is_equal(load(GiltTopBar.GEM_ART))
	assert_str(gems.label.text).is_equal(GemBank.text(GemBank.total()))


func test_statistics_has_one_title_no_kicker_and_no_footer() -> void:
	# Design review M5, m7, m8: "Statistics", no kicker, no Close, no sync line (the × closes it)
	var d := StatsDialog.make()
	d.show_in(_host())
	assert_str(d.leaf.title_label.text).is_equal("Statistics")
	assert_bool(d.leaf.eyebrow_label.visible).is_false()
	assert_int(d.leaf.footer.get_child_count()).is_equal(0)
	assert_bool(d.leaf.footer.visible).is_false()
	assert_bool(d.leaf.close_button.visible).is_true()

func test_pennant_art_region_starts_at_the_top_and_fills_the_width() -> void:
	# A 1000 x 1500 card art in a 274 x 274 frame: cut from (just under) the top, the frame's aspect, nearly the
	# full width (ART_CUT off each side).
	var r := GiltBanner.art_region(Vector2(1000, 1500), Vector2(274, 274), Vector2(0.5, 0.0))
	var trim := 1000.0 * GiltBanner.ART_CUT
	assert_float(r.position.y).is_equal_approx(trim, 0.01)
	assert_float(r.size.x / r.size.y).is_equal_approx(1.0, 0.001)
	assert_float(r.position.x).is_equal_approx(trim, 0.01)
	assert_float(r.end.x).is_equal_approx(1000.0 - trim, 0.01)


func test_versus_bot_draft_moves_the_selection_and_closes_up_the_panel() -> void:
	# Arrange
	var mm := _menu()
	mm.pick("@bot")
	await await_idle_frame()
	await await_idle_frame()
	var leaf := mm.page_view.find_child("Leaf_bot", true, false) as MenuLeaf
	var start := leaf.find_child("Start", true, false) as Control
	var check := leaf.find_child("ChooseBotDeck", true, false) as Control
	assert_bool(leaf.body.is_ancestor_of(check)).is_true()
	assert_float(_centre_x(start)).is_equal_approx(_centre_x(leaf.panel), 1.0)
	# Owner, 10 Dec 2026, batch b (#18): nothing is preselected; Custom decks shows the check
	assert_bool(check.visible).is_false()
	mm._rows_decks.buttons[0].pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(check.visible).is_true()
	var h := leaf.rect.size.y
	# Act: the player clicks the Draft tile
	mm._rows_decks.buttons[1].pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	# Assert: Draft is the chosen tile, the check hides and the panel closes up (Start series still centred)
	assert_int(mm._rows_decks.selected).is_equal(1)
	assert_bool(mm._rows_decks.buttons[1].chosen).is_true()
	assert_bool(mm._rows_decks.buttons[0].chosen).is_false()
	assert_bool(check.visible).is_false()
	assert_float(leaf.rect.size.y).is_less(h - 20.0)
	assert_float(_centre_x(start)).is_equal_approx(_centre_x(leaf.panel), 1.0)
	# And back: Custom decks shows the check and the panel opens again
	mm._rows_decks.buttons[0].pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	assert_float(leaf.rect.size.y).is_equal_approx(h, 1.0)


func test_page_panels_are_titled_by_function_with_the_campaign_head() -> void:
	# Design review M8: no panel repeats its page's title; every page panel has the centred head without ×
	var mm := _menu()
	for p in ["bot", "host", "tutorial", "campaign"]:
		mm.open_page(p)
		var leaf := mm.page_view.find_child("Leaf_*", true, false) as MenuLeaf
		assert_str(leaf.title_label.text.to_upper()).override_failure_message(p).is_not_equal(String(MainMenu.PAGES[p][0]).to_upper())
		assert_bool(leaf.close_button.visible).override_failure_message(p).is_false()
		assert_int(leaf.title_label.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)


func test_menu_modals_have_no_bottom_close_and_no_kicker() -> void:
	# Design review M5, m7: the × closes Credits, Customisation, Settings and Statistics; titles alone
	var host := _host()
	for id in ["settings", "credits", "customisation", "stats"]:
		var p: Control = MenuCog.build_section(id, host)
		var leaf: MenuLeaf = p.leaf if p is StatsDialog else p
		assert_object(leaf.footer.find_child("Close", false, false)).override_failure_message(id).is_null()
		assert_bool(leaf.eyebrow_label.visible).override_failure_message(id).is_false()
		p.free()


func test_customisation_footer_is_preview_table_alone_centred() -> void:
	var leaf := MenuCog.build_section("customisation", _host()) as MenuLeaf
	leaf.open(_host())
	var buttons := leaf.footer.get_children().filter(func(c): return c is GiltButton and (c as Control).visible)
	assert_int(buttons.size()).is_equal(1)
	assert_str((buttons[0] as GiltButton).text).is_equal("Preview table")
	assert_bool(leaf.footer_centred()).is_true()


func test_cog_has_quit_at_the_top_level_and_on_the_pages() -> void:
	# Owner, 10 Dec 2026 (b), #37: "Add the quit to desktop option to the settings pop-up on the main menu" (batch 4
	# had left it out at the top level).
	var mm := _menu()
	mm.toggle_cog_menu()
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).contains(["quit"])
	mm.toggle_cog_menu()
	mm.pick("@play")
	mm.toggle_cog_menu()
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).contains(["quit"])


func test_profile_chooser_rows_sit_centred_as_a_block() -> void:
	# Design review M6: the widest row's icon-and-label block is centred; all rows start at the same x
	var pm: ProfileMenu = auto_free(ProfileMenu.new())
	var w := ProfileMenu.PANEL_W - pm.panel.padding.x - pm.panel.padding.z
	var widest := 0.0
	for r in pm.rows:
		widest = maxf(widest, r.content_width() - 2.0 * GiltDropdown.Row.INSET)
		assert_float(r.inset).is_equal(pm.rows[0].inset)
	assert_float(pm.rows[0].inset + widest / 2.0).is_equal_approx(w / 2.0, 1.0)


func test_pennant_descriptions_leave_no_word_alone_on_a_line() -> void:
	# Design review M7: every pennant's description wraps evenly (no one-word last line)
	var f := Gilt.body_font()
	for n in MainMenu.BANNERS:
		var w := (308.0 if n in ["tutorial", "solo", "online"] else MainMenu.ONLINE_BANNER_W) - 2.0 * GiltBanner.CLOTH_INSET - 2.0 * GiltBanner.CONTENT_PAD
		var lines := GiltBanner.balanced_lines(String(MainMenu.BANNERS[n]["desc"]), f, GiltBanner.DESC_PX, w)
		if lines.size() > 1:
			assert_int(lines[lines.size() - 1].split(" ").size()).override_failure_message(n + ": " + str(lines)).is_greater(1)

# ---------------------------------------------------------------- the card fan behind modals

func test_card_fan_stays_behind_the_dim_for_every_centred_section() -> void:
	# Arrange
	var mm := _menu()
	for id in ["settings", "credits", "customisation", "stats"]:
		# Act
		mm.pick(id)
		# Assert: shown, under the scrim (drawn after it), and holding still
		assert_bool(mm._showcase.visible).override_failure_message(id).is_true()
		assert_bool(mm._scrim.visible).override_failure_message(id).is_true()
		assert_bool(mm._scrim.is_greater_than(mm.card_fan)).is_true()
		assert_bool(mm.card_fan.is_paused()).override_failure_message(id).is_true()
		mm.step_back()
	assert_bool(mm.card_fan.is_paused()).is_false()


func test_card_fan_holds_still_under_dialogs_and_confirms() -> void:
	var mm := _menu()
	assert_bool(mm.card_fan.is_paused()).is_false()
	var pm := mm.open_profile_menu()
	assert_bool(mm.card_fan.is_paused()).is_true()
	assert_bool(pm.is_greater_than(mm.card_fan)).is_true()
	pm.pick("profile")
	assert_bool(mm.card_fan.is_paused()).is_true()
	mm.step_back()
	var d := ConfirmDialog.open_choices(mm, "Lobby closed", "", [ConfirmDialog.choice("OK")], "Online")
	assert_bool(mm.card_fan.is_paused()).is_true()
	d.close(false)
	assert_bool(mm.card_fan.is_paused()).is_false()


func test_a_splayed_fan_folds_when_a_modal_opens_without_the_pointer_moving() -> void:
	# Arrange: the pointer rests on the centre card; the fan splays
	var mm := _menu()
	await await_idle_frame()
	var fan := mm.card_fan
	var p: Vector2 = fan.holders[2].get_global_transform() * (MenuCardFan.CARD / 2.0)
	fan._pointer = p
	fan.update_pointer(p, 1.0)
	assert_bool(fan.splayed).is_true()
	# Act: a dialog opens from the keyboard (the pointer never moves)
	mm.open_profile_menu()
	fan._process(0.016)
	# Assert: folded at once
	assert_bool(fan.splayed).is_false()
	assert_object(fan.hovered).is_null()



# ---------------------------------------------------------------- design review 2 (N2, N4)

func test_saved_series_row_shows_numbers_only_no_bot_line_and_a_short_date() -> void:
	# Arrange
	var sv := {"id": "a", "mode": "bot", "best_of": 5, "game_no": 3, "names": ["Player", "Bot"], "scores": [2, 1],
		"saved_at": "2026-12-09T08:05:31"}
	var box: VBoxContainer = auto_free(VBoxContainer.new())
	# Act
	SavedSeriesList.add_to(box, [sv], func(_i, _m): pass, func(_i): pass)
	# Assert
	assert_array(box.find_children("*", "GiltPips", true, false)).is_empty()
	assert_str(SavedSeriesList.info_line(sv)).is_equal("Best of 5  ·  Game 4")
	assert_str((box.find_child("When", true, false) as Label).text).is_equal("9 Dec  ·  08:05")
	assert_str((box.find_child("Score", true, false) as Label).text).is_equal("2 — 1")


func test_saved_series_info_line_keeps_the_mode_when_the_names_do_not_say_it() -> void:
	var sv := {"mode": "steam", "best_of": 3, "game_no": 0}
	assert_str(SavedSeriesList.info_line(sv)).is_equal("Online  ·  Best of 3  ·  Game 1")
	assert_str(SavedSeriesList.when_text("not a date")).is_equal("not a date")


func test_saved_series_modal_is_centred() -> void:
	var mm := _menu()
	var cr := Series.new()
	cr.setup({"seed": 7, "best_of": 5, "deck_mode": "starter", "mode": "bot", "names": ["Player", "Bot"]})
	cr.submit(0, {"t": "pick_starter", "index": 0})
	cr.submit(1, {"t": "pick_starter", "index": 1})
	SeriesStore.save(cr)
	mm.pick("saves")
	await await_idle_frame()
	await await_idle_frame()
	var leaf := mm._menu_center.find_child("Leaf_saves", true, false) as MenuLeaf
	assert_float(_centre_x(leaf.panel)).is_equal_approx(800.0, 1.0)
	assert_float(leaf.panel.get_global_rect().get_center().y).is_equal_approx(500.0, 2.0)


func test_join_game_friends_panel_has_a_centred_title_and_shrinks_when_empty() -> void:
	# Arrange: no friends, Steam off (forced: GodotSteam connects when the machine's Steam client accepts it, and then
	# the panel would list that account's real online friends).
	SteamBridge.fake_friends = []
	var was_ok := SteamBridge._ok
	SteamBridge._ok = false
	# Act
	var fp: FriendsPanel = auto_free(FriendsPanel.new(func(_f): pass))
	SteamBridge._ok = was_ok
	# Assert
	var t := fp.find_child("HeadTitle", true, false) as Label
	assert_str(t.text).is_equal("Friends")
	assert_int(t.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
	assert_bool(fp.empty.visible).is_true()
	assert_float(fp.size.y).is_less(FriendsPanel.RECT.size.y / 2.0)


func test_join_game_title_stays_centred_without_a_count() -> void:
	SteamBridge.fake_friends = []
	var fp := FriendsPanel.new(func(_f): pass)
	_host().add_child(fp)
	await await_idle_frame()
	await await_idle_frame()
	var t := fp.find_child("HeadTitle", true, false) as Label
	assert_float(_centre_x(t)).is_equal_approx(_centre_x(fp), 1.0)
