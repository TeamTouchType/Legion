class_name NetSpectators
extends RefCounted
## The people watching a hosted game: who they are, whose side they watch, and which player lets them see their cards. Kept
## by the host only (NetSession). A permission ends when its spectator leaves: one who comes back starts from nothing.

## How much of the game's log somebody was sent.
class LogSent:
	extends RefCounted
	var seq := 0
	var game := -1

	## The next view carries the whole log.
	func restart() -> void:
		seq = 0
		game = -1


class Watcher:
	extends RefCounted
	var id := 0
	var name := ""
	var token := ""
	## The seat whose side they watch.
	var follow := 0
	var sent_log := LogSent.new()


var _by_peer: Dictionary = {}              # peer id -> Watcher, in joining order
var _allowed: Array = [{}, {}]             # per seat: the ids that may see its cards
var _next_id := 1
var _cursor_at: Array = [0, 0]             # per seat: when its cursor was last passed on (msec)


func size() -> int:
	return _by_peer.size()


func is_empty() -> bool:
	return _by_peer.is_empty()


func has(peer: int) -> bool:
	return _by_peer.has(peer)


func peers() -> Array:
	return _by_peer.keys()


## The spectator connected as `peer`, or null.
func of(peer: int) -> Watcher:
	return _by_peer.get(peer)


## The peer of spectator `id`, or 0.
func peer_of(id: int) -> int:
	for p in _by_peer:
		if _by_peer[p].id == id:
			return p
	return 0


## The peer, other than `except`, whose spectator has session token `token`, or 0.
func peer_with(token: String, except: int = 0) -> int:
	for p in _by_peer:
		if p != except and _by_peer[p].token == token:
			return p
	return 0


func add(peer: int, name: String, token: String) -> Watcher:
	var w := Watcher.new()
	w.id = _next_id
	w.name = name
	w.token = token
	_next_id += 1
	_by_peer[peer] = w
	return w


## Forgets `peer`'s spectator and every permission given to them; returns them, or null.
func drop(peer: int) -> Watcher:
	var w := of(peer)
	if w != null:
		_by_peer.erase(peer)
		for seat in 2:
			_allowed[seat].erase(w.id)
	return w


## True when player `seat` lets spectator `id` see their cards.
func may_see(seat: int, id: int) -> bool:
	return _allowed[seat].has(id)


## True when player `seat` lets anyone see their cards.
func anyone_may_see(seat: int) -> bool:
	return not _allowed[seat].is_empty()


## Player `seat` lets spectator `w` see their cards, who then watches that side, or no longer does. Private log lines
## differ between views, so the whole log goes out again.
func allow(seat: int, w: Watcher, on: bool) -> void:
	if on:
		_allowed[seat][w.id] = true
		w.follow = seat
	else:
		_allowed[seat].erase(w.id)
	w.sent_log.restart()


## The spectators as player `seat` sees them: [{"id", "name", "allowed"}] in joining order.
func list(seat: int) -> Array:
	var out := _by_peer.values().map(func(w): return {"id": w.id, "name": w.name, "allowed": may_see(seat, w.id)})
	out.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	return out


## The spectators as another spectator sees them: [{"id", "name"}] (who lets whom see cards is the players' business).
func people() -> Array:
	return list(0).map(func(s): return {"id": s["id"], "name": s["name"]})


func restart_logs() -> void:
	for p in _by_peer:
		_by_peer[p].sent_log.restart()


## The peers that get seat `seat`'s cursor at `now` (msec): those watching that side with leave to see its cards, at most
## CursorTrack.MAX_RELAY_HZ times a second.
func cursor_peers(seat: int, now: int) -> Array:
	if now - int(_cursor_at[seat]) < int(1000.0 / CursorTrack.MAX_RELAY_HZ):
		return []
	_cursor_at[seat] = now
	return _by_peer.keys().filter(func(p): return _by_peer[p].follow == seat and may_see(seat, _by_peer[p].id))


## Tests: the next cursor position goes out whenever the last one did.
func forget_cursor_times() -> void:
	_cursor_at = [0, 0]
