class_name CampaignDecks
extends RefCounted
## The campaign's enemy decks (owner, 9 Dec 2026, batch 4: "these decks are to be used by the enemies on the
## campaign map, the user doesn't need to see them for now, just keep them in the game and randomly assign them to
## the enemy options on the campaign map matching the correct tier"). Read from data/campaign_decks.json:
##
##   {"decks": [{"id": "t01-c1", "name", "theme", "tier": 1..13, "kind": "combat" | "elite" | "boss",
##               "main_card": id, "main": [ids, one per copy], "extra": [ids]}]}
##
## `tier` is the map floor (1..12, CampaignMap's room "tier" + 1); the boss decks are tier 13. Each fight room of a
## new run gets one of these (CampaignMap.generate, `pick`); the room's map card is the deck's `main_card`, the fight
## plays the deck and shows its name. The Structure decks (data/starter_decks.json) stay for everything else, and
## for runs saved before these decks existed (their rooms name a Structure deck by index).

## Where the decks live.
const PATH := "res://data/campaign_decks.json"
## The kinds of fight, and which kinds stand in for one when a floor has none of it (an elite floor with no elite
## deck plays a combat deck of that floor; a boss with no boss deck plays the strongest elite, then combat).
const KINDS := ["combat", "elite", "boss"]
const KIND_FALLBACK := {"combat": ["combat"], "elite": ["elite", "combat"], "boss": ["boss", "elite", "combat"]}
## The boss decks' tier.
const BOSS_TIER := 13

static var _cache: Array = []
static var _cached_path := ""


## Every deck of the file at `path` (cached per path), each normalised: {"id": String, "name", "theme", "tier": int,
## "kind", "main_card": int, "main": [int], "extra": [int]}. Decks without an id, a known kind or a single card are
## left out. [] when the file is missing or unreadable (new runs then fall back to the Structure decks).
static func load_all(path: String = PATH) -> Array:
	if _cached_path == path:
		return _cache
	_cached_path = path
	_cache = parse(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	return _cache


## Forgets the loaded decks (tests; a hot reload of the file).
static func reset_cache() -> void:
	_cache = []
	_cached_path = ""


## The decks of JSON text `text` (see load_all).
static func parse(text: String) -> Array:
	var out := []
	if text.strip_edges() == "":
		return out
	var d = JSON.parse_string(text)
	var raw = d.get("decks", []) if d is Dictionary else (d if d is Array else [])
	if not (raw is Array):
		return out
	for dk in raw:
		if not (dk is Dictionary):
			continue
		var kind := String(dk.get("kind", "combat"))
		var id := String(dk.get("id", ""))
		var main: Array = _ids(dk.get("main", []))
		var extra: Array = _ids(dk.get("extra", []))
		if id == "" or not (kind in KINDS) or main.size() + extra.size() == 0:
			continue
		out.append({"id": id, "name": String(dk.get("name", id)), "theme": String(dk.get("theme", "")),
			"tier": int(dk.get("tier", BOSS_TIER if kind == "boss" else 1)), "kind": kind,
			"main_card": int(dk.get("main_card", -1)), "main": main, "extra": extra})
	return out


static func _ids(a) -> Array:
	if not (a is Array):
		return []
	var out := []
	for i in a:
		if (i is int or i is float) and int(i) > 0:
			out.append(int(i))
	return out


## The deck with id `id` among `decks` ({} when none).
static func by_id(decks: Array, id: String) -> Dictionary:
	for dk in decks:
		if String(dk["id"]) == id:
			return dk
	return {}


## The deck for a fight of `kind` on map floor `tier` (1..12; a boss: any tier), drawn from `rng`, avoiding the ids in
## `avoid` (the decks already on that floor) while another one fits. When the floor has no deck of that kind the
## nearest lower floor's are used, then the nearest higher; then the next kind of KIND_FALLBACK. {} when `decks` is
## empty.
static func pick(decks: Array, tier: int, kind: String, rng: RandomNumberGenerator, avoid: Array = []) -> Dictionary:
	var pool := candidates(decks, tier, kind)
	if pool.is_empty():
		return {}
	var fresh := pool.filter(func(dk): return not (String(dk["id"]) in avoid))
	if not fresh.is_empty():
		pool = fresh
	return pool[rng.randi_range(0, pool.size() - 1)]


## The decks a fight of `kind` on floor `tier` may draw from (see pick), in file order.
static func candidates(decks: Array, tier: int, kind: String) -> Array:
	for k in KIND_FALLBACK.get(kind, ["combat"]):
		var of_kind := decks.filter(func(dk): return String(dk["kind"]) == k)
		if of_kind.is_empty():
			continue
		if k == "boss":
			return of_kind
		var want := BOSS_TIER if kind == "boss" else tier
		# The floor itself, then the nearest lower floor, then the nearest higher.
		var tiers := {}
		for dk in of_kind:
			tiers[int(dk["tier"])] = true
		var best := -1
		if tiers.has(want):
			best = want
		else:
			for t in tiers:
				if int(t) < want and (best == -1 or int(t) > best):
					best = int(t)
			if best == -1:
				for t in tiers:
					if best == -1 or int(t) < best:
						best = int(t)
		return of_kind.filter(func(dk): return int(dk["tier"]) == best)
	return []


## Why deck `dk` cannot be played ("" when it can): every card must be in the card database.
static func problem(dk: Dictionary) -> String:
	CardDB.ensure_loaded()
	for id in dk["main"] + dk["extra"]:
		if CardDB.get_def(int(id)).is_empty():
			return "%s: unknown card %d" % [dk["id"], int(id)]
	if int(dk["main_card"]) > 0 and CardDB.get_def(int(dk["main_card"])).is_empty():
		return "%s: unknown main card %d" % [dk["id"], int(dk["main_card"])]
	return ""
