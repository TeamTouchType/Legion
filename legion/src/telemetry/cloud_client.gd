class_name CloudClient
extends RefCounted
## What every client of the cloud database shares: one request at a time, sign-in before each step, the Firestore REST
## requests, the waits after a failure, and the packing of large bodies. Driven by tick() about once a second (Telemetry);
## nothing here ever waits or loops.
##
## Offline, time-outs, 408, 429 and 5xx wait min(cap, base * 2^n) * 0.5..1 seconds after n failures in a row. A refusal
## waits too, and the third in a row stops the client until the game starts again.

## Firestore rules cap of an encoded body.
const MAX_BODY := 200000
## The largest body unpacked from the cloud.
const MAX_RAW := 4194304
## The encoding of a packed body: base64 of gzip.
const ENC := "gzip64"
const MAX_REFUSALS := 3

var transport                        # TelemetryHttp or a test fake (send(req, cb))
var auth: TelemetryAuth
var base_url: String                 # ".../documents"
var timeout_s: float = 15.0
var backoff_base_s: float = 5.0
var backoff_cap_s: float = 900.0
var rng := RandomNumberGenerator.new()
var now_ms: Callable = func() -> int: return int(Time.get_unix_time_from_system() * 1000.0)
## False while the player has sharing off, the kill switch is set, or too many refusals: nothing is sent.
var enabled: bool = true

var busy := false
var next_try_ms := 0
var failures := 0
var refusals := 0
## Counters for the developer tool and tests.
var stats := {"transient": 0, "refused": 0}


func _init(p_transport, p_auth: TelemetryAuth, p_base_url: String) -> void:
	transport = p_transport
	auth = p_auth
	base_url = p_base_url


## Runs one step if one is due. Cheap when idle.
func tick() -> void:
	pass


## Sharing was turned back on: start over with nothing held against the cloud.
func reset() -> void:
	enabled = true
	busy = false
	failures = 0
	refusals = 0
	next_try_ms = 0


# ------------------------------------------------------------------ steps

## Signs in, then calls `step`, which must end in _step_done, _backoff or _refuse.
func _start(step: Callable) -> void:
	busy = true
	auth.ensure_token(func(kind: String):
		if kind != TelemetryAuth.OK_:
			_backoff(kind == TelemetryAuth.PERMANENT)
			return
		if not enabled:
			busy = false
			return
		step.call())


## A step succeeded: the next may run at once. The counts are cleared only once everything is in sync, so a refused
## write can never loop through the steps before it.
func _step_done() -> void:
	busy = false
	next_try_ms = 0
	if _in_sync():
		failures = 0
		refusals = 0
		_show("synced")


## Overridden: nothing is left to send or read.
func _in_sync() -> bool:
	return true


## Overridden by clients that tell the player or a tool how they are doing: syncing | synced | pending | error.
func _show(_state: String) -> void:
	pass


## Waits after a failure that may pass; `permanent` (sign-in refused for good) waits the longest.
func _backoff(permanent: bool) -> void:
	stats["transient"] += 1
	busy = false
	failures += 1
	var delay := backoff_cap_s if permanent else _delay(mini(failures - 1, 16))
	next_try_ms = now_ms.call() + int(delay * rng.randf_range(0.5, 1.0) * 1000.0)
	_show("pending")


## Offline, time-outs, 408, 429 and 5xx wait. True when `res` was one of these.
func _transient(res: Dictionary) -> bool:
	if not is_transient(res):
		return false
	_backoff(false)
	return true


static func is_transient(res: Dictionary) -> bool:
	var code := int(res.get("status", 0))
	return not res.get("network_ok", false) or code == 408 or code == 429 or code >= 500


## The ID token was not accepted: the next step signs in again.
func _token_expired() -> void:
	auth.invalidate()
	_backoff(false)


## The server refused (403 or another 4xx).
func _refuse(_res: Dictionary) -> void:
	stats["refused"] += 1
	refusals += 1
	busy = false
	if refusals >= MAX_REFUSALS:
		enabled = false
		_show("error")
		return
	failures += 1
	next_try_ms = now_ms.call() + int(_delay(failures) * 1000.0)
	_show("pending")


func _delay(doublings: int) -> float:
	return minf(backoff_cap_s, backoff_base_s * pow(2.0, float(doublings)))


# ------------------------------------------------------------------ requests

func _headers() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + auth.id_token()])


## "projects/<p>/databases/<d>/documents" from the REST base URL.
func _doc_root() -> String:
	var i := base_url.find("/v1/")
	return base_url.substr(i + 4) if i >= 0 else base_url


## Reads document `path`; `done.call(res)` gets the answer, except one that only means "later" (_transient).
func _read(path: String, done: Callable) -> void:
	transport.send({"method": "GET", "url": "%s/%s" % [base_url, path], "timeout_s": timeout_s, "headers": _headers()},
		func(res: Dictionary):
			if not _transient(res):
				done.call(res))


## Commits `write` (document_write); `done` as for _read.
func _commit(write: Dictionary, done: Callable) -> void:
	_send_commit(write, func(res: Dictionary):
		if not _transient(res):
			done.call(res))


func _send_commit(write: Dictionary, answered: Callable) -> void:
	transport.send({"method": "POST", "url": base_url + ":commit", "timeout_s": timeout_s, "headers": _headers(),
		"body": JSON.stringify({"writes": [write]})}, answered)


## The write of a whole document: `fields` (Firestore REST values) at `path`, with the server's time in field `stamp`.
## `only_if`: the precondition ({"exists": false} or {"updateTime": ...}), {} for none.
func document_write(path: String, fields: Dictionary, stamp: String, only_if: Dictionary = {}) -> Dictionary:
	var write := {"update": {"name": "%s/%s" % [_doc_root(), path], "fields": fields},
		"updateTransforms": [{"fieldPath": stamp, "setToServerValue": "REQUEST_TIME"}]}
	if not only_if.is_empty():
		write["currentDocument"] = only_if
	return write


# ------------------------------------------------------------------ bodies

## [packed body, raw length] of `data` (JSON, gzip, base64).
static func encode_body(data: Dictionary) -> Array:
	var raw := JSON.stringify(data).to_utf8_buffer()
	return [pack(raw), raw.size()]


static func pack(raw: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))


## The text of a stored body, "" when it cannot be read within `max_raw`. A cloud copy may come from anyone.
static func decode_body(enc: String, body: String, max_raw: int = MAX_RAW) -> String:
	if body.length() > max_raw:
		return ""
	if enc == "json":
		return body
	if enc != ENC or body == "":
		return ""
	var raw := Marshalls.base64_to_raw(body)
	if raw.is_empty():
		return ""
	var out := raw.decompress_dynamic(max_raw, FileAccess.COMPRESSION_GZIP)
	return out.get_string_from_utf8() if not out.is_empty() else ""


## Value `kind` of field `key` in Firestore REST fields `f`, or `fallback`.
static func field(f: Dictionary, key: String, kind: String, fallback: Variant) -> Variant:
	var v = f.get(key)
	return v.get(kind, fallback) if v is Dictionary else fallback
