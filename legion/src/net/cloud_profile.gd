class_name CloudProfile
extends RefCounted
## Cloud copy of the player's profile (the chosen name and icon) and saved decks, one Firestore document
## per anonymous Firebase uid (docs/cloud-profiles.md). Owner, 9 Dec 2026: "We need to start saving profiles
## for the players in firebase".
##
## Identity: the telemetry install identity (TelemetryAuth: one anonymous uid per installation, reused across
## launches through the refresh token in user://telemetry/credential.cfg). It is NOT a verified Steam identity:
## a backup comes back on an install that kept that credential file, not on another computer.
##
## Path (firebase/firestore.rules): <collection>/{uid}, where the collection depends on the environment
## (TelemetryConfig.profile_collection: player_profiles for playtest and production, dev_player_profiles,
## test_player_profiles), so dev and test builds never touch the players' copies. Fields: FIELDS below.
##
## Protocol (one request at a time, ticked about once a second by the Telemetry node; never blocks):
##   pull (GET, once per run, before any write) -> restore what is missing locally -> push (documents:commit,
##   a full replacement) whenever the local profile or decks differ from the cloud copy, debounced after the
##   last local save. Rules for the pull:
##   - a local part (the [profile] section, or decks.json) that is missing gets the cloud part (a new install);
##   - a local part that exists is kept and pushed over the cloud one (local always wins);
##   - decks saved during this run before the pull answered are merged with the cloud decks (local wins by name);
##   - an unreadable local decks.json is set aside as decks.json.corrupt, then restored from the cloud;
##   - the gem total (GemBank, owner 9 Dec 2026 batch 4) missing locally gets the cloud total; when both exist the
##     larger one is kept (gems can only be earned so far, so the larger total is the one that has seen more games;
##     revisit once gems can be spent) and pushed if it is the local one. Since gems can be spent (card collection,
##     10 Dec 2026) the backup also holds the gems spent (gems_spent): two copies merge as the larger earned
##     (total + spent) less the larger spent, so a purchase made offline never brings its gems back;
##   - the card collection (CardCollection, 10 Dec 2026) is merged both ways: a union of copies by uid (a purchase is
##     never lost), the larger mastery counters, the newer border choice; the merged copy is pushed.
## The local files are the queue: nothing is lost offline, and the next run (or the next backoff step) pushes
## whatever still differs. Offline, 408, 429 and 5xx back off exponentially with jitter; three refusals in a row
## (for example before the rules are deployed) stop the cloud copy for this run. A cloud document written by a
## newer schema is never overwritten or restored from.

const SCHEMA := 1
## Rules cap for the encoded decks string (JSON, or base64 of gzip JSON when the JSON is longer).
const MAX_BODY := 200000
## Rules caps mirrored here so a push never fails validation.
const MAX_DECKS := 1000
const NAME_MAX := 32
const DECK_NAME_MAX := 64
const DECK_CARDS_MAX := 200
## The document's fields, all required (firebase/firestore.rules validProfile).
const FIELDS := ["schema", "uid", "env", "build", "display_name", "icon", "has_profile", "steam_hash",
	"steam_link", "has_decks", "deck_count", "decks_enc", "decks", "saved_at", "updated_at"]
## Optional fields (rules profileOptional): written only when there is something to back up, so documents of
## builds before them stay valid and read back as "none". gems: the gem total (GemBank).
## gems_spent, collection_enc and collection (card collection, 10 Dec 2026): the gems spent so far and the card
## collection (CardCollection.snapshot, JSON or base64 gzip JSON like the decks).
const OPTIONAL_FIELDS := ["gems", "gems_spent", "collection_enc", "collection"]
## The optional fields builds before the card collection knew: a push carrying the newer ones that is refused (rules
## not deployed yet) is sent again with these only, so the profile and decks backup never stops over them.
const LEGACY_OPTIONAL := ["gems"]
## Rules cap for the encoded collection string.
const MAX_COLLECTION_BODY := 300000
## Rules cap of the gem total.
const GEMS_MAX := 1000000000

