class_name CombinedPeer
extends MultiplayerPeerExtension
## One server-side multiplayer peer over several transports at once: each added link (`add_link`) is a listening
## MultiplayerPeer (an ENet server, a Steam host socket), and Godot's SceneMultiplayer sees the clients of all of them
## as the clients of one server.
##
## Ids: a client picks its own id, so clients of two transports can arrive with the same one. Each client therefore has a
## public id, unique here (its own id when free, else a new one); only this class knows the link and the link's id behind
## it. The client never learns its public id: without a server relay no message carries it.
##
## Delivery: the transfer mode and channel of every packet are passed on unchanged, and each client's packets keep the
## order its link delivered them in. Links may be added and removed while clients of the others stay connected. A link
## whose socket dies is dropped (its clients disconnect, `link_lost`) without touching the others.

## Link `kind` stopped by itself (its socket failed); its clients have been reported as disconnected.
signal link_lost(kind: String)

const SERVER_ID := 1
const MAX_ID := 0x7fffffff
## The largest packet offered to the caller (ENet's own limit; a link may refuse a smaller one itself).
const MAX_PACKET := 1 << 24

## One transport: its peer and both directions of the id mapping.
class Link extends RefCounted:
	var kind := ""
	var peer: MultiplayerPeer
	var public_of: Dictionary = {}   # the link's own id -> public id

var _links: Dictionary = {}          # kind -> Link, in the order added
var _clients: Dictionary = {}        # public id -> [Link, the link's own id]
var _inbox: Array = []               # received packets: [public id, transfer mode, channel, bytes]
var _open := true
var _target := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _channel := 0
var _refusing := false


# ---------------------------------------------------------------- links

## Adds listening peer `peer` as transport `kind`, replacing an older link of that kind. False when this peer is closed
## or `peer` is not listening.
func add_link(kind: String, peer: MultiplayerPeer) -> bool:
	if not _open or peer == null or peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return false
	remove_link(kind)
	var l := Link.new()
	l.kind = kind
	l.peer = peer
	_links[kind] = l
	peer.refuse_new_connections = _refusing
	peer.peer_connected.connect(_on_link_connected.bind(l))
	peer.peer_disconnected.connect(_on_link_disconnected.bind(l))
	return true


## Closes transport `kind`: its socket, and its clients (peer_disconnected for each). The other links are untouched.
func remove_link(kind: String) -> void:
	var l: Link = _links.get(kind)
	if l == null:
		return
	_links.erase(kind)
	_release(l)
	l.peer.close()
	for id in l.public_of.values():
		_forget(id)
		peer_disconnected.emit(id)


func has_link(kind: String) -> bool:
	return _links.has(kind)


## The peer of transport `kind`, or null.
func link_peer(kind: String) -> MultiplayerPeer:
	return (_links[kind] as Link).peer if _links.has(kind) else null


## The transport client `id` is connected over ("" for an unknown id).
func kind_of(id: int) -> String:
	return (_clients[id][0] as Link).kind if _clients.has(id) else ""


## Client `id`'s id on its own transport (0 for an unknown id).
func link_id_of(id: int) -> int:
	return int(_clients[id][1]) if _clients.has(id) else 0


## The public id of the client that transport `kind` calls `link_id` (0 when there is none).
func public_id(kind: String, link_id: int) -> int:
	return int((_links[kind] as Link).public_of.get(link_id, 0)) if _links.has(kind) else 0


## Cuts client `id` off at once and reports it (unlike disconnect_peer with `force`, which reports nothing).
func drop_client(id: int) -> void:
	if not _clients.has(id):
		return
	_disconnect_peer(id, true)
	peer_disconnected.emit(id)


func _on_link_connected(link_id: int, l: Link) -> void:
	if not _open or _links.get(l.kind) != l:
		return
	var id := link_id
	while id <= SERVER_ID or _clients.has(id):
		id = randi_range(SERVER_ID + 1, MAX_ID)
	l.public_of[link_id] = id
	_clients[id] = [l, link_id]
	peer_connected.emit(id)


