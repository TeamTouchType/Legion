class_name CardUpgrades
extends RefCounted
## Card upgrades (design/quick-specs/rewards-v2-upgrades.md): the definitions in data/card_upgrades.json, read once. A
## deck copy holds an Array of upgrade keys (Series.deck_upgrades); a game instance carries them as `upgrades` with
## `upgrades_used` (each fires once per game: GameCore.upgrade_ready / upgrade_fire). Every surface (rules, bot, views,
## UI tooltips) reads the definitions through this class.

const PATH := "res://data/card_upgrades.json"
## The upgrades the engine names, each with its own hook.
const INNATE := "innate"                  # MatchEngine._apply_innate
const ELEMENTAL := "elemental"            # FusionOps._req_ok / _op_fusion_tribute
const CURSED_IDOL := "cursed_idol"        # EffectEngine.emit ("tribute_or_sacrifice", a Tribute)
const DEAD_MANS_SWITCH := "dead_mans_switch"   # EffectEngine.destroy (by an attack)
const MAGIC_SHIELD := "magic_shield"      # EffectEngine.destroy
const DIMENSION_TRAVELLER := "dimension_traveller"   # GameCore.move_to_pile (to Exhaust)
const GOLD_STASH := "gold_stash"          # a play upgrade; the campaign adds the Gold (Series._campaign_game_over)
const REPLAY := "replay"                  # SpecialOps._op_replay

static var _defs: Array = []
static var _by_key: Dictionary = {}
static var _play_keys: Array = []
static var _offer_count: int = 3


## Reads the data once. The tables are built aside and put in place whole, `_defs` last: the bot thinks on several
## threads, and one that finds `_defs` filled must find the others filled too.
static func _ensure() -> void:
	if not _defs.is_empty():
		return
	var defs := []
	var by_key := {}
	var play_keys_read := []
	var raw = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (raw is Dictionary):
		push_error("card_upgrades.json is missing or malformed")
		return
	_offer_count = int(raw.get("offer_count", 3))
	for u in raw.get("upgrades", []):
		var e := {"key": String(u["key"]), "name": String(u.get("name", String(u["key"]).capitalize())),
			"text": String(u.get("text", "")), "amount": int(u.get("amount", 0)), "extra_deck": bool(u.get("extra_deck", true)),
			"not_on": (u.get("not_on", []) as Array).map(func(c): return String(c)),
			"units_only": bool(u.get("units_only", false)), "campaign_only": bool(u.get("campaign_only", false)),
			"needs_effect": bool(u.get("needs_effect", false)), "trigger": String(u.get("trigger", "")),
			"icon": String(u.get("icon", "")), "colour": String(u.get("colour", "")),
			"colours": (u.get("colours", []) as Array).map(func(c): return String(c))}
		defs.append(e)
		by_key[e["key"]] = e
		if e["trigger"] == "play":
			play_keys_read.append(e["key"])
	_by_key = by_key
	_play_keys = play_keys_read
	_defs = defs


## Every upgrade key in data order.
static func keys() -> Array:
	_ensure()
	return _defs.map(func(e): return e["key"])


## The upgrades that fire when the card is played (the data's `trigger` "play"; SpecialOps.fire_play_upgrades), in data
## order. Read-only.
static func play_keys() -> Array:
	_ensure()
	return _play_keys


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


## True when upgrade `key` may sit on card `card_id`: Innate never on an Extra Deck card, Economy never on a Trap
## (`not_on`), the "this Unit" upgrades (Elemental, Cursed Idol, Dead Mans Switch) on Units only, Replay only on a
## card with an effect that can be activated. Campaign-only upgrades are a matter of where they are offered
## (available), not of what a copy may keep.
static func allowed_on(card_id: int, key: String) -> bool:
	_ensure()
	if not _by_key.has(key):
		return false
	if not CardDB.has(card_id):
		return true
	var e: Dictionary = _by_key[key]
	var cat := String(CardDB.get_def(card_id)["category"])
	if not bool(e["extra_deck"]) and CardDB.is_extra_category(cat):
		return false
	if bool(e["units_only"]) and not CardDB.is_unit_category(cat):
		return false
	if bool(e["needs_effect"]) and not has_activated_effect(card_id):
		return false
	return not (cat in (e["not_on"] as Array))


## True when upgrade `key` is offered only in the campaign (Gold Stash, Replay).
static func campaign_only(key: String) -> bool:
	_ensure()
	return _by_key.has(key) and bool(_by_key[key]["campaign_only"])


## True when card `card_id` has an effect that can be activated (Replay: "excludes Ongoing Effects"): a triggered
## effect, an activated ability (a Transform is a Summon, not an effect), a Spell's or a Trap's effect.
static func has_activated_effect(card_id: int) -> bool:
	var e := CardScripts.get_entry(card_id)
	if not (e.get("on", []) as Array).is_empty() or e.has("spell") or e.has("trap"):
		return true
	for ab in e.get("abilities", []):
		if not bool((ab as Dictionary).get("transform", false)):
			return true
	return false


## The upgrades a copy of `card_id` holding `have` can still gain, in data order; `campaign`: a campaign offer (the
## campaign-only upgrades are offered there and nowhere else).
static func available(card_id: int, have: Array, campaign: bool = false) -> Array:
	return keys().filter(func(k): return not (k in have) and allowed_on(card_id, k) and (campaign or not campaign_only(k)))


## `ups` cleaned for a copy of `card_id`: known keys it may hold, each once, in data order.
static func normalise(card_id: int, ups: Variant) -> Array:
	if not (ups is Array):
		return []
	var have: Array = ups.map(func(k): return String(k))
	return keys().filter(func(k): return k in have and allowed_on(card_id, k))


## The wax colours of upgrade `key` as hex (several for a mixed seal), [] when unknown.
static func colours(key: String) -> Array:
	_ensure()
	return (_by_key[key]["colours"] as Array).duplicate() if _by_key.has(key) else []


## Full definition of upgrade `key` (every data field, read-only copy), {} when unknown.
static func def_of(key: String) -> Dictionary:
	_ensure()
	return (_by_key[key] as Dictionary).duplicate(true) if _by_key.has(key) else {}