var transport                        # TelemetryHttp or a test fake (send(req, cb))
var auth: TelemetryAuth
var base_url: String                 # ".../documents"
var collection: String
var env: String
var build: String
## The salted Steam-ID hash telemetry already uses ("" without Steam); stored flagged "unverified".
var steam_hash_provider: Callable = func() -> String: return ""
## Called with the parts restored from the cloud (any of "profile", "decks", "gems") so screens can refresh.
var restored_cb: Callable = func(_parts: Array) -> void: pass
## Bounded developer diagnostics sink (Telemetry._diag).
var diag: Callable = func(_text: String) -> void: pass
var timeout_s: float = 15.0
var debounce_ms: int = 5000
var backoff_base_s: float = 5.0
var backoff_cap_s: float = 900.0
var rng := RandomNumberGenerator.new()
var now_ms: Callable = func() -> int: return int(Time.get_unix_time_from_system() * 1000.0)
## False while sharing is off or the kill switch is set: nothing is sent.
var enabled: bool = true
## True after a push with the card collection fields was refused this run: later pushes leave them out.
var legacy_fields := false
var _pushed_new_fields := false

var busy := false
var pulled := false
var next_try_ms := 0
var failures := 0
var refusals := 0
## The cloud copy as last read or written (a state, see local_state); {} before the first pull.
var cloud: Dictionary = {}
var cloud_sig := ""
var _cloud_uid := ""
var _boot_decks := ""                # "missing" | "ok" | "corrupt" when this run started
var _seen_rev := -1
var _dirty_at := 0
var _snap: Dictionary = {}
var _snap_rev := -2
## Counters for the developer tool and tests.
var stats := {"pulls": 0, "pushes": 0, "restored_profile": 0, "restored_decks": 0, "merged_decks": 0, "restored_gems": 0, "restored_collection": 0,
	"transient": 0, "refused": 0}


func _init(p_transport, p_auth: TelemetryAuth, p_base_url: String, p_collection: String, p_env: String, p_build: String) -> void:
	transport = p_transport
	auth = p_auth
	base_url = p_base_url
	collection = p_collection
	env = p_env
	build = p_build
	_boot_decks = String(read_local_decks()["state"])
	_seen_rev = _rev()


## Sharing was turned back on: read the cloud copy again, with a clean backoff.
func reset() -> void:
	enabled = true
	busy = false
	pulled = false
	failures = 0
	refusals = 0
	next_try_ms = 0


## One step of the protocol if one is due. Cheap when idle: the local files are read only after a save.
func tick() -> void:
	if not enabled:
		return
	var rev := _rev()
	if rev != _seen_rev:
		_seen_rev = rev
		_dirty_at = now_ms.call()
	if busy or now_ms.call() < next_try_ms:
		return
	if pulled and auth.uid != _cloud_uid:
		pulled = false                # a new anonymous identity: its document is a different one
	if not pulled:
		_start(_pull)
		return
	if _snap_rev != _seen_rev:
		if now_ms.call() - _dirty_at < debounce_ms:
			return
		_snap = local_state(cloud)
		_snap_rev = _seen_rev
	if state_sig(_snap) != cloud_sig:
		_start(_push)


## Local saves so far (PlayerProfile.save, DeckStore writes and GemBank changes bump these).
static func _rev() -> int:
	return DeckStore.revision + PlayerProfile.revision + GemBank.revision + CardCollection.revision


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


func _headers() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + auth.id_token()])


func _doc_root() -> String:
	var i := base_url.find("/v1/")
	return base_url.substr(i + 4) if i >= 0 else base_url


# ------------------------------------------------------------------ local state

## The player's profile as saved locally: {has, name, icon}. `has` is false when the [profile] section was
## never written (a new install); a saved default name or icon is "" and still counts as present.
static func read_local_profile() -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(PlayerProfile.settings_path()) != OK or not (cf.has_section_key(PlayerProfile.SECTION, PlayerProfile.KEY_NAME)
			or cf.has_section_key(PlayerProfile.SECTION, PlayerProfile.KEY_ICON)):
		return {"has": false, "name": "", "icon": ""}
	return {"has": true, "name": clean_name(cf.get_value(PlayerProfile.SECTION, PlayerProfile.KEY_NAME, "")),
		"icon": clean_icon(cf.get_value(PlayerProfile.SECTION, PlayerProfile.KEY_ICON, ""))}


## The saved decks: {state: "missing" | "ok" | "corrupt", list: canonical decks}. Missing means no decks file
## at all (a new install); an empty list in an existing file means the player deleted every deck.
static func read_local_decks() -> Dictionary:
	if not FileAccess.file_exists(DeckStore.PATH):
		return {"state": "missing", "list": []}
	if not (JSON.parse_string(FileAccess.get_file_as_string(DeckStore.PATH)) is Array):
		return {"state": "corrupt", "list": []}
	return {"state": "ok", "list": canonical_decks(DeckStore.list())}


