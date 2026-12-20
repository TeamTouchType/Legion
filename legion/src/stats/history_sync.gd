class_name HistorySync
extends AccountDocSync
## The cloud copy of the game history (RunHistory, in player_history/{Steam hash}; see AccountDocSync).
##
## A document of its own, not a field of the statistics': every released build writes player_stats as a full replacement of
## what it knows, so a history kept there would be erased by the next write of an older build, and it would compete with
## the duels for the body cap.
## Costs about 2 reads per start-up and History page, and 1 write per recorded run or series.

## The largest history unpacked from the cloud (100 full records are well under 1 MB of JSON).
const MAX_HISTORY_RAW := 2097152

## local | syncing | synced | pending | error (developer tool and tests; no screen shows it).
var state := "syncing"


func _init(p_transport, p_auth: TelemetryAuth, p_base_url: String, p_hash: String, p_cfg_path: String) -> void:
	super(p_transport, p_auth, p_base_url, p_hash, p_cfg_path, RunHistory.store, "player_history")


func _show(p_state: String) -> void:
	state = p_state


func _shown() -> String:
	return state


func _pack() -> Dictionary:
	return fit(RunHistory.load_data())


func _decode(doc: Variant) -> Dictionary:
	return decode_doc(doc)


## What `fit` would upload: open series and other local-only changes never make the copy dirty.
func _local_signature() -> String:
	return RunHistory.signature(_pack()["shared"])


## The shared history in a Firestore document (REST JSON) with "_rev": records only, checked; {} when it cannot be read.
static func decode_doc(doc: Variant) -> Dictionary:
	var got := read_doc(doc, MAX_HISTORY_RAW)
	if got.is_empty():
		return {}
	var out := RunHistory.sanitize({"runs": got["data"].get("runs", [])})
	out["_rev"] = got["rev"]
	return out


## The shared history to upload, trimmed (oldest records first) until it fits the cap.
static func fit(data: Dictionary) -> Dictionary:
	var sh := RunHistory.shared(data).duplicate(true)
	var enc := encode_body(sh)
	while String(enc[0]).length() > MAX_BODY and not (sh["runs"] as Array).is_empty():
		sh["runs"] = (sh["runs"] as Array).slice(maxi(1, int((sh["runs"] as Array).size() / 10.0)))
		enc = encode_body(sh)
	return {"shared": sh, "body": enc[0], "raw_len": enc[1]}
