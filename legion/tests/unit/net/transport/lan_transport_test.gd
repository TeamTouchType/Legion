extends GdUnitTestSuite
## LanTransport's choice of ports. On macOS a socket for every address may share its port with another program's
## IPv4-only socket, which then takes every IPv4 packet: a host on such a port never hears its guests.


func test_a_port_held_for_ipv4_only_is_not_free() -> void:
	var held := PacketPeerUDP.new()
	held.bind(0, "0.0.0.0")
	assert_bool(LanTransport.port_free(held.get_local_port())).is_false()
	held.close()


func test_a_system_chosen_port_is_never_one_held_for_ipv4() -> void:
	# 100 held ports: asking the system for port 0 met one of them about once in 160 times.
	var held := range(100).map(func(_i):
		var s := PacketPeerUDP.new()
		s.bind(0, "0.0.0.0")
		return s)
	var taken := held.map(func(s): return s.get_local_port())
	for i in 1000:
		var p := LanTransport.free_port()
		assert_int(p).is_greater(0)
		if taken.has(p):
			fail("port %d is held" % p)
			break
	for s in held:
		s.close()


func test_a_host_skips_a_port_held_for_ipv4_and_reports_the_one_it_has() -> void:
	var held := PacketPeerUDP.new()
	held.bind(0, "0.0.0.0")
	var lan := LanTransport.new()
	var peer := lan.listen(2, [held.get_local_port(), 0])
	assert_object(peer).is_not_null()
	assert_int(lan.port).is_not_equal(held.get_local_port())
	assert_int(peer.host.get_local_port()).is_equal(lan.port)
	peer.close()
	held.close()
