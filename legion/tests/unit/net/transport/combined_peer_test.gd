extends GdUnitTestSuite
## CombinedPeer: one server over two transports. Two ENet servers on different ports stand in for LAN and Steam (real
## Steam cannot run in a test); the clients are real ENet clients, each with its own SceneMultiplayer, talking through
## real RPCs over localhost.

const A := "lan"
const B := "steam"


## One end of the session: a node with the RPCs under test and its own SceneMultiplayer.
class End extends Node:
	var api := SceneMultiplayer.new()
	var got: Array = []          # [sender, payload]
	var connected: Array = []
	var gone: Array = []

	func _enter_tree() -> void:
		name = "End"
		get_tree().set_multiplayer(api, get_path())
		api.peer_connected.connect(func(id: int): connected.append(id))
		api.peer_disconnected.connect(func(id: int): gone.append(id))

	func _exit_tree() -> void:
		if api.multiplayer_peer != null:
			api.multiplayer_peer.close()
		api.multiplayer_peer = null

	@rpc("any_peer", "call_remote", "reliable")
	func say(payload: Variant) -> void:
		got.append([api.get_remote_sender_id(), payload])

	@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
	func hint(payload: Variant) -> void:
		got.append([api.get_remote_sender_id(), payload])


var server: End
var combined: CombinedPeer
var ports: Array[int]


func before_test() -> void:
	ports = NetTestPorts.take(2)
	server = _end()
	combined = CombinedPeer.new()
	assert_bool(combined.add_link(A, _listen(ports[0]))).is_true()
	assert_bool(combined.add_link(B, _listen(ports[1]))).is_true()
	server.api.multiplayer_peer = combined


func after_test() -> void:
	for c in get_children():
		if c.get_child_count() > 0 and c.get_child(0) is End:
			c.free()


func _end() -> End:
	var root := Node.new()
	add_child(root)
	var e := End.new()
	root.add_child(e)
	return e


func _listen(port: int) -> ENetMultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	assert_int(p.create_server(port, 8)).is_equal(OK)
	return p


func _wait(cond: Callable, msec: int = 5000) -> bool:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


## A client connected over the transport listening on `port`; its public id is the server's newest.
func _client(port: int) -> End:
	var n := server.connected.size()
	var e := _end()
	var p := ENetMultiplayerPeer.new()
	assert_int(p.create_client("127.0.0.1", port)).is_equal(OK)
	e.api.multiplayer_peer = p
	assert_bool(await _wait(func(): return server.connected.size() > n and e.connected.has(1))).is_true()
	return e


func _payloads(e: End) -> Array:
	return e.got.map(func(g: Array): return g[1])


func test_clients_of_both_transports_talk_to_one_server() -> void:
	# Arrange
	var a := await _client(ports[0])
	var b := await _client(ports[1])
	var ida: int = server.connected[0]
	var idb: int = server.connected[1]
	# Act
	a.say.rpc_id(1, "from a")
	b.say.rpc_id(1, "from b")
	assert_bool(await _wait(func(): return server.got.size() == 2)).is_true()
	server.say.rpc_id(ida, "to a")
	server.say.rpc_id(idb, "to b")
	assert_bool(await _wait(func(): return a.got.size() == 1 and b.got.size() == 1)).is_true()
	# Assert
	assert_array(server.got).contains([[ida, "from a"], [idb, "from b"]])
	assert_array(a.got).is_equal([[1, "to a"]])
	assert_array(b.got).is_equal([[1, "to b"]])
	assert_str(combined.kind_of(ida)).is_equal(A)
	assert_str(combined.kind_of(idb)).is_equal(B)


