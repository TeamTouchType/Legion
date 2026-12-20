class_name NetTestPorts
extends RefCounted
## UDP ports for network tests. Two test runs on one computer never get the same one: a port is handed out only while this
## process holds the TCP port of the same number, which the system gives to one program at a time and takes back when the
## process ends. They lie below the range the system picks from by itself (49152 and up on macOS and Windows, 32768 on
## Linux) and outside the players' own (LanTransport.HOST_PORTS, LanBeacon.PORTS).

const FIRST := 25000
const LAST := 32700
## Ports this process holds before it uses the first one again.
const HELD := 48

static var _locks: Dictionary = {}       # port -> the TCPServer that holds it
static var _order: Array[int] = []       # the held ports, next one first
static var _next := FIRST + (OS.get_process_id() * 61) % (LAST - FIRST)


## `n` different UDP ports, free now.
static func take(n: int = 1) -> Array[int]:
	var out: Array[int] = []
	while out.size() < n:
		out.append(one())
	return out


## One UDP port, free now.
static func one() -> int:
	if _order.size() >= HELD:
		for i in _order.size():
			var p: int = _order.pop_front()
			_order.append(p)
			if LanTransport.port_free(p):
				return p
	for i in LAST - FIRST:
		var p := _next
		_next = FIRST + (_next + 1 - FIRST) % (LAST - FIRST)
		if _locks.has(p):
			continue
		var lock := TCPServer.new()
		if lock.listen(p, "127.0.0.1") != OK:
			continue
		if not LanTransport.port_free(p):
			lock.stop()
			continue
		_locks[p] = lock
		_order.append(p)
		return p
	assert(false, "no free UDP port")
	return 0
