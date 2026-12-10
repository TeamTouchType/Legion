class_name CardUpgrades
extends RefCounted
## Card upgrades (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): the definitions in
## data/card_upgrades.json, read once. A deck copy holds an Array of upgrade keys (Series.deck_upgrades);
## a game instance carries them as `upgrades` with `upgrades_used` (SpecialOps.fire_play_upgrades).
## Every surface (rules, bot, views, UI tooltips) reads the definitions through this class.

const PATH := "res://data/card_upgrades.json"
## The upgrades that fire when the card is played (the rest, Innate, act when the game starts).
const PLAY_KEYS := ["economy", "vitality", "empower"]
const INNATE := "innate"

static var _defs: Array = []
static var _by_key: Dictionary = {}
static var _offer_count: int = 3


static func _ensure() -> void:
	if not _defs.is_empty():
		return
	var raw = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (raw is Dictionary):
		push_error("card_upgrades.json is missing or malformed")
		return
	_offer_count = int(raw.get("offer_count", 3))
	for u in raw.get("upgrades", []):
		var e := {"key": String(u["key"]), "name": String(u.get("name", String(u["key"]).capitalize())),
			"text": String(u.get("text", "")), "amount": int(u.get("amount", 0)), "extra_deck": bool(u.get("extra_deck", true)),
			"not_on": (u.get("not_on", []) as Array).map(func(c): return String(c))}
		_defs.append(e)
		_by_key[e["key"]] = e


## Every upgrade key in data order.
static func keys() -> Array:
	_ensure()
	return _defs.map(func(e): return e["key"])


static func has_key(key: String) -> bool:
	_ensure()
	return _by_key.has(key)


## {key, name, text} of upgrade `key` (the reward offer's and the stamp tooltip's fields), or {}.
static func info(key: String) -> Dictionary:
	_ensure()
	if not _by_key.has(key):
		return {}
	var e: Dictionary = _by_key[key]
	return {"key": e["key"], "name": e["name"], "text": e["text"]}


static func display_name(key: String) -> String:
	_ensure()
	return String(_by_key[key]["name"]) if _by_key.has(key) else key.capitalize()


## The effect's number (Economy's AP, Vitality's HP, Empower's ATK).
static func amount(key: String) -> int:
	_ensure()
	return int(_by_key[key]["amount"]) if _by_key.has(key) else 0


## How many upgrades the Upgrade a card reward offers.
static func offer_count() -> int:
	_ensure()
	return _offer_count


## True when upgrade `key` may sit on card `card_id` (Innate never on an Extra Deck card; an upgrade's `not_on`
## categories never: owner, 10 Dec 2026, no Economy on a Trap).
static func allowed_on(card_id: int, key: String) -> bool:
	_ensure()
	if not _by_key.has(key):
		return false
	if not CardDB.has(card_id):
		return true
	var cat := String(CardDB.get_def(card_id)["category"])
	if not bool(_by_key[key]["extra_deck"]) and CardDB.is_extra_category(cat):
		return false
	return not (cat in (_by_key[key]["not_on"] as Array))


## The upgrades a copy of `card_id` holding `have` can still gain, in data order.
static func available(card_id: int, have: Array) -> Array:
	return keys().filter(func(k): return not (k in have) and allowed_on(card_id, k))


## `ups` cleaned for a copy of `card_id`: known keys it may hold, each once, in data order.
static func normalise(card_id: int, ups) -> Array:
	if not (ups is Array):
		return []
	var have: Array = ups.map(func(k): return String(k))
	return keys().filter(func(k): return k in have and allowed_on(card_id, k))