func test_a_message_far_past_one_datagram_arrives_whole_both_ways_on_both_transports() -> void:
	var a := await _client(ports[0])
	var b := await _client(ports[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var big := PackedByteArray()
	big.resize(400000)
	for i in range(0, big.size(), 4):
		big.encode_u32(i, rng.randi())
	a.say.rpc_id(1, big)
	b.say.rpc_id(1, big)
	server.say.rpc_id(server.connected[0], big)
	server.say.rpc_id(server.connected[1], big)
	assert_bool(await _wait(func(): return server.got.size() == 2 and a.got.size() == 1 and b.got.size() == 1, 15000)).is_true()
	for e in [a, b]:
		assert_bool(e.got[0][1] == big).is_true()
	assert_bool(server.got[0][1] == big and server.got[1][1] == big).is_true()


func test_each_clients_reliable_messages_keep_their_order() -> void:
	var a := await _client(ports[0])
	var b := await _client(ports[1])
	var ida: int = server.connected[0]
	var want := range(200)
	for i in want:
		# Every tenth one is large, so fragments and small packets mix.
		var pad := PackedByteArray()
		pad.resize(5000 if i % 10 == 0 else 0)
		a.say.rpc_id(1, [i, pad])
		b.say.rpc_id(1, [i, pad])
		server.say.rpc_id(ida, [i, pad])
	assert_bool(await _wait(func(): return server.got.size() == 400 and a.got.size() == 200, 15000)).is_true()
	for id in server.connected:
		assert_array(server.got.filter(func(g): return g[0] == id).map(func(g): return g[1][0])).is_equal(want)
	assert_array(_payloads(a).map(func(p): return p[0])).is_equal(want)


func test_a_broadcast_reaches_everyone_and_a_negative_target_skips_one() -> void:
	var a := await _client(ports[0])
	var a2 := await _client(ports[0])
	var b := await _client(ports[1])
	server.say.rpc("all")
	assert_bool(await _wait(func(): return [a, a2, b].all(func(e): return _payloads(e) == ["all"]))).is_true()
	# SceneMultiplayer sends raw bytes with the target it is given: 0 everyone, -id everyone but id.
	var raw := {}
	for e in [a, a2, b]:
		raw[e] = []
		e.api.peer_packet.connect(func(_id: int, data: PackedByteArray): raw[e].append(data.get_string_from_utf8()))
	server.api.send_bytes("skip".to_utf8_buffer(), -server.connected[1])
	server.api.send_bytes("end".to_utf8_buffer(), 0)
	assert_bool(await _wait(func(): return raw.values().all(func(r): return r.has("end")))).is_true()
	assert_array(raw[a]).is_equal(["skip", "end"])
	assert_array(raw[a2]).is_equal(["end"])
	assert_array(raw[b]).is_equal(["skip", "end"])


func test_transfer_mode_and_channel_are_passed_on() -> void:
	var b := await _client(ports[1])
	var id: int = server.connected[0]
	server.api.multiplayer_peer.poll()
	b.api.multiplayer_peer.set_target_peer(1)
	b.api.multiplayer_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	b.api.multiplayer_peer.transfer_channel = 3
	b.api.multiplayer_peer.put_packet("x".to_utf8_buffer())
	server.process_mode = Node.PROCESS_MODE_INHERIT
	# Read below the SceneMultiplayer: it would consume the packet. The peer is polled here only.
	server.api.multiplayer_peer = null
	var until := Time.get_ticks_msec() + 3000
	while combined.get_available_packet_count() == 0 and Time.get_ticks_msec() < until:
		combined.poll()
		b.api.poll()
		OS.delay_msec(1)
	assert_int(combined.get_available_packet_count()).is_equal(1)
	assert_int(combined.get_packet_peer()).is_equal(id)
	assert_int(combined.get_packet_mode()).is_equal(MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
	assert_int(combined.get_packet_channel()).is_equal(3)
	assert_str(combined.get_packet().get_string_from_utf8()).is_equal("x")


func test_unreliable_messages_arrive_over_both_transports() -> void:
	var a := await _client(ports[0])
	var b := await _client(ports[1])
	var sent := [0]
	assert_bool(await _wait(func():
		sent[0] += 1
		server.hint.rpc_id(server.connected[0], sent[0])
		server.hint.rpc_id(server.connected[1], sent[0])
		return a.got.size() > 3 and b.got.size() > 3)).is_true()
	for e in [a, b]:
		var seen := _payloads(e)
		var sorted := seen.duplicate()
		sorted.sort()
		assert_array(seen).is_equal(sorted)


func test_one_transport_dropping_leaves_the_other_playing() -> void:
	var a := await _client(ports[0])
	var b := await _client(ports[1])
	var ida: int = server.connected[0]
	var idb: int = server.connected[1]
	combined.remove_link(A)
	assert_array(server.gone).is_equal([ida])
	assert_bool(combined.has_link(A)).is_false()
	b.say.rpc_id(1, "still here")
	server.say.rpc_id(idb, "you too")
	assert_bool(await _wait(func(): return server.got.size() == 1 and b.got.size() == 1 and a.gone.has(1))).is_true()
	assert_array(server.gone).is_equal([ida])
	assert_int(combined.get_connection_status()).is_equal(MultiplayerPeer.CONNECTION_CONNECTED)


func test_a_transport_whose_socket_dies_is_reported_once_and_the_other_goes_on() -> void:
	await _client(ports[0])
	var b := await _client(ports[1])
	var lost: Array = []
	combined.link_lost.connect(func(k: String): lost.append(k))
	combined.link_peer(A).close()
	assert_bool(await _wait(func(): return lost == [A])).is_true()
	assert_array(server.gone).is_equal([server.connected[0]])
	b.say.rpc_id(1, "on")
	assert_bool(await _wait(func(): return server.got.size() == 1)).is_true()


func test_a_transport_added_later_takes_clients_beside_the_first() -> void:
	combined.remove_link(B)
	var a := await _client(ports[0])
	var later := NetTestPorts.one()
	assert_bool(combined.add_link(B, _listen(later))).is_true()
	var b := await _client(later)
	a.say.rpc_id(1, 1)
	b.say.rpc_id(1, 2)
	assert_bool(await _wait(func(): return server.got.size() == 2)).is_true()


func test_a_client_leaving_is_reported_with_its_public_id() -> void:
	var a := await _client(ports[0])
	await _client(ports[1])
	a.api.multiplayer_peer.close()
	assert_bool(await _wait(func(): return server.gone.size() == 1)).is_true()
	assert_array(server.gone).is_equal([server.connected[0]])
	assert_str(combined.kind_of(server.connected[0])).is_empty()


func test_the_server_can_disconnect_one_client() -> void:
	var a := await _client(ports[0])
	var b := await _client(ports[1])
	combined.disconnect_peer(server.connected[1])
	assert_bool(await _wait(func(): return b.gone.has(1) and server.gone == [server.connected[1]])).is_true()
	combined.drop_client(server.connected[0])
	assert_array(server.gone).is_equal([server.connected[1], server.connected[0]])
	assert_bool(await _wait(func(): return a.gone.has(1))).is_true()


func test_refusing_new_connections_holds_for_both_transports() -> void:
	server.api.refuse_new_connections = true
	assert_bool(combined.link_peer(A).refuse_new_connections and combined.link_peer(B).refuse_new_connections).is_true()
	server.api.refuse_new_connections = false
	await _client(ports[1])


func test_closing_frees_both_ports() -> void:
	await _client(ports[0])
	server.api.multiplayer_peer = null
	combined.close()
	assert_int(combined.get_connection_status()).is_equal(MultiplayerPeer.CONNECTION_DISCONNECTED)
	for p in ports:
		_listen(p).close()


# ---------------------------------------------------------------- colliding ids (a scripted link: ENet picks its ids)

## A listening peer whose clients, ids and packets the test scripts.
class FakeLink extends MultiplayerPeerExtension:
	var sent: Array = []         # [target, mode, channel, text]
	var dropped: Array = []
	var inbox: Array = []        # [id, text]
	var open := true
	var _t := 0
	var _m := MultiplayerPeer.TRANSFER_MODE_RELIABLE
	var _c := 0

	func _poll() -> void: pass
	func _close() -> void: open = false
	func _is_server() -> bool: return true
	func _get_unique_id() -> int: return 1
	func _get_max_packet_size() -> int: return 1 << 20
	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		return MultiplayerPeer.CONNECTION_CONNECTED if open else MultiplayerPeer.CONNECTION_DISCONNECTED
	func _set_target_peer(id: int) -> void: _t = id
	func _set_transfer_mode(m: MultiplayerPeer.TransferMode) -> void: _m = m
	func _get_transfer_mode() -> MultiplayerPeer.TransferMode: return _m
	func _set_transfer_channel(c: int) -> void: _c = c
	func _get_transfer_channel() -> int: return _c
	func _set_refuse_new_connections(_on: bool) -> void: pass
	func _is_refusing_new_connections() -> bool: return false
	func _disconnect_peer(id: int, _force: bool) -> void: dropped.append(id)
	func _put_packet_script(d: PackedByteArray) -> Error:
		sent.append([_t, _m, _c, d.get_string_from_utf8()])
		return OK
	func _get_available_packet_count() -> int: return inbox.size()
	func _get_packet_peer() -> int: return inbox[0][0]
	func _get_packet_mode() -> MultiplayerPeer.TransferMode: return MultiplayerPeer.TRANSFER_MODE_RELIABLE
	func _get_packet_channel() -> int: return 0
	func _get_packet_script() -> PackedByteArray: return (inbox.pop_front()[1] as String).to_utf8_buffer()


func test_the_same_id_on_both_transports_becomes_two_clients() -> void:
	var c := CombinedPeer.new()
	var fa := FakeLink.new()
	var fb := FakeLink.new()
	c.add_link(A, fa)
	c.add_link(B, fb)
	var ids: Array = []
	var gone: Array = []
	c.peer_connected.connect(func(id: int): ids.append(id))
	c.peer_disconnected.connect(func(id: int): gone.append(id))
	fa.peer_connected.emit(77)
	fb.peer_connected.emit(77)
	assert_int(ids.size()).is_equal(2)
	assert_int(ids[0]).is_equal(77)
	assert_int(ids[1]).is_not_equal(77)
	assert_int(c.link_id_of(ids[1])).is_equal(77)
	assert_int(c.public_id(B, 77)).is_equal(ids[1])
	# Each is addressed on its own link under the link's id, and its packets carry its public id.
	c.transfer_channel = 2
	c.set_target_peer(ids[1])
	c.put_packet("hi b".to_utf8_buffer())
	assert_array(fa.sent).is_empty()
	assert_array(fb.sent).is_equal([[77, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 2, "hi b"]])
	fa.inbox.append([77, "a"])
	fb.inbox.append([77, "b"])
	c.poll()
	var read: Array = []
	while c.get_available_packet_count() > 0:
		var from := c.get_packet_peer()
		read.append([from, c.get_packet().get_string_from_utf8()])
	assert_array(read).is_equal([[ids[0], "a"], [ids[1], "b"]])
	# One of them leaving frees only itself; packets it left unread are dropped.
	fb.inbox.append([77, "late"])
	c.poll()
	fb.peer_disconnected.emit(77)
	assert_array(gone).is_equal([ids[1]])
	assert_int(c.get_available_packet_count()).is_equal(0)
	assert_str(c.kind_of(ids[0])).is_equal(A)


func test_a_client_claiming_the_servers_id_gets_another() -> void:
	var c := CombinedPeer.new()
	var f := FakeLink.new()
	c.add_link(A, f)
	var ids: Array = []
	c.peer_connected.connect(func(id: int): ids.append(id))
	f.peer_connected.emit(1)
	assert_int(ids[0]).is_greater(1)


func test_sending_to_an_unknown_client_fails() -> void:
	combined.set_target_peer(123456)
	assert_int(combined.put_packet("x".to_utf8_buffer())).is_not_equal(OK)
