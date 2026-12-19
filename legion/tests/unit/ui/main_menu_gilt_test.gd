extends GdUnitTestSuite
## Gilt menu redesign (owner, 5 Dec 2026; design/ui-redesign-2026-12-05.md) and the owner's feedback of
## 6 Dec 2026 (design/ui-feedback-2026-12-06.md M1-M9, Q1-Q3, C4): the main menu's items, the Continue
## banner and Current Series panel, the cog menu, the Play / Online / Host / Join / Versus Bot pages and
## their crumbs, the banners' live footers, the series pickers, the Open Seat invite, the friends list,
## the tagline, the LAN fields and the confirm dialog's layout. Uses its own saves directory and
## never presses anything that writes a settings file.

const SAVES := "user://test_saves_menu_gilt"

var _saved_dir := ""


func before_test() -> void:
	_saved_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES
	SteamBridge.fake_friends = []
	_wipe()


func after_test() -> void:
	NetSession.lan_enabled = false   # the LAN switch is left off, as shipped
	_wipe()
	SeriesStore.DIR = _saved_dir
	SteamBridge.fake_friends = []
	SteamBridge.join_handler = Callable()


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES)
	for fn in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute("%s/%s" % [SAVES, fn])
	CampaignRun.delete_save()   # in a sub folder of SAVES (campaign/run.json)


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


# ---------------------------------------------------------------- tree (owner M2-M4, M8, M9)

func test_root_items_are_continue_play_collection_settings_quit() -> void:
	# MM6 (owner, 7 Dec 2026): the Decks item reads Collection. Owner (9 Dec 2026): "Continue", above Play. Owner
	# (14 Dec 2026, #11): Settings above Quit.
	var labels := MainMenu.ROOT_ITEMS.map(func(it): return String(it[0]))
	# (19 Dec 2026): they stay in the list although the burger's menu has them too.
	assert_array(labels).is_equal(["Continue", "Play", "Collection", "Settings", "Quit"])


func test_menus_offer_no_options_decks_hot_seat_or_lan() -> void:
	var labels := MainMenu.ROOT_ITEMS.map(func(it): return String(it[0]))
	for p in MainMenu.PAGES:
		labels.append(String(MainMenu.PAGES[p][0]))
	for b in MainMenu.BANNERS:
		labels.append(String(MainMenu.BANNERS[b]["title"]))
	for it in MainMenu.COG_ITEMS:
		labels.append(String(it[0]))
	for gone in ["Options", "Decks", "Hot-seat", "Host LAN", "Join LAN"]:
		assert_array(labels).not_contains([gone])


func test_every_destination_is_reachable() -> void:
	# Pages: Play > (Tutorial, Solo > (Versus Bot, Campaign), Online > (Host Game, Join Game)); the cog's
	# sections and Quit (owner, 8 Dec 2026); Customisation and Statistics from the profile chooser (batch 4).
	for p in ["play", "online", "host", "join", "solo", "bot", "campaign", "tutorial"]:
		assert_bool(MainMenu.PAGES.has(p)).override_failure_message(p).is_true()
	var cog := MainMenu.COG_ITEMS.map(func(it): return String(it[1]))
	assert_array(cog).is_equal(["settings", "main_menu", "quit"])   # group N (11 Dec 2026): Credits from Settings' foot
	var prof := ProfileMenu.ITEMS.map(func(it): return String(it[1]))
	assert_array(prof).is_equal(["profile", "customisation", "history", "stats"])   # owner, 10 Dec 2026 (b) #13: History above Statistics


func test_items_have_no_sub_lines() -> void:
	# M3: no italic sub line under any item.
	_save_series()
	var mm := _menu()
	assert_int(mm.menu_items().size()).is_greater_equal(3)
	for it in mm.menu_items():
		assert_str(it.sub).override_failure_message(it.label_text).is_equal("")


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


func test_series_panel_lists_the_saves_in_a_centred_dimmed_modal() -> void:
	# Batch 4 (design review N2): the saved series list is a centred modal over the dim, like the other sections.
	_save_series()
	var mm := _menu()
	mm.series_panel.pressed.emit()
	assert_str(mm._menu_leaf).is_equal("saves")
	assert_bool(mm._scrim.visible).is_true()
	assert_bool(mm.card_fan.is_paused()).is_true()
	assert_object(mm._menu_center.find_child("SavedSeries", true, false)).is_not_null()
	mm.step_back()
	assert_str(mm._menu_leaf).is_equal("")
	assert_bool(mm._showcase.visible).is_true()


func test_collection_item_opens_the_decks_tab() -> void:
	# M4: one item opens the Decks page (its Decks tab); MM6 (7 Dec 2026): it reads Collection.
	var mm := _menu()
	var fired := [0]
	mm.decks_requested.connect(func(): fired[0] += 1)
	var decks: MenuItem = null
	for it in mm.menu_items():
		if it.label_text == "Collection":
			decks = it
	assert_object(decks).is_not_null()
	decks.pressed.emit()
	assert_int(fired[0]).is_equal(1)


func test_collection_target_still_opens_the_card_list() -> void:
	var mm := _menu()
	var fired := [false]
	mm.card_list_requested.connect(func(): fired[0] = true)
	mm.pick("cards")
	assert_bool(fired[0]).is_true()


# ---------------------------------------------------------------- pages (owner M8, M9)

func _banner(mm: MainMenu, n: String) -> GiltBanner:
	return mm.banners.get(n) as GiltBanner


func test_play_opens_its_banner_page() -> void:
	var mm := _menu()
	var play: MenuItem = mm.menu_items().filter(func(it): return it.label_text == "Play")[0]
	play.pressed.emit()
	assert_str(mm.page).is_equal("play")
	assert_bool(mm._root_view.visible).is_false()
	assert_array(mm.banners.keys()).contains_exactly(["tutorial", "solo", "online"])
	assert_str(mm.page_view.crumb.text).is_equal("Main menu")
	assert_str(mm.page_view.title.text).is_equal("PLAY")


