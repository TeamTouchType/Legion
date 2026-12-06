extends GdUnitTestSuite
## Q1 / Q2 (owner, 6 Dec 2026): what a network session publishes as Steam rich presence. A host waiting
## for an opponent is "hosting" (best of n, the lobby), both players of a live series "in_series" (the
## game being played or next), and once the series is over both are back "online". An old saved
## "public_lobby" choice is dropped (lobbies are always friends-only). Over real ENet on localhost;
## SteamBridge.set_presence is a no-op without Steam, so each session's presence_now() is checked.

const PORT := 24821

var host: NetSession
var client: NetSession
var roots: Array = []


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	var hroot := Node.new()
	add_child(hroot)
	var croot := Node.new()
	add_child(croot)
	roots = [hroot, croot]
	host = NetSession.new()
	hroot.add_child(host)
	client = NetSession.new()
	croot.add_child(client)


func after_test() -> void:
	for n in roots:
		if is_instance_valid(n):
			n.queue_free()
	roots = []
	for i in 5:
		await get_tree().process_frame
	SteamBridge.set_presence("online")


func _wait(cond: Callable, frames: int = 600) -> bool:
	var deadline := Time.get_ticks_msec() + frames * 1000 / 60
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func test_waiting_host_publishes_hosting_with_the_series_length() -> void:
	# Act
	assert_str(host.host_enet(PORT, {"seed": 3, "best_of": 11})).is_empty()
	# Assert: no lobby on LAN, so nothing for a friend to join
	assert_array(host.presence_now()).is_equal(["hosting", {"best_of": 11, "lobby_id": 0}])
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_int(int(SteamBridge.presence["best_of"])).is_equal(11)


func test_both_players_are_in_series_from_the_join_to_the_final_result() -> void:
	# Arrange
	assert_str(host.host_enet(PORT, {"seed": 3, "best_of": 9})).is_empty()
	assert_str(client.join_enet("127.0.0.1", PORT)).is_empty()
	# Act 1: the client joins (deck choice: game 1 is next)
	assert_bool(await _wait(func(): return host.remote_peer != 0 and not client.local_seat.last_view.is_empty())).is_true()
	# Assert 1
	assert_array(host.presence_now()).is_equal(["in_series", {"game": 1, "best_of": 9}])
	assert_array(client.presence_now()).is_equal(["in_series", {"game": 1, "best_of": 9}])
	# Act 2: game 1 is played
	host.local_seat.send({"t": "pick_starter", "index": 0})
	client.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return String(client.local_seat.last_view.get("stage", "")) == Series.STAGE_GAME)).is_true()
	assert_array(client.presence_now()).is_equal(["in_series", {"game": 1, "best_of": 9}])
	# Act 3: the client forfeits the series
	client.local_seat.send({"t": "forfeit_series"})
	assert_bool(await _wait(func(): return String(client.local_seat.last_view.get("stage", "")) == Series.STAGE_OVER)).is_true()
	# Assert 3
	assert_array(host.presence_now()).is_equal(["online", {}])
	assert_array(client.presence_now()).is_equal(["online", {}])
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")


func test_between_games_presence_names_the_next_game() -> void:
	# Arrange: game 1 decided by a concession
	assert_str(host.host_enet(PORT, {"seed": 3, "best_of": 11})).is_empty()
	assert_str(client.join_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and not client.local_seat.last_view.is_empty())).is_true()
	host.local_seat.send({"t": "pick_starter", "index": 0})
	client.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_GAME)).is_true()
	# Act
	host.local_seat.send({"t": "concede"})
	assert_bool(await _wait(func(): return String(client.local_seat.last_view.get("stage", "")) == Series.STAGE_REWARDS)).is_true()
	# Assert
	assert_array(host.presence_now()).is_equal(["in_series", {"game": 2, "best_of": 11}])
	assert_array(client.presence_now()).is_equal(["in_series", {"game": 2, "best_of": 11}])


func test_old_public_lobby_choice_is_dropped_from_the_series() -> void:
	assert_str(host.host_enet(PORT, {"seed": 3, "best_of": 3, "public_lobby": true})).is_empty()
	assert_bool(host.series.cfg.has("public_lobby")).is_false()
