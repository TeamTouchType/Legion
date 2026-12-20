class_name AccountDocSync
extends CloudClient
## Keeps one AccountStore (the statistics, the game history) in a Firestore document of the player's Steam account, so it
## is the same on every computer (docs/telemetry/README.md "Cloud statistics").
##
## Identity: an UNVERIFIED Steam link. The key is the salted one-way hash of the Steam ID this client reports
## (Telemetry.hash_steam_id), never the raw one. A modified client could claim another player's hash and write there, so
## nothing here is used for match authority or the competitive metrics, and every copy read is checked field by field.
##
## Paths (firebase/firestore.rules):
##   stats_links/{uid}      {steam_hash, linked_at}: this anonymous uid claims one hash.
##   <collection>/{hash}    {schema_version, steam_hash, uid, rev, enc, raw_len, updated_at, body}: readable and writable
##                          only by a uid whose link names `hash`.
## Steps:
##   link (once per uid and hash; the link file is shared by all syncs) -> pull (at start-up and when a screen opens, at
##   most once a minute) -> merge into the local file -> push, when the shared part differs from the cloud's, only if
##   the document is still the one read. When another computer wrote first: pull, merge, push again. The merge gives the
##   same result in any order.
## The local file is the queue: offline nothing is lost, and whatever differs goes up at the next try.

const LINKS := "stats_links"
const SCHEMA := 1

var store: AccountStore
var collection: String
var steam_hash: String = ""
## Remembers which uid linked which hash ([sync] linked_hash / linked_uid).
var cfg_path: String = ""
var debounce_ms: int = 4000
var refresh_after_ms: int = 60000

var linked := false
var pulled := false
var update_time := ""                # updateTime of the cloud document last seen ("" = none)
var cloud_rev := 0
var cloud_sig := ""                  # signature of the shared part the cloud holds
var last_pull_ms := 0
var _seen_rev := -1
var _dirty_at := 0
var _sig_rev := -1
var _sig := ""
## The next link step writes the link even when the link file remembers it.
var _relink := false


func _init(p_transport, p_auth: TelemetryAuth, p_base_url: String, p_hash: String, p_cfg_path: String, p_store: AccountStore,
		p_collection: String) -> void:
	super(p_transport, p_auth, p_base_url)
	steam_hash = p_hash
	cfg_path = p_cfg_path
	store = p_store
	collection = p_collection
	stats = {"links": 0, "pulls": 0, "pushes": 0, "conflicts": 0, "transient": 0, "refused": 0}
	store.use_account(steam_hash)


## Overridden: {"shared", "body", "raw_len"} of what goes up, within the body cap.
func _pack() -> Dictionary:
	return {}


## Overridden: the shared record in a Firestore document with "_rev", checked; {} when it cannot be read.
func _decode(_doc: Variant) -> Dictionary:
	return {}


## Overridden: the signature of what the cloud should hold.
func _local_signature() -> String:
	return store.signature(store.data())


## Overridden: the state last shown (_show).
func _shown() -> String:
	return ""


func reset() -> void:
	super()
	pulled = false
	_show("syncing")


## Asks for a fresh copy (a screen showing it opened); at most once a minute.
func refresh() -> void:
	if enabled and pulled and now_ms.call() - last_pull_ms >= refresh_after_ms and not busy:
		pulled = false
		if failures == 0:
			next_try_ms = 0


func tick() -> void:
	if not enabled:
		return
	if store.revision != _seen_rev:
		_seen_rev = store.revision
		_dirty_at = now_ms.call()
	if busy or now_ms.call() < next_try_ms:
		return
	if not linked:
		_start(_link)
	elif not pulled:
		_start(_pull)
	elif _dirty() and now_ms.call() - _dirty_at >= debounce_ms:
		_start(_push)


## True when the cloud should hold something else. Worked out once per change of the store.
func _dirty() -> bool:
	if _sig_rev != store.revision:
		_sig_rev = store.revision
		_sig = _local_signature()
	return _sig != cloud_sig


func _in_sync() -> bool:
	return linked and pulled and not _dirty()


func _start(step: Callable) -> void:
	if _shown() != "synced" or step != _push:
		_show("syncing")
	super(step)


# ------------------------------------------------------------------ link

## True when link file `path` says that `uid` already claims `hash`.
static func link_known(path: String, account_hash: String, uid: String) -> bool:
	var cf := AtomicFile.read_config(path)
	return uid != "" and String(cf.get_value("sync", "linked_hash", "")) == account_hash and String(cf.get_value("sync", "linked_uid", "")) == uid


func _link() -> void:
	if not _relink and link_known(cfg_path, steam_hash, auth.uid):
		linked = true
		_step_done()
		return
	_commit(document_write("%s/%s" % [LINKS, auth.uid], {"steam_hash": {"stringValue": steam_hash}}, "linked_at"), _on_link)


