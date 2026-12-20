class_name StatsSync
extends AccountDocSync
## The cloud copy of PlayerStats (player_stats/{Steam hash}; see AccountDocSync). Costs about 2 reads per start-up and
## Statistics dialog, and 1 write per duel or series end.

## For the developer tool and tests: {"state": local | syncing | synced | pending | error, "reason", "at"}.
static var status: Dictionary = {"state": "local", "reason": "", "at": 0}


func _init(p_transport, p_auth: TelemetryAuth, p_base_url: String, p_hash: String, p_cfg_path: String) -> void:
	super(p_transport, p_auth, p_base_url, p_hash, p_cfg_path, PlayerStats.store, "player_stats")
	linked = link_known(cfg_path, steam_hash, auth.uid)
	_relink = true   # not known now: write it
	_show("syncing")


func _show(state: String) -> void:
	set_status(state)


func _shown() -> String:
	return String(status.get("state", ""))


func _pack() -> Dictionary:
	return fit(PlayerStats.load_data())


func _decode(doc: Variant) -> Dictionary:
	return decode_doc(doc)


## `status` in words: {state, label, detail}.
static func describe() -> Dictionary:
	var st := String(status.get("state", "local"))
	var reason := String(status.get("reason", ""))
	match st:
		"synced":
			return {"state": st, "label": "Synced with your Steam account", "detail": _ago(int(status.get("at", 0)))}
		"syncing":
			return {"state": st, "label": "Syncing with your Steam account…", "detail": ""}
		"pending":
			return {"state": st, "label": "Saved on this computer", "detail": "will sync when online"}
		"error":
			return {"state": st, "label": "Saved on this computer", "detail": "cloud copy unavailable right now"}
	return {"state": "local", "label": "Kept on this computer only", "detail": reason}


static func set_status(state: String, reason: String = "") -> void:
	status = {"state": state, "reason": reason, "at": int(Time.get_unix_time_from_system())}


static func _ago(at: int) -> String:
	var s := maxi(0, int(Time.get_unix_time_from_system()) - at)
	if s < 60:
		return "just now"
	if s < 3600:
		return "%d min ago" % int(s / 60.0)
	return "%d h ago" % int(s / 3600.0)


## The shared record in a Firestore document (REST JSON) with "_rev"; {} when it cannot be read.
static func decode_doc(doc: Variant) -> Dictionary:
	var got := read_doc(doc)
	if got.is_empty():
		return {}
	var out := PlayerStats.sanitize(got["data"])
	out["_rev"] = got["rev"]
	return out


## The shared record to upload, trimmed (oldest duels, then series first) until it fits the cap.
static func fit(data: Dictionary) -> Dictionary:
	var sh := PlayerStats.shared(data).duplicate(true)
	var enc := encode_body(sh)
	while String(enc[0]).length() > MAX_BODY and (not sh["duels"].is_empty() or not sh["series"].is_empty()):
		var key := "series" if sh["duels"].is_empty() else "duels"
		sh[key] = sh[key].slice(maxi(1, sh[key].size() / 10))
		enc = encode_body(sh)
	return {"shared": sh, "body": enc[0], "raw_len": enc[1]}
