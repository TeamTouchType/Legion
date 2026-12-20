class_name LanBeacon
extends RefCounted
## The packet a host broadcasts on the local network so Join Game can list it (design/multiplayer-steam-and-lan.md has
## the byte table). Pure encoding and decoding: LanAnnouncer sends, LanDiscovery receives.
##
## A game is {"session": 16 hex digits (random per hosting), "version": the game version, "port": the ENet port, "name",
## "best_of", "game" (the game a running series is on), "state": "hosting" | "in_series", "seat_open": the opponent's
## seat is free, "full": no room to watch either, "closed": hosting ended}. Nothing else is sent: no Steam id, lobby id,
## token or address (the receiver uses the address the packet came from).
##
## decode() trusts nothing: the exact length, the magic, every range and every character are checked, and anything odd
## makes the whole packet {}.

const MAGIC := 0x424E474C            # "LGNB"
## The layout's version. A change to the bytes raises it; packets of another format are ignored.
const FORMAT := 1
const MAX_NAME := 24
const MAX_VERSION := 16
const SESSION_BYTES := 8
## Bytes before the version text: magic, format, flags, best of, game, port, session.
const HEAD := 4 + 1 + 1 + 1 + 1 + 2 + SESSION_BYTES
const MAX_SIZE := HEAD + 1 + MAX_VERSION + 1 + MAX_NAME * 4
const MAX_BEST_OF := 99

const FLAG_IN_SERIES := 1
const FLAG_SEAT_OPEN := 2
const FLAG_FULL := 4
const FLAG_CLOSED := 8
const FLAGS := FLAG_IN_SERIES | FLAG_SEAT_OPEN | FLAG_FULL | FLAG_CLOSED

## UDP ports beacons are sent to and listened for on: a listener takes the first free one (two games on one computer),
## a host sends to all. Empty switches beacons off, as in automated runs; tests set their own.
const PORTS := [24670, 24671, 24672]
static var ports: Array = PORTS if LanTransport.is_player_run() else []
## Tests: the addresses to send to instead of the network's broadcast addresses.
static var targets_override: Array = []


## A new random session id.
static func new_session() -> String:
	return Crypto.new().generate_random_bytes(SESSION_BYTES).hex_encode()


## The packet for `game`.
static func encode(game: Dictionary) -> PackedByteArray:
	var flags := 0
	if String(game.get("state", "")) == "in_series":
		flags |= FLAG_IN_SERIES
	if bool(game.get("seat_open", false)):
		flags |= FLAG_SEAT_OPEN
	if bool(game.get("full", false)):
		flags |= FLAG_FULL
	if bool(game.get("closed", false)):
		flags |= FLAG_CLOSED
	var version := String(game.get("version", "")).to_ascii_buffer().slice(0, MAX_VERSION)
	var nm := NetChat.clean_name(String(game.get("name", ""))).substr(0, MAX_NAME)
	var b := StreamPeerBuffer.new()
	b.put_u32(MAGIC)
	b.put_u8(FORMAT)
	b.put_u8(flags)
	b.put_u8(clampi(int(game.get("best_of", 1)), 1, MAX_BEST_OF))
	b.put_u8(clampi(int(game.get("game", 0)), 0, MAX_BEST_OF))
	b.put_u16(int(game.get("port", 0)))
	b.put_data(String(game.get("session", "")).hex_decode())
	b.put_u8(version.size())
	b.put_data(version)
	b.put_u8(nm.length())
	for i in nm.length():
		b.put_u32(nm.unicode_at(i))
	return b.data_array


## The game packet `data` describes, or {} when it is not a well-formed beacon of this format.
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < HEAD + 2 or data.size() > MAX_SIZE:
		return {}
	if data.decode_u32(0) != MAGIC or data[4] != FORMAT:
		return {}
	var flags := data[5]
	var best_of := data[6]
	var game_no := data[7]
	var port := data.decode_u16(8)
	if flags & ~FLAGS != 0 or best_of < 1 or best_of > MAX_BEST_OF or best_of % 2 == 0 or game_no > best_of or port == 0:
		return {}
	var version_size := data[HEAD]
	if version_size < 1 or version_size > MAX_VERSION or data.size() < HEAD + 1 + version_size + 1:
		return {}
	var version := data.slice(HEAD + 1, HEAD + 1 + version_size)
	for c in version:
		if not (c == 45 or c == 46 or (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)):
			return {}   # only - . 0-9 A-Z a-z
	var at := HEAD + 1 + version_size
	var length := data[at]
	if length < 1 or length > MAX_NAME or data.size() != at + 1 + length * 4:
		return {}
	var nm := ""
	for i in length:
		var cp := data.decode_u32(at + 1 + i * 4)
		if not _name_char(cp):
			return {}
		nm += String.chr(cp)
	return {"session": data.slice(10, 10 + SESSION_BYTES).hex_encode(), "version": version.get_string_from_ascii(),
		"port": port, "name": NetChat.clean_name(nm), "best_of": best_of, "game": game_no,
		"state": "in_series" if flags & FLAG_IN_SERIES else "hosting", "seat_open": flags & FLAG_SEAT_OPEN != 0,
		"full": flags & FLAG_FULL != 0, "closed": flags & FLAG_CLOSED != 0}


## True for a printable code point: no control character, surrogate, or mark that reorders the text around it.
static func _name_char(cp: int) -> bool:
	if cp < 32 or cp > 0x10FFFF or (cp >= 127 and cp < 160) or (cp >= 0xD800 and cp <= 0xDFFF):
		return false
	return not ((cp >= 0x202A and cp <= 0x202E) or (cp >= 0x2066 and cp <= 0x2069))


## Where a host sends its beacon: the broadcast address, the broadcast address of each private IPv4 network this
## computer is on (taken as a /24, so a second network card is reached too) and this computer itself.
static func targets() -> Array:
	if not targets_override.is_empty():
		return targets_override
	var out := ["255.255.255.255", "127.0.0.1"]
	for a in IP.get_local_addresses():
		if is_private(a) and not String(a).begins_with("127."):
			var t := "%s.255" % String(a).get_basename()
			if not out.has(t):
				out.append(t)
	return out


## True for an IPv4 address of a local network (10/8, 172.16/12, 192.168/16, link-local) or this computer.
static func is_private(ip: String) -> bool:
	var p := ip.split(".")
	if p.size() != 4 or not ip.is_valid_ip_address():
		return false
	var a := int(p[0])
	var b := int(p[1])
	return a == 10 or a == 127 or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168) or (a == 169 and b == 254)
