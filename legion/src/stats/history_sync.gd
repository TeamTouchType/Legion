class_name HistorySync
extends RefCounted
## Keeps the game history (RunHistory) in Firestore so a player sees the same History screen on another computer
## (owner, 10 Dec 2026 b: "Game history should sync to the cloud yes"; docs/telemetry/README.md "Cloud game history").
##
## Why a document of its own (player_history/{hash}) and not a field of the statistics' player_stats/{hash}: every
## released build writes player_stats as a full replacement of what it knows (PlayerStats.shared: duels, series,
## devices), and its sanitize / merge drop any other key. A history kept in that body would be erased by the next
## write of any older build on any of the player's computers, and the history would also compete with the duel rows
## for the 200,000-character body cap. Older builds never read or write player_history, so they cannot touch it.
##
## Identity and protocol are the statistics' (StatsSync): the same unverified Steam-hash link (stats_links/{uid}, shared
## with StatsSync through the same link file, so one link write serves both), the same document shape and rules
## (schema_version, steam_hash, uid, rev, enc, raw_len, updated_at, body), the same steps:
##   link (once per uid and hash) -> pull (GET; at start-up and when the History page opens, at most once a minute) ->
##   merge into the local history (RunHistory.merge: union by record id, newer kept, newest MAX_RUNS by date) -> push
##   (documents:commit with an updateTime / exists=false precondition) whenever the shared part differs from the cloud's.
##   A lost race is a precondition failure: pull, merge, push again. The merge is a CRDT, so the order never matters.
## The local file is the queue: offline, nothing is lost and whatever differs goes up at the next try. Offline, 408,
## 429 and 5xx back off exponentially; three refusals in a row stop the cloud copy for this run. Never blocks, never
## shows an error. A cloud copy is untrusted (anyone holding the hash can write it): it is decoded within MAX_RAW, at
## most RunHistory.MAX_SCAN records are looked at, and every field is typed and bounded (RunHistory.sanitize).
## Quota: about 2 reads per start-up (and per History page refresh) and 1 write per recorded run or series.

const LINKS := "stats_links"
const DOCS := "player_history"
const SCHEMA := 1
## Rules cap for the encoded body (base64 of gzip JSON), as the statistics'.
const MAX_BODY := StatsSync.MAX_BODY
## The largest decoded body read from the cloud (100 full records are well under 1 MB of JSON).
const MAX_RAW := 2097152
const ENC := StatsSync.ENC

var transport
var auth: TelemetryAuth
var base_url: String                 # ".../documents"
var steam_hash: String = ""
## The link file (StatsSync's: [sync] linked_hash / linked_uid), so a link made by either serves both.
var cfg_path: String = ""
var timeout_s: float = 15.0
var debounce_ms: int = 4000
var refresh_after_ms: int = 60000
var backoff_base_s: float = 5.0
var backoff_cap_s: float = 900.0
var rng := RandomNumberGenerator.new()
var now_ms: Callable = func() -> int: return int(Time.get_unix_time_from_system() * 1000.0)
## False while sharing is off or the kill switch is set: nothing is sent.
var enabled: bool = true
## local | syncing | synced | pending | error (developer tool and tests; no screen shows it).
var state := "syncing"

var busy := false
var linked := false
var pulled := false
var update_time := ""                # updateTime of the cloud document we last saw ("" = none)
var cloud_rev := 0
var cloud_sig := ""                  # signature of the shared part the cloud holds
var next_try_ms := 0
var failures := 0
var refusals := 0
var last_pull_ms := 0
var _seen_rev := -1
var _dirty_at := 0
var _local_sig_rev := -1
var _local_sig := ""
## The cloud refused us (403): the next link step writes the link even if the link file remembers it.
var _relink := false
## Counters for the developer tool and tests.
var stats := {"links": 0, "pulls": 0, "pushes": 0, "conflicts": 0, "transient": 0, "refused": 0}


func _init(p_transport, p_auth: TelemetryAuth, p_base_url: String, p_hash: String, p_cfg_path: String) -> void:
	transport = p_transport
	auth = p_auth
	base_url = p_base_url
	steam_hash = p_hash
	cfg_path = p_cfg_path
	RunHistory.use_account(steam_hash)


## Sharing was turned back on: start over (link check, pull, push) with a clean backoff.
func reset() -> void:
	enabled = true
	busy = false
	pulled = false
	failures = 0
	refusals = 0
	next_try_ms = 0
	state = "syncing"


## Ask for a fresh copy (the History page opened); at most once a minute.
func refresh() -> void:
	if enabled and pulled and now_ms.call() - last_pull_ms >= refresh_after_ms and not busy:
		pulled = false
		if failures == 0:
			next_try_ms = 0


## One step of the protocol if one is due. Cheap when idle.
func tick() -> void:
	if not enabled:
		return
	if RunHistory.revision != _seen_rev:
		_seen_rev = RunHistory.revision
		_dirty_at = now_ms.call()
	if busy or now_ms.call() < next_try_ms:
		return
	if not linked:
		_start(_link)
	elif not pulled:
		_start(_pull)
	elif _dirty() and now_ms.call() - _dirty_at >= debounce_ms:
		_start(_push)