func test_play_online_host_join_navigation_and_crumbs() -> void:
	var mm := _menu()
	mm.pick("@play")
	_banner(mm, "online").pressed.emit()
	assert_str(mm.page).is_equal("online")
	assert_array(mm.banners.keys()).contains_exactly(["join", "host"])   # batch 4: Join left, Host right
	assert_str(mm.page_view.crumb.text).is_equal("Play")
	_banner(mm, "host").pressed.emit()
	assert_str(mm.page).is_equal("host")
	assert_str(mm.page_view.crumb.text).is_equal("Multiplayer")
	assert_object(mm.page_view.find_child("Leaf_host_online", true, false)).is_not_null()
	# The crumb goes up one page at a time: Host -> Online -> Play -> the top level.
	mm.page_view.crumb.pressed.emit()
	assert_str(mm.page).is_equal("online")
	_banner(mm, "join").pressed.emit()
	assert_str(mm.page).is_equal("join")
	assert_str(mm.page_view.crumb.text).is_equal("Multiplayer")
	assert_object(mm.page_view.find_child("FriendsPanel", true, false)).is_not_null()
	mm.step_back()
	assert_str(mm.page).is_equal("online")
	mm.step_back()
	assert_str(mm.page).is_equal("play")
	mm.step_back()
	assert_str(mm.page).is_equal("")
	assert_bool(mm._root_view.visible).is_true()


func test_tutorial_and_versus_bot_banners_open_their_pages() -> void:
	var mm := _menu()
	mm.pick("@play")
	_banner(mm, "tutorial").pressed.emit()
	assert_str(mm.page).is_equal("tutorial")
	assert_object(mm.page_view.find_child("Lessons", true, false)).is_not_null()
	mm.back_out()
	# Owner (8 Dec 2026): Versus Bot is under Solo, beside the Campaign.
	_banner(mm, "solo").pressed.emit()
	assert_str(mm.page).is_equal("solo")
	assert_array(mm.banners.keys()).contains_exactly(["campaign", "bot"])
	_banner(mm, "bot").pressed.emit()
	assert_str(mm.page).is_equal("bot")
	assert_str(mm.page_view.crumb.text).is_equal("Single player")
	assert_object(mm.page_view.find_child("ChooseBotDeck", true, false)).is_not_null()


func test_page_panel_close_goes_up_one_page() -> void:
	var mm := _menu()
	mm.pick("@host")
	var leaf := mm.page_view.find_child("Leaf_host_online", true, false) as MenuLeaf
	leaf.close_button.pressed.emit()
	assert_str(mm.page).is_equal("online")


func test_banners_have_no_footer_and_carry_the_owners_lines() -> void:
	# Owner, 10 Dec 2026: the small text at the bottom of each pennant is gone; the line under the image is the owner's.
	SteamBridge.fake_friends = _friends()
	var mm := _menu()
	var want := {"tutorial": "Learn the game", "solo": "Play the bot", "online": "Play your friends",
		"campaign": "Begin the adventure", "bot": "Sharpen your skills", "host": "Setup a series",
		"join": "Join a friends lobby"}
	for page in ["@play", "@solo", "@online"]:
		mm.pick(page)
		assert_int(mm.banners.size()).override_failure_message(page).is_greater(1)
		for n in mm.banners:
			var b := mm.banners[n] as GiltBanner
			assert_str(b.footer).override_failure_message(n).is_empty()
			assert_str(b.description).override_failure_message(n).is_equal(want[n])
	assert_bool(mm.has_method("banner_footer")).is_false()
	assert_bool(mm.has_method("bot_record")).is_false()


func test_banner_lifts_and_lights_while_hot() -> void:
	var b: GiltBanner = auto_free(GiltBanner.new("Steam", "Online", null, "globe", "Host or join.", "", Gilt.GOLD))
	assert_float(b.self_modulate.a).is_equal_approx(GiltBanner.REST_ALPHA, 0.001)
	b.set_hot(true)
	assert_bool(b.is_hot()).is_true()
	assert_float(b.lift).is_equal(1.0)
	assert_float(b.self_modulate.a).is_equal(1.0)
	b.set_hot(false)
	assert_float(b.lift).is_equal(0.0)


# ---------------------------------------------------------------- the cog menu (owner M5)

func test_cog_opens_a_dropdown_with_settings_and_quit() -> void:
	# Owner, 9 Dec 2026, batch 4: Customisation and Statistics moved to the profile chooser. Owner, 10 Dec 2026
	# (b), #37: the top level's menu has Quit too (it was left out in batch 4, design review m5). Group N (11 Dec
	# 2026): Credits left for Settings' foot; Main menu is not offered on the front page itself.
	var mm := _menu()
	mm.cog.pressed.emit()
	assert_bool(mm.cog_menu_open()).is_true()
	var ids := mm.cog_menu.rows.map(func(r): return r.id)
	assert_array(ids).is_equal(["settings", "quit"])
	# Esc closes the dropdown first; the menu stays where it was.
	mm.step_back()
	assert_bool(mm.cog_menu_open()).is_false()
	assert_str(mm.page).is_equal("")


func test_cog_items_open_their_sections_over_the_dimmed_menu() -> void:
	var mm := _menu()
	for id in ["settings"]:
		mm.toggle_cog_menu()
		var row: GiltDropdown.Row = mm.cog_menu.rows.filter(func(r): return r.id == id)[0]
		row.pressed.emit()
		assert_bool(mm.cog_menu_open()).override_failure_message(id).is_false()
		assert_str(mm._menu_leaf).is_equal(id)
		assert_bool(mm._scrim.visible).override_failure_message(id).is_true()
		assert_vector(mm._menu_center.position).is_equal(Vector2.ZERO)   # #21: the section centres itself (MenuLeaf.centre)
		assert_int(mm._menu_center.get_child_count()).override_failure_message(id).is_equal(1)
		mm.step_back()
		assert_str(mm._menu_leaf).is_equal("")
		assert_int(mm._menu_center.get_child_count()).is_equal(0)
		assert_vector(mm._menu_center.position).is_equal(Vector2.ZERO)


