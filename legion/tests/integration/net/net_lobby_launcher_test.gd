extends GdUnitTestSuite
## The Host Game screen's lobby as Main runs it through SessionLauncher (owner feedback 6 Dec 2026):
## the guest's join path (Steam invite, Steam's "Join Game", Join Game's Join all call the same
## join_lobby_* path) no longer lands on an empty field: no game screen exists while the guest waits in
## the lobby, and the game screen appears with the series' first view once the host starts. Closing the
## Host Game screen leaves the session; opening it again never leaves a second lobby behind. ENet stands
## in for Steam (same NetSession lobby paths).

const PORT := 24851
const CFG := {"seed": 17, "best_of": 3, "deck_mode": "starter"}

var roots: Array = []
var host_l: SessionLauncher
var guest_l: SessionLauncher
var host_root: Control
var guest_root: Control


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	host_root = _root()
	guest_root = _root()
	host_l = SessionLauncher.new(host_root, SessionOptions.new())
	guest_l = SessionLauncher.new(guest_root, SessionOptions.new())


func after_test() -> void:
	for l in [host_l, guest_l]:
		l.clear()
	for n in roots:
		if is_instance_valid(n):
			n.queue_free()
	roots = []
	for i in 8:
		await get_tree().process_frame
	SteamBridge.set_presence("online")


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


## Host opens the lobby; the guest joins and has the host's lobby view.
func _joined() -> void:
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	assert_str(guest_l.join_lobby_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _wait(func(): return guest_l.net.in_lobby and host_l.net.remote_peer != 0)).is_true()


func _net_sessions(root: Node) -> Array:
	return root.get_children().filter(func(c): return c is NetSession and not c.is_queued_for_deletion())


func test_the_joining_guest_gets_no_game_screen_while_in_the_lobby() -> void:
	# Act
	await _joined()
	# Assert: before 6 Dec the guest's field was shown (empty) from the moment of joining
	assert_object(guest_l.screen).is_null()
	assert_bool(guest_l.has_lobby()).is_true()
	assert_object(host_l.screen).is_null()
	assert_int(guest_root.get_children().filter(func(c): return c is GameScreen).size()).is_equal(0)


func test_the_lobby_reports_changes_to_its_screen() -> void:
	# Arrange
	var host_changes := [0]
	var guest_changes := [0]
	host_l.lobby_changed.connect(func(): host_changes[0] += 1)
	guest_l.lobby_changed.connect(func(): guest_changes[0] += 1)
	# Act
	await _joined()
	# Assert: the host heard of the guest joining, the guest of the host's lobby
	assert_int(host_changes[0]).is_greater(0)
	assert_int(guest_changes[0]).is_greater(0)
	assert_bool(host_l.net.lobby_state()["guest_joined"]).is_true()


func test_the_start_brings_both_to_a_game_screen_with_content() -> void:
	# Arrange
	await _joined()
	var started := [0]
	guest_l.lobby_series_started.connect(func(): started[0] += 1)
	assert_str(host_l.start_lobby_series()).is_equal("Your guest is not ready.")
	assert_object(host_l.screen).is_null()
	guest_l.net.set_lobby_deck_mode("starter")   # owner, 10 Dec 2026, batch b (#18): the guest chooses before readying
	assert_bool(await _wait(func(): return host_l.net.guest_deck_mode == "starter")).is_true()
	guest_l.net.set_lobby_ready(true)
	assert_bool(await _wait(func(): return host_l.net.lobby_can_start())).is_true()
	# Act
	assert_str(host_l.start_lobby_series()).is_empty()
	# Assert: the host's screen shows the deck choice at once; the guest is told, then shows it too
	assert_object(host_l.screen).is_not_null()
	assert_str(String(host_l.screen.view.get("stage", ""))).is_equal(Series.STAGE_DECKS)
	assert_bool(await _wait(func(): return started[0] > 0)).is_true()
	guest_l.attach_net_screen()
	await get_tree().process_frame
	assert_str(String(guest_l.screen.view.get("stage", ""))).is_equal(Series.STAGE_DECKS)
	assert_bool(guest_l.screen.overlays.overlay.visible).is_true()
	assert_bool(guest_l.has_lobby()).is_false()


func test_closing_the_lobby_leaves_the_session() -> void:
	# Arrange
	await _joined()
	var net := host_l.net
	# Act
	host_l.close_lobby()
	# Assert: the session is gone (presence back to online) and the guest is told
	assert_object(host_l.net).is_null()
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")
	assert_bool(await _wait(func(): return guest_l.net.lobby_closed)).is_true()
	await get_tree().process_frame
	assert_bool(is_instance_valid(net)).is_false()


func test_reopening_the_host_screen_leaves_one_lobby() -> void:
	# Act: open, close, open again at once (the same port: the first must be closed right away)
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	var first := host_l.net
	host_l.close_lobby()
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	# And open over an open one
	var second := host_l.net
	assert_str(host_l.open_host_lobby_enet(PORT, CFG.duplicate(true))).is_empty()
	await get_tree().process_frame
	# Assert
	assert_bool(is_instance_valid(first)).is_false()
	assert_bool(is_instance_valid(second)).is_false()
	assert_int(_net_sessions(host_root).size()).is_equal(1)
	assert_bool(host_l.net.in_lobby).is_true()
