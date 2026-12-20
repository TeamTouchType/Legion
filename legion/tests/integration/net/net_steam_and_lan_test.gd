extends GdUnitTestSuite
## One game over Steam and the local network at once, with real sockets in one process. Steam cannot run here: a second
## ENet server added as the "steam" link stands in for it, and SteamTransport.id_lookup answers who its clients are
## (Steam verifies that itself). Every port is a free one.

const CFG := {"seed": 41, "best_of": 3, "deck_mode": "starter"}
const ALICE := 76561198000000001
const BOB := 76561198000000002
const TOKEN := "guest-install-token-0001"
const SaveFixture := preload("res://tests/helpers/save_fixture.gd")
## A player's files as 0.8.26 left them: one token per Steam lobby beside the install's, and a saved Steam series.
const OLD := "0.8.26"
const OLD_SESSIONS := "user://test_0826_sessions.cfg"
const OLD_LOBBY := "steam:109775240000000033"

var roots: Array = []
var steam_ids: Dictionary = {}       # the stand-in's link id -> Steam id
var saved_sessions: String


func before_test() -> void:
	SteamOff.begin()
	SeriesStore.DIR = "user://test_saves"
	saved_sessions = NetSession.SESSION_FILE
	steam_ids = {}
	SteamTransport.id_lookup = func(link_id: int) -> int: return int(steam_ids.get(link_id, 0))


func after_test() -> void:
	SteamOff.end()
	for r in roots:
		if is_instance_valid(r):
			r.free()
	roots = []
	NetSession.SESSION_FILE = saved_sessions
	SaveFixture.remove(OLD_SESSIONS)
	SteamTransport.id_lookup = Callable()
	LanBeacon.ports = []
	LanBeacon.targets_override = []


func _wait(cond: Callable, msec: int = 8000) -> bool:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _session(token: String = "") -> NetSessionProbe:
	var r := Node.new()
	add_child(r)
	roots.append(r)
	var n := NetSessionProbe.new()
	r.add_child(n)
	n._token = token
	return n


## A host open on the local network with the Steam stand-in beside it; returns [session, the stand-in's port].
func _host(cfg: Dictionary = CFG, hold: bool = true) -> Array:
	var h := _session()
	h.host_game(cfg.duplicate(true), hold, false, true)
	assert_str(h.lan_session).is_not_empty()
	return [h, _open_steam(h)]


func _open_steam(h: NetSession) -> int:
	var port := NetTestPorts.one()
	var p := ENetMultiplayerPeer.new()
	assert_int(p.create_server(port, 8)).is_equal(OK)
	assert_bool(h.add_link(SteamTransport.KIND, p)).is_true()
	return port


func _join_lan(h: NetSession, token: String) -> NetSessionProbe:
	var c := _session(token)
	assert_str(c.join_enet("127.0.0.1", h.lan.port)).is_empty()
	return c


## Joins through the Steam stand-in as the Steam account `id`.
func _join_steam(port: int, token: String, id: int) -> NetSessionProbe:
	var c := _session(token)
	assert_str(c.join_enet("127.0.0.1", port)).is_empty()
	steam_ids[c.api.multiplayer_peer.get_unique_id()] = id
	return c


func _seated(h: NetSession, c: NetSession) -> bool:
	return await _wait(func(): return h.remote_peer != 0 and not c.is_spectator and not c.local_seat.last_view.is_empty())


func _watching(c: NetSession) -> bool:
	return await _wait(func(): return c.is_spectator and not c.local_seat.last_view.is_empty())


func _ready_and_start(h: NetSession, c: NetSession) -> void:
	c.set_lobby_deck_mode("starter")
	assert_bool(await _wait(func(): return h.guest_deck_mode == "starter")).is_true()
	c.set_lobby_ready(true)
	assert_bool(await _wait(func(): return h.guest_ready)).is_true()
	assert_str(h.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return String(c.local_seat.last_view.get("stage", "")) == Series.STAGE_DECKS)).is_true()


func _stage(n: NetSession) -> String:
	return String(n.local_seat.last_view.get("stage", ""))


# ---------------------------------------------------------------- seats

