extends "res://tests/integration/qa/qa_net_base.gd"
## The Host Game screen's lobby (owner feedback 6 Dec 2026): a host opened "on hold" waits in a lobby;
## a friend joins and sees the host's settings (a lobby view, no series content); Ready up reaches the
## host; the host may start only once the guest has joined and is ready; a settings change after the
## guest readied un-readies them (Best of; each player's deck or draft is their own, 10 Dec 2026) and the series
## starts with the latest settings; a guest leaving frees
## the seat and gates the start again; the host leaving closes the lobby for the guest. Over real ENet
## on localhost (NetSession.host_enet with `hold`; the Steam transport shares every lobby path).

const LOBBY_CFG := {"seed": 41, "best_of": 3, "deck_mode": "starter"}


func port() -> int:
	return 24841


## Hosts a held lobby and lets the client join; returns once the client has the host's lobby view.
func _lobby(cfg: Dictionary = LOBBY_CFG) -> void:
	assert_str(host.host_enet(port(), cfg.duplicate(true), true)).is_empty()
	assert_str(client.join_enet("127.0.0.1", port())).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and client.in_lobby)) \
		.override_failure_message("the client never received the host's lobby view").is_true()


## The guest readies (`on`); a guest who has not chosen a deck or draft picks Custom decks first (owner, 10 Dec 2026,
## batch b, #18: nothing is preselected and a guest readies only once chosen).
func _ready_up(on: bool = true) -> void:
	if on and client.my_lobby_deck_mode == "":
		client.set_lobby_deck_mode("starter")
		assert_bool(await _wait(func(): return host.guest_deck_mode == "starter")).is_true()
	client.set_lobby_ready(on)
	assert_bool(await _wait(func(): return host.guest_ready == on and bool(client.lobby_state()["guest_ready"]) == on)) \
		.override_failure_message("the guest's ready (%s) never reached both sides" % on).is_true()


func test_held_host_waits_in_a_lobby_and_shows_as_hosting() -> void:
	# Act
	assert_str(host.host_enet(port(), LOBBY_CFG.duplicate(true), true)).is_empty()
	# Assert: a lobby, no series under way, friends see "Hosting · Best of 3"
	assert_bool(host.in_lobby).is_true()
	assert_bool(host.is_active()).is_false()
	assert_array(host.presence_now()).is_equal(["hosting", {"best_of": 3, "lobby_id": 0}])
	assert_str(host.start_lobby_series()).is_equal("No one has joined yet.")
	assert_bool(host.lobby_can_start()).is_false()


func test_the_joined_guest_gets_a_lobby_view_without_series_content() -> void:
	# Act
	await _lobby()
	# Assert: the lobby stage, the settings, both names; no deck choice, decks or match
	var v := cview()
	assert_str(String(v["stage"])).is_equal(NetSession.LOBBY_STAGE)
	assert_int(int(v["best_of"])).is_equal(3)
	assert_str(String(v["deck_mode"])).is_equal("starter")
	assert_array(v["names"]).is_equal(["Host", "Guest"])
	for k in ["starters", "draft", "deck", "match", "tel_ids"]:
		assert_bool(v.has(k)).override_failure_message("lobby view leaks '%s'" % k).is_false()
	var st := client.lobby_state()
	assert_bool(st["connected"]).is_true()
	assert_bool(st["guest_joined"]).is_true()
	assert_bool(st["guest_ready"]).is_false()
	assert_str(String(host.lobby_state()["guest_name"])).is_equal("Guest")
	assert_bool(client.is_active()).is_false()
	assert_array(client.presence_now()).is_equal(["online", {}])


func test_the_start_is_gated_until_the_guest_is_ready() -> void:
	# Arrange
	await _lobby()
	# Act / Assert 1: joined but not ready
	assert_bool(host.lobby_can_start()).is_false()
	assert_str(host.start_lobby_series()).is_equal("Your guest is not ready.")
	assert_bool(host.in_lobby).is_true()
	# Act / Assert 2: ready
	await _ready_up()
	assert_bool(host.lobby_can_start()).is_true()
	assert_bool(host.lobby_state()["can_start"]).is_true()


func test_ready_toggles_back_to_not_ready() -> void:
	await _lobby()
	await _ready_up(true)
	await _ready_up(false)
	assert_bool(host.lobby_can_start()).is_false()


