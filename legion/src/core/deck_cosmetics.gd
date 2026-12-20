class_name DeckCosmetics
extends RefCounted
## The table (match field background) and card back of a seat that has no player to choose them: a bot's deck
## (bot practice, campaign enemies) or the tutorial opponent (owner, 10 Dec 2026 b, #33: "for bot decks assign a
## combination of cards and backs to them"). Data-driven from data/deck_cosmetics.json:
##
##   {"by_type": {Type: {"table", "back"}}, "decks": {deck name: {"table", "back"}},
##    "fallback": {"table", "back"}, "tutorial": {"table", "back"}}
##
## A deck plays its own entry of "decks" when it has one, else the combination of its most common card Type, so a
## Fire deck meets you on the Scorched Wastes. Presentation only: the ids are plain strings the UI resolves
## (Customisation; an unknown id shows the default), the rules engine never reads them.
##
##     DeckCosmetics.for_deck("Ember Hatchlings", ids)   # {"table": "volcano", "back": "wyrm"}

const PATH := "res://data/deck_cosmetics.json"
## Card Types in tie-break order (a deck with as many Fire as Water cards plays Fire's combination).
const TYPES := ["Fire", "Water", "Lightning", "Earth", "Light", "Dark", "Physical"]
## Longest id kept from outside data (a guest's hello, a save).
const MAX_ID := 24

static var _cfg: Dictionary = {}
static var _memo: Dictionary = {}


## The parsed data file (loaded once; {} keys when it is missing).
static func config() -> Dictionary:
	if _cfg.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_cfg = d if d is Dictionary else {}
		if _cfg.is_empty():
			_cfg = {"_empty": true}
	return _cfg


## Forgets the loaded data and every resolved deck (tests).
static func reset_cache() -> void:
	_cfg = {}
	_memo = {}


## {"table", "back"} of `c` when it is a Dictionary of short strings, else {} (never trusts outside data).
static func sanitize(c: Variant) -> Dictionary:
	if not (c is Dictionary):
		return {}
	var out := {}
	for k in ["table", "back"]:
		var v = (c as Dictionary).get(k, null)
		if v is String and (v as String) != "" and (v as String).length() <= MAX_ID:
			out[k] = v
	return out if out.size() == 2 else {}


## A random combination for a bot practice series (owner, 11 Dec 2026): a table and a back drawn with `rng` from the
## config's "random" lists; the fallback when either list is missing or empty.
static func random(rng: RandomNumberGenerator) -> Dictionary:
	var pool: Dictionary = config().get("random", {}) if config().get("random", {}) is Dictionary else {}
	var tables: Array = pool.get("tables", []) if pool.get("tables", []) is Array else []
	var backs: Array = pool.get("backs", []) if pool.get("backs", []) is Array else []
	if tables.is_empty() or backs.is_empty():
		return fallback()
	var c := sanitize({"table": tables[rng.randi_range(0, tables.size() - 1)], "back": backs[rng.randi_range(0, backs.size() - 1)]})
	return c if not c.is_empty() else fallback()


## The combination of deck `name` with card ids `ids` (main + Extra): its own entry, else its most common Type's,
## else the fallback. Memoised per name and list.
static func for_deck(name: String, ids: Array) -> Dictionary:
	var key := "%s|%d" % [name, ids.hash()]
	if _memo.has(key):
		return (_memo[key] as Dictionary).duplicate()
	var cfg := config()
	var out := sanitize((cfg.get("decks", {}) as Dictionary).get(name, null)) if cfg.get("decks") is Dictionary else {}
	if out.is_empty():
		var t := dominant_type(ids)
		if t != "" and cfg.get("by_type") is Dictionary:
			out = sanitize((cfg["by_type"] as Dictionary).get(t, null))
	if out.is_empty():
		out = fallback()
	_memo[key] = out
	return out.duplicate()


## The most common card Type of `ids` (TYPES order breaks ties), or "" when no card has a Type.
static func dominant_type(ids: Array) -> String:
	var counts := {}
	for i in ids:
		var id := int(i)
		if not CardDB.has(id):
			continue
		var t := String(CardDB.get_def(id).get("type", ""))
		if t != "":
			counts[t] = int(counts.get(t, 0)) + 1
	var best := ""
	var best_n := 0
	for t in TYPES:
		if int(counts.get(t, 0)) > best_n:
			best = t
			best_n = int(counts[t])
	return best


## The combination of a deck with nothing to go on.
static func fallback() -> Dictionary:
	var f := sanitize(config().get("fallback", null))
	return f if not f.is_empty() else {"table": "storm", "back": "runes"}


## The tutorial opponent's combination.
static func tutorial() -> Dictionary:
	var t := sanitize(config().get("tutorial", null))
	return t if not t.is_empty() else fallback()
