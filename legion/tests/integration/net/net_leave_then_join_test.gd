extends GdUnitTestSuite
## Owner, 11 Dec 2026: "when you leave an online game then try to join another one it hangs on connecting" (and once
## crashed). Leaving MID-series (not after a finished one, which G6 covers), then a new lobby and a join, over ENet
## standing in for Steam, through SessionLauncher as Main runs it. Helpers copied from net_g6_second_series_test.
## G6 (owner, 7 Dec 2026): two players finished an online series; the host then hosted a new lobby for a
## second series and the friend could not see it in Join Game. The session side, as Main runs it
## through SessionLauncher (ENet stands in for Steam: the same NetSession lobby and presence paths):
##   - after a finished series the host's new lobby is published as "hosting" and the friend joins it;
##     the reverse (the friend hosts the next series) works the same way;
##   - the launcher frees the finished session at the end of the frame; that late close must not put
##     "online" over the new lobby's "hosting" (before G6 it did whenever the old session was still
##     "in_series", e.g. a series left to host or accept another);
##   - the main menu rebuilt under an open lobby (its _ready publishes "online") keeps it "hosting".
## One process runs both players here, so SteamBridge.presence is shared: it is read while only the
## session under test publishes.

const PORT := 24871
const PORT_2 := 24872
const CFG := {"seed": 23, "best_of": 3, "deck_mode": "starter"}

var roots: Array = []
var host_l: SessionLauncher
var guest_l: SessionLauncher


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	PlayerStats.clear()
	SteamBridge.reset_session_state()
	SteamBridge.set_presence("online")
	host_l = SessionLauncher.new(_root(), SessionOptions.new())
	guest_l = SessionLauncher.new(_root(), SessionOptions.new())


func after_test() -> void:
	for l in [host_l, guest_l]:
		l.clear()
	for n in roots:
		if is_instance_valid(n):
			n.queue_free()
	roots = []
	for i in 8:
		await get_tree().process_frame
	SteamBridge.reset_session_state()
	SteamBridge.set_presence("online")
	PlayerStats.clear()


func _root() -> Control:
	var c := Control.new()
	c.size = Vector2(1600, 1000)
	add_child(c)
	roots.append(c)
	return c


func _wait(cond: Callable, frames: int = 600) -> bool:
	var deadline := Time.get_ticks_msec() + frames * 1000 / 60
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## `h` hosts a lobby on `port`, `g` joins it, readies, and `h` starts the series (deck choice).
func _lobby_series(h: SessionLauncher, g: SessionLauncher, port: int) -> void:
	assert_str(h.open_host_lobby_enet(port, CFG.duplicate(true))).is_empty()
	assert_str(g.join_lobby_enet("127.0.0.1", port)).is_empty()
	assert_bool(await _wait(func(): return g.net.in_lobby and h.net.remote_peer != 0)).is_true()
	g.net.set_lobby_deck_mode("starter")   # owner, 10 Dec 2026, batch b (#18): the guest chooses before readying
	assert_bool(await _wait(func(): return h.net.guest_deck_mode == "starter")).is_true()
	g.net.set_lobby_ready(true)
	assert_bool(await _wait(func(): return h.net.lobby_can_start())).is_true()
	assert_str(h.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return String(g.net.local_seat.last_view.get("stage", "")) == Series.STAGE_DECKS)).is_true()
	g.attach_net_screen()


## Plays into game 1 of the running series (both pick a starter deck).
func _into_game(h: SessionLauncher, g: SessionLauncher) -> void:
	h.net.local_seat.send({"t": "pick_starter", "index": 0})
	g.net.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return String(g.net.local_seat.last_view.get("stage", "")) == Series.STAGE_GAME)).is_true()


## The guest forfeits: the series is over for both.
func _finish(h: SessionLauncher, g: SessionLauncher) -> void:
	g.net.local_seat.send({"t": "forfeit_series"})
	assert_bool(await _wait(func(): return h.net.series_over() and g.net.series_over())).is_true()


func _joined(h: SessionLauncher, g: SessionLauncher) -> bool:
	return await _wait(func(): return g.net != null and g.net.in_lobby and h.net.remote_peer != 0 \
		and bool(g.net.lobby_state().get("connected", false)))


