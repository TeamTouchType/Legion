extends GdUnitTestSuite
## LanBeacon: the packet a host broadcasts. What is encoded comes back; anything malformed is refused whole.

const GAME := {"session": "0123456789abcdef", "version": "0.8.27", "port": 24680, "name": "Zoë 龍", "best_of": 5,
	"game": 2, "state": "in_series", "seat_open": false, "full": true, "closed": false}


func _with(at: int, value: int) -> PackedByteArray:
	var b := LanBeacon.encode(GAME)
	b[at] = value
	return b


func test_a_game_comes_back_as_it_was_sent() -> void:
	assert_dict(LanBeacon.decode(LanBeacon.encode(GAME))).is_equal(GAME)
	var lobby := GAME.duplicate()
	lobby.merge({"state": "hosting", "seat_open": true, "full": false, "game": 0}, true)
	assert_dict(LanBeacon.decode(LanBeacon.encode(lobby))).is_equal(lobby)


func test_the_longest_beacon_stays_within_the_limit() -> void:
	var g := GAME.duplicate()
	g["name"] = "龍".repeat(60)
	g["version"] = "1.2.3-" + "9".repeat(40)
	var data := LanBeacon.encode(g)
	assert_int(data.size()).is_equal(LanBeacon.MAX_SIZE)
	assert_str(String(LanBeacon.decode(data)["name"])).is_equal("龍".repeat(LanBeacon.MAX_NAME))


func test_only_the_listed_fields_are_sent() -> void:
	var g := GAME.duplicate()
	g.merge({"steam_id": 76561198000000001, "lobby_id": 109775243409823771, "token": "secret-session-token"})
	assert_array(Array(LanBeacon.encode(g))).is_equal(Array(LanBeacon.encode(GAME)))


func test_every_wrong_length_is_refused() -> void:
	var good := LanBeacon.encode(GAME)
	for n in good.size():
		assert_dict(LanBeacon.decode(good.slice(0, n))).override_failure_message("%d bytes" % n).is_empty()
	var longer := good.duplicate()
	longer.append(0)
	assert_dict(LanBeacon.decode(longer)).is_empty()
	var huge := PackedByteArray()
	huge.resize(60000)
	assert_dict(LanBeacon.decode(huge)).is_empty()


func test_another_magic_or_format_is_refused() -> void:
	assert_dict(LanBeacon.decode(_with(0, 0))).is_empty()
	assert_dict(LanBeacon.decode(_with(4, LanBeacon.FORMAT + 1))).is_empty()


func test_values_out_of_range_are_refused() -> void:
	assert_dict(LanBeacon.decode(_with(5, 0x80))).is_empty()     # an unknown flag
	for best_of in [0, 2, 100, 255]:
		assert_dict(LanBeacon.decode(_with(6, best_of))).is_empty()
	assert_dict(LanBeacon.decode(_with(7, 6))).is_empty()        # game 6 of a best of 5
	var no_port := LanBeacon.encode(GAME)
	no_port.encode_u16(8, 0)
	assert_dict(LanBeacon.decode(no_port)).is_empty()
	assert_dict(LanBeacon.decode(_with(LanBeacon.HEAD, 0))).is_empty()      # version length
	assert_dict(LanBeacon.decode(_with(LanBeacon.HEAD, 200))).is_empty()
	assert_dict(LanBeacon.decode(_with(LanBeacon.HEAD + 1, 10))).is_empty() # a line break in the version


func test_control_and_text_reordering_characters_in_a_name_are_refused() -> void:
	var at := LanBeacon.HEAD + 1 + String(GAME["version"]).length() + 1
	for cp in [0, 10, 27, 0x85, 0xD800, 0x202E, 0x2066, 0x110000, 0xFFFFFFFF]:
		var b := LanBeacon.encode(GAME)
		b.encode_u32(at, cp)
		assert_dict(LanBeacon.decode(b)).override_failure_message("U+%X" % cp).is_empty()


func test_random_bytes_never_decode_and_never_fail() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 500:
		var b := PackedByteArray()
		b.resize(rng.randi_range(0, LanBeacon.MAX_SIZE + 4))
		for k in b.size():
			b[k] = rng.randi() & 0xFF
		if b.size() > 4:
			b.encode_u32(0, LanBeacon.MAGIC)
			b[4] = LanBeacon.FORMAT
		var g := LanBeacon.decode(b)
		if not g.is_empty():
			assert_int(String(g["name"]).length()).is_between(1, LanBeacon.MAX_NAME)


func test_private_addresses() -> void:
	for ip in ["10.0.0.4", "172.16.0.1", "172.31.9.9", "192.168.1.20", "169.254.3.3", "127.0.0.1"]:
		assert_bool(LanBeacon.is_private(ip)).override_failure_message(ip).is_true()
	for ip in ["8.8.8.8", "172.32.0.1", "192.169.1.1", "", "fe80::1", "192.168.1", "192.168.1.999"]:
		assert_bool(LanBeacon.is_private(ip)).override_failure_message(ip).is_false()


func test_automated_runs_send_and_hear_no_beacon() -> void:
	assert_array(LanBeacon.ports).is_empty()
	assert_array(LanTransport.host_ports).is_equal([0])
