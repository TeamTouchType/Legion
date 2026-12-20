class_name LanDiscovery
extends Node
## Guest: the games hosted on the local network, from the beacons heard (LanBeacon). It only listens: it sends nothing,
## and its socket is open only between start() and stop() (or the node leaving the tree).
##
## Every packet is untrusted. Only local addresses count; packets are limited per sender and in all; a sender may fill
## only a few places of a short list; and a game keeps the address it was first heard from, so another computer cannot
## take over its entry.

## The list changed (a game appeared, changed or went).
signal changed

## A game not heard for this long is dropped (three missed beacons).
const EXPIRE_MS := 3500
const MAX_GAMES := 16
const MAX_GAMES_PER_SENDER := 4
## Packets read per second: from one sender (a host sends a few copies each second) and in all. The rest is discarded.
const MAX_PACKETS_PER_SENDER := 20
const MAX_PACKETS := 200

## The clock, in milliseconds (tests set their own).
var now_ms: Callable = Time.get_ticks_msec
## This game's version: a host of another version is listed but cannot be joined.
var version := SteamBridge.build_version()

var _socket: PacketPeerUDP
var _games: Dictionary = {}          # session id -> entry
var _window := -1                    # the second being counted
var _heard := 0
var _heard_from: Dictionary = {}     # sender -> packets this second


## Listens on the first free beacon port. False when none is free or beacons are off: the list stays empty.
func start() -> bool:
	stop()
	for p in LanBeacon.ports:
		var s := PacketPeerUDP.new()
		if s.bind(int(p), "0.0.0.0") == OK:
			_socket = s
			return true
	return false


func is_listening() -> bool:
	return _socket != null


## Closes the socket and forgets every game.
func stop() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	_games.clear()


## The games heard, each as a Join Game row reads it (the keys of SteamBridge.friends(), so both are listed alike) with
## "lan": true, "session", "address", "port", "seat_open", "full", "version" and "joinable".
func games() -> Array:
	return _games.values().map(func(g: Dictionary) -> Dictionary: return g.duplicate())


func _process(_delta: float) -> void:
	if _socket == null:
		return
	for i in MAX_PACKETS:
		if _socket == null or _socket.get_available_packet_count() == 0:
			break
		var data := _socket.get_packet()
		take(_socket.get_packet_ip(), data)
	expire()


## Takes packet `data` from address `ip`. True when it changed the list.
func take(ip: String, data: PackedByteArray) -> bool:
	if not _allowed(ip) or not LanBeacon.is_private(ip):
		return false
	var b := LanBeacon.decode(data)
	if b.is_empty():
		return false
	var id := String(b["session"])
	var old: Dictionary = _games.get(id, {})
	if not old.is_empty() and String(old["address"]) != ip:
		return false   # heard over a second network, or someone else's claim: the first address stays
	if bool(b["closed"]):
		if old.is_empty():
			return false
		_games.erase(id)
		changed.emit()
		return true
	if old.is_empty() and (_games.size() >= MAX_GAMES or _count_from(ip) >= MAX_GAMES_PER_SENDER):
		return false
	var g := {"lan": true, "id": 0, "session": id, "address": ip, "port": int(b["port"]), "name": String(b["name"]),
		"online": true, "state": String(b["state"]), "best_of": int(b["best_of"]), "game": int(b["game"]), "lobby_id": 0,
		"avatar": null, "app_id": 0, "seat_open": bool(b["seat_open"]), "full": bool(b["full"]),
		"version": String(b["version"]), "joinable": String(b["version"]) == version and not bool(b["full"])}
	var same := not old.is_empty() and _same(old, g)
	g["heard"] = int(now_ms.call())
	_games[id] = g
	if same:
		return false
	changed.emit()
	return true


## Drops the games not heard lately. True when one went.
func expire() -> bool:
	var now := int(now_ms.call())
	var gone := _games.keys().filter(func(id: String) -> bool: return now - int(_games[id]["heard"]) > EXPIRE_MS)
	for id in gone:
		_games.erase(id)
	if gone.is_empty():
		return false
	changed.emit()
	return true


static func _same(a: Dictionary, b: Dictionary) -> bool:
	for k in b:
		if k != "heard" and a.get(k) != b[k]:
			return false
	return true


func _count_from(ip: String) -> int:
	return _games.values().filter(func(g: Dictionary) -> bool: return String(g["address"]) == ip).size()


## Counts a packet from `ip` against this second's limits.
func _allowed(ip: String) -> bool:
	var second := int(int(now_ms.call()) / 1000.0)
	if second != _window:
		_window = second
		_heard = 0
		_heard_from.clear()
	_heard += 1
	if _heard > MAX_PACKETS:
		return false
	_heard_from[ip] = int(_heard_from.get(ip, 0)) + 1
	return int(_heard_from[ip]) <= MAX_PACKETS_PER_SENDER


func _exit_tree() -> void:
	stop()
