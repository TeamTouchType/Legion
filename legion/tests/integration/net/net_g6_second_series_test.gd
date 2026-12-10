extends GdUnitTestSuite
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

const PORT := 24861
const PORT_2 := 24862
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


func test_after_a_finished_series_the_friend_sees_and_joins_the_hosts_new_lobby() -> void:
	# Arrange: a whole series together, then both go back to the menus (Main frees the sessions)
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	await _finish(host_l, guest_l)
	guest_l.clear()
	await _frames(3)
	# Act 1: the host opens the Host Game screen again, in the frame its old session is freed
	host_l.clear()
	assert_str(host_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	await _frames(4)
	# Assert 1: friends are shown the lobby
	assert_array(host_l.net.presence_now()).is_equal(["hosting", {"best_of": 3, "lobby_id": 0}])
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_int(int(SteamBridge.presence["best_of"])).is_equal(3)
	# Act 2: the friend joins it
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	# Assert 2: the friend is in the new lobby, the host sees them
	assert_bool(await _wait(func(): return guest_l.net.in_lobby and host_l.net.remote_peer != 0)).is_true()
	assert_bool(host_l.net.lobby_state()["guest_joined"]).is_true()
	assert_bool(guest_l.net.lobby_state()["connected"]).is_true()


func test_after_a_finished_series_the_friend_can_host_the_next_one() -> void:
	# Arrange
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	await _finish(host_l, guest_l)
	host_l.clear()
	await _frames(3)
	# Act 1: the former guest hosts, in the frame its old session is freed
	guest_l.clear()
	assert_str(guest_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	await _frames(4)
	# Assert 1
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_bool(guest_l.net.is_host).is_true()
	# Act 2: the former host joins
	assert_str(host_l.join_lobby_enet("127.0.0.1", PORT_2)).is_empty()
	# Assert 2
	assert_bool(await _wait(func(): return host_l.net.in_lobby and guest_l.net.remote_peer != 0)).is_true()
	assert_bool(guest_l.net.lobby_state()["guest_joined"]).is_true()


func test_a_series_session_freed_late_never_wipes_the_new_lobby() -> void:
	# Arrange: a live series; the friend leaves, so only the host publishes ("in_series", paused)
	await _lobby_series(host_l, guest_l, PORT)
	await _into_game(host_l, guest_l)
	guest_l.clear()
	assert_bool(await _wait(func(): return host_l.net.remote_peer == 0)).is_true()
	await _frames(2)
	assert_str(String(SteamBridge.presence["state"])).is_equal("in_series")
	# Act: the host leaves the series for a new lobby in one frame (the launcher frees the old session
	# at the end of that frame, after the new lobby published "hosting")
	host_l.clear()
	assert_str(host_l.open_host_lobby_enet(PORT_2, CFG.duplicate(true))).is_empty()
	await _frames(6)
	# Assert: before G6 the old session's close published "online" over the lobby
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_bool(SteamBridge.owns_presence(host_l.net)).is_true()


func test_the_main_menu_rebuilt_under_an_open_lobby_keeps_it_hosting() -> void:
	# Arrange
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	await _frames(2)
	# Act: what MainMenu._ready and the deck builder publish
	SteamBridge.set_presence("online")
	SteamBridge.set_presence("deck_building")
	# Assert
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_int(int(SteamBridge.presence["best_of"])).is_equal(3)
	# Act 2: the host closes the lobby
	host_l.close_lobby()
	# Assert 2: back online, and the menus publish freely again
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")
	SteamBridge.set_presence("deck_building")
	assert_str(String(SteamBridge.presence["state"])).is_equal("deck_building")


func test_a_closed_session_publishes_nothing_more() -> void:
	# Arrange
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	var net := host_l.net
	net.close()
	# Act: anything that would broadcast after the close (a late RPC, a timer)
	net._broadcast()
	# Assert
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")
	assert_bool(SteamBridge.owns_presence(net)).is_false()