func test_a_lan_opponent_with_steam_off_plays_into_a_game() -> void:
	var h := _session()
	h.host_game(CFG.duplicate(true), true, false, true)
	var c := _join_lan(h, TOKEN)
	assert_bool(await _seated(h, c)).is_true()
	await _ready_and_start(h, c)
	assert_str(String(h.series.cfg["mode"])).is_equal("lan")
	h.local_seat.send({"t": "pick_starter", "index": 0})
	c.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return _stage(c) == Series.STAGE_GAME)).is_true()


func test_the_first_to_join_plays_and_everyone_later_watches_whatever_the_transport() -> void:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	var player := _join_steam(hp[1], "steam-player-token-1", ALICE)
	assert_bool(await _seated(h, player)).is_true()
	var lan_watcher := _join_lan(h, "lan-watcher-token-01")
	var steam_watcher := _join_steam(hp[1], "steam-watcher-token", BOB)
	assert_bool(await _watching(lan_watcher) and await _watching(steam_watcher)).is_true()
	assert_int(h.spectators.size()).is_equal(2)
	assert_int(h.client_steam_id).is_equal(ALICE)
	await _ready_and_start(h, player)
	assert_str(String(h.series.cfg["mode"])).is_equal("steam")
	assert_bool(await _wait(func(): return _stage(lan_watcher) == Series.STAGE_DECKS and _stage(steam_watcher) == Series.STAGE_DECKS)).is_true()
	# Chat reaches everyone, from either side.
	lan_watcher.send_chat("from the sofa")
	assert_bool(await _wait(func(): return [h, player, steam_watcher].all(func(n): return n.chat_log.any(func(e): return e["text"] == "from the sofa")))).is_true()
	# Permission and the cursor cross transports.
	var sid := h.spectators.of(h.spectators.peers().filter(func(p): return h._kind_of(p) == LanTransport.KIND)[0]).id
	player.local_seat.send({"t": "spectator_allow", "id": sid})
	assert_bool(await _wait(func(): return player.cursor_wanted())).is_true()
	var seen := []
	lan_watcher.cursor_received.connect(func(seat: int, pos: Vector2): seen.append([seat, pos]))
	assert_bool(await _wait(func():
		player.send_cursor(Vector2(0.25, 0.5))
		return not seen.is_empty())).is_true()
	assert_int(seen[0][0]).is_equal(1)


func test_spectators_are_capped_across_transports() -> void:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	assert_bool(await _seated(h, _join_lan(h, TOKEN))).is_true()
	for i in NetSession.MAX_SPECTATORS:
		if i % 2 == 0:
			_join_lan(h, "watcher-token-%04d" % i)
		else:
			_join_steam(hp[1], "watcher-token-%04d" % i, BOB + i)
	assert_bool(await _wait(func(): return h.spectators.size() == NetSession.MAX_SPECTATORS)).is_true()
	assert_bool(h.beacon_game()["full"]).is_true()
	var refused := []
	var late := _session("one-too-many-token")
	late.local_seat.status_changed.connect(func(t: String): refused.append(t))
	late.join_enet("127.0.0.1", hp[1])
	assert_bool(await _wait(func(): return refused.has(NetSession.SPECTATORS_FULL))).is_true()
	assert_int(h.spectators.size()).is_equal(NetSession.MAX_SPECTATORS)


func test_steam_ids_and_the_lobby_id_never_go_to_lan_players() -> void:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	h.lobby_id = 109775243409823771
	h.transport = SteamTransport.KIND
	var player := _join_steam(hp[1], "steam-player-token-1", ALICE)
	assert_bool(await _seated(h, player)).is_true()
	var watcher := _join_lan(h, "lan-watcher-token-01")
	assert_bool(await _watching(watcher)).is_true()
	assert_int(int(player.local_seat.last_view["lobby"]["ids"][1])).is_equal(ALICE)
	await _ready_and_start(h, player)
	assert_bool(await _wait(func(): return _stage(watcher) == Series.STAGE_DECKS)).is_true()
	for v in watcher.raw_received:
		var text := var_to_str(v)
		assert_bool(text.contains(str(ALICE)) or text.contains("109775243409823771")).is_false()
	h.lobby_id = 0


