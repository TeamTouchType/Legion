class_name LobbyState
extends RefCounted
## What a lobby screen shows, for the host or a guest (NetSession.lobby_state() makes it, MainMenu.set_lobby() reads it).

## "host" | "guest"; "" before there is a lobby.
var role := ""
var in_lobby := false
var best_of := 0
## The host's own deck mode ("" until chosen).
var deck_mode := ""
## [the host's, the guest's] deck mode; [] until known.
var deck_modes: Array = []
var host_name := ""
var guest_name := ""
var guest_joined := false
var guest_ready := false
## Host: a guest is in, ready, and both have chosen a deck.
var can_start := false
## Guest: the host's lobby has arrived.
var connected := false
## Guest: the host closed the lobby.
var closed := false
var spectator := false
## The Steam lobby (0 without one).
var lobby_id := 0
## Steam avatars, null without Steam; a chosen card icon (its id) shows instead.
var host_avatar: Texture2D = null
var guest_avatar: Texture2D = null
var host_icon := ""
var guest_icon := ""
## Host: friends can be invited over Steam / the game is open on the local network.
var steam := true
var lan := false
## The lobby of a saved series, and that series' score ([0, 0] otherwise).
var resume := false
var scores: Array = []


## A state with the fields named in `d`; the others keep their defaults.
static func from_dict(d: Dictionary) -> LobbyState:
	var out := LobbyState.new()
	for k in d:
		assert(String(k) in out, "LobbyState has no field " + String(k))
		out.set(String(k), d[k])
	return out