func test_open_settings_shows_the_settings_form() -> void:
	var mm := _menu()
	mm.open_settings()
	assert_str(mm._menu_leaf).is_equal("settings")
	assert_object(mm.find_child("SettingsForm", true, false)).is_not_null()


# ---------------------------------------------------------------- set-up panels (host-game.png)

func test_series_pickers_edit_the_session_options() -> void:
	var opts := SessionOptions.new()
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	var p: Control = auto_free(mm._leaf_panel("bot"))
	var length := p.find_child("SeriesLength", true, false) as GiltSegments
	var decks := p.find_child("DeckMode", true, false) as DeckModePicker
	# Every series length the game supports, data-driven, labelled by number (owner Q1: 1 to 11).
	assert_int(length.buttons.size()).is_equal(SessionOptions.BEST_OF_CHOICES.size())
	assert_array(length.buttons.map(func(b): return b.text)).is_equal(["1", "3", "5", "7", "9", "11"])
	length.buttons[SessionOptions.BEST_OF_CHOICES.find(11)].pressed.emit()
	assert_int(int(opts.series["best_of"])).is_equal(11)
	# Custom decks / Draft only (owner: no Structure decks option), as two picture tiles; nothing preselected (owner,
	# 10 Dec 2026, batch b, #18) and the bot's deck box waits for Custom decks.
	assert_int(decks.buttons.size()).is_equal(2)
	assert_int(decks.selected).is_equal(-1)
	assert_bool(decks.buttons[0].chosen).is_false()
	assert_bool(decks.buttons[1].chosen).is_false()
	assert_str(String(opts.series["deck_mode"])).is_equal("")
	var bot_deck := p.find_child("ChooseBotDeck", true, false) as Control
	assert_bool(bot_deck.visible).is_false()
	decks.buttons[0].pressed.emit()
	assert_bool(bot_deck.visible).is_true()
	decks.buttons[1].pressed.emit()
	assert_str(String(opts.series["deck_mode"])).is_equal("draft")
	assert_bool(decks.buttons[1].chosen).is_true()
	assert_bool(decks.buttons[0].chosen).is_false()
	# A draft has no deck to choose for the bot.
	assert_bool(bot_deck.visible).is_false()


func test_best_of_choices_run_to_eleven() -> void:
	assert_array(SessionOptions.BEST_OF_CHOICES).is_equal([1, 3, 5, 7, 9, 11])
	assert_str(MainMenu.best_of_text(1)).is_equal("Single game")
	assert_str(MainMenu.best_of_text(11)).is_equal("Best of 11")


func test_start_banner_emits_the_session_request() -> void:
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var fired := [false]
	mm.bot_requested.connect(func(): fired[0] = true)
	var p: Control = auto_free(mm._leaf_panel("bot"))
	var start := p.find_child("Start", true, false) as GiltButton
	# #18: disabled until a deck or draft is chosen; #28: "Start duel"
	assert_str(start.text).is_equal("Start duel")
	assert_bool(start.disabled).is_true()
	start.pressed.emit()
	assert_bool(fired[0]).is_false()
	(p.find_child("DeckMode", true, false) as DeckModePicker).buttons[1].pressed.emit()
	assert_bool(start.disabled).is_false()
	start.pressed.emit()
	assert_bool(fired[0]).is_true()


func test_the_lan_panels_are_not_built_while_lan_is_switched_off() -> void:
	# Owner, 10 Dec 2026: LAN stays in the code but no player can reach it; hot-seat is gone for good.
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	assert_bool(NetSession.lan_enabled).is_false()
	for t in ["host_lan", "join_lan", "hotseat"]:
		assert_object(mm._leaf_panel(t)).override_failure_message(t).is_null()


func test_join_lan_reads_host_and_port() -> void:
	# Join LAN is not offered (owner M9, 10 Dec 2026): its panel exists only while the LAN switch is on.
	NetSession.lan_enabled = true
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
	NetSession.lan_enabled = true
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


func test_host_game_has_no_public_toggle_and_no_cancel() -> void:
	# Owner Q1 (friends-only lobbies) and M7; batch 4: no × either (the page panels' head: Esc and the crumb).
	var mm: MainMenu = auto_free(MainMenu.new(SessionOptions.new()))
	var p: MenuLeaf = auto_free(mm._leaf_panel("host_online"))
	assert_object(p.find_child("PublicLobby", true, false)).is_null()
	assert_object(p.footer.find_child("Cancel", true, false)).is_null()
	assert_bool(p.close_button.visible).is_false()
	assert_object(p.find_child("YouSeat", true, false)).is_not_null()
	assert_object(p.find_child("Start", true, false)).is_not_null()