func test_join_game_can_watch_a_lan_series_already_running() -> void:
	# Through the launcher, as Join Game's Watch does: the first view is a running series, so the game screen opens.
	var h: NetSessionProbe = (await _host())[0]
	var c := _join_lan(h, TOKEN)
	assert_bool(await _seated(h, c)).is_true()
	await _ready_and_start(h, c)
	assert_str(h.beacon_game()["state"]).is_equal("in_series")
	assert_bool(h.beacon_game()["seat_open"]).is_false()
	var root := Control.new()
	add_child(root)
	roots.append(root)
	var launcher := SessionLauncher.new(root, SessionOptions.new())
	var started := [0]
	launcher.lobby_series_started.connect(func(): started[0] += 1)
	launcher._new_net()
	launcher.net._token = "late-watcher-token-1"
	launcher._watch_lobby()
	assert_str(launcher.net.join_enet("127.0.0.1", h.lan.port)).is_empty()
	assert_bool(await _wait(func(): return started[0] > 0)).is_true()
	assert_bool(launcher.net.is_spectator).is_true()


# ---------------------------------------------------------------- dropping and reconnecting

func test_a_dropped_lan_player_reconnects_while_a_steam_spectator_watches_on() -> void:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	var c := _join_lan(h, TOKEN)
	assert_bool(await _seated(h, c)).is_true()
	var w := _join_steam(hp[1], "steam-watcher-token", BOB)
	assert_bool(await _watching(w)).is_true()
	await _ready_and_start(h, c)
	c._reconnect_timer.wait_time = 0.05
	var before := h.remote_peer
	c.simulate_drop()
	assert_bool(await _wait(func(): return h.paused)).is_true()
	assert_bool(h.beacon_game()["seat_open"]).is_true()          # Join Game offers the seat to the one who lost it
	assert_bool(await _wait(func(): return h.remote_peer != 0 and h.remote_peer != before and not h.paused)).is_true()
	assert_str(c.transport).is_equal(LanTransport.KIND)
	assert_int(h.spectators.size()).is_equal(1)


func test_closing_lan_disconnects_its_players_only_and_opening_it_again_works() -> void:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	var player := _join_steam(hp[1], "steam-player-token-1", ALICE)
	assert_bool(await _seated(h, player)).is_true()
	var w := _join_lan(h, "lan-watcher-token-01")
	assert_bool(await _watching(w)).is_true()
	var port := h.lan.port
	h.set_lan(false)
	assert_int(h.spectators.size()).is_equal(0)
	assert_int(h.remote_peer).is_not_equal(0)
	assert_str(h.lan_session).is_empty()
	assert_bool(LanTransport.port_free(port)).is_true()
	assert_dict(h.beacon_game()).is_empty()
	h.set_lan(true)
	var back := _join_lan(h, "lan-watcher-token-01")
	assert_bool(await _watching(back)).is_true()


func test_steams_report_of_a_member_leaving_frees_their_seat() -> void:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	var c := _join_steam(hp[1], "steam-player-token-1", ALICE)
	assert_bool(await _seated(h, c)).is_true()
	h.steam.client_left.emit(c.api.multiplayer_peer.get_unique_id())
	assert_int(h.remote_peer).is_equal(0)
	assert_bool(h._peer.has_link(LanTransport.KIND)).is_true()


func test_a_connection_that_never_says_hello_is_cut() -> void:
	var h: NetSessionProbe = (await _host())[0]
	var silent := ENetMultiplayerPeer.new()
	silent.create_client("127.0.0.1", h.lan.port)
	var open := func() -> bool:
		silent.poll()
		return silent.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	assert_bool(await _wait(open)).is_true()
	assert_bool(await _wait(func(): silent.poll(); return not h.api.get_peers().is_empty())).is_true()
	h._cut_if_silent(h.api.get_peers()[0])      # what the HELLO_SECONDS timer calls
	assert_bool(await _wait(func(): return not open.call())).is_true()


# ---------------------------------------------------------------- saved series

func test_seat_matches() -> void:
	var m := func(token, steam_id, seat_token, seat_steam): return NetSession.seat_matches(token, steam_id, seat_token, seat_steam)
	assert_bool(m.call("a", 0, "", 0)).is_true()             # a free seat
	assert_bool(m.call("a", ALICE, "", 0)).is_true()
	assert_bool(m.call("new", ALICE, "a", ALICE)).is_true()  # the account is enough over Steam
	assert_bool(m.call("a", BOB, "a", ALICE)).is_false()     # and the only thing that counts there
	assert_bool(m.call("a", 0, "a", ALICE)).is_true()        # over LAN the token is
	assert_bool(m.call("b", 0, "a", ALICE)).is_false()
	assert_bool(m.call("a", 0, "", ALICE)).is_false()        # a save without a token: Steam only
	assert_bool(m.call("a", ALICE, "a", 0)).is_true()        # saved over LAN, back over Steam
	assert_bool(m.call("b", ALICE, "a", 0)).is_false()


