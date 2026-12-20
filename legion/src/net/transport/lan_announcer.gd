class_name LanAnnouncer
extends Node
## Host: broadcasts the hosted game (LanBeacon) once a second while it runs, so Join Game on other computers lists it.
## About 100 bytes to each address and port: under 2 KB/s in all. A send that fails (no network, no permission) is
## skipped; hosting itself never depends on it. Its socket only sends and closes with stop() or when the node leaves.

const INTERVAL := 1.0

var _describe: Callable
var _timer: Timer
var _socket: PacketPeerUDP
var _last: Dictionary = {}
var _warned := false


## Starts announcing what `describe` returns each time (a LanBeacon game; {} = nothing to join now).
func start(describe: Callable) -> void:
	stop()
	if LanBeacon.ports.is_empty():
		return
	_describe = describe
	_socket = PacketPeerUDP.new()
	_socket.set_broadcast_enabled(true)
	if _timer == null:
		_timer = Timer.new()
		_timer.wait_time = INTERVAL
		_timer.timeout.connect(announce)
		add_child(_timer)
	_timer.start()
	announce()


func is_announcing() -> bool:
	return _socket != null


## Sends the beacon now. A game that stopped being joinable is taken back once (closed) and then not sent.
func announce() -> void:
	if _socket == null:
		return
	var game: Dictionary = _describe.call() if _describe.is_valid() else {}
	if game.is_empty():
		_take_back()
		return
	_last = game
	_send(game)


## Takes the game off the other computers' lists and closes the socket.
func stop() -> void:
	if _timer != null:
		_timer.stop()
	if _socket == null:
		return
	_take_back()
	_socket.close()
	_socket = null


func _take_back() -> void:
	if _last.is_empty():
		return
	_last["closed"] = true
	_send(_last)
	_last = {}


func _send(game: Dictionary) -> void:
	var data := LanBeacon.encode(game)
	var sent := false
	for address in LanBeacon.targets():
		if String(address).begins_with("127.") and not LanBeacon.targets_override.has(address):
			_send_to(address, data)   # this computer always answers: it says nothing about the network
		elif _send_to(address, data):
			sent = true
	if not sent and not _warned:
		_warned = true   # once per session: a blocked network fails every second
		print("[lan] The local network refused the beacon (no network or no permission).")


## Sends `data` to every beacon port of `address`. True when the system took one.
func _send_to(address: String, data: PackedByteArray) -> bool:
	var sent := false
	for p in LanBeacon.ports:
		if _socket.set_dest_address(address, int(p)) == OK and _socket.put_packet(data) == OK:
			sent = true
	return sent


func _exit_tree() -> void:
	stop()