## The gem total as saved locally: {has, n}. `has` is false until a total was ever saved (a new install).
static func read_local_gems() -> Dictionary:
	GemBank.reset_cache()   # the file is the truth (a restore or another writer may have changed it)
	return {"has": GemBank.has_saved(), "n": clean_gems(GemBank.total()), "spent": clean_gems(GemBank.spent())}


## The card collection as saved locally: {has, data (CardCollection.clean state)}. `has` is false until a collection
## file exists.
static func read_local_collection() -> Dictionary:
	CardCollection.reset_cache()   # the file is the truth
	return {"has": CardCollection.has_saved(), "data": CardCollection.snapshot()}


## The state to upload: {profile: {has, name, icon}, decks: {has, list}, gems: {has, n}}. An unreadable local decks
## file carries the cloud decks over unchanged, so it never wipes the backup.
static func local_state(cloud_state: Dictionary = {}) -> Dictionary:
	var ld := read_local_decks()
	var decks := {"has": ld["state"] == "ok", "list": ld["list"]}
	if ld["state"] == "corrupt" and cloud_state.has("decks"):
		decks = cloud_state["decks"].duplicate(true)
	return {"profile": read_local_profile(), "decks": decks, "gems": read_local_gems(),
		"collection": read_local_collection()}


## The state of an install with nothing saved (and of a cloud document that does not exist).
static func empty_state() -> Dictionary:
	return {"profile": {"has": false, "name": "", "icon": ""}, "decks": {"has": false, "list": []},
		"gems": {"has": false, "n": 0, "spent": 0}, "collection": {"has": false, "data": CardCollection.clean(null)}}


## A gem total as stored: a whole number from 0 to GEMS_MAX (anything else is 0).
static func clean_gems(v: Variant) -> int:
	if v is String and String(v).is_valid_int():
		v = int(v)
	if not (v is int or v is float):
		return 0
	return clampi(int(v), 0, GEMS_MAX)


## A stable signature of a state (sorted-key JSON, then SHA-256).
static func state_sig(state: Dictionary) -> String:
	return JSON.stringify(state, "", true).sha256_text()


## A player name as stored: PlayerProfile's cleaning, at most NAME_MAX characters; anything else is "".
static func clean_name(v: Variant) -> String:
	if not (v is String or v is StringName):
		return ""
	return PlayerProfile.clean_name(String(v)).left(NAME_MAX)


## An icon id as stored: "steam", "card:<id>" or "" (the default); anything else is "".
static func clean_icon(v: Variant) -> String:
	if not (v is String or v is StringName):
		return ""
	var s := String(v)
	return s if s == "" or RegEx.create_from_string("^(steam|card:[0-9]{1,5})$").search(s) != null else ""


## Decks in the shape DeckStore saves ({name, cards, description, created, and "variants" when any}), checked field by field (a cloud
## copy may have been written by a modified client), names unique (the last one wins), at most MAX_DECKS.
static func canonical_decks(raw: Variant) -> Array:
	var out: Array = []
	if not (raw is Array):
		return out
	var seen := {}
	var rev: Array = raw.duplicate()
	rev.reverse()                     # walk newest first so the last deck of a name wins
	for e in rev:
		if not (e is Dictionary) or not (e.get("name") is String) or String(e["name"]) == "":
			continue
		var nm := String(e["name"]).left(DECK_NAME_MAX)
		if seen.has(nm):
			continue
		seen[nm] = true
		var cards: Array = []
		if e.get("cards") is Array:
			for c in e["cards"]:
				if (c is int or c is float) and int(c) >= 0 and int(c) < 100000 and cards.size() < DECK_CARDS_MAX:
					cards.append(int(c))
		var created = e.get("created", 0)
		var deck := {"name": nm, "cards": cards, "description": DeckStore.clean_description(e.get("description", "")),
			"created": maxi(0, int(created)) if (created is int or created is float) else 0}
		var vars := DeckStore.clean_variants(e.get("variants", {}), cards)   # card collection: per-copy variants
		if not vars.is_empty():
			deck["variants"] = vars
		out.append(deck)
		if out.size() >= MAX_DECKS:
			break
	out.reverse()
	return out


