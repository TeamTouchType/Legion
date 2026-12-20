class_name SteamTransport
extends NetTransport
## Steam: a friends-only lobby (friends find it through the host's rich presence, or an invite) and a Steam peer-to-peer
## connection between its members. Only used while SteamBridge.available().

const KIND := "steam"
## Virtual ports a lobby's connection may use (port_for): never 0.
const PORT_SPAN := 30000
## Steam's lobby member changes that mean the member is gone (left, disconnected, kicked, banned).
const CHAT_MEMBER_GONE := 2 | 4 | 8 | 16
## A first connection may fetch the relay network config and punch through NAT; a shorter wait could abandon it just
## before it succeeds, over and over.
const CONNECT_SECONDS := 25.0

## Tests: when valid, called with the link id instead of asking Steam who a client is (platform_id).
static var id_lookup: Callable = Callable()

## The open (host) or joined (guest) lobby; 0 = none.
var lobby_id := 0
## Guest: the lobby owner's Steam id.
var host_id := 0
var _requested := 0
var _port := 0
var _error := OK
var _hosting := false
var _peer: SteamMultiplayerPeer
var _data: Dictionary = {}


## The virtual port of lobby `id`'s connection. Both sides work it out from the id, so a connection left over from an
## earlier game between the same two players can never answer for this one.
static func port_for(id: int) -> int:
	return 1 + posmod(id, PORT_SPAN)


## True when Steam's lobby member change `state` means the member is gone.
static func member_gone(state: int) -> bool:
	return state & CHAT_MEMBER_GONE != 0


func kind() -> String:
	return KIND


# ---------------------------------------------------------------- host

## Asks Steam for a friends-only lobby of `max_members`; `listening` or `failed` follows.
func open_lobby(max_members: int) -> void:
	_hosting = true
	SteamBridge.create_lobby(_on_lobby_created, max_members)


## The lobby data friends' games read ({key: String}); written now, or as soon as the lobby exists.
func set_data(data: Dictionary) -> void:
	_data = data
	if not _hosting or lobby_id == 0 or not SteamBridge.available():
		return
	var s := SteamBridge.steam()
	s.setLobbyData(lobby_id, SteamBridge.LOBBY_GAME_KEY, SteamBridge.LOBBY_GAME_VALUE)
	for k in _data:
		s.setLobbyData(lobby_id, String(k), String(_data[k]))


func _on_lobby_created(result: int, id: int) -> void:
	var s := SteamBridge.steam()
	if not _hosting or lobby_id != 0:
		# Not this session's lobby (a closed session, or a second answer): never keep it open.
		if result == 1 and id != lobby_id:
			s.leaveLobby(id)
		return
	if result != 1:
		failed.emit("Could not create a Steam lobby (result %d)." % result)
		return
	lobby_id = id
	set_data(_data)
	s.setLobbyJoinable(id, true)
	if not s.lobby_chat_update.is_connected(_on_member_change):
		s.lobby_chat_update.connect(_on_member_change)
	_peer = SteamMultiplayerPeer.new()
	_port = port_for(id)
	var err := _peer.create_host(_port)
	if err != OK:
		# Friends must not be offered a lobby nobody can connect to: leave it and stop advertising it.
		_peer = null
		s.leaveLobby(id)
		lobby_id = 0
		failed.emit("Could not open the Steam host socket (error %d)." % err)
		return
	listening.emit(_peer)


## A member left this lobby: their connection is reported gone at once (client_left) instead of when Steam notices the
## dead link, which would hold the player's place and block their next join.
func _on_member_change(lobby: int, changed_id: int, _by: int, state: int) -> void:
	if not _hosting or _peer == null or lobby != lobby_id or not member_gone(state):
		return
	var link_id := _peer.get_peer_id_for_steam_id(changed_id)
	if link_id > 0:
		client_left.emit(link_id)


func platform_id(peer: MultiplayerPeer, link_id: int) -> int:
	if id_lookup.is_valid():
		return int(id_lookup.call(link_id))
	return (peer as SteamMultiplayerPeer).get_steam_id_for_peer_id(link_id) if peer is SteamMultiplayerPeer else 0


# ---------------------------------------------------------------- guest

## Joins lobby `id`; `ready_to_connect` or `failed` follows.
func join_lobby(id: int) -> void:
	_requested = id
	var s := SteamBridge.steam()
	if not s.lobby_joined.is_connected(_on_lobby_joined):
		s.lobby_joined.connect(_on_lobby_joined)
	s.joinLobby(id)


func _on_lobby_joined(id: int, _perm: int, _locked: bool, response: int) -> void:
	if _hosting or _requested == 0 or id != _requested:
		return
	if response != SteamBridge.LOBBY_ENTER_SUCCESS:
		failed.emit("Could not join the lobby (Steam response %d)." % response)
		return
	var s := SteamBridge.steam()
	lobby_id = id
	_port = port_for(id)
	host_id = s.getLobbyOwner(id)
	if host_id == s.getSteamID():
		failed.emit("Could not join: you are the host of this lobby.")
		return
	ready_to_connect.emit()


func new_client_peer() -> MultiplayerPeer:
	var peer := SteamMultiplayerPeer.new()
	_error = peer.create_client(host_id, _port)
	return peer if _error == OK else null


func last_error() -> int:
	return _error


func host_label() -> String:
	return "%s over Steam" % SteamBridge.name_of(host_id)


func connect_seconds() -> float:
	return CONNECT_SECONDS


## When the host leaves, Steam hands the lobby to another member: the series is gone once that is this player.
func host_gone() -> bool:
	return SteamBridge.available() and lobby_id != 0 and SteamBridge.steam().getLobbyOwner(lobby_id) == SteamBridge.my_id()


func close() -> void:
	if SteamBridge.available():
		var s := SteamBridge.steam()
		if s.lobby_chat_update.is_connected(_on_member_change):
			s.lobby_chat_update.disconnect(_on_member_change)
		if s.lobby_joined.is_connected(_on_lobby_joined):
			s.lobby_joined.disconnect(_on_lobby_joined)
		if lobby_id != 0:
			s.leaveLobby(lobby_id)
		elif _requested != 0:
			s.leaveLobby(_requested)   # a join still on its way
	lobby_id = 0
	_requested = 0
	_hosting = false
	_peer = null