func test_game_commands_are_refused_while_the_lobby_holds() -> void:
	# Arrange
	await _lobby()
	# Act
	client.local_seat.send({"t": "pick_starter", "index": 0})
	# Assert
	assert_bool(await _wait(func(): return client_errors.has(NetSession.LOBBY_NOT_STARTED))).is_true()
	assert_bool(host.in_lobby).is_true()


func test_a_settings_change_unreadies_the_guest_and_they_see_it() -> void:
	# Arrange
	await _lobby()
	await _ready_up()
	# Act: the host picks Best of 7, Draft
	host.set_lobby_config({"best_of": 7, "deck_mode": "draft", "names": ["ignored", "ignored"]})
	# Assert: un-readied on both sides, the guest follows the settings, friends see Best of 7
	assert_bool(host.guest_ready).is_false()
	assert_bool(host.lobby_can_start()).is_false()
	assert_bool(await _wait(func(): return int(client.lobby_state()["best_of"]) == 7)).is_true()
	var st := client.lobby_state()
	assert_str(String(st["deck_mode"])).is_equal("draft")
	assert_bool(st["guest_ready"]).is_false()
	assert_array(host.presence_now()).is_equal(["hosting", {"best_of": 7, "lobby_id": 0}])


func test_an_unchanged_setting_keeps_the_guest_ready() -> void:
	await _lobby()
	await _ready_up()
	host.set_lobby_config({"best_of": 3, "deck_mode": "starter"})
	assert_bool(host.guest_ready).is_true()


func test_the_series_starts_with_the_latest_settings_for_both() -> void:
	# Arrange: settings changed after the guest joined, then readied
	await _lobby()
	host.set_lobby_config({"best_of": 5, "deck_mode": "starter"})
	await _ready_up()
	# Act
	assert_str(host.start_lobby_series()).is_empty()
	# Assert: both get the deck choice of a Best of 5 with the guest's name; the game runs as before
	assert_bool(await _wait(func(): return String(cview().get("stage", "")) == Series.STAGE_DECKS)).is_true()
	assert_bool(host.in_lobby).is_false()
	assert_bool(client.in_lobby).is_false()
	assert_int(int(cview()["best_of"])).is_equal(5)
	assert_array(cview()["names"]).is_equal(["Host", "Guest"])
	assert_bool(cview().has("starters")).is_true()
	assert_int(int(host.series.cfg["best_of"])).is_equal(5)
	assert_bool(host.is_active()).is_true()
	assert_array(host.presence_now()).is_equal(["in_series", {"game": 1, "best_of": 5}])
	host.local_seat.send({"t": "pick_starter", "index": 0})
	client.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_GAME)).is_true()
	assert_str(host.series.client_token).is_equal(host.client_token)


func test_the_hosts_draft_is_the_hosts_own() -> void:
	# Owner, 10 Dec 2026: the host's Draft no longer decides for the guest (who kept Custom decks).
	await _lobby()
	host.set_lobby_config({"best_of": 3, "deck_mode": "draft"})
	await _ready_up()
	assert_str(host.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return String(cview().get("stage", "")) == Series.STAGE_DECKS)).is_true()
	assert_bool(host.local_seat.last_view.has("draft")).is_true()
	assert_str(String(cview()["deck_mode"])).is_equal("starter")
	assert_bool(cview().has("starters")).is_true()


func test_both_players_choosing_draft_both_draft() -> void:
	await _lobby()
	host.set_lobby_config({"best_of": 3, "deck_mode": "draft"})
	client.set_lobby_deck_mode("draft")
	assert_bool(await _wait(func(): return host.guest_deck_mode == "draft")).is_true()
	await _ready_up()
	assert_str(host.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return String(cview().get("stage", "")) == Series.STAGE_DECKS)).is_true()
	assert_str(String(cview()["deck_mode"])).is_equal("draft")
	assert_bool(cview().has("draft")).is_true()
	assert_int(int(cview()["draft"]["opponent"]["total"])).is_greater(0)


func test_the_hosts_own_deck_mode_keeps_the_guest_ready() -> void:
	# Owner, 10 Dec 2026: the host's deck or draft is the host's own, not a series setting the guest confirms.
	await _lobby()
	await _ready_up()
	host.set_lobby_config({"best_of": 3, "deck_mode": "draft"})
	assert_bool(host.guest_ready).is_true()
	assert_bool(await _wait(func(): return (client.lobby_state()["deck_modes"] as Array) == ["draft", "starter"])).is_true()


