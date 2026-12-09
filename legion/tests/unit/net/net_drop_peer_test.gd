extends GdUnitTestSuite
## Owner, 9 Dec 2026: after three online games in a row, neither player could join the other ("Connecting" hung).
## Dropping a connection without closing it can leave the Steam link to the other player open, so every path that
## lets go of the connection must close it.


## A connection that records whether it was closed.
class RecordingPeer extends MultiplayerPeerExtension:
	var closed := false

	func _close() -> void:
		closed = true

	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		return MultiplayerPeer.CONNECTION_CONNECTED

	func _get_unique_id() -> int:
		return 2

	func _get_available_packet_count() -> int:
		return 0

	func _get_max_packet_size() -> int:
		return 1024

	func _poll() -> void:
		pass


var session: NetSession


func before_test() -> void:
	session = NetSession.new()
	add_child(session)
	await get_tree().process_frame


func after_test() -> void:
	if is_instance_valid(session):
		session.free()


func _disconnect_with(setup: Callable) -> RecordingPeer:
	# Arrange: a guest connected through `peer`.
	var peer := RecordingPeer.new()
	session.api.multiplayer_peer = peer
	setup.call()
	# Act: the host's side of the link goes away.
	session._on_server_disconnected()
	await get_tree().process_frame
	await get_tree().process_frame
	return peer


func test_host_closing_the_lobby_closes_the_guests_connection() -> void:
	var peer := await _disconnect_with(func(): session.in_lobby = true)
	assert_bool(peer.closed).is_true()
	assert_object(session.api.multiplayer_peer).is_null()


func test_a_lost_link_mid_series_closes_the_old_connection_before_reconnecting() -> void:
	var peer := await _disconnect_with(func(): pass)
	assert_bool(peer.closed).is_true()
	assert_object(session.api.multiplayer_peer).is_null()