func _on_link(res: Dictionary) -> void:
	if int(res["status"]) != 200:
		_refuse(res)
		return
	stats["links"] += 1
	linked = true
	_relink = false
	DirAccess.make_dir_recursive_absolute(cfg_path.get_base_dir())
	AtomicFile.update_config(cfg_path, "sync", {"linked_hash": steam_hash, "linked_uid": auth.uid})
	_step_done()


## A 403: the cloud may not know the link (changed, or the rules are not deployed yet). It is claimed again; the link file
## stays, as other syncs read it.
func _forget_link() -> void:
	linked = false
	_relink = true


# ------------------------------------------------------------------ pull

func _pull() -> void:
	_read("%s/%s" % [collection, steam_hash], _on_pull)


func _on_pull(res: Dictionary) -> void:
	match int(res["status"]):
		404:
			update_time = ""
			cloud_rev = 0
			cloud_sig = store.signature(store.empty())
			_pulled()
		200:
			var doc = JSON.parse_string(String(res.get("body", "")))
			var cloud := _decode(doc)
			if cloud.is_empty():
				_refuse(res)   # unreadable: keep the local record and write nothing over the cloud's
				return
			update_time = String(doc.get("updateTime", ""))
			cloud_rev = int(cloud["_rev"])
			cloud.erase("_rev")
			cloud_sig = store.signature(cloud)
			var merged := store.merge(store.data(), cloud)
			if store.signature(merged) != store.signature(store.data()):
				store.replace(merged)
			_pulled()
		401:
			_token_expired()
		403:
			_forget_link()
			_refuse(res)
		_:
			_refuse(res)


func _pulled() -> void:
	stats["pulls"] += 1
	pulled = true
	last_pull_ms = now_ms.call()
	_dirty_at = 0                     # what the merge added goes up at once
	_seen_rev = store.revision
	_step_done()


## {"data": the parsed body, "rev"} of a Firestore document (REST JSON) in the shape above; {} when it cannot be read.
static func read_doc(doc: Variant, max_raw: int = MAX_RAW) -> Dictionary:
	if not (doc is Dictionary) or not (doc.get("fields") is Dictionary):
		return {}
	var f: Dictionary = doc["fields"]
	var body = field(f, "body", "stringValue", "")
	var enc = field(f, "enc", "stringValue", "")
	var rev = field(f, "rev", "integerValue", "0")
	if not (body is String and enc is String):
		return {}
	var text := decode_body(enc, body, max_raw)
	var parsed = JSON.parse_string(text) if text != "" else null
	if not (parsed is Dictionary):
		return {}
	return {"data": parsed, "rev": clampi(int(rev), 0, 1000000000) if rev is String and rev.is_valid_int() else 0}


# ------------------------------------------------------------------ push

func _push() -> void:
	var up := _pack()
	var rev := cloud_rev + 1
	var fields := {"schema_version": {"integerValue": str(SCHEMA)}, "steam_hash": {"stringValue": steam_hash},
		"uid": {"stringValue": auth.uid}, "rev": {"integerValue": str(rev)}, "enc": {"stringValue": ENC},
		"raw_len": {"integerValue": str(int(up["raw_len"]))}, "body": {"stringValue": String(up["body"])}}
	var only_if: Dictionary = {"updateTime": update_time} if update_time != "" else {"exists": false}
	_commit(document_write("%s/%s" % [collection, steam_hash], fields, "updated_at", only_if),
		_on_push.bind(rev, store.signature(up["shared"])))


func _on_push(res: Dictionary, rev: int, sig: String) -> void:
	var code := int(res["status"])
	if code == 200:
		update_time = _written_at(res)
		if update_time == "":
			pulled = false    # unknown version: read it back before the next write
		cloud_rev = rev
		cloud_sig = sig
		stats["pushes"] += 1
		_step_done()
	elif code == 409 or (code == 400 and _lost_race(res)):
		stats["conflicts"] += 1
		pulled = false
		busy = false
		next_try_ms = 0
	elif code == 401:
		_token_expired()
	elif code == 403:
		_forget_link()
		pulled = false
		_refuse(res)
	else:
		_refuse(res)


## The updateTime a commit gave the document ("" when the answer does not say).
static func _written_at(res: Dictionary) -> String:
	var d = JSON.parse_string(String(res.get("body", "")))
	var results = d.get("writeResults", []) if d is Dictionary else []
	if not (results is Array) or results.is_empty() or not (results[0] is Dictionary):
		return ""
	return String(results[0].get("updateTime", d.get("commitTime", "")))


## True when a 400 means that another computer wrote first.
static func _lost_race(res: Dictionary) -> bool:
	var d = JSON.parse_string(String(res.get("body", "")))
	return d is Dictionary and d.get("error") is Dictionary and String(d["error"].get("status", "")) in ["FAILED_PRECONDITION", "ABORTED", "ALREADY_EXISTS"]