func test_each_player_picks_their_own_deck_mode_and_a_mixed_series_runs() -> void:
	# Owner, 10 Dec 2026: "one player can draft one player can use a standard deck, not just the host decides for
	# both". Arrange: the host brings a deck, the guest picks Draft in the lobby
	await _lobby()
	client.set_lobby_deck_mode("draft")
	# Assert 1: the guest's choice reaches the host and comes back in both lobby states
	assert_bool(await _wait(func(): return host.guest_deck_mode == "draft")).is_true()
	assert_array(host.lobby_state()["deck_modes"]).is_equal(["starter", "draft"])
	assert_bool(await _wait(func(): return (client.lobby_state()["deck_modes"] as Array) == ["starter", "draft"])).is_true()
	assert_str(String(client.lobby_state()["deck_mode"])).is_equal("starter")   # the host's own, as before
	# Act 2: ready, start
	await _ready_up()
	assert_str(host.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return String(cview().get("stage", "")) == Series.STAGE_DECKS)).is_true()
	# Assert 2: the host chooses a deck, the guest drafts
	assert_bool(host.local_seat.last_view.has("starters")).is_true()
	assert_bool(cview().has("draft")).is_true()
	assert_bool(cview().has("starters")).is_false()
	assert_array(cview()["deck_modes"]).is_equal(["starter", "draft"])
	# Act 3: the host locks its deck in; it waits on the guest's draft (progress only)
	host.local_seat.send({"t": "pick_starter", "index": 0})
	assert_bool(await _wait(func(): return host.local_seat.last_view.has("opponent_draft"))).is_true()
	assert_str(host.series.stage).is_equal(Series.STAGE_DECKS)
	# Act 4: the guest drafts (the bot drafter plays the guest's seat through the network) and confirms
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var bot := BotDrafter.new(NetSession.CLIENT_SEAT, r)
	for i in 120:
		var cmd := bot.series_command(host.series)
		if cmd.is_empty():
			break
		var step := int(host.series.draft[NetSession.CLIENT_SEAT].get("step", 0))
		var ready_before := bool(host.series.deck_ready[NetSession.CLIENT_SEAT])
		client.local_seat.send(cmd)
		await _wait(func(): return int(host.series.draft[NetSession.CLIENT_SEAT].get("step", 0)) != step \
			or bool(host.series.deck_ready[NetSession.CLIENT_SEAT]) != ready_before \
			or bot.series_command(host.series) != cmd, 60)
	# Assert 4: the game is under way for both
	assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_GAME)).is_true()
	assert_bool(await _wait(func(): return String(cview().get("stage", "")) == Series.STAGE_GAME)).is_true()


func test_a_guest_leaving_resets_the_open_seats_deck_mode() -> void:
	await _lobby()
	client.set_lobby_deck_mode("draft")
	assert_bool(await _wait(func(): return host.guest_deck_mode == "draft")).is_true()
	client.close()
	assert_bool(await _wait(func(): return host.remote_peer == 0)).is_true()
	assert_str(host.guest_deck_mode).is_equal("")   # #18: the next guest chooses afresh


func test_no_deck_mode_is_preselected_and_both_must_choose_before_the_start() -> void:
	# Owner, 10 Dec 2026, batch b (#18): "each player should pick their own deck method ... we should not preselect one
	# of these options by default". Arrange: the host opens the lobby without a choice; the guest joins.
	var cfg := LOBBY_CFG.duplicate(true)
	cfg["deck_mode"] = ""
	await _lobby(cfg)
	# Assert 1: nobody has chosen, on either side
	assert_array(host.lobby_state()["deck_modes"]).is_equal(["", ""])
	assert_bool(await _wait(func(): return (client.lobby_state()["deck_modes"] as Array) == ["", ""])).is_true()
	# Act 2: the guest tries to ready up before choosing: the host refuses it
	client.set_lobby_ready(true)
	await _wait(func(): return host.guest_ready, 20)
	assert_bool(host.guest_ready).is_false()
	# Act 3: the guest chooses Draft and readies; the host has still not chosen
	client.set_lobby_deck_mode("draft")
	assert_bool(await _wait(func(): return host.guest_deck_mode == "draft")).is_true()
	client.set_lobby_ready(true)
	assert_bool(await _wait(func(): return host.guest_ready)).is_true()
	assert_bool(host.lobby_can_start()).is_false()
	assert_str(host.start_lobby_series()).is_equal("Choose your deck first.")
	# Act 4: the host chooses Custom decks: the start opens, the guest stays ready
	host.set_lobby_config({"best_of": 3, "deck_mode": "starter"})
	assert_bool(host.guest_ready).is_true()
	assert_bool(host.lobby_can_start()).is_true()
	assert_bool(await _wait(func(): return (client.lobby_state()["deck_modes"] as Array) == ["starter", "draft"])).is_true()
	assert_str(host.start_lobby_series()).is_empty()
	assert_array(host.series.cfg["deck_modes"]).is_equal(["starter", "draft"])


