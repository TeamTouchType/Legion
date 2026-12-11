extends GdUnitTestSuite
## Owner feedback of 10 Dec 2026 (b), group D2 (design/owner-feedback-2026-12-10b.md):
##   #17 the main menu's top icons name themselves (tooltips); #21 the settings modal is centred on every screen it
##   opens over; #36 (version: main_menu_identity_test); #37 Quit in the main menu's menu; #38 the burger in place of
##   the cog; #52-#54 one series, one campaign run and one multiplayer series can be continued: Continue's label and
##   target, the Saved games list, the box under the cards (the most recently played), the resume lobby.
## Uses its own saves directory and profile; never writes the player's files.

const SAVES := "user://test_saves_d2_1210b"
const PROFILE := "user://test_profile_d2_1210b.cfg"

var _saved_dir := ""


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	_wipe()


func after_test() -> void:
	NetSession.lan_enabled = false
	_wipe()
	SeriesStore.DIR = _saved_dir
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])
	CampaignRun.delete_save()
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)


## A screen like Main: 1600 x 1000 (or `sz`) with the game's theme.
func _screen(sz: Vector2 = Vector2(1600, 1000)) -> Control:
	var host := Control.new()
	host.size = sz
	host.theme = UIStyle.make_theme()
	add_child(host)
	auto_free(host)
	return host


func _menu() -> MainMenu:
	var mm := MainMenu.new(SessionOptions.new())
	_screen().add_child(mm)
	return mm


## Saves a series of `mode` at a checkpoint, stamped `saved_at`; returns its id.
func _save_series(mode: String, saved_at: String, names: Array = ["Ana", "Bot"], scores: Array = [1, 0]) -> String:
	var s := Series.new()
	s.setup({"seed": saved_at.hash() & 0xffff, "best_of": 3, "deck_mode": "starter", "mode": mode, "names": names})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)
	var p := "%s/%s.json" % [SAVES, s.save_id]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	d["saved_at"] = saved_at
	d["scores"] = scores
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return s.save_id