## Cloud decks first, then every local deck (a local deck replaces a cloud deck of the same name).
static func merge_decks(cloud_list: Array, local_list: Array) -> Array:
	var names := local_list.map(func(e): return e["name"])
	return cloud_list.filter(func(e): return not names.has(e["name"])) + local_list


# ------------------------------------------------------------------ encoding

## {enc, body} for a decks list: plain JSON when it fits MAX_BODY, else base64 of gzip; {} when even that is
## too long.
static func encode_decks(list: Array) -> Dictionary:
	var text := JSON.stringify(list)
	if text.length() <= MAX_BODY:
		return {"enc": "json", "body": text}
	var z := Marshalls.raw_to_base64(text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	return {"enc": "gzip64", "body": z} if z.length() <= MAX_BODY else {}


## Firestore REST fields of `state` for `uid` (updated_at is added by a REQUEST_TIME transform); {} when the
## decks cannot fit the cap.
func build_fields(state: Dictionary, uid: String) -> Dictionary:
	var enc := encode_decks(state["decks"]["list"])
	if enc.is_empty():
		return {}
	var h := String(steam_hash_provider.call())
	if RegEx.create_from_string("^[0-9a-f]{32}$").search(h) == null:
		h = ""
	var fields := {"schema": {"integerValue": str(SCHEMA)}, "uid": {"stringValue": uid}, "env": {"stringValue": env},
		"build": {"stringValue": build.left(48)}, "display_name": {"stringValue": String(state["profile"]["name"])},
		"icon": {"stringValue": String(state["profile"]["icon"])},
		"has_profile": {"booleanValue": bool(state["profile"]["has"])},
		"steam_hash": {"stringValue": h}, "steam_link": {"stringValue": "unverified" if h != "" else "none"},
		"has_decks": {"booleanValue": bool(state["decks"]["has"])},
		"deck_count": {"integerValue": str((state["decks"]["list"] as Array).size())},
		"decks_enc": {"stringValue": enc["enc"]}, "decks": {"stringValue": enc["body"]},
		"saved_at": {"integerValue": str(int(now_ms.call()))}}
	var gems: Dictionary = state.get("gems", {})
	if bool(gems.get("has", false)):
		fields["gems"] = {"integerValue": str(clean_gems(gems.get("n", 0)))}
		if not legacy_fields:
			fields["gems_spent"] = {"integerValue": str(clean_gems(gems.get("spent", 0)))}
	var col: Dictionary = state.get("collection", {})
	if bool(col.get("has", false)) and not legacy_fields:
		var ce := encode_collection(col.get("data", {}))
		if ce.is_empty():
			diag.call("cloud profile: card collection too large for the document; not uploaded")
		else:
			fields["collection_enc"] = {"stringValue": ce["enc"]}
			fields["collection"] = {"stringValue": ce["body"]}
	return fields


## {enc, body} for a collection state: plain JSON when it fits MAX_COLLECTION_BODY, else base64 of gzip; {} when even
## that is too long.
static func encode_collection(data: Variant) -> Dictionary:
	var text := JSON.stringify(CardCollection.clean(data))
	if text.length() <= MAX_COLLECTION_BODY:
		return {"enc": "json", "body": text}
	var z := Marshalls.raw_to_base64(text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	return {"enc": "gzip64", "body": z} if z.length() <= MAX_COLLECTION_BODY else {}


## The state held by a Firestore REST document, with "_schema"; {} when it is unreadable.
static func decode_doc(doc: Variant) -> Dictionary:
	if not (doc is Dictionary) or not (doc.get("fields") is Dictionary):
		return {}
	var f: Dictionary = doc["fields"]
	var schema := int(String(_val(f, "schema", "integerValue", "0")))
	if schema > SCHEMA:
		return {"_schema": schema}
	if schema != SCHEMA:
		return {}
	var state := empty_state()
	state["profile"] = {"has": bool(_val(f, "has_profile", "booleanValue", false)),
		"name": clean_name(_val(f, "display_name", "stringValue", "")), "icon": clean_icon(_val(f, "icon", "stringValue", ""))}
	if bool(_val(f, "has_decks", "booleanValue", false)):
		var text := StatsSync.decode_body(String(_val(f, "decks_enc", "stringValue", "")), String(_val(f, "decks", "stringValue", "")))
		var parsed = JSON.parse_string(text) if text != "" else null
		if not (parsed is Array):
			return {}
		state["decks"] = {"has": true, "list": canonical_decks(parsed)}
	if f.get("gems") is Dictionary:
		state["gems"] = {"has": true, "n": clean_gems(_val(f, "gems", "integerValue", "0")),
			"spent": clean_gems(_val(f, "gems_spent", "integerValue", "0"))}
	if f.get("collection") is Dictionary:
		var ctext := StatsSync.decode_body(String(_val(f, "collection_enc", "stringValue", "")),
			String(_val(f, "collection", "stringValue", "")))
		var j := JSON.new()
		if ctext != "" and j.parse(ctext) == OK and j.data is Dictionary:
			state["collection"] = {"has": true, "data": CardCollection.clean(j.data)}
	state["_schema"] = schema
	return state


static func _val(f: Dictionary, key: String, kind: String, fallback: Variant) -> Variant:
	var v = f.get(key)
	return v.get(kind, fallback) if v is Dictionary else fallback


# ------------------------------------------------------------------ pull and restore

func _pull() -> void:
	_pushed_new_fields = false
	var uid := auth.uid
	transport.send({"method": "GET", "url": "%s/%s/%s" % [base_url, collection, uid], "timeout_s": timeout_s,
		"headers": _headers()}, func(res: Dictionary):
			if _transient(res):
				return
			var code := int(res["status"])
			if code == 404:
				_pulled(uid, empty_state())
			elif code == 200:
				var state := decode_doc(JSON.parse_string(String(res.get("body", ""))))
				if int(state.get("_schema", 0)) > SCHEMA:
					# Written by a newer build: never overwrite it or restore from it in this run.
					diag.call("cloud profile: schema %d is newer than %d; not syncing" % [int(state["_schema"]), SCHEMA])
					enabled = false
					busy = false
					return
				if state.is_empty():
					diag.call("cloud profile: unreadable cloud copy; keeping local")
					state = empty_state()
				state.erase("_schema")
				_pulled(uid, state)
			elif code == 401:
				auth.invalidate()
				_backoff(false)
			else:
				_refused(res))


func _pulled(uid: String, state: Dictionary) -> void:
	stats["pulls"] += 1
	pulled = true
	_cloud_uid = uid
	cloud = state
	cloud_sig = state_sig(state)
	var restored := restore(state, _boot_decks)
	if restored.has("decks"):
		_boot_decks = "ok"
	_snap = local_state(cloud)
	_seen_rev = _rev()
	_snap_rev = _seen_rev
	_ok_step()
	if not restored.is_empty():
		restored_cb.call(restored)


## Applies the restore rules (see the header) to the local files; returns the parts written.
func restore(state: Dictionary, boot_decks: String) -> Array:
	var out: Array = []
	var p: Dictionary = state["profile"]
	if p["has"] and not read_local_profile()["has"]:
		write_local_profile(String(p["name"]), String(p["icon"]))
		stats["restored_profile"] += 1
		out.append("profile")
	if state["decks"]["has"]:
		var ld := read_local_decks()
		var list: Array = state["decks"]["list"]
		if ld["state"] == "corrupt":
			DirAccess.copy_absolute(DeckStore.PATH, DeckStore.PATH + ".corrupt")
			diag.call("cloud profile: unreadable local decks set aside; restoring the cloud copy")
		if ld["state"] != "ok":
			write_local_decks(list)
			stats["restored_decks"] += 1
			out.append("decks")
		elif boot_decks != "ok":
			# Decks saved this run before the pull answered: keep them and bring the cloud ones back too.
			var merged := merge_decks(list, ld["list"])
			if state_sig({"d": merged}) != state_sig({"d": ld["list"]}):
				write_local_decks(merged)
				stats["merged_decks"] += 1
				out.append("decks")
	var g: Dictionary = state.get("gems", {"has": false, "n": 0})
	if bool(g.get("has", false)):
		var lg := read_local_gems()
		var m := merge_gems(lg, g)
		if not lg["has"] or int(m["n"]) != int(lg["n"]) or int(m["spent"]) != int(lg["spent"]):
			# Missing here (a new install), or the backup has seen more earning or spending.
			GemBank.set_total_spent(int(m["n"]), int(m["spent"]))
			stats["restored_gems"] += 1
			out.append("gems")
	var col: Dictionary = state.get("collection", {})
	if bool(col.get("has", false)) and CardCollection.merge(col.get("data", {})):
		stats["restored_collection"] += 1
		out.append("collection")
	return out


## The gem totals `local` and `cloud` ({has, n, spent}) merged: the larger earned (n + spent) less the larger spent
## (never below 0). A missing local total takes the cloud's.
static func merge_gems(local: Dictionary, cloud_g: Dictionary) -> Dictionary:
	var cn := clean_gems(cloud_g.get("n", 0))
	var cs := clean_gems(cloud_g.get("spent", 0))
	if not bool(local.get("has", false)):
		return {"n": cn, "spent": cs}
	var ln := clean_gems(local.get("n", 0))
	var ls := clean_gems(local.get("spent", 0))
	var spent := maxi(ls, cs)
	return {"n": maxi(0, maxi(ln + ls, cn + cs) - spent), "spent": spent}


## Writes the [profile] keys (keeping the file's other sections) without PlayerProfile.save's checks, so a
## Steam icon comes back even before Steam is up; PlayerProfile falls back to the default while it is not offered.
static func write_local_profile(n: String, icon: String) -> void:
	var path := PlayerProfile.settings_path()
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value(PlayerProfile.SECTION, PlayerProfile.KEY_NAME, clean_name(n))
	cf.set_value(PlayerProfile.SECTION, PlayerProfile.KEY_ICON, clean_icon(icon))
	cf.save(path)
	PlayerProfile.reset_cache()


## Writes the decks file in DeckStore's own format (through a temporary file).
static func write_local_decks(list: Array) -> void:
	var tmp := DeckStore.PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(list, " "))
	f.close()
	if FileAccess.file_exists(DeckStore.PATH):
		DirAccess.remove_absolute(DeckStore.PATH)
	DirAccess.rename_absolute(tmp, DeckStore.PATH)


# ------------------------------------------------------------------ push

func _push() -> void:
	var state := _snap.duplicate(true)
	var sig := state_sig(state)
	var uid := auth.uid
	var fields := build_fields(state, uid)
	_pushed_new_fields = fields.keys().any(func(k): return OPTIONAL_FIELDS.has(k) and not LEGACY_OPTIONAL.has(k))
	if fields.is_empty():
		diag.call("cloud profile: decks too large for one document; not uploaded")
		cloud_sig = sig               # nothing to send until the decks change again
		busy = false
		return
	var write := {"update": {"name": "%s/%s/%s" % [_doc_root(), collection, uid], "fields": fields},
		"updateTransforms": [{"fieldPath": "updated_at", "setToServerValue": "REQUEST_TIME"}]}
	transport.send({"method": "POST", "url": base_url + ":commit", "timeout_s": timeout_s, "headers": _headers(),
		"body": JSON.stringify({"writes": [write]})}, func(res: Dictionary):
			if _transient(res):
				return
			var code := int(res["status"])
			if code == 200:
				cloud = state
				cloud_sig = sig
				stats["pushes"] += 1
				_ok_step()
			elif code == 401:
				auth.invalidate()
				_backoff(false)
			else:
				_refused(res))


# ------------------------------------------------------------------ outcomes

func _ok_step() -> void:
	busy = false
	next_try_ms = 0
	if pulled and state_sig(_snap) == cloud_sig:
		failures = 0
		refusals = 0


func _transient(res: Dictionary) -> bool:
	var code := int(res.get("status", 0))
	if not res.get("network_ok", false) or code == 408 or code == 429 or code >= 500:
		_backoff(false)
		return true
	return false


## A refusal (403 / other 4xx): try again later, and after three in a row stop for this run.
func _refused(res: Dictionary) -> void:
	stats["refused"] += 1
	if _pushed_new_fields and not legacy_fields and int(res.get("status", 0)) == 403:
		# Most likely rules from before the card collection: send the older shape from now on, at once.
		legacy_fields = true
		_pushed_new_fields = false
		busy = false
		diag.call("cloud profile: card collection fields refused; backing up without them this run")
		return
	refusals += 1
	busy = false
	diag.call("cloud profile: refused %d" % int(res.get("status", 0)))
	if refusals >= 3:
		enabled = false
		return
	failures += 1
	next_try_ms = now_ms.call() + int(minf(backoff_cap_s, backoff_base_s * pow(2.0, float(failures))) * 1000.0)


func _backoff(permanent: bool) -> void:
	stats["transient"] += 1
	busy = false
	failures += 1
	var delay := minf(backoff_cap_s, backoff_base_s * pow(2.0, float(mini(failures - 1, 16))))
	if permanent:
		delay = backoff_cap_s
	next_try_ms = now_ms.call() + int(delay * rng.randf_range(0.5, 1.0) * 1000.0)
