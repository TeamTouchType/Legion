extends "res://tests/integration/qa/qa_net_base.gd"
## What a session leaves behind when it ends.

const OWN := "user://test_session_end.cfg"

var _file := ""


func before_test() -> void:
	_file = NetSession.SESSION_FILE
	NetSession.SESSION_FILE = OWN
	PlayerStats.clear()
	StatsObserver.client = null
	await super()


func after_test() -> void:
	await super()
	NetSession.SESSION_FILE = _file
	AtomicFile.remove(OWN)
	PlayerStats.clear()
	StatsObserver.client = null


func test_closing_the_hosts_session_lets_go_of_its_series() -> void:
	var m := await _start()
	var s := host.series
	assert_object(StatsObserver.current.series).is_same(s)
	host.close()
	assert_object(StatsObserver.current).is_null()
	assert_object(s.stats_observer).is_null()
	assert_object(m.stats_observer).is_null()


func test_closing_one_session_keeps_the_observer_of_the_next() -> void:
	await _start()
	var next := Series.new()
	next.setup({"seed": 5, "mode": "campaign"})
	StatsObserver.attach(next, "campaign")
	host.close()
	assert_object(StatsObserver.current.series).is_same(next)
	StatsObserver.release(next)


func test_a_guest_who_leaves_and_rejoins_counts_no_game_twice() -> void:
	await _start()
	host.local_seat.send({"t": "concede"})
	assert_bool(await _wait(func(): return cview().get("stage", "") == Series.STAGE_REWARDS)).is_true()
	var recorded := func() -> int: return PlayerStats.load_data()["duels"].size()
	var before: int = recorded.call()
	client.close()
	assert_bool(await _wait(func(): return host.remote_peer == 0)).is_true()
	var again := NetSessionProbe.new()
	roots[1].remove_child(client)
	client.queue_free()
	client = again
	roots[1].add_child(again)
	assert_str(again.join_enet("127.0.0.1", port)).is_empty()
	assert_bool(await _wait(func(): return cview().get("stage", "") == Series.STAGE_REWARDS)).is_true()
	assert_bool(again.is_spectator).is_false()
	assert_int(recorded.call()).is_equal(before)


func test_the_command_counter_is_saved_when_the_session_closes() -> void:
	await _start()
	assert_int(client._seq).is_greater(0)
	client.close()
	assert_int(int(AtomicFile.read_config(OWN).get_value(NetSession.IDENTITY, "seq", -1))).is_equal(client._seq)
	assert_str(String(AtomicFile.read_config(OWN).get_value(NetSession.IDENTITY, "token", ""))).is_equal(client._token)