## Saves a campaign run stamped `saved_at`.
func _save_run(saved_at: String) -> void:
	var run := CampaignRun.create("WOODMAP1")
	run.save()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CampaignRun.path()))
	d["saved_at"] = saved_at
	var f := FileAccess.open(CampaignRun.path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ---------------------------------------------------------------- #38, #17: the burger and the tooltips

func test_menu_button_is_the_burger_with_a_tooltip() -> void:
	# Act
	var cog: MenuCog = auto_free(MenuCog.new())
	# Assert
	assert_str(cog.icon_name).is_equal("menu")
	assert_str(cog.tooltip_text).is_equal("Menu")
	assert_bool(ResourceLoader.exists("res://assets/icons/gilt/menu.svg")).is_true()


func test_main_menu_and_its_pages_wear_the_burger_and_name_their_top_icons() -> void:
	# Arrange
	var mm := _menu()
	# Assert: the top bar's menu button, gems and profile have tooltips
	assert_str(mm.cog.icon_name).is_equal("menu")
	assert_str(mm.cog.tooltip_text).is_equal("Menu")
	var gems := mm.top_bar.find_child("Gems", true, false) as Control
	assert_str(gems.tooltip_text).is_equal("Gems")
	var prof := mm.top_bar.find_child("Profile", true, false) as Control
	assert_str(prof.tooltip_text).is_equal(MainMenu.PROFILE_TIP)
	assert_int(prof.mouse_filter).is_not_equal(Control.MOUSE_FILTER_IGNORE)
	# A page's menu button too.
	mm.open_page("play")
	assert_str(mm.page_view.cog.icon_name).is_equal("menu")


# ---------------------------------------------------------------- #37: Quit in the main menu's menu

func test_main_menu_menu_offers_quit_at_the_top_level() -> void:
	# Arrange
	var mm := _menu()
	# Act
	mm.toggle_cog_menu()
	# Assert: Settings and Quit (group N: Credits opens from Settings; no Main menu on the front page), Quit with the
	# other menus' Quit icon
	assert_array(mm.cog_menu.rows.map(func(r): return r.id)).is_equal(["settings", "quit"])
	assert_str(String(MainMenu.COG_ITEMS[2][2])).is_equal("x")


# ---------------------------------------------------------------- #21: centred everywhere

func test_main_menu_settings_is_centred_on_the_screen() -> void:
	# Arrange
	var mm := _menu()
	# Act
	mm.pick("settings")
	await _frames(3)
	# Assert
	var leaf := mm._menu_center.find_child("Leaf_settings", true, false) as MenuLeaf
	var r := leaf.panel.get_global_rect()
	assert_float(r.get_center().x).is_equal_approx(800.0, 1.0)
	assert_float(r.get_center().y).is_equal_approx(500.0, 1.0)
	# It fits its content (as laid out with the game's theme), no taller than its design rect.
	assert_float(r.size.y).is_equal_approx(ceilf(leaf.panel.get_combined_minimum_size().y), 1.0)
	assert_float(r.size.y).is_less_equal(MainMenu.LEAF_RECTS["settings"].size.y)


func test_settings_from_a_menu_button_on_another_screen_is_centred() -> void:
	# Arrange: a screen like the campaign map (its own MenuCog), and a wider one (a 16:9 window)
	for sz in [Vector2(1600, 1000), Vector2(1778, 1000)]:
		var scr := _screen(sz)
		var cog := MenuCog.new()
		scr.add_child(cog)
		# Act
		cog.open_section("settings")
		await _frames(3)
		# Assert
		var leaf := cog.section.panel as MenuLeaf
		var r := leaf.panel.get_global_rect()
		assert_float(r.get_center().x).override_failure_message(str(sz)).is_equal_approx(sz.x / 2.0, 1.0)
		assert_float(r.get_center().y).override_failure_message(str(sz)).is_equal_approx(sz.y / 2.0, 1.0)
		cog.section.close()


func test_credits_customisation_and_statistics_are_centred_too() -> void:
	for id in ["credits", "customisation", "stats"]:
		# Arrange
		var mm := _menu()
		# Act
		mm.pick(id)
		await _frames(3)
		# Assert
		var leaf: MenuLeaf = null
		for n in mm._menu_center.find_children("*", "MenuLeaf", true, false):
			leaf = n
		assert_object(leaf).override_failure_message(id).is_not_null()
		var c := leaf.panel.get_global_rect().get_center()
		assert_float(c.x).override_failure_message(id).is_equal_approx(800.0, 1.0)
		assert_float(c.y).override_failure_message(id).is_equal_approx(500.0, 1.0)


# ---------------------------------------------------------------- #53: one of each kind

func test_series_store_keeps_one_save_per_kind() -> void:
	# Arrange: two bot series and one online series
	var first := _save_series("bot", "2026-12-10T08:00:00")
	var online := _save_series("steam", "2026-12-10T08:30:00", ["Ana", "Mira"])
	# Act
	var second := _save_series("bot", "2026-12-10T09:00:00", ["Ana", "Bot"])
	# Assert: the new bot series replaced the older one; the online series stays
	var ids := SeriesStore.list().map(func(sv): return String(sv["id"]))
	assert_array(ids).contains_exactly_in_any_order([second, online])
	assert_bool(ids.has(first)).is_false()
	assert_str(SeriesStore.kind_of("steam")).is_equal(SavedGames.KIND_ONLINE)
	assert_str(SeriesStore.kind_of("lan")).is_equal(SavedGames.KIND_ONLINE)
	assert_str(SeriesStore.kind_of("bot")).is_equal(SavedGames.KIND_SERIES)


func test_saved_games_lists_each_kind_most_recent_first() -> void:
	# Arrange
	_save_series("bot", "2026-12-10T08:00:00")
	_save_series("steam", "2026-12-10T10:00:00", ["Ana", "Mira"])
	_save_run("2026-12-10T09:00:00")
	# Act
	var games := SavedGames.entries()
	# Assert
	assert_array(games.map(func(e): return String(e["kind"]))).is_equal(
		[SavedGames.KIND_ONLINE, SavedGames.KIND_CAMPAIGN, SavedGames.KIND_SERIES])
	assert_str(String(games[1]["title"])).is_equal(CampaignRun.TITLE)
	assert_str(SavedGames.continue_label(games)).is_equal("Continue")


func test_continue_label_names_the_one_game() -> void:
	assert_str(SavedGames.continue_label([])).is_equal("")
	assert_str(SavedGames.continue_label([{"kind": SavedGames.KIND_SERIES}])).is_equal("Continue series")
	assert_str(SavedGames.continue_label([{"kind": SavedGames.KIND_ONLINE}])).is_equal("Continue series")
	assert_str(SavedGames.continue_label([{"kind": SavedGames.KIND_CAMPAIGN}])).is_equal("Continue campaign")


func test_continue_with_only_a_series_resumes_it() -> void:
	# Arrange
	var id := _save_series("bot", "2026-12-10T08:00:00")
	var mm := _menu()
	var got := []
	mm.resume_requested.connect(func(i, m): got.append([i, m]))
	# Act
	assert_str(mm.continue_button.label_text).is_equal("Continue series")
	mm.continue_button.pressed.emit()
	# Assert
	assert_array(got).is_equal([[id, "bot"]])
	assert_str(mm._menu_leaf).is_equal("")


func test_continue_with_only_a_campaign_resumes_the_run() -> void:
	# Arrange
	_save_run("2026-12-10T08:00:00")
	var mm := _menu()
	var got := [0]
	mm.campaign_resume_requested.connect(func(): got[0] += 1)
	# Act
	assert_str(mm.continue_button.label_text).is_equal("Continue campaign")
	mm.continue_button.pressed.emit()
	# Assert
	assert_int(got[0]).is_equal(1)


func test_continue_with_several_games_opens_saved_games() -> void:
	# Arrange
	_save_series("bot", "2026-12-10T08:00:00")
	_save_series("steam", "2026-12-10T08:10:00", ["Ana", "Mira"])
	_save_run("2026-12-10T09:00:00")
	var mm := _menu()
	var got := []
	mm.resume_requested.connect(func(i, m): got.append(i))
	# Act
	assert_str(mm.continue_button.label_text).is_equal("Continue")
	mm.continue_button.pressed.emit()
	await _frames(2)
	# Assert: nothing resumed; the modal titled Saved games, a row per game, the campaign's own row
	assert_array(got).is_empty()
	assert_str(mm._menu_leaf).is_equal("saves")
	var leaf := mm._menu_center.find_child("Leaf_saves", true, false) as MenuLeaf
	assert_str(leaf.title_label.text).is_equal("Saved games")
	var rows := leaf.body.get_children().filter(func(c): return c is SavedSeriesList.Row).map(func(c): return String(c.name))
	assert_array(rows).is_equal(["SavedCampaign", "SavedOnline", "SavedSeries"])   # the most recently played first
	var c := leaf.panel.get_global_rect().get_center()
	assert_float(c.x).is_equal_approx(800.0, 1.0)
	assert_float(c.y).is_equal_approx(500.0, 1.0)


func test_saved_games_campaign_row_resumes_and_its_delete_asks_to_abandon() -> void:
	# Arrange
	_save_series("bot", "2026-12-10T08:00:00")
	_save_run("2026-12-10T09:00:00")
	var mm := _menu()
	mm.pick("saves")
	var row := mm._menu_center.find_child("SavedCampaign", true, false)
	var got := [0]
	mm.campaign_resume_requested.connect(func(): got[0] += 1)
	# Act 1
	(row.find_child("Resume", true, false) as GiltButton).pressed.emit()
	# Assert 1
	assert_int(got[0]).is_equal(1)
	# Act 2: Abandon asks first; confirming abandons the run and the list keeps the series only
	(row.find_child("Abandon", true, false) as GiltButton).pressed.emit()
	assert_object(mm._abandon_confirm).is_not_null()
	mm.abandon_campaign()
	await _frames(2)
	# Assert 2
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_str(mm._menu_leaf).is_equal("saves")
	assert_object(mm._menu_center.find_child("SavedCampaign", true, false)).is_null()
	assert_str(mm.continue_button.label_text).is_equal("Continue series")


# ---------------------------------------------------------------- #52, #54: the box under the cards

func test_box_shows_the_most_recently_played_game() -> void:
	# Arrange: the run is newer than the series
	_save_series("bot", "2026-12-10T08:00:00")
	_save_run("2026-12-10T09:00:00")
	# Act
	var mm := _menu()
	# Assert
	assert_object(mm.series_panel).is_not_null()
	assert_str(mm.series_panel.kind).is_equal(SavedGames.KIND_CAMPAIGN)
	assert_int(mm.series_panel.stack).is_equal(2)
	assert_vector(mm.series_panel.position).is_equal(MainMenu.SERIES_POS)


func test_box_shows_a_multiplayer_series_with_its_opponent_and_score() -> void:
	# Arrange
	_save_series("steam", "2026-12-10T08:00:00", ["Ana", "Mira"], [2, 1])
	# Act
	var mm := _menu()
	# Assert
	assert_str(mm.series_panel.kind).is_equal(SavedGames.KIND_ONLINE)
	assert_array(mm.series_panel.save["names"]).is_equal(["Ana", "Mira"])
	assert_array((mm.series_panel.save["scores"] as Array).map(func(x): return int(x))).is_equal([2, 1])
	assert_str(String(MenuSeriesPanel.KIND_WORDS[SavedGames.KIND_ONLINE])).is_equal("ONLINE SERIES")


func test_box_campaign_figures_are_floor_hp_and_gold() -> void:
	var stats := MenuSeriesPanel.campaign_stats({"floor": 3, "floors": 12, "hp": 41, "max_hp": 60, "gold": 75})
	assert_array(stats.map(func(s): return s[0])).is_equal(["crown", "heart", "coins"])
	assert_array(stats.map(func(s): return s[1])).is_equal(["3 / 12", "41 / 60", GemBank.text(75)])


func test_box_click_opens_saved_games() -> void:
	_save_run("2026-12-10T09:00:00")
	var mm := _menu()
	mm.series_panel.pressed.emit()
	assert_str(mm._menu_leaf).is_equal("saves")


# ---------------------------------------------------------------- #53: the resume lobby

func test_resuming_a_multiplayer_series_opens_its_locked_lobby() -> void:
	# Arrange
	var id := _save_series("steam", "2026-12-10T08:00:00", ["Ana", "mira"], [1, 0])
	var mm := _menu()
	var opened := [0]
	mm.lobby_opened.connect(func(): opened[0] += 1)
	# Act: Continue (the one game) goes to its lobby
	mm.continue_button.pressed.emit()
	await _frames(2)
	# Assert: the Host Game screen as the host, the lobby opened for this save
	assert_str(mm.page).is_equal("host")
	assert_int(opened[0]).is_equal(1)
	assert_str(mm.lobby_resume_id()).is_equal(id)
	# Best of locked on the save's 3: only its segment lit, nothing takes clicks
	var bo := mm._rows_best_of
	assert_int(SessionOptions.BEST_OF_CHOICES[bo.selected]).is_equal(3)
	for b in bo.buttons:
		assert_int(b.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	# Decks locked on the save's deck
	for t in mm._rows_decks.buttons:
		assert_int(t.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int(mm._rows_decks.selected).is_equal(DeckModePicker.index_of("starter"))
	# The saved opponent's seat invites; the score stands between the seats; Resume series
	assert_str(mm.lobby_seat.title).is_equal("Mira")
	assert_bool(mm.lobby_seat.clickable).is_true()
	assert_str((mm.page_view.find_child("Versus", true, false) as Label).text).is_equal("1 — 0")
	assert_str(mm.lobby_button.text).is_equal(MainMenu.RESUME_START_TEXT)
	assert_bool(mm.lobby_button.disabled).is_true()
	# Leaving the screen forgets the resume.
	mm.back_out()
	assert_str(mm.lobby_resume_id()).is_equal("")


func test_the_resume_lobby_follows_the_net_state() -> void:
	# Arrange
	_save_series("steam", "2026-12-10T08:00:00", ["Ana", "Mira"], [1, 0])
	var mm := _menu()
	mm.continue_button.pressed.emit()
	# Act: the saved opponent joined and is ready
	mm.set_lobby({"role": "host", "in_lobby": true, "best_of": 3, "deck_mode": "starter", "deck_modes": ["starter", "starter"],
		"host_name": "Ana", "guest_name": "Mira", "guest_joined": true, "guest_ready": true, "can_start": true,
		"connected": true, "closed": false, "spectator": false, "resume": true, "scores": [1, 0]})
	# Assert
	assert_str(mm.lobby_seat.title).is_equal("Mira")
	assert_bool(mm.lobby_seat.ready_mark).is_true()
	assert_bool(mm.lobby_button.disabled).is_false()


func test_a_guest_in_someone_elses_saved_series_is_told_they_can_watch() -> void:
	# Arrange
	var mm := _menu()
	mm.open_guest_lobby()
	# Act
	mm.set_lobby({"role": "guest", "in_lobby": true, "best_of": 3, "deck_mode": "starter", "deck_modes": ["starter", "draft"],
		"host_name": "Ana", "guest_name": "Mira", "guest_joined": false, "guest_ready": false, "can_start": false,
		"connected": true, "closed": false, "spectator": true, "resume": true, "scores": [2, 1]})
	# Assert
	assert_str(mm.status_label.text).is_equal(MainMenu.RESUME_SPECTATOR_TEXT % "Mira")
	assert_bool(mm.lobby_button.disabled).is_true()
	assert_str((mm.page_view.find_child("Versus", true, false) as Label).text).is_equal("2 — 1")


func test_the_saved_opponent_as_guest_sees_the_save_locked_and_can_ready() -> void:
	# Arrange
	var mm := _menu()
	mm.open_guest_lobby()
	# Act
	mm.set_lobby({"role": "guest", "in_lobby": true, "best_of": 5, "deck_mode": "starter", "deck_modes": ["starter", "draft"],
		"host_name": "Ana", "guest_name": "Mira", "guest_joined": true, "guest_ready": false, "can_start": false,
		"connected": true, "closed": false, "spectator": false, "resume": true, "scores": [0, 1]})
	# Assert: their deck is the save's draft, locked; Ready up open
	assert_int(mm._rows_decks.selected).is_equal(DeckModePicker.index_of("draft"))
	for t in mm._rows_decks.buttons:
		assert_int(t.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_bool(mm.lobby_button.disabled).is_false()
	assert_str(mm.lobby_seat.deck_art).is_equal("draft")


func test_a_new_series_asks_before_replacing_a_saved_one() -> void:
	# Arrange
	_save_series("bot", "2026-12-10T08:00:00")
	var mm := _menu()
	var started := [0]
	# Act 1: a saved series of the same kind: asked first
	mm._start_or_replace(SavedGames.KIND_SERIES, func(): started[0] += 1)
	# Assert 1
	assert_int(started[0]).is_equal(0)
	var dlg: ConfirmDialog = null
	for c in mm.get_children():
		if c is ConfirmDialog:
			dlg = c
	assert_object(dlg).is_not_null()
	# Act 2: no multiplayer series saved: it starts at once
	mm._start_or_replace(SavedGames.KIND_ONLINE, func(): started[0] += 1)
	# Assert 2
	assert_int(started[0]).is_equal(1)


# ---------------------------------------------------------------- hot-seat and LAN gone (owner, 10 Dec 2026)

func test_a_hot_seat_save_of_an_older_build_is_deleted_when_the_saves_are_listed() -> void:
	# Arrange: a bot series, and a copy of it the way an older build wrote a hot-seat series (mode "local")
	var bot := _save_series("bot", "2026-12-10T08:00:00")
	var hot_id := "hotseat_save"
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [SAVES, bot]))
	d["save_id"] = hot_id
	d["cfg"]["mode"] = "local"
	d["saved_at"] = "2026-12-10T09:00:00"
	var path := "%s/%s.json" % [SAVES, hot_id]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	assert_bool(FileAccess.file_exists(path)).is_true()
	# Act
	var games := SavedGames.entries()
	# Assert: it is not offered, cannot be loaded and its file is gone; the bot series is untouched
	assert_array(games.map(func(e): return String(e["id"]))).is_equal([bot])
	assert_bool(FileAccess.file_exists(path)).is_false()
	assert_object(SeriesStore.load_series(hot_id)).is_null()


func test_a_lan_save_is_hidden_while_lan_is_switched_off_and_kept_on_disk() -> void:
	# Arrange
	var lan := _save_series("lan", "2026-12-10T09:00:00", ["Ana", "Mira"])
	var bot := _save_series("bot", "2026-12-10T08:00:00")
	assert_bool(NetSession.lan_enabled).is_false()
	# Act / Assert: hidden, the file stays
	assert_array(SavedGames.entries().map(func(e): return String(e["id"]))).is_equal([bot])
	assert_bool(FileAccess.file_exists("%s/%s.json" % [SAVES, lan])).is_true()
	# Act / Assert: back when LAN is switched on
	NetSession.lan_enabled = true
	var ids := SavedGames.entries().map(func(e): return String(e["id"]))
	NetSession.lan_enabled = false
	assert_array(ids).contains_exactly_in_any_order([lan, bot])