## A series whose guest (over the Steam stand-in or LAN) won game 1, as its save restores it.
func _saved_series(over_steam: bool) -> Series:
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	var c := _join_steam(hp[1], TOKEN, ALICE) if over_steam else _join_lan(h, TOKEN)
	assert_bool(await _seated(h, c)).is_true()
	await _ready_and_start(h, c)
	h.local_seat.send({"t": "pick_starter", "index": 0})
	c.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return h.series.stage == Series.STAGE_GAME)).is_true()
	h.local_seat.send({"t": "concede"})
	assert_bool(await _wait(func(): return _stage(c) == Series.STAGE_REWARDS)).is_true()
	var id := h.series.save_id
	h.get_parent().free()
	c.get_parent().free()
	var s := SeriesStore.load_series(id)
	assert_object(s).is_not_null()
	SeriesStore.delete(id)
	return s


func test_a_series_saved_over_steam_resumes_with_the_same_player_over_lan() -> void:
	var s := await _saved_series(true)
	assert_int(int(s.seat_ids[1])).is_equal(ALICE)
	var h: NetSessionProbe = (await _host({"resume": s}))[0]
	var stranger := _join_lan(h, "someone-elses-token-1")
	assert_bool(await _watching(stranger)).is_true()
	var c := _join_lan(h, TOKEN)
	assert_bool(await _seated(h, c)).is_true()
	c.set_lobby_ready(true)
	assert_bool(await _wait(func(): return h.guest_ready)).is_true()
	assert_str(h.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return _stage(c) == Series.STAGE_REWARDS)).is_true()
	assert_array(c.local_seat.last_view["scores"]).is_equal([0, 1])
	assert_int(int(h.series.seat_ids[1])).is_equal(ALICE)    # the account still gets them back in over Steam
	assert_str(String(h.series.cfg["mode"])).is_equal("lan")


func test_a_series_saved_over_lan_resumes_with_the_same_player_over_steam() -> void:
	var s := await _saved_series(false)
	var hp := await _host({"resume": s})
	var h: NetSessionProbe = hp[0]
	var c := _join_steam(hp[1], TOKEN, ALICE)
	assert_bool(await _seated(h, c)).is_true()
	assert_int(int(h.series.seat_ids[1])).is_equal(ALICE)


func test_a_lan_player_cannot_claim_a_saved_steam_seat_without_its_token() -> void:
	var s := await _saved_series(true)
	var h: NetSessionProbe = (await _host({"resume": s}))[0]
	var c := _join_lan(h, "forged-token-00000001")
	assert_bool(await _watching(c)).is_true()
	assert_int(h.remote_peer).is_equal(0)


func test_a_seat_freed_after_a_resumed_series_is_open_to_anyone() -> void:
	# The finished series went back to the lobby (Try again) with its guest still there; they then leave.
	var s := await _saved_series(false)
	var h: NetSessionProbe = (await _host({"resume": s}))[0]
	var c := _join_lan(h, TOKEN)
	assert_bool(await _seated(h, c)).is_true()
	c.set_lobby_ready(true)
	assert_bool(await _wait(func(): return h.guest_ready)).is_true()
	h.start_lobby_series()
	h.local_seat.send({"t": "forfeit_series"})
	assert_bool(await _wait(func(): return _stage(c) == Series.STAGE_OVER)).is_true()
	assert_bool(h.reopen_lobby()).is_true()
	c.close()
	assert_bool(await _wait(func(): return h.remote_peer == 0)).is_true()
	var other := _join_lan(h, "another-players-token")
	assert_bool(await _seated(h, other)).is_true()


func test_one_install_token_serves_steam_and_lan() -> void:
	var c := _session()
	c._join_over(c.lan)
	var over_lan := c._token
	c._token = ""
	c._join_over(c.steam)
	assert_str(c._token).is_equal(over_lan)
	assert_int(over_lan.length()).is_between(NetSession.TOKEN_MIN, NetSession.TOKEN_MAX)


