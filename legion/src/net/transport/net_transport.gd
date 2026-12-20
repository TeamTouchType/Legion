class_name NetTransport
extends RefCounted
## One way two computers reach each other (SteamTransport, LanTransport), behind the same few calls, so NetSession holds
## no transport details. A host opens its transports' listening peers and joins them in one CombinedPeer; a guest uses
## the one transport it joined with, for its first connection and for every reconnect.

## Host: the listening peer is open and may be added to the session. Emitted by the transports (subclasses).
@warning_ignore("unused_signal")
signal listening(peer: MultiplayerPeer)
## Guest: the host is known; NetSession connects now. Emitted by the transports (subclasses).
@warning_ignore("unused_signal")
signal ready_to_connect
## `text` (player-facing) says why this transport cannot host or join. Emitted by the transports (subclasses).
@warning_ignore("unused_signal")
signal failed(text: String)
## Host: the transport knows client `link_id` (its own id) left, before the connection noticed. Emitted by the
## transports (subclasses).
@warning_ignore("unused_signal")
signal client_left(link_id: int)


## The transport's id: CombinedPeer link kind, NetSession.transport and the views' net "transport" value.
func kind() -> String:
	return ""


## Guest: a new connecting peer to the host, or null (last_error() says why).
func new_client_peer() -> MultiplayerPeer:
	return null


func last_error() -> int:
	return OK


## Guest: the host as status lines name it.
func host_label() -> String:
	return ""


## Guest: seconds a connection attempt may take before it is abandoned and tried again.
func connect_seconds() -> float:
	return 10.0


## Guest: the transport knows the host is gone for good.
func host_gone() -> bool:
	return false


## Host: the verified platform id (Steam id) of client `link_id` of listening peer `peer`; 0 when the transport cannot
## verify one.
func platform_id(_peer: MultiplayerPeer, _link_id: int) -> int:
	return 0


## Lets go of everything the transport holds outside the connection itself. Safe to call more than once.
func close() -> void:
	pass
