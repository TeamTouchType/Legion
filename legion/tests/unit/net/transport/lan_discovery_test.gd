extends GdUnitTestSuite
## LanDiscovery: the list of games made from the beacons heard, with a scripted clock (no waiting). The last tests send
## real packets over localhost on ports of their own.

const HOST_IP := "192.168.1.20"

var d: LanDiscovery
var clock := [1000]
var changes := [0]


func before_test() -> void:
	clock = [1000]
	changes = [0]
	d = auto_free(LanDiscovery.new())
	d.version = "0.8.27"
	d.now_ms = func() -> int: return clock[0]
	d.changed.connect(func(): changes[0] += 1)


func after_test() -> void:
	LanBeacon.ports = []
	LanBeacon.targets_override = []


func _beacon(session: int, over: Dictionary = {}) -> PackedByteArray:
	var g := {"session": "%016x" % session, "version": "0.8.27", "port": 24680, "name": "Mira", "best_of": 3, "game": 0,
		"state": "hosting", "seat_open": true}
	g.merge(over, true)
	return LanBeacon.encode(g)


func _wait(cond: Callable, msec: int = 5000) -> bool:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func test_a_beacon_lists_the_game_at_the_address_it_came_from() -> void:
	assert_bool(d.take(HOST_IP, _beacon(1))).is_true()
	var g: Dictionary = d.games()[0]
	assert_str(g["address"]).is_equal(HOST_IP)
	assert_int(g["port"]).is_equal(24680)
	assert_str(g["name"]).is_equal("Mira")
	assert_bool(g["joinable"]).is_true()
	assert_int(changes[0]).is_equal(1)


func test_the_same_beacon_again_changes_nothing_and_a_new_state_does() -> void:
	d.take(HOST_IP, _beacon(1))
	assert_bool(d.take(HOST_IP, _beacon(1))).is_false()
	assert_int(d.games().size()).is_equal(1)
	assert_bool(d.take(HOST_IP, _beacon(1, {"state": "in_series", "game": 1, "seat_open": false}))).is_true()
	assert_int(d.games().size()).is_equal(1)
	assert_str(d.games()[0]["state"]).is_equal("in_series")
	assert_int(changes[0]).is_equal(2)


func test_a_game_expires_when_its_beacons_stop() -> void:
	d.take(HOST_IP, _beacon(1))
	clock[0] += LanDiscovery.EXPIRE_MS
	assert_bool(d.expire()).is_false()
	d.take(HOST_IP, _beacon(1))            # heard again: the wait starts over
	clock[0] += LanDiscovery.EXPIRE_MS
	assert_bool(d.expire()).is_false()
	clock[0] += 1
	assert_bool(d.expire()).is_true()
	assert_array(d.games()).is_empty()


func test_a_closing_host_is_taken_off_at_once() -> void:
	d.take(HOST_IP, _beacon(1))
	assert_bool(d.take(HOST_IP, _beacon(1, {"closed": true}))).is_true()
	assert_array(d.games()).is_empty()
	assert_bool(d.take(HOST_IP, _beacon(2, {"closed": true}))).is_false()


func test_another_address_cannot_take_over_or_close_a_game() -> void:
	d.take(HOST_IP, _beacon(1))
	assert_bool(d.take("192.168.1.66", _beacon(1, {"name": "Mallory", "port": 666}))).is_false()
	assert_bool(d.take("192.168.1.66", _beacon(1, {"closed": true}))).is_false()
	assert_int(d.games().size()).is_equal(1)
	assert_str(d.games()[0]["address"]).is_equal(HOST_IP)
	assert_int(d.games()[0]["port"]).is_equal(24680)


func test_the_list_and_each_senders_share_of_it_are_capped() -> void:
	for i in 10:
		d.take(HOST_IP, _beacon(i + 1))
	assert_int(d.games().size()).is_equal(LanDiscovery.MAX_GAMES_PER_SENDER)
	for i in 40:
		d.take("10.0.0.%d" % (i + 1), _beacon(100 + i))
	assert_int(d.games().size()).is_equal(LanDiscovery.MAX_GAMES)


func test_a_flood_from_one_sender_does_not_keep_others_out() -> void:
	for i in 100:
		d.take("192.168.1.66", _beacon(1, {"port": 1000 + i}))
	assert_int(d.games()[0]["port"]).is_equal(1000 + LanDiscovery.MAX_PACKETS_PER_SENDER - 1)   # the rest was discarded
	assert_bool(d.take(HOST_IP, _beacon(2))).is_true()
	for i in 300:
		d.take("10.0.%d.1" % i, _beacon(1000 + i))
	assert_bool(d.take("10.9.9.9", _beacon(9999))).is_false()   # this second's limit for everyone
	clock[0] += 1000
	assert_bool(d.take(HOST_IP, _beacon(2, {"best_of": 5}))).is_true()


func test_malformed_and_foreign_packets_change_nothing() -> void:
	assert_bool(d.take(HOST_IP, PackedByteArray())).is_false()
	assert_bool(d.take(HOST_IP, "hello".to_utf8_buffer())).is_false()
	assert_bool(d.take("8.8.8.8", _beacon(1))).is_false()
	assert_bool(d.take("", _beacon(1))).is_false()
	assert_array(d.games()).is_empty()
	assert_int(changes[0]).is_equal(0)


func test_another_version_or_a_full_game_is_listed_but_not_joinable() -> void:
	d.take(HOST_IP, _beacon(1, {"version": "0.8.26"}))
	d.take("192.168.1.21", _beacon(2, {"full": true, "seat_open": false}))
	assert_array(d.games().map(func(g): return g["joinable"])).is_equal([false, false])


func test_without_beacon_ports_nothing_is_opened() -> void:
	assert_bool(d.start()).is_false()
	assert_bool(d.is_listening()).is_false()


func test_an_announced_game_is_heard_and_taken_back_and_the_port_is_freed() -> void:
	LanBeacon.ports = NetTestPorts.take(2)
	LanBeacon.targets_override = ["127.0.0.1"]
	var held := PacketPeerUDP.new()
	held.bind(LanBeacon.ports[0], "0.0.0.0")          # the first port is in use: the next one serves
	var found: LanDiscovery = auto_free(LanDiscovery.new())
	add_child(found)
	assert_bool(found.start()).is_true()
	var host: LanAnnouncer = auto_free(LanAnnouncer.new())
	add_child(host)
	var game := [LanBeacon.decode(_beacon(7))]
	host.start(func() -> Dictionary: return game[0])
	assert_bool(await _wait(func(): return found.games().size() == 1)).is_true()
	assert_str(found.games()[0]["address"]).is_equal("127.0.0.1")
	# Nothing to join any more: taken back at once, not after the expiry.
	game[0] = {}
	host.announce()
	assert_bool(await _wait(func(): return found.games().is_empty(), 2000)).is_true()
	host.stop()
	assert_bool(host.is_announcing()).is_false()
	found.stop()
	held.close()
	for p in LanBeacon.ports:
		assert_bool(LanTransport.port_free(p)).is_true()


func test_leaving_the_tree_closes_the_listening_socket() -> void:
	LanBeacon.ports = NetTestPorts.take(1)
	var found := LanDiscovery.new()
	add_child(found)
	found.start()
	assert_bool(LanTransport.port_free(LanBeacon.ports[0])).is_false()
	found.free()
	assert_bool(LanTransport.port_free(LanBeacon.ports[0])).is_true()