func test_a_guest_who_has_not_chosen_cannot_be_started() -> void:
	# The host chose; the guest joined but never picked (a stale ready from an older client is refused too).
	await _lobby()
	assert_str(host.guest_deck_mode).is_equal("")
	host.guest_ready = true   # as if a ready got through
	assert_bool(host.lobby_can_start()).is_false()
	assert_str(host.start_lobby_series()).is_equal("Your guest has not chosen a deck yet.")
	assert_bool(host.in_lobby).is_true()


func test_the_guest_leaving_frees_the_seat_and_regates_the_start() -> void:
	# Arrange
	await _lobby()
	await _ready_up()
	# Act: the guest leaves (closes its screen)
	client.close()
	# Assert
	assert_bool(await _wait(func(): return host.remote_peer == 0)).is_true()
	assert_bool(host.guest_ready).is_false()
	assert_bool(host.lobby_can_start()).is_false()
	assert_bool(host.paused).is_false()
	assert_str(host.start_lobby_series()).is_equal("No one has joined yet.")
	assert_array(host.series.names).is_equal(["Host", NetSession.WAITING_NAME])
	assert_bool(host.lobby_state()["guest_joined"]).is_false()
	# Act 2: someone joins again: seated as the guest, not as a spectator
	var croot2 := Node.new()
	add_child(croot2)
	roots.append(croot2)
	var c2 := NetSession.new()
	croot2.add_child(c2)
	assert_str(c2.join_enet("127.0.0.1", port())).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and c2.in_lobby)).is_true()
	assert_bool(c2.is_spectator).is_false()
	assert_bool(host.spectators.is_empty()).is_true()


func test_the_host_leaving_closes_the_lobby_for_the_guest() -> void:
	# Arrange
	await _lobby()
	var changed := [0]
	client.lobby_changed.connect(func(): changed[0] += 1)
	# Act
	host.close()
	# Assert: closed, nothing to reconnect to, nothing to forfeit
	assert_bool(await _wait(func(): return client.lobby_closed)).is_true()
	assert_bool(client.in_lobby).is_false()
	assert_bool(client.host_gone).is_true()
	assert_bool(client.is_active()).is_false()
	assert_bool(client.lobby_state()["closed"]).is_true()
	assert_int(changed[0]).is_greater(0)


func test_closing_the_host_resets_presence_to_online() -> void:
	assert_str(host.host_enet(port(), LOBBY_CFG.duplicate(true), true)).is_empty()
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	host.close()
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")


func test_a_resumed_series_asked_to_hold_waits_in_its_own_lobby() -> void:
	# Owner, 10 Dec 2026 (b), #53: a saved multiplayer series resumes through a lobby holding that series (it used to
	# skip the lobby); net_resume_lobby_test covers the lobby itself.
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 3, "deck_mode": "starter", "names": ["Host", "Guest"]})
	assert_str(host.host_enet(port(), {"resume": s}, true)).is_empty()
	assert_bool(host.in_lobby).is_true()
	assert_bool(host.resume_lobby).is_true()
	assert_object(host.series).is_same(s)


func test_a_resumed_series_not_asked_to_hold_starts_at_once() -> void:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 3, "deck_mode": "starter", "names": ["Host", "Guest"]})
	assert_str(host.host_enet(port(), {"resume": s})).is_empty()
	assert_bool(host.in_lobby).is_false()
	assert_bool(host.resume_lobby).is_false()


func test_invite_goes_through_the_invite_handler_with_the_lobby() -> void:
	# The Open Seat's invite path: NetSession.invite_friend -> SteamBridge.open_invite (overlay swapped out).
	var got := []
	SteamBridge.invite_handler = func(id: int): got.append(id)
	var n: NetSession = auto_free(NetSession.new())
	n.transport = "steam"
	n.invite_friend()
	assert_array(got).is_empty()   # no lobby yet: nothing to invite to
	n.lobby_id = 77
	n.invite_friend()
	SteamBridge.invite_handler = Callable()
	assert_array(got).is_equal([77])