## True when the history the cloud should hold (what `fit` would upload) differs from what it holds. Open series and
## other local-only changes never make it dirty. Computed once per history revision.
func _dirty() -> bool:
	if _local_sig_rev != RunHistory.revision:
		_local_sig_rev = RunHistory.revision
		_local_sig = RunHistory.signature(fit(RunHistory.load_data())["shared"])
	return _local_sig != cloud_sig


func _start(step: Callable) -> void:
	busy = true
	if state != "synced" or step != _push:
		state = "syncing"
	auth.ensure_token(func(kind: String):
		if kind != TelemetryAuth.OK_:
			_backoff(kind == TelemetryAuth.PERMANENT)
			return
		if not enabled:
			busy = false
			return
		step.call())


func _headers() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + auth.id_token()])


func _doc_root() -> String:
	var i := base_url.find("/v1/")
	return base_url.substr(i + 4) if i >= 0 else base_url


# ------------------------------------------------------------------ link

## True when the link file says this uid already claims this hash (written by StatsSync or by us).
func _link_known() -> bool:
	var cf := ConfigFile.new()
	if cf.load(cfg_path) != OK or auth.uid == "":
		return false
	return String(cf.get_value("sync", "linked_hash", "")) == steam_hash and String(cf.get_value("sync", "linked_uid", "")) == auth.uid


func _link() -> void:
	if not _relink and _link_known():
		linked = true
		_ok_step()
		return
	var body := {"writes": [{
		"update": {"name": "%s/%s/%s" % [_doc_root(), LINKS, auth.uid], "fields": {"steam_hash": {"stringValue": steam_hash}}},
		"updateTransforms": [{"fieldPath": "linked_at", "setToServerValue": "REQUEST_TIME"}]}]}
	transport.send({"method": "POST", "url": base_url + ":commit", "timeout_s": timeout_s, "headers": _headers(),
		"body": JSON.stringify(body)}, func(res: Dictionary):
			if _transient(res):
				return
			if int(res["status"]) == 200:
				stats["links"] += 1
				linked = true
				_relink = false
				var cf := ConfigFile.new()
				cf.load(cfg_path)
				cf.set_value("sync", "linked_hash", steam_hash)
				cf.set_value("sync", "linked_uid", auth.uid)
				DirAccess.make_dir_recursive_absolute(cfg_path.get_base_dir())
				cf.save(cfg_path)
				_ok_step()
			else:
				_refused(res))


## A 403 says the cloud may not know our link (changed, or the rules not deployed yet): claim it again once. The link
## file is left as it is (StatsSync reads it too).
func _forget_link() -> void:
	linked = false
	_relink = true


# ------------------------------------------------------------------ pull

func _pull() -> void:
	transport.send({"method": "GET", "url": "%s/%s/%s" % [base_url, DOCS, steam_hash], "timeout_s": timeout_s,
		"headers": _headers()}, func(res: Dictionary):
			if _transient(res):
				return
			var code := int(res["status"])
			if code == 404:
				update_time = ""
				cloud_rev = 0
				cloud_sig = RunHistory.signature(RunHistory.empty())
				_pulled()
			elif code == 200:
				var doc = JSON.parse_string(String(res.get("body", "")))
				var cloud := decode_doc(doc)
				if cloud.is_empty():
					_refused(res)   # unreadable copy: keep the local history, write nothing over it
					return
				update_time = String(doc.get("updateTime", ""))
				cloud_rev = int(cloud["_rev"])
				cloud.erase("_rev")
				cloud_sig = RunHistory.signature(cloud)
				var local := RunHistory.load_data()
				var merged := RunHistory.merge(local, cloud)
				if RunHistory.signature(merged) != RunHistory.signature(local):
					RunHistory.replace(merged)
				_pulled()
			elif code == 401:
				auth.invalidate()
				_backoff(false)
			elif code == 403:
				_forget_link()        # link missing or changed (or the rules not deployed yet): claim again once
				_refused(res)
			else:
				_refused(res))


func _pulled() -> void:
	stats["pulls"] += 1
	pulled = true
	last_pull_ms = now_ms.call()
	_dirty_at = 0                     # merged changes are pushed at once, not debounced
	_seen_rev = RunHistory.revision
	_ok_step()


## The shared history from a Firestore document (REST JSON) with "_rev": records only (no open series, no account),
## sanitised; {} when it cannot be read.
static func decode_doc(doc) -> Dictionary:
	if not (doc is Dictionary) or not (doc.get("fields") is Dictionary):
		return {}
	var f: Dictionary = doc["fields"]
	var body_f = f.get("body", {})
	var enc_f = f.get("enc", {})
	var rev_f = f.get("rev", {})
	var body := String(body_f.get("stringValue", "")) if body_f is Dictionary and body_f.get("stringValue") is String else ""
	var enc := String(enc_f.get("stringValue", "")) if enc_f is Dictionary and enc_f.get("stringValue") is String else ""
	var rev_s := String(rev_f.get("integerValue", "0")) if rev_f is Dictionary and rev_f.get("integerValue") is String else "0"
	var text := decode_body(enc, body)
	var parsed = JSON.parse_string(text) if text != "" else null
	if not (parsed is Dictionary):
		return {}
	var out := RunHistory.sanitize({"runs": parsed.get("runs", [])})
	out["_rev"] = clampi(int(rev_s), 0, 1000000000) if rev_s.is_valid_int() else 0
	return out


