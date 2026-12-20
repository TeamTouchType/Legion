class_name NetSessionProbe
extends NetSession
## A NetSession tests can look into and misuse: it keeps the last views as they arrived, can lose its connection, and can
## send a command with any number. On the wire it is a NetSession.

## The last 8 views received, before the log is put together.
var raw_received: Array = []


func _merge_client_log(v: Dictionary) -> void:
	raw_received.append(v.duplicate(true))
	if raw_received.size() > 8:
		raw_received.pop_front()
	super(v)


## Drops the guest's connection as if the network failed.
func simulate_drop() -> void:
	if api.multiplayer_peer != null:
		api.multiplayer_peer.close()
	# Closing our own peer does not emit server_disconnected; run the same path.
	_on_server_disconnected()


func send_raw(seq: int, cmd: Dictionary) -> void:
	_c2s_command.rpc_id(1, seq, cmd)