# ---------------------------------------------------------------- a guest who updates from 0.8.26

## Gives this computer the 0.8.26 session file, with or without the install's own section (a player who never joined
## over the local network has none). Returns the lobby's [token, last command number].
func _old_sessions(with_install_token: bool) -> Array:
	SaveFixture.install(OLD, "legion_sessions.cfg", OLD_SESSIONS)
	var cf := ConfigFile.new()
	assert_int(cf.load(OLD_SESSIONS)).is_equal(OK)
	if not with_install_token:
		cf.erase_section(NetSession.IDENTITY)
		cf.save(OLD_SESSIONS)
	NetSession.SESSION_FILE = OLD_SESSIONS
	return [String(cf.get_value(OLD_LOBBY, "token")), int(cf.get_value(OLD_LOBBY, "seq"))]


func test_a_guest_who_updates_from_0826_during_a_steam_series_gets_the_seat_back(with_install_token: bool,
		test_parameters := [[true], [false]]) -> void:
	# Arrange: a series under way, the guest known by the lobby's token and numbering commands from where 0.8.26 was
	var old := _old_sessions(with_install_token)
	var hp := await _host()
	var h: NetSessionProbe = hp[0]
	var before := _join_steam(hp[1], old[0], ALICE)
	before._seq = old[1]
	assert_bool(await _seated(h, before)).is_true()
	await _ready_and_start(h, before)
	h.local_seat.send({"t": "pick_starter", "index": 0})
	before.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return h.series.stage == Series.STAGE_GAME)).is_true()
	var used: int = h.last_seq[1]
	assert_int(used).is_greater(old[1])
	before.get_parent().free()
	assert_bool(await _wait(func(): return h.paused)).is_true()
	_old_sessions(with_install_token)   # the stand-in for 0.8.26 saved over it
	# Act: the updated game joins again, with whatever the file holds
	var after := _join_steam(hp[1], "", ALICE)
	assert_str(after._token).is_not_equal(old[0])
	assert_int(after._seq).is_less(used)
	var refused := []
	after.local_seat.status_changed.connect(func(t: String): refused.append(t))
	assert_bool(await _seated(h, after)).is_true()
	assert_bool(h.paused).is_false()
	after.local_seat.send({"t": "concede"})
	# Assert: the seat is theirs and the command counted
	assert_bool(await _wait(func(): return h.series.stage == Series.STAGE_REWARDS)).is_true()
	assert_array(h.series.scores).is_equal([1, 0])
	assert_int(h.last_seq[1]).is_equal(used + 1)
	assert_array(refused).is_empty()


func test_a_guest_who_updates_from_0826_resumes_a_series_saved_over_steam(with_install_token: bool,
		test_parameters := [[true], [false]]) -> void:
	# Arrange: 0.8.26's save, between two games
	_old_sessions(with_install_token)
	var save: Dictionary = SaveFixture.json(OLD, "series/online_rewards.json")
	var guest_id := int(save["seat_ids"][1])
	var s := Series.from_save(save)
	var hp := await _host({"resume": s})
	var h: NetSessionProbe = hp[0]
	# Act
	var c := _join_steam(hp[1], "", guest_id)
	assert_str(c._token).is_not_equal(String(save["client_token"]))
	var refused := []
	c.local_seat.status_changed.connect(func(t: String): refused.append(t))
	assert_bool(await _seated(h, c)).is_true()
	c.set_lobby_ready(true)
	assert_bool(await _wait(func(): return h.guest_ready)).is_true()
	assert_str(h.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return _stage(c) == Series.STAGE_REWARDS)).is_true()
	c.local_seat.send({"t": "forfeit_series"})
	# Assert
	assert_bool(await _wait(func(): return h.series.stage == Series.STAGE_OVER)).is_true()
	assert_int(h.series.forfeit_by).is_equal(1)
	assert_array(refused).is_empty()
	SeriesStore.delete(h.series.save_id)


# ---------------------------------------------------------------- the beacon and the sockets

