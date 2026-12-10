class_name SavedGames
extends RefCounted
## What the player can continue (owner, 10 Dec 2026 (b), #52-#54): at most one series on this computer (against the
## bot), one campaign run and one multiplayer series this player hosts (SeriesStore keeps one save per
## kind). The main menu's Continue, the box under its cards and the Saved games list all read entries() here.
##
## An entry is a Dictionary with "kind" (KIND_SERIES, KIND_CAMPAIGN or KIND_ONLINE) and "saved_at" (ISO, local
## time). A series entry is SeriesStore.list()'s; a campaign entry is CampaignRun.saved_summary()'s (floor, floors,
## hp, max_hp, gold, seed) with the run's "title".

const KIND_SERIES := SeriesStore.KIND_SERIES
const KIND_ONLINE := SeriesStore.KIND_ONLINE
const KIND_CAMPAIGN := "campaign"
## The Continue item's label: one entry of a kind, or several (#53).
const CONTINUE_LABELS := {KIND_SERIES: "Continue series", KIND_ONLINE: "Continue series", KIND_CAMPAIGN: "Continue campaign"}
const CONTINUE_MANY := "Continue"


## Everything that can be continued, the most recently played first (at most one per kind; the newest save of a kind
## when older saves from before the one-per-kind rule are still on disk).
static func entries() -> Array:
	var out: Array = []
	var seen := {}
	for sv in SeriesStore.list():
		if String(sv.get("mode", "")) == "lan" and not NetSession.lan_enabled:
			continue   # a LAN series of an older build stays on disk, out of sight, until LAN comes back
		var k := String(sv.get("kind", SeriesStore.kind_of(String(sv.get("mode", "")))))
		if seen.has(k):
			continue
		seen[k] = true
		var e: Dictionary = (sv as Dictionary).duplicate()
		e["kind"] = k
		out.append(e)
	var run := CampaignRun.saved_summary()
	if not run.is_empty():
		var e := run.duplicate()
		e["kind"] = KIND_CAMPAIGN
		e["title"] = CampaignRun.TITLE
		out.append(e)
	out.sort_custom(func(a, b): return String(a.get("saved_at", "")) > String(b.get("saved_at", "")))
	return out


## The Continue item's label for `list` (entries()): "" when there is nothing to continue.
static func continue_label(list: Array) -> String:
	if list.is_empty():
		return ""
	if list.size() > 1:
		return CONTINUE_MANY
	return String(CONTINUE_LABELS.get(String(list[0]["kind"]), CONTINUE_MANY))


## The entry of kind `kind` in `list` (entries()), else {}.
static func of_kind(list: Array, kind: String) -> Dictionary:
	for e in list:
		if String(e["kind"]) == kind:
			return e
	return {}