func test_open_seat_invites_and_stays_on_the_host_screen() -> void:
	# M6 and the lobby (owner, 6 Dec 2026): the Open Seat only opens Steam's invite dialog for the open
	# lobby; the player stays on the Host Game screen and nothing starts.
	var mm := _menu()
	var closed := []
	mm.lobby_closed.connect(func(role): closed.append(role))
	mm.pick("@host")
	var seat := mm.page_view.find_child("OpenSeat", true, false) as GiltSeat
	assert_bool(seat.clickable).is_true()
	assert_int(seat.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	var invites := [0]
	var hosts := [0]
	mm.steam_invite_requested.connect(func(): invites[0] += 1)
	mm.steam_host_requested.connect(func(): hosts[0] += 1)
	seat.pressed.emit()
	assert_int(invites[0]).is_equal(1)
	assert_int(hosts[0]).is_equal(0)
	assert_str(mm.page).is_equal("host")
	assert_array(closed).is_empty()


# ---------------------------------------------------------------- the lobby (owner, 6 Dec 2026)

## A host lobby state as NetSession.lobby_state() gives it.
static func _host_state(joined: bool, ready: bool, guest_mode: String = "starter") -> Dictionary:
	return {"role": "host", "in_lobby": true, "best_of": 3, "deck_mode": "starter", "deck_modes": ["starter", guest_mode], "host_name": "Fergus",
		"guest_name": "Mira" if joined else "", "guest_joined": joined, "guest_ready": joined and ready,
		"can_start": joined and ready, "connected": true, "closed": false, "spectator": false,
		"host_avatar": null, "guest_avatar": null}


## A guest lobby state; `connected` false before the host's lobby view arrived.
static func _guest_state(connected: bool, best_of: int, deck_mode: String, ready: bool, guest_mode: String = "starter") -> Dictionary:
	return {"role": "guest", "in_lobby": connected, "best_of": best_of, "deck_mode": deck_mode,
		"deck_modes": [deck_mode, guest_mode] if connected else [],
		"host_name": "Mira", "guest_name": "Fergus", "guest_joined": connected, "guest_ready": ready,
		"can_start": false, "connected": connected, "closed": false, "spectator": false,
		"host_avatar": null, "guest_avatar": null}


func test_host_screen_opens_the_lobby_and_every_way_out_closes_it() -> void:
	# Arrange
	var mm := _menu()
	var opened := [0]
	var closed := []
	mm.lobby_opened.connect(func(): opened[0] += 1)
	mm.lobby_closed.connect(func(role): closed.append(role))
	# Act / Assert: opening the screen opens the lobby; the close button, the crumb and Esc close it
	mm.pick("@host")
	assert_int(opened[0]).is_equal(1)
	(mm.page_view.find_child("Leaf_host_online", true, false) as MenuLeaf).close_button.pressed.emit()
	assert_array(closed).is_equal(["host"])
	mm.pick("@host")
	mm.page_view.crumb.pressed.emit()
	mm.pick("@host")
	mm.step_back()
	assert_int(opened[0]).is_equal(3)
	assert_array(closed).is_equal(["host", "host", "host"])
	assert_str(mm.page).is_equal("online")


func test_host_lobby_waits_for_a_joined_and_ready_guest() -> void:
	# Arrange
	var mm := _menu()
	var starts := [0]
	mm.steam_host_requested.connect(func(): starts[0] += 1)
	mm.pick("@host")
	var start := mm.page_view.find_child("Start", true, false) as GiltButton
	var seat := mm.page_view.find_child("OpenSeat", true, false) as GiltSeat
	# Assert 1: nobody yet: disabled, pressing does nothing
	assert_bool(start.disabled).is_true()
	start.pressed.emit()
	assert_int(starts[0]).is_equal(0)
	# Act 2: a friend joins (not ready): the seat shows them, still disabled, no tick
	mm.set_lobby(_host_state(true, false))
	assert_str(seat.title).is_equal("Mira")
	assert_bool(seat.open).is_false()
	assert_bool(seat.clickable).is_false()
	assert_bool(seat.ready_mark).is_false()
	assert_bool(start.disabled).is_true()
	# Act 3: they ready up: the tick, Host Lobby enabled and starting
	mm.set_lobby(_host_state(true, true))
	assert_bool(seat.ready_mark).is_true()
	assert_bool(start.disabled).is_false()
	start.pressed.emit()
	assert_int(starts[0]).is_equal(1)
	# Act 4: a settings change un-readies them (the session resets it): disabled again
	mm.set_lobby(_host_state(true, false))
	assert_bool(start.disabled).is_true()
	# Act 5: they leave: the Open Seat again, clickable, disabled
	mm.set_lobby(_host_state(false, false))
	assert_str(seat.title).is_equal("Open Seat")
	assert_bool(seat.open).is_true()
	assert_bool(seat.clickable).is_true()
	assert_bool(seat.ready_mark).is_false()
	assert_bool(start.disabled).is_true()


func test_host_screen_without_steam_disables_the_seat_and_the_button() -> void:
	var mm := _menu()
	mm.pick("@host")
	mm.set_lobby({"role": "host", "steam": false})
	var seat := mm.page_view.find_child("OpenSeat", true, false) as GiltSeat
	assert_bool(seat.clickable).is_false()
	assert_float(seat.modulate.a).is_less(1.0)
	assert_bool((mm.page_view.find_child("Start", true, false) as GiltButton).disabled).is_true()


func test_guest_screen_shows_the_hosts_best_of_read_only_and_keeps_its_own_deck_choice() -> void:
	# Arrange
	var mm := _menu()
	var opened := [0]
	mm.lobby_opened.connect(func(): opened[0] += 1)
	var options_changed := [0]
	mm.series_options_changed.connect(func(): options_changed[0] += 1)
	# Act 1: joined, the host's lobby not here yet
	mm.open_guest_lobby()
	# Assert 1: the same Host Game screen, no lobby of its own, Ready up disabled, the host connecting
	assert_str(mm.page).is_equal("host")
	assert_str(mm.lobby_role).is_equal("guest")
	assert_int(opened[0]).is_equal(0)
	assert_object(mm.page_view.find_child("Start", true, false)).is_null()
	var ready_btn := mm.page_view.find_child("ReadyUp", true, false) as GiltButton
	assert_bool(ready_btn.disabled).is_true()
	var host_seat := mm.page_view.find_child("HostSeat", true, false) as GiltSeat
	assert_str(host_seat.sub).is_equal("Connecting…")
	assert_object(mm.page_view.find_child("OpenSeat", true, false)).is_null()
	var dm := mm.page_view.find_child("DeckMode", true, false) as DeckModePicker
	for t in dm.buttons:
		assert_bool(t.disabled).is_true()   # nothing to choose for until the host's lobby arrives
	# Act 2: the host's lobby: Best of 7, the host drafts (the guest has not chosen yet)
	mm.set_lobby(_guest_state(true, 7, "draft", false, ""))
	var bo := mm.page_view.find_child("SeriesLength", true, false) as GiltSegments
	# Assert 2: Best of shown and locked (nothing takes clicks); Decks is the guest's own (owner, 10 Dec 2026):
	# their choice, live; the host seated with the host's draft pictured; Ready up enabled
	assert_int(bo.selected).is_equal(SessionOptions.BEST_OF_CHOICES.find(7))
	for i in bo.buttons.size():
		assert_int(bo.buttons[i].mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
		assert_bool(bo.buttons[i].disabled).is_equal(i != bo.selected)
	assert_int(dm.selected).is_equal(-1)   # owner, 10 Dec 2026, batch b (#18): nothing preselected
	for t in dm.buttons:
		assert_int(t.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
		assert_bool(t.disabled).is_false()
		assert_bool(t.pending).is_true()
	assert_str(host_seat.title).is_equal("Mira")
	assert_bool(host_seat.open).is_false()
	assert_str(host_seat.deck_art).is_equal("draft")
	assert_bool(ready_btn.disabled).is_true()   # Ready up waits for the guest's own choice
	# Act 3: the host changes to Best of 3, Custom decks
	mm.set_lobby(_guest_state(true, 3, "starter", false, ""))
	# Assert 3: Best of followed; the guest's own deck choice and options were never touched
	assert_int(bo.selected).is_equal(SessionOptions.BEST_OF_CHOICES.find(3))
	assert_int(dm.selected).is_equal(-1)
	assert_str(host_seat.deck_art).is_equal("stack")
	assert_int(options_changed[0]).is_equal(0)


func test_guest_picks_their_own_deck_mode_until_ready() -> void:
	# Arrange
	var opts := SessionOptions.new()
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	add_child(mm)
	var options_changed := [0]
	mm.series_options_changed.connect(func(): options_changed[0] += 1)
	mm.open_guest_lobby()
	mm.set_lobby(_guest_state(true, 3, "starter", false, ""))
	var dm := mm.page_view.find_child("DeckMode", true, false) as DeckModePicker
	var you := mm.page_view.find_child("YouSeat", true, false) as GiltSeat
	var ready_btn := mm.page_view.find_child("ReadyUp", true, false) as GiltButton
	# Assert 0 (#18): nothing chosen: the seat shows the empty slot, Ready up waits
	assert_str(you.deck_art).is_equal("pending")
	assert_bool(ready_btn.disabled).is_true()
	# Act 1: the guest picks Draft
	dm.buttons[1].pressed.emit()
	# Assert 1: their option (Main sends it to the host), their seat pictures it at once, Ready up opens
	assert_str(String(opts.series["deck_mode"])).is_equal("draft")
	assert_int(options_changed[0]).is_equal(1)
	assert_str(you.deck_art).is_equal("draft")
	assert_bool(ready_btn.disabled).is_false()
	# Act 2: the host's echo, then they ready up
	mm.set_lobby(_guest_state(true, 3, "starter", false, "draft"))
	assert_str(you.deck_art).is_equal("draft")
	mm.set_lobby(_guest_state(true, 3, "starter", true, "draft"))
	# Assert 2: locked while ready, the choice still lit
	for t in dm.buttons:
		assert_bool(t.disabled).is_true()
		assert_int(t.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_bool(dm.buttons[1].chosen).is_true()
	assert_object(mm.page_view.find_child("Field_Yourdeck", true, false)).is_not_null()


func test_host_lobby_seats_picture_each_players_own_deck_choice() -> void:
	# Arrange
	var mm := _menu()
	mm.pick("@host")
	var host_seat := mm.page_view.find_child("YouSeat", true, false) as GiltSeat
	var seat := mm.page_view.find_child("OpenSeat", true, false) as GiltSeat
	# Assert 1: the host has not chosen yet (#18: the empty slot); the open seat none
	assert_str(host_seat.deck_art).is_equal("pending")
	assert_str(seat.deck_art).is_empty()
	# Act 1b: a guest who has not chosen joins: their seat shows the empty slot too
	var st := _host_state(true, false, "")
	st["deck_modes"] = ["", ""]
	mm.set_lobby(st)
	assert_str(seat.deck_art).is_equal("pending")
	# Act 2: the guest picks Draft
	mm.set_lobby(_host_state(true, false, "draft"))
	# Assert 2
	assert_str(seat.deck_art).is_equal("draft")
	# Act 3: the host switches to Draft
	(mm.page_view.find_child("DeckMode", true, false) as DeckModePicker).buttons[1].pressed.emit()
	assert_str(host_seat.deck_art).is_equal("draft")
	# Act 4: the guest leaves
	mm.set_lobby(_host_state(false, false))
	assert_str(seat.deck_art).is_empty()


func test_guest_ready_up_toggles_and_marks_their_seat() -> void:
	# Arrange
	var mm := _menu()
	var toggles := []
	mm.lobby_ready_toggled.connect(func(on): toggles.append(on))
	mm.open_guest_lobby()
	mm.set_lobby(_guest_state(true, 3, "starter", false))
	var btn := mm.page_view.find_child("ReadyUp", true, false) as GiltButton
	var you := mm.page_view.find_child("YouSeat", true, false) as GiltSeat
	assert_str(btn.text).is_equal("Ready up")
	(mm.page_view.find_child("DeckMode", true, false) as DeckModePicker).buttons[0].pressed.emit()   # #18
	# Act 1
	btn.pressed.emit()
	mm.set_lobby(_guest_state(true, 3, "starter", true))   # the host's echo
	# Assert 1
	assert_str(btn.text).is_equal("Unready")
	assert_bool(you.ready_mark).is_true()
	# Act 2
	btn.pressed.emit()
	mm.set_lobby(_guest_state(true, 3, "starter", false))
	# Assert 2
	assert_array(toggles).is_equal([true, false])
	assert_str(btn.text).is_equal("Ready up")
	assert_bool(you.ready_mark).is_false()


func test_guest_leaving_returns_to_online_and_leaves_the_lobby() -> void:
	var mm := _menu()
	var closed := []
	mm.lobby_closed.connect(func(role): closed.append(role))
	mm.open_guest_lobby()
	(mm.page_view.find_child("Leaf_host_online", true, false) as MenuLeaf).close_button.pressed.emit()
	assert_str(mm.page).is_equal("online")
	assert_array(closed).is_equal(["guest"])
	assert_str(mm.lobby_role).is_equal("host")   # the next Host Game is this player's own


func test_seat_set_player_swaps_the_portrait_and_ready_mark() -> void:
	var seat: GiltSeat = auto_free(GiltSeat.new("Open Seat", "Invite a friend", null, "user-plus", true))
	seat.set_player("Mira", "Guest", MainMenu.card_art(146))
	assert_object(seat.avatar).is_not_null()
	seat.ready_mark = true
	seat.set_player("Open Seat", "Invite a friend", null, "user-plus", true)
	assert_object(seat.avatar).is_null()
	assert_bool(seat.open).is_true()


func test_open_seat_hover_lights_it() -> void:
	var seat: GiltSeat = auto_free(GiltSeat.new("Open Seat", "Invite a friend", null, "user-plus", true))
	seat.clickable = true
	add_child(seat)
	seat._light(true)
	await get_tree().create_timer(0.3).timeout
	assert_float(seat.hover_k).is_equal_approx(1.0, 0.01)
	seat._light(false)
	await get_tree().create_timer(0.35).timeout
	assert_float(seat.hover_k).is_equal_approx(0.0, 0.01)


func test_invite_waits_for_the_lobby_then_opens_the_dialog() -> void:
	var main_script: GDScript = load("res://src/ui/main.gd")
	var stub := InviteStub.new()
	main_script.invite_when_hosted(get_tree(), stub, 2.0)
	await get_tree().process_frame
	assert_int(stub.invites).is_equal(0)
	stub.lobby_id = 77
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(stub.invites).is_equal(1)


## Stands in for a NetSession whose Steam lobby is being created.
class InviteStub extends RefCounted:
	var lobby_id := 0
	var invites := 0

	func invite_friend() -> void:
		invites += 1


# ---------------------------------------------------------------- Join Game (owner Q2)

## join-game.png's friends: Mira hosting, Old Tom in a series, Sable building a deck, two offline.
static func _friends() -> Array:
	return [
		{"id": 11, "name": "Old Tom", "state": "in_series", "game": 2, "best_of": 5},
		{"id": 12, "name": "Mira", "state": "hosting", "best_of": 3, "lobby_id": 9001},
		{"id": 13, "name": "Sable", "state": "deck_building"},
		{"id": 14, "name": "Ash", "state": "offline"},
		{"id": 15, "name": "Bryn", "state": "offline"},
	]


func test_join_lists_online_friends_with_join_on_hosts() -> void:
	SteamBridge.fake_friends = _friends()
	var joined := []
	var fp: FriendsPanel = auto_free(FriendsPanel.new(func(f): joined.append(int(f["id"]))))
	# Online friends only, hosting first (SteamBridge.friends() order).
	assert_array(fp.rows.map(func(r): return String(r.friend["name"]))).is_equal(["Mira", "Old Tom", "Sable"])
	assert_str(fp.count_label.text).is_equal("3 of 5")
	assert_bool(fp.empty.visible).is_false()
	assert_object(fp.rows[0].join_button).is_not_null()
	assert_object(fp.rows[1].join_button).is_null()
	assert_object(fp.rows[2].join_button).is_null()
	fp.rows[0].join_button.pressed.emit()
	assert_array(joined).is_equal([12])
	assert_object(FriendsPanel.dot_color(fp.rows[1].friend)).is_equal(FriendsPanel.DOT_BUSY)


func test_join_shows_the_empty_state_without_online_friends() -> void:
	SteamBridge.fake_friends = [{"id": 1, "name": "Ash", "state": "offline"}]
	var fp: FriendsPanel = auto_free(FriendsPanel.new(func(_f): pass))
	assert_int(fp.rows.size()).is_equal(0)
	assert_bool(fp.empty.visible).is_true()
	assert_str(fp.count_label.text).is_equal("0 of 1")


func test_join_button_joins_through_steam_bridge() -> void:
	SteamBridge.fake_friends = _friends()
	var got := []
	SteamBridge.join_handler = func(lobby: int, friend: int): got.append([lobby, friend])
	var mm := _menu()
	mm.pick("@join")
	var join := mm.page_view.find_child("Join", true, false) as BaseButton
	assert_object(join).is_not_null()
	join.pressed.emit()
	assert_array(got).is_equal([[9001, 12]])


func test_menu_sets_online_presence() -> void:
	SteamBridge.set_presence("deck_building")
	_menu()
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")


# ---------------------------------------------------------------- title block (M1) and fan (C4)

func test_tagline_sits_under_the_wordmark_at_its_width() -> void:
	var mm := _menu()
	var block: Control = mm.find_child("TitleBlock", true, false)
	var logo: GiltLogo = block.find_child("Logo", false, false)
	var tag: GiltTagline = block.find_child("Tagline", false, false)
	assert_str(tag.text).is_equal("RISE OF THE ORDER")
	assert_int(tag.get_index()).is_equal(logo.get_index() + 1)
	assert_float(tag.width).is_equal_approx(logo.ink_width(), 0.01)
	# The letters span the width exactly: the last glyph ends at `width`.
	var xs := tag.glyph_xs()
	var last := tag._font().get_string_size(tag.text[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x
	assert_float(xs[-1] + last).is_equal_approx(tag.width, 0.5)
	assert_float(xs[0]).is_equal(0.0)


func test_menu_fan_does_not_flip_on_hover() -> void:
	var mm := _menu()
	assert_int(mm.card_fan.cards.size()).is_equal(3)
	for c in mm.card_fan.cards:
		assert_bool(c.flip_on_hover).is_false()


# ---------------------------------------------------------------- pieces

func test_series_panel_words_and_pips() -> void:
	assert_str(MenuSeriesPanel.length_words(5)).is_equal("BEST OF 5")
	assert_str(MenuSeriesPanel.length_words(1)).is_equal("SINGLE GAME")
	assert_str(MenuSeriesPanel.length_words(9)).is_equal("BEST OF 9")
	assert_str(MenuSeriesPanel.length_words(11)).is_equal("BEST OF 11")
	assert_int(MenuSeriesPanel.wins_needed(3)).is_equal(2)
	assert_int(MenuSeriesPanel.wins_needed(7)).is_equal(4)


func test_showcase_picks_the_strongest_distinct_units() -> void:
	CardDB.ensure_loaded()
	var a := MenuCardFan.find_card("The Legendary Swordsman")
	var b := MenuCardFan.find_card("Chaos Witch")
	var c := MenuCardFan.find_card("Wukong, Monk of Agility")
	var ids := MenuCardFan.strongest([c, b, a, a, b], 3)
	assert_array(ids).is_equal([a, b, c])


func test_showcase_pool_is_three_cost_units_two_plus_arcane_and_three_cost_spirit() -> void:
	# Arrange / Act (owner, 7 Dec 2026)
	var pool := MenuCardFan.showcase_pool()
	# Assert: every card fits a rule, and the named examples are in or out
	assert_int(pool.size()).is_greater_equal(3)
	for id in pool:
		var d := CardDB.get_def(id)
		var cat := String(d["category"])
		var cost := int(d["cost"])
		var fits := (cat == "unit" and cost == 3) or (cat == "arcane" and cost >= 2) or (cat == "spirit" and cost == 3)
		assert_bool(fits).override_failure_message("%s (%s %d) is not a showcase card" % [d["name"], cat, cost]).is_true()
		assert_bool(CardDB.is_collectible(id)).is_true()
	assert_array(pool).contains([MenuCardFan.find_card("Chaos Witch"), MenuCardFan.find_card("The Legendary Swordsman"),
		MenuCardFan.find_card("Yamata, Apophis of the Flame")])
	assert_array(pool).not_contains([MenuCardFan.find_card("Sparky")])


func test_showcase_draws_three_different_pool_cards_at_random() -> void:
	# Arrange
	var pool := MenuCardFan.showcase_pool()
	var seen := {}
	# Act: twenty seeded draws
	for s in 20:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var ids := MenuCardFan.showcase_ids("", rng)
		# Assert: three distinct cards, all from the pool
		assert_int(ids.size()).is_equal(3)
		assert_int({ids[0]: 1, ids[1]: 1, ids[2]: 1}.size()).is_equal(3)
		for id in ids:
			assert_array(pool).contains([id])
			seen[id] = true
	# The draws vary (not a fixed trio), and the same seed gives the same three.
	assert_int(seen.size()).is_greater(6)
	var a := RandomNumberGenerator.new()
	a.seed = 7
	var b := RandomNumberGenerator.new()
	b.seed = 7
	assert_array(MenuCardFan.showcase_ids("", a)).is_equal(MenuCardFan.showcase_ids("", b))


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


func test_campaign_panel_start_run_starts_a_random_run_without_options() -> void:
	# Owner (9 Dec 2026): the panel reads "New campaign" with Options and Start run; no seed = random ("").
	var mm := _menu()
	mm.pick("@campaign")
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_str(leaf.title_label.text).is_equal("New campaign")
	var texts := leaf.footer.get_children().filter(func(c): return c is GiltButton).map(func(b): return (b as GiltButton).text)
	assert_array(texts).is_equal(["Options", "Start run"])
	assert_object(leaf.find_child("Seed", true, false)).is_null()
	assert_object(leaf.find_child("SeedCode", true, false)).is_null()
	var got := []
	mm.campaign_new_requested.connect(func(c): got.append(c))
	(leaf.find_child("StartRun", true, false) as BaseButton).pressed.emit()
	assert_array(got).is_equal([""])


func test_campaign_panel_is_smaller_than_before() -> void:
	var mm := _menu()
	mm.pick("@campaign")
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_float(leaf.rect.size.x).is_less(780.0)
	assert_float(leaf.rect.size.y).is_less(460.0)


func test_campaign_options_seed_is_used_by_start_run() -> void:
	# Arrange
	var mm := _menu()
	mm.pick("@campaign")
	var got := []
	mm.campaign_new_requested.connect(func(c): got.append(c))
	# Act: Options, a seed typed as a player would (lower case, the dash), Done, then Start run
	(mm.page_view.find_child("Options", true, false) as BaseButton).pressed.emit()
	assert_bool(mm.dialog_open()).is_true()
	var opts := mm.find_child("CampaignOptions", true, false) as GiltModal
	var seed := opts.find_child("Seed", true, false) as LineEdit
	seed.text = "abcd-efgh"
	seed.text_changed.emit(seed.text)
	(opts.find_child("Done", true, false) as BaseButton).pressed.emit()
	assert_bool(mm.dialog_open()).is_false()
	# Batch 4: the panel itself shows no seed (it lives in Options)
	assert_object(mm.page_view.find_child("SeedCode", true, false)).is_null()
	(mm.page_view.find_child("StartRun", true, false) as BaseButton).pressed.emit()
	# Assert
	assert_str(mm.campaign_seed).is_equal("ABCDEFGH")
	assert_array(got).is_equal(["ABCDEFGH"])


func test_campaign_options_empty_seed_is_random_and_esc_closes_the_dialog() -> void:
	var mm := _menu()
	mm.pick("@campaign")
	var opts := mm.open_campaign_options()
	var seed := opts.find_child("Seed", true, false) as LineEdit
	seed.text = "ABCD"
	seed.text_changed.emit(seed.text)
	seed.text = ""
	seed.text_changed.emit(seed.text)
	mm.step_back()
	# Esc closed the dialog only: the Campaign page stays.
	assert_bool(mm.dialog_open()).is_false()
	assert_str(mm.page).is_equal("campaign")
	assert_str(mm.campaign_seed).is_equal("")


# ---------------------------------------------------------------- owner's notes, 9 Dec 2026 (second pass)

func _save_run() -> void:
	var cr := CampaignRun.create("WYRMHAWK")
	cr.gold = 145
	cr.hp = 41
	cr.save()


func _texts(box: Node) -> Array:
	return box.get_children().filter(func(c): return c is GiltButton).map(func(b): return (b as GiltButton).text)


func test_campaign_panel_with_a_saved_run_offers_continue_and_abandon_only() -> void:
	# Arrange
	_save_run()
	var mm := _menu()
	var resumed := [0]
	mm.campaign_resume_requested.connect(func(): resumed[0] += 1)
	# Act
	mm.pick("@campaign")
	# Assert: the run's floor, HP and gold, centred (batch 4: no seed); Abandon (danger) and Continue (primary),
	# centred
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_str(leaf.title_label.text).is_equal(MainMenu.CAMPAIGN_SAVED_TITLE)
	var well := leaf.find_child("SavedRun", true, false) as HBoxContainer
	assert_int(well.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	for n in ["Floor", "HP", "Gold"]:
		assert_object(well.get_node_or_null(n)).override_failure_message(n).is_not_null()
	assert_object(leaf.find_child("Seed", true, false)).is_null()
	assert_array(_texts(leaf.footer)).is_equal(["Abandon", "Continue"])
	assert_int(leaf.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	assert_str((leaf.find_child("Abandon", true, false) as GiltButton).kind).is_equal("danger")
	assert_str((leaf.find_child("Continue", true, false) as GiltButton).kind).is_equal("primary")
	assert_object(leaf.find_child("StartRun", true, false)).is_null()
	assert_object(leaf.find_child("Options", true, false)).is_null()
	(leaf.find_child("Continue", true, false) as BaseButton).pressed.emit()
	assert_int(resumed[0]).is_equal(1)


func test_campaign_saved_run_gold_shows_a_coin_not_a_gem() -> void:
	_save_run()
	var mm := _menu()
	mm.pick("@campaign")
	var gold := mm.page_view.find_child("Gold", true, false) as HBoxContainer
	assert_object((gold.get_child(0) as TextureRect).texture).is_equal(Gilt.icon("coins"))
	assert_str((gold.get_child(1) as Label).text).is_equal("145")


func test_campaign_abandon_asks_then_deletes_the_save_and_shows_the_new_run_panel() -> void:
	# Arrange
	_save_run()
	var mm := _menu()
	mm.pick("@campaign")
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	# Act 1: Abandon asks first; nothing is deleted yet
	(leaf.find_child("Abandon", true, false) as BaseButton).pressed.emit()
	var confirm := mm.find_child("ConfirmDialog", true, false) as ConfirmDialog
	assert_object(confirm).is_not_null()
	assert_str(confirm.modal.title_label.text).is_equal("Abandon campaign?")
	assert_bool(CampaignRun.has_saved()).is_true()
	# Act 2: confirmed
	assert_bool(confirm.press("Abandon")).is_true()
	# Assert: the save is gone, the new-run panel shows, the top level's Continue is gone
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_str(mm.page).is_equal("campaign")
	var fresh := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_object(fresh).is_not_same(leaf)
	assert_str(fresh.title_label.text).is_equal("New campaign")
	assert_array(_texts(fresh.footer)).is_equal(["Options", "Start run"])
	assert_object(mm.continue_button).is_null()


func test_campaign_abandon_cancelled_keeps_the_run() -> void:
	_save_run()
	var mm := _menu()
	mm.pick("@campaign")
	var confirm := mm.confirm_abandon_campaign()
	assert_bool(confirm.press("Cancel")).is_true()
	assert_bool(CampaignRun.has_saved()).is_true()
	var leaf := mm.page_view.find_child("Leaf_campaign", true, false) as MenuLeaf
	assert_str(leaf.title_label.text).is_equal(MainMenu.CAMPAIGN_SAVED_TITLE)


func test_host_lobby_start_battle_is_centred() -> void:
	# Arrange / Act
	var mm := _menu()
	mm.pick("@host")
	await await_idle_frame()
	await await_idle_frame()
	# Assert: no spacer pushes it right; its centre is the panel's
	var leaf := mm.page_view.find_child("Leaf_host_online", true, false) as MenuLeaf
	var start := leaf.find_child("Start", true, false) as GiltButton
	assert_str(start.text).is_equal(MainMenu.HOST_START_TEXT)
	assert_int(leaf.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	assert_object(leaf.footer.get_node_or_null("Spacer")).is_null()
	assert_float(start.get_global_rect().get_center().x).is_equal_approx(leaf.panel.get_global_rect().get_center().x, 1.0)


func test_guest_lobby_ready_up_is_centred() -> void:
	var mm := _menu()
	mm.open_guest_lobby()
	await await_idle_frame()
	await await_idle_frame()
	var leaf := mm.page_view.find_child("Leaf_host_online", true, false) as MenuLeaf
	var ready_btn := leaf.find_child("ReadyUp", true, false) as GiltButton
	assert_int(leaf.footer.alignment).is_equal(BoxContainer.ALIGNMENT_CENTER)
	assert_float(ready_btn.get_global_rect().get_center().x).is_equal_approx(leaf.panel.get_global_rect().get_center().x, 1.0)