## Body text of an encoded payload ("" when it cannot be decoded within MAX_RAW).
static func decode_body(enc: String, body: String) -> String:
	if enc == "json":
		return body if body.length() <= MAX_RAW else ""
	if enc != ENC or body == "" or body.length() > MAX_RAW:
		return ""
	var raw := Marshalls.base64_to_raw(body)
	if raw.is_empty():
		return ""
	var out := raw.decompress_dynamic(MAX_RAW, FileAccess.COMPRESSION_GZIP)
	return out.get_string_from_utf8() if not out.is_empty() else ""


## The shared history to upload, trimmed (oldest records first) until it fits the rules' body cap.
static func fit(data: Dictionary) -> Dictionary:
	var sh := RunHistory.shared(data).duplicate(true)
	var enc := StatsSync.encode_body(sh)
	while String(enc[0]).length() > MAX_BODY and not (sh["runs"] as Array).is_empty():
		sh["runs"] = (sh["runs"] as Array).slice(maxi(1, (sh["runs"] as Array).size() / 10))
		enc = StatsSync.encode_body(sh)
	return {"shared": sh, "body": enc[0], "raw_len": enc[1]}


# ------------------------------------------------------------------ push

func _push() -> void:
	var pack := fit(RunHistory.load_data())
	var rev := cloud_rev + 1
	var fields := {"schema_version": {"integerValue": str(SCHEMA)}, "steam_hash": {"stringValue": steam_hash},
		"uid": {"stringValue": auth.uid}, "rev": {"integerValue": str(rev)}, "enc": {"stringValue": ENC},
		"raw_len": {"integerValue": str(int(pack["raw_len"]))}, "body": {"stringValue": String(pack["body"])}}
	var write := {"update": {"name": "%s/%s/%s" % [_doc_root(), DOCS, steam_hash], "fields": fields},
		"updateTransforms": [{"fieldPath": "updated_at", "setToServerValue": "REQUEST_TIME"}],
		"currentDocument": {"updateTime": update_time} if update_time != "" else {"exists": false}}
	var sig := RunHistory.signature(pack["shared"])
	transport.send({"method": "POST", "url": base_url + ":commit", "timeout_s": timeout_s, "headers": _headers(),
		"body": JSON.stringify({"writes": [write]})}, func(res: Dictionary):
			if _transient(res):
				return
			var code := int(res["status"])
			if code == 200:
				var d = JSON.parse_string(String(res.get("body", "")))
				var wr = d.get("writeResults", []) if d is Dictionary else []
				update_time = String(wr[0].get("updateTime", d.get("commitTime", ""))) if wr is Array and not wr.is_empty() and wr[0] is Dictionary else ""
				if update_time == "":
					pulled = false    # unknown version: read it back before the next write
				cloud_rev = rev
				cloud_sig = sig
				stats["pushes"] += 1
				_ok_step()
			elif code == 409 or (code == 400 and StatsSync._precondition(res)):
				# Another computer wrote first: read, merge and write again.
				stats["conflicts"] += 1
				pulled = false
				busy = false
				next_try_ms = 0
			elif code == 401:
				auth.invalidate()
				_backoff(false)
			elif code == 403:
				_forget_link()
				pulled = false
				_refused(res)
			else:
				_refused(res))


# ------------------------------------------------------------------ outcomes

## A step succeeded: the next one may run at once. The refusal and backoff counts are cleared only once the history is
## fully in sync, so a refused write can never loop link -> pull -> push.
func _ok_step() -> void:
	busy = false
	next_try_ms = 0
	if linked and pulled and not _dirty():
		failures = 0
		refusals = 0
		state = "synced"


## Offline, timeout, 408, 429, 5xx: back off and report "pending". True when handled.
func _transient(res: Dictionary) -> bool:
	var code := int(res.get("status", 0))
	if not res.get("network_ok", false) or code == 408 or code == 429 or code >= 500:
		_backoff(false)
		return true
	return false


## A refusal (403 / other 4xx): try again later, and after three in a row stop for this run.
func _refused(_res: Dictionary) -> void:
	stats["refused"] += 1
	refusals += 1
	busy = false
	if refusals >= 3:
		enabled = false
		state = "error"
		return
	failures += 1
	next_try_ms = now_ms.call() + int(minf(backoff_cap_s, backoff_base_s * pow(2.0, float(failures))) * 1000.0)
	state = "pending"


func _backoff(permanent: bool) -> void:
	stats["transient"] += 1
	busy = false
	failures += 1
	var delay := minf(backoff_cap_s, backoff_base_s * pow(2.0, float(mini(failures - 1, 16))))
	if permanent:
		delay = backoff_cap_s
	next_try_ms = now_ms.call() + int(delay * rng.randf_range(0.5, 1.0) * 1000.0)
	state = "pending"