func _on_link_disconnected(link_id: int, l: Link) -> void:
	if not l.public_of.has(link_id):
		return
	var id: int = l.public_of[link_id]
	_forget(id)
	l.public_of.erase(link_id)
	peer_disconnected.emit(id)


## Forgets client `id` and whatever it sent that was not read yet.
func _forget(id: int) -> void:
	_clients.erase(id)
	_inbox = _inbox.filter(func(p: Array) -> bool: return p[0] != id)


func _release(l: Link) -> void:
	if l.peer.peer_connected.is_connected(_on_link_connected):
		l.peer.peer_connected.disconnect(_on_link_connected)
	if l.peer.peer_disconnected.is_connected(_on_link_disconnected):
		l.peer.peer_disconnected.disconnect(_on_link_disconnected)


# ---------------------------------------------------------------- MultiplayerPeer

func _poll() -> void:
	for l: Link in _links.values():
		if not _open:
			return   # a disconnect handler closed this peer
		if _links.get(l.kind) != l:
			continue
		if l.peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			l.peer.poll()
		if not _open or _links.get(l.kind) != l:
			continue
		if l.peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			remove_link(l.kind)
			link_lost.emit(l.kind)
			continue
		while l.peer.get_available_packet_count() > 0:
			var link_id := l.peer.get_packet_peer()
			var mode := l.peer.get_packet_mode()
			var channel := l.peer.get_packet_channel()
			var data := l.peer.get_packet()
			if l.public_of.has(link_id):
				_inbox.append([l.public_of[link_id], mode, channel, data])


func _put_packet_script(data: PackedByteArray) -> Error:
	if not _open:
		return ERR_UNCONFIGURED
	if _target > 0:
		return _send(_target, data)
	var err := OK
	for id: int in _clients.keys():
		if id == -_target:
			continue   # a negative target: everyone but that one
		var e := _send(id, data)
		if e != OK:
			err = e
	return err


func _send(id: int, data: PackedByteArray) -> Error:
	if not _clients.has(id):
		return ERR_INVALID_PARAMETER
	var l: Link = _clients[id][0]
	l.peer.transfer_mode = _mode
	l.peer.transfer_channel = _channel
	l.peer.set_target_peer(_clients[id][1])
	return l.peer.put_packet(data)


func _get_available_packet_count() -> int:
	return _inbox.size()


func _get_packet_script() -> PackedByteArray:
	return _inbox.pop_front()[3] if not _inbox.is_empty() else PackedByteArray()


func _get_packet_peer() -> int:
	return _inbox[0][0] if not _inbox.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return _inbox[0][1] if not _inbox.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_packet_channel() -> int:
	return _inbox[0][2] if not _inbox.is_empty() else 0


func _get_max_packet_size() -> int:
	return MAX_PACKET


func _set_target_peer(id: int) -> void:
	_target = id


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _disconnect_peer(id: int, force: bool) -> void:
	if not _clients.has(id):
		return
	var l: Link = _clients[id][0]
	var link_id: int = _clients[id][1]
	if force:
		l.public_of.erase(link_id)
		_forget(id)
	l.peer.disconnect_peer(link_id, force)


func _close() -> void:
	if not _open:
		return
	_open = false
	for l: Link in _links.values():
		_release(l)
		l.peer.close()
	_links.clear()
	_clients.clear()
	_inbox.clear()


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return MultiplayerPeer.CONNECTION_CONNECTED if _open else MultiplayerPeer.CONNECTION_DISCONNECTED


func _get_unique_id() -> int:
	return SERVER_ID


func _is_server() -> bool:
	return true


func _is_server_relay_supported() -> bool:
	return false


func _set_refuse_new_connections(on: bool) -> void:
	_refusing = on
	for l: Link in _links.values():
		l.peer.refuse_new_connections = on


func _is_refusing_new_connections() -> bool:
	return _refusing