func test_guest_leaves_mid_series_then_joins_the_hosts_next_lobby() -> void:
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	guest_l.clear()                     # the guest leaves the running series
	await _frames(30)
	host_l.clear()                      # the host leaves too and hosts again
	assert_str(host_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	await _frames(4)
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	assert_bool(await _joined(host_l, guest_l)).is_true()


func test_host_leaves_mid_series_then_joins_the_guests_lobby() -> void:
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	host_l.clear()                      # the host leaves the running series
	await _frames(30)
	guest_l.clear()
	assert_str(guest_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	await _frames(4)
	assert_str(host_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	assert_bool(await _joined(guest_l, host_l)).is_true()


func test_leaving_and_joining_in_the_same_frame_still_connects() -> void:
	# As Main does when an invite is accepted during a series: the old session is freed at the end of the frame the
	# new one is made in.
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	host_l.clear()
	assert_str(host_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	guest_l.clear()
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	assert_bool(await _joined(host_l, guest_l)).is_true()


func test_a_second_leave_and_join_round_still_connects() -> void:
	for round in 3:
		var port := PORT + 10 * round
		await _lobby_series(host_l, guest_l, port)
		await _into_game(host_l, guest_l)
		guest_l.clear()
		await _frames(10)
		host_l.clear()
		await _frames(10)
	assert_str(host_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	assert_bool(await _joined(host_l, guest_l)).is_true()


# ---------------------------------------------------------------- the Steam side (owner, 11 Dec 2026)

func test_each_steam_lobby_gets_its_own_nonzero_virtual_port() -> void:
	# Every game used port 0 before, so a connection left from the last game could meet the next one.
	var a := NetSession.steam_port_for(109775243409823771)
	var b := NetSession.steam_port_for(109775243409823772)
	assert_int(a).is_not_equal(0)
	assert_int(b).is_not_equal(0)
	assert_int(a).is_not_equal(b)
	assert_int(NetSession.steam_port_for(109775243409823771)).is_equal(a)   # host and guest work it out alike
	assert_int(NetSession.steam_port_for(-5)).is_between(1, NetSession.STEAM_PORT_SPAN)


func test_leaving_closes_the_old_session_at_once_not_at_the_end_of_the_frame() -> void:
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	var old: NetSession = guest_l.net
	# Act: leave, as Main does before opening another session in the same frame
	guest_l.clear()
	# Assert: the old connection is already closed, before the node itself is freed
	assert_bool(is_instance_valid(old)).is_true()
	assert_bool(old._closed).is_true()
	assert_object(old.api.multiplayer_peer).is_null()


# ---------------------------------------------------------------- leaving a LOBBY (owner, 11 Dec 2026: "Next join hangs")

func _in_lobby(h: SessionLauncher, g: SessionLauncher, port: int) -> void:
	assert_str(h.open_host_lobby_enet(port, CFG.duplicate(true))).is_empty()
	assert_str(g.join_lobby_enet("127.0.0.1", port)).is_empty()
	assert_bool(await _joined(h, g)).is_true()


func test_guest_leaves_the_lobby_then_rejoins_the_same_lobby() -> void:
	await _in_lobby(host_l, guest_l, PORT)
	guest_l.close_lobby()
	assert_bool(await _wait(func(): return host_l.net.remote_peer == 0)).is_true()   # the host's seat frees
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _joined(host_l, guest_l)).is_true()


func test_guest_leaves_and_rejoins_the_same_lobby_at_once() -> void:
	await _in_lobby(host_l, guest_l, PORT)
	guest_l.close_lobby()
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT)).is_empty()   # same frame, before the host saw the leave
	assert_bool(await _joined(host_l, guest_l)).is_true()


func test_guest_leaves_the_lobby_and_the_host_reopens_it() -> void:
	await _in_lobby(host_l, guest_l, PORT)
	guest_l.close_lobby()
	host_l.close_lobby()
	assert_str(host_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	assert_bool(await _joined(host_l, guest_l)).is_true()


func test_host_closes_the_lobby_on_the_guest_then_the_guest_hosts() -> void:
	await _in_lobby(host_l, guest_l, PORT)
	host_l.close_lobby()
	assert_bool(await _wait(func(): return guest_l.net == null or guest_l.net.lobby_closed)).is_true()
	guest_l.close_lobby()
	assert_str(guest_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	assert_str(host_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	assert_bool(await _joined(guest_l, host_l)).is_true()


func test_three_lobby_leave_and_rejoin_rounds() -> void:
	await _in_lobby(host_l, guest_l, PORT)
	for i in 3:
		guest_l.close_lobby()
		await _frames(5)
		assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT)).is_empty()
		assert_bool(await _joined(host_l, guest_l)).is_true()


func test_steams_member_left_states_are_recognised() -> void:
	# Owner, 11 Dec 2026 ("Next join hangs"): the host closes a departing member's Steam connection when Steam's lobby
	# reports them gone (left 2, disconnected 4, kicked 8, banned 16), never when they enter (1).
	for st in [2, 4, 8, 16, 2 | 4]:
		assert_bool(NetSession.member_gone(st)).is_true()
	assert_bool(NetSession.member_gone(1)).is_false()
	assert_bool(NetSession.member_gone(0)).is_false()


func test_a_member_change_is_ignored_by_a_guest_and_for_other_lobbies() -> void:
	await _in_lobby(host_l, guest_l, PORT)
	var peer_before: int = host_l.net.remote_peer
	guest_l.net._on_lobby_member_change(0, 1, 1, 2)                 # a guest never acts
	host_l.net._on_lobby_member_change(999, 1, 1, 2)                # another lobby (ENet host: lobby_id 0 differs)
	assert_int(host_l.net.remote_peer).is_equal(peer_before)