func test_the_hosts_game_is_found_joined_and_gone_with_every_socket_closed() -> void:
	LanBeacon.ports = NetTestPorts.take(1)
	LanBeacon.targets_override = ["127.0.0.1"]
	var found: LanDiscovery = auto_free(LanDiscovery.new())
	add_child(found)
	assert_bool(found.start()).is_true()
	var h: NetSessionProbe = (await _host())[0]
	assert_bool(await _wait(func(): return found.games().size() == 1)).is_true()
	var g: Dictionary = found.games()[0]
	assert_bool(g["seat_open"] and g["joinable"]).is_true()
	assert_int(g["best_of"]).is_equal(3)
	var c := _session(TOKEN)
	assert_str(c.join_enet(g["address"], g["port"])).is_empty()
	assert_bool(await _seated(h, c)).is_true()
	h._announcer.announce()
	assert_bool(await _wait(func(): return found.games().size() == 1 and not found.games()[0]["seat_open"])).is_true()
	var port := h.lan.port
	h.close()
	assert_bool(await _wait(func(): return found.games().is_empty(), 2000)).is_true()
	assert_bool(h._announcer.is_announcing()).is_false()
	assert_bool(LanTransport.port_free(port)).is_true()


func test_a_beacon_never_carries_a_steam_name() -> void:
	var h: NetSessionProbe = (await _host())[0]
	assert_str(String(h.beacon_game()["name"])).is_equal(PlayerProfile.custom_name())
	assert_array(h.beacon_game().keys()).contains_exactly_in_any_order(["session", "version", "port", "name", "best_of", "game",
		"state", "seat_open", "full"])


func test_a_port_in_use_falls_back_to_the_next() -> void:
	var ports := NetTestPorts.take(2)
	var held := PacketPeerUDP.new()
	held.bind(ports[0], "0.0.0.0")
	var lan := LanTransport.new()
	var peer := lan.listen(2, ports)
	assert_object(peer).is_not_null()
	assert_int(lan.port).is_equal(ports[1])
	peer.close()
	assert_object(lan.listen(2, [ports[0]])).is_null()
	assert_int(lan.last_error()).is_not_equal(OK)
	held.close()


func test_hosting_goes_on_over_steam_when_lan_cannot_open() -> void:
	var port := NetTestPorts.one()
	var held := PacketPeerUDP.new()
	held.bind(port)
	var was := LanTransport.host_ports
	LanTransport.host_ports = [port]
	var h := _session()
	h.host_game(CFG.duplicate(true), true, false, true)
	LanTransport.host_ports = was
	held.close()
	assert_str(h.lan_session).is_empty()
	var steam_port := _open_steam(h)
	assert_bool(await _seated(h, _join_steam(steam_port, TOKEN, ALICE))).is_true()


func test_hosting_goes_on_over_lan_when_steam_fails() -> void:
	var h: NetSessionProbe = (await _host())[0]
	h.transport = SteamTransport.KIND
	h.steam.failed.emit("Could not create a Steam lobby (result 2).")
	assert_bool(h.lobby_state()["steam"]).is_false()
	assert_bool(h.lobby_state()["lan"]).is_true()
	assert_bool(await _seated(h, _join_lan(h, TOKEN))).is_true()


## With the local network switched off the lobby stays a Steam one; switching it on afterwards opens it as a LAN one.
func test_a_steam_failure_does_not_turn_a_steam_only_game_into_a_lan_one() -> void:
	var h: NetSessionProbe = (await _host())[0]
	h.transport = SteamTransport.KIND
	h.set_lan(false)
	h.steam.failed.emit("Could not create a Steam lobby (result 2).")
	assert_bool(h.lobby_state()["steam"]).is_true()
	assert_bool(h.lobby_state()["lan"]).is_false()
	h.set_lan(true)
	assert_bool(h.lobby_state()["steam"]).is_false()
	assert_bool(h.lobby_state()["lan"]).is_true()


func test_a_view_claiming_an_absurd_size_is_ignored() -> void:
	var c := _session(TOKEN)
	var packed := var_to_bytes({"stage": "lobby"}).compress(FileAccess.COMPRESSION_ZSTD)
	c._s2c_view(packed, 1 << 40)
	c._s2c_view(packed, -1)
	c._s2c_view(var_to_bytes("text").compress(FileAccess.COMPRESSION_ZSTD), var_to_bytes("text").size())
	assert_dict(c.local_seat.last_view).is_empty()
