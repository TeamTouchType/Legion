extends GdUnitTestSuite
## Owner feedback of 14 Dec 2026, #18 (group E): the online series result's Try again "puts you back into the lobby".
## As Main runs it through SessionLauncher.back_to_lobby (ENet stands in for Steam: the same NetSession lobby paths):
##   - the host's Try again reopens its lobby on the same connection, the opponent still seated, the settings kept;
##   - the guest's result stays until they press Try again (lobby views are ignored over a finished series); then they
##     wait on the lobby screen and get the host's lobby, their deck choice sent again, and can ready up;
##   - Try again after the opponent left still opens the host's lobby, the seat open (no hang);
##   - a guest waiting whose host leaves instead is told the lobby closed (never left waiting);
##   - a new series starts from the reopened lobby.

const PORT := 24871
const CFG := {"seed": 29, "best_of": 3, "deck_mode": "starter"}

var roots: Array = []
var host_l: SessionLauncher
var guest_l: SessionLauncher


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_try_again_1214"
	DirAccess.make_dir_recursive_absolute(SeriesStore.DIR)
	PlayerStats.clear()
	SteamBridge.reset_session_state()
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
	for fn in DirAccess.get_files_at(SeriesStore.DIR):
		DirAccess.remove_absolute("%s/%s" % [SeriesStore.DIR, fn])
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


## A lobby series played to its end (the guest forfeits), both players on their game screens.
func _finished() -> void:
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _wait(func(): return guest_l.net.in_lobby and host_l.net.remote_peer != 0)).is_true()
	guest_l.net.set_lobby_deck_mode("draft")
	assert_bool(await _wait(func(): return host_l.net.guest_deck_mode == "draft")).is_true()
	guest_l.net.set_lobby_ready(true)
	assert_bool(await _wait(func(): return host_l.net.lobby_can_start())).is_true()
	assert_str(host_l.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return String(guest_l.net.local_seat.last_view.get("stage", "")) == Series.STAGE_DECKS)).is_true()
	guest_l.attach_net_screen()
	guest_l.net.local_seat.send({"t": "forfeit_series"})
	assert_bool(await _wait(func(): return host_l.net.series_over() and guest_l.net.series_over())).is_true()
	await _frames(2)


func test_host_try_again_reopens_the_lobby_with_the_opponent_seated() -> void:
	await _finished()
	var conn := host_l.net
	# Act
	assert_str(host_l.back_to_lobby()).is_equal("host")
	# Assert: the same session, a lobby again, no game screen; the guest keeps the seat (not ready) and the settings stay.
	assert_object(host_l.net).is_same(conn)
	assert_object(host_l.screen).is_null()
	assert_bool(host_l.has_lobby()).is_true()
	var st := host_l.net.lobby_state()
	assert_bool(st["in_lobby"]).is_true()
	assert_bool(st["guest_joined"]).is_true()
	assert_bool(st["guest_ready"]).is_false()
	assert_int(int(st["best_of"])).is_equal(3)
	assert_array(st["deck_modes"]).is_equal(["starter", "draft"])
	assert_bool(host_l.net.is_active()).is_false()   # leaving the lobby forfeits nothing


func test_guest_result_stays_until_their_own_try_again() -> void:
	await _finished()
	var gs := guest_l.screen
	host_l.back_to_lobby()
	assert_bool(await _wait(func(): return guest_l.net.in_lobby)).is_true()
	await _frames(2)
	# The guest's game screen still shows the finished series (the lobby view is not drawn over it).
	assert_object(guest_l.screen).is_same(gs)
	assert_str(String(gs.view.get("stage", ""))).is_equal(Series.STAGE_OVER)
	assert_bool(gs.overlays.overlay.visible).is_true()


func test_guest_try_again_waits_then_joins_the_reopened_lobby_and_can_ready() -> void:
	await _finished()
	var changes := [0]
	guest_l.lobby_changed.connect(func(): changes[0] += 1)
	var started := [0]
	guest_l.lobby_series_started.connect(func(): started[0] += 1)
	# Act 1: the guest presses Try again first.
	assert_str(guest_l.back_to_lobby()).is_equal("guest")
	assert_object(guest_l.screen).is_null()
	assert_bool(guest_l.has_lobby()).is_true()
	assert_bool(guest_l.net.awaiting_lobby).is_true()
	assert_bool(guest_l.net.lobby_state()["connected"]).is_false()   # waiting for the host's lobby
	# A broadcast of the finished series meanwhile is no new series.
	host_l.net._broadcast()
	await _frames(6)
	assert_int(started[0]).is_equal(0)
	# Act 2: the host presses Try again.
	host_l.back_to_lobby()
	assert_bool(await _wait(func(): return guest_l.net.lobby_state()["connected"])).is_true()
	assert_int(changes[0]).is_greater(0)
	assert_bool(guest_l.net.awaiting_lobby).is_false()
	# The guest's deck choice was sent again (the same setup) and they can ready up.
	assert_bool(await _wait(func(): return host_l.net.guest_deck_mode == "draft")).is_true()
	guest_l.net.set_lobby_ready(true)
	assert_bool(await _wait(func(): return host_l.net.lobby_can_start())).is_true()
	# Act 3: a new series from the reopened lobby.
	assert_str(host_l.start_lobby_series()).is_empty()
	assert_bool(await _wait(func(): return started[0] > 0)).is_true()
	assert_str(String(host_l.screen.view.get("stage", ""))).is_equal(Series.STAGE_DECKS)
	assert_array(host_l.net.series.scores).is_equal([0, 0])


func test_host_try_again_after_the_opponent_left_opens_the_lobby_with_the_seat_open() -> void:
	await _finished()
	guest_l.clear()
	assert_bool(await _wait(func(): return host_l.net.remote_peer == 0)).is_true()
	# Act
	assert_str(host_l.back_to_lobby()).is_equal("host")
	# Assert: the lobby, the seat open to anyone (a new first bind), nothing waited for.
	var st := host_l.net.lobby_state()
	assert_bool(st["in_lobby"]).is_true()
	assert_bool(st["guest_joined"]).is_false()
	assert_str(host_l.net.client_token).is_empty()
	assert_str(String(host_l.net.series.names[NetSession.CLIENT_SEAT])).is_equal(NetSession.WAITING_NAME)
	assert_bool(host_l.net.paused).is_false()


func test_a_waiting_guest_whose_host_leaves_is_told_the_lobby_closed() -> void:
	await _finished()
	var changes := [0]
	guest_l.lobby_changed.connect(func(): changes[0] += 1)
	assert_str(guest_l.back_to_lobby()).is_equal("guest")
	# Act: the host goes to the main menu instead.
	host_l.clear()
	# Assert
	assert_bool(await _wait(func(): return guest_l.net.lobby_closed)).is_true()
	assert_int(changes[0]).is_greater(0)
	assert_bool(guest_l.net.awaiting_lobby).is_false()
	assert_str(guest_l.back_to_lobby()).is_empty()   # nothing to go back to: Main hosts a new lobby


func test_no_lobby_to_go_back_to_without_a_finished_online_series() -> void:
	assert_str(host_l.back_to_lobby()).is_empty()   # no session
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	assert_str(host_l.back_to_lobby()).is_empty()   # a lobby, no series yet
