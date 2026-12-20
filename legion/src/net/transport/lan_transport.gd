class_name LanTransport
extends NetTransport
## The local network: an ENet (UDP) server or client. Finding games is LanAnnouncer's (host) and LanDiscovery's (guest)
## job; this is only the connection.

## The id stays "enet": it is what older games and saved session files call this transport.
const KIND := "enet"
const DEFAULT_PORT := 24680
## The ports a host tries, in order; the last resort is any free port (0). The beacon carries the one it got.
const HOST_PORTS := [24680, 24681, 24682, 24683, 24684, 24685, 24686, 24687, 0]

## The ports open() tries. Automated runs take any free port, so runs side by side never meet.
static var host_ports: Array = HOST_PORTS if is_player_run() else [0]

## Host: the port listened on. Guest: the host's port.
var port := 0
## Guest: the host's address.
var address := ""
var _error := OK


## False for automated runs (tests, dev scripts, screenshot drivers): they never use the players' ports or beacons.
static func is_player_run() -> bool:
	return SeriesStore._default_dir() == SeriesStore.PLAYER_DIR


func kind() -> String:
	return KIND


# ---------------------------------------------------------------- host

## Listens on the first free port of `ports` for up to `max_peers` clients. Null when none could be opened.
func listen(max_peers: int, ports: Array = host_ports) -> MultiplayerPeer:
	for wanted in ports:
		var p: int = int(wanted) if int(wanted) != 0 else LanTransport.free_port()
		if not LanTransport.port_free(p):
			_error = ERR_ALREADY_IN_USE
			continue
		var peer := ENetMultiplayerPeer.new()
		_error = peer.create_server(p, max_peers)
		if _error == OK:
			port = p
			return peer
	return null


## True when UDP port `p` can be opened now, for IPv4 alone and for every address: a program holding only its IPv4 side
## would still take the local network's packets, and the system lets both be open at once. (Asked before hosting: a failed
## ENet server prints an engine error.)
static func port_free(p: int) -> bool:
	for bind_address in ["0.0.0.0", "*"]:
		var probe := PacketPeerUDP.new()
		var ok := probe.bind(p, bind_address) == OK
		probe.close()
		if not ok:
			return false
	return true


## A UDP port the system has free for every address (port_free). Asking for port 0 is not enough: the system may then
## choose one whose IPv4 side another program holds, and nothing would ever arrive. 0 when none was found.
static func free_port() -> int:
	for i in 32:
		var probe := PacketPeerUDP.new()
		var ok := probe.bind(0, "0.0.0.0") == OK
		var p := probe.get_local_port() if ok else 0
		probe.close()
		if p != 0 and port_free(p):
			return p
	return 0


# ---------------------------------------------------------------- guest

func set_host(p_address: String, p_port: int) -> void:
	address = p_address
	port = p_port


func new_client_peer() -> MultiplayerPeer:
	var peer := ENetMultiplayerPeer.new()
	_error = peer.create_client(address, port, 0, 0, 0, LanTransport.free_port())
	return peer if _error == OK else null


## A host on the local network answers in milliseconds; one that has not by now is asked again.
func connect_seconds() -> float:
	return 5.0


func last_error() -> int:
	return _error


func host_label() -> String:
	return "%s:%d" % [address, port]
