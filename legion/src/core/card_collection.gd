class_name CardCollection
extends RefCounted
## The player's card collection, cosmetics and card mastery (owner, 10 Dec 2026, evening; design/card-collection.md,
## the record and the API contract every group codes against).
##
## - A copy is one owned instance of a card: {"uid", "id", "finish", "art", "alt_rarity", "t", "src"}. Custom decks
##   may hold a card at most as many times as copies are owned (deck_limit). Owner, 11 Dec 2026 ("Do not unlock the
##   basics by default"): Basic Units are bought like every other card; is_free (data "free_categories", now empty)
##   stays as the knob. Draft, Structure, campaign and bot decks need no ownership.
## - Copies are bought (buy_price(id) gems: a Common, original-art copy; the card's base_price from the owner's price
##   table, plus prices().buy_unit_step for every copy of a Unit already owned, owner 11 Dec 2026) or won on a spin (prices().spin gems: a finish by the odds, plus a separate alt art bonus roll for Extra Deck cards only). GemBank is the purse; a purchase
##   never charges without granting nor grants without charging.
## - Card mastery: per card id, plays and wins; six tiers (data/card_collection.json "tiers") unlock borders, the
##   player icon and the (placeholder) summon animation. The player picks each card's border among those unlocked.
##
## Saved in user://card_collection.json (automated runs: TEST_PATH, like DeckStore). `revision` bumps on every save;
## CloudProfile watches it and backs the collection up (snapshot() / merge()). events().changed fires after every
## change so open screens can refresh.

const FINISHES := ["common", "foil", "gilded", "holo"]
const ALT_RARITIES := ["rare", "super", "ultra"]
const ARTS := ["original", "alt"]
const BORDERS := ["standard", "bronze", "silver", "gold", "elemental"]
const SOURCES := ["buy", "spin", "grant"]

const PLAYER_PATH := "user://card_collection.json"
const TEST_PATH := "user://test_card_collection.json"
const DATA_PATH := "res://data/card_collection.json"

## The collection file. Automated runs (GdUnit, `-s` scripts, shot drivers) use TEST_PATH so a test never touches
## the player's real collection; tests may also point it anywhere and call reset_cache().
static var PATH := TEST_PATH if DeckStore._default_path() == DeckStore.TEST_PATH else PLAYER_PATH
## Bumped by every save; CloudProfile and open screens watch it.
static var revision: int = 0

## A deck may hold a free card (Basic Unit) this many times (it is not limited by ownership; DeckStore's own caps
## still apply).
const FREE_LIMIT := 999
## Load bounds: a hostile or corrupt file is cut down to these, never trusted to be small.
const MAX_FILE_BYTES := 8 * 1024 * 1024
const MAX_COPIES := 20000
const MAX_MASTERY := 4096
const MAX_COUNTER := 1000000000
const MAX_UID_LEN := 40
const MAX_STAMP := 1 << 52
## Won games already counted (keys of record_win), newest last: a game's win is counted once even if its end is
## shown again (an online reconnect).
const WON_KEEP := 64

## Defaults when the data file is missing or broken (the same values as the shipped data).
const DEFAULT_ODDS := {"common": 0.5, "foil": 0.3, "gilded": 0.15, "holo": 0.05, "alt": 0.1}
const DEFAULT_ALT_OF_FINISH := {"common": "rare", "foil": "rare", "gilded": "super", "holo": "ultra"}
## "buy_unit_step": what each copy of a Unit already owned adds to the next copy's price (owner, 11 Dec 2026: "the
## price of a unit should go up by 50 for every copy you have"; buy_price).
## "buy": the base price of a card no rule of the price table covers (base_price_rule "default"; no collectible card).
const DEFAULT_PRICES := {"spin": 800, "buy": 150, "buy_unit_step": 50}
## The most a bought copy ever costs (owner, 14 Dec 2026: "add a max value to buy a copy price never more than spin at
## max"): data prices "buy_max"; when the data leaves it out, the spin price (prices().buy_max always holds the cap).
const BUY_MAX_KEY := "buy_max"
## buy_block_reason / spin_block_reason when the purse is what is short (GemShortDialog offers the gem shop then).
const NOT_ENOUGH_GEMS := "Not enough gems."
## The owner's base price table (11 Dec 2026: "basics should cost 50, 1 costs should cost 100, 2 costs should cost
## 200 three costs should cost 300, 0 costs should cost 150, 1 rune should cost 150 2 rune 200 3 rune 300 4 rune 350
## fusions that have the 20 atk material should cost 350 and regular fusions should cost 250 spirits should cost their
## cost * 100"); data prices "base" overrides it key by key. Past the tables: an AP cost above the table costs
## cost × ap_step; a rune count above it the last entry plus rune_step per rune; a variable rune cost ("?") costs
## rune_variable. A Fusion is premium when its material names fusion_premium_material.
const DEFAULT_BASE := {
	"basic_unit": 50,
	"ap": {"0": 150, "1": 100, "2": 200, "3": 300}, "ap_step": 100,
	"runes": {"1": 150, "2": 200, "3": 300, "4": 350}, "rune_step": 50, "rune_variable": 350,
	"fusion": 250, "fusion_premium": 350, "fusion_premium_material": "20 or more ATK",
	"spirit_per_cost": 100,
}
const DEFAULT_FREE := []   # owner, 11 Dec 2026: no card is free (Basic Units are bought too)
const DEFAULT_TIERS := [
	{"tier": 1, "reward": "border_bronze", "label": "Bronze border", "plays": 1, "wins": 0},
	{"tier": 2, "reward": "icon", "label": "Player icon", "plays": 3, "wins": 0},
	{"tier": 3, "reward": "border_silver", "label": "Silver border", "plays": 5, "wins": 1},
	{"tier": 4, "reward": "border_gold", "label": "Gold border", "plays": 10, "wins": 2},
	{"tier": 5, "reward": "summon_anim", "label": "Summon animation", "plays": 15, "wins": 3},
	{"tier": 6, "reward": "border_elemental", "label": "Elemental border", "plays": 20, "wins": 5},
]
## What each challenge is called (mastery().next.needs[].label).
const NEED_LABELS := {"plays": "Play this card", "wins": "Win with this card in your deck"}


## The change notifier: `CardCollection.events().changed.connect(...)` (a freed listener is disconnected by Godot).
class Events extends RefCounted:
	signal changed


static var _events: Events = null
## Loaded state: {"copies": [copy...], "mastery": {"<id>": {"plays", "wins"}}, "borders": {"<id>": {"b", "t"}},
## "won": [key...], "resets": {"<id>": n}}; null until loaded from PATH. "resets" counts the dev resets of each card
## (dev_reset): the cloud merge lets the side that has seen more resets of a card hold that card's whole record.
static var _state: Variant = null
static var _loaded_path := ""
static var _data: Variant = null


## The change notifier (see Events).
static func events() -> Events:
	if _events == null:
		_events = Events.new()
	return _events


## Forgets the loaded collection and data (the next read reloads PATH). Test hook.
static func reset_cache() -> void:
	_state = null
	_loaded_path = ""
	_data = null


# ---------------------------------------------------------------------------------------------------------------- data

static func _cfg() -> Dictionary:
	if _data is Dictionary:
		return _data
	var d: Variant = null
	if FileAccess.file_exists(DATA_PATH):
		d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_data = d if d is Dictionary else {}
	return _data


## The spin odds: {"common", "foil", "gilded", "holo"} (finish chances, normalised to sum 1) and "alt" (the alt art
## bonus chance for Extra Deck cards), from the data file.
static func odds() -> Dictionary:
	var src: Variant = _cfg().get("odds", DEFAULT_ODDS)
	if not (src is Dictionary):
		src = DEFAULT_ODDS
	var out := {}
	var sum := 0.0
	for f in FINISHES:
		var v := float((src as Dictionary).get(f, DEFAULT_ODDS[f])) if _is_num((src as Dictionary).get(f, 0)) else 0.0
		out[f] = maxf(0.0, v)
		sum += out[f]
	if sum <= 0.0:
		return DEFAULT_ODDS.duplicate()
	for f in FINISHES:
		out[f] = out[f] / sum
	var a: Variant = (src as Dictionary).get("alt", DEFAULT_ODDS["alt"])
	out["alt"] = clampf(float(a), 0.0, 1.0) if _is_num(a) else float(DEFAULT_ODDS["alt"])
	return out


## Prices in gems: {"spin", "buy", "buy_unit_step", "buy_max"}. "buy" prices only a card the price table does not
## cover; a card's own price is buy_price(id) (base_price + the Unit step, never above "buy_max", which defaults to
## the spin price).
static func prices() -> Dictionary:
	var src: Variant = _cfg().get("prices", DEFAULT_PRICES)
	var out := DEFAULT_PRICES.duplicate()
	if src is Dictionary:
		for k in out:
			if _is_num((src as Dictionary).get(k)):
				out[k] = maxi(0, int((src as Dictionary)[k]))
	var cap: Variant = (src as Dictionary).get(BUY_MAX_KEY) if src is Dictionary else null
	out[BUY_MAX_KEY] = maxi(0, int(cap)) if _is_num(cap) else int(out["spin"])
	return out


## The base price table (DEFAULT_BASE, each key overridden by data prices "base" when of the same kind).
static func price_table() -> Dictionary:
	var out := DEFAULT_BASE.duplicate(true)
	var pr: Variant = _cfg().get("prices", {})
	var src: Variant = (pr as Dictionary).get("base", {}) if pr is Dictionary else {}
	if not (src is Dictionary):
		return out
	for k in out:
		var v: Variant = (src as Dictionary).get(k)
		if out[k] is Dictionary and v is Dictionary:
			var t := {}
			for n in v:
				if _is_num(v[n]) and String(n).is_valid_int():
					t[String(n)] = maxi(0, int(v[n]))
			if not t.is_empty():
				out[k] = t
		elif out[k] is String and v is String and String(v) != "":
			out[k] = v
		elif _is_num(out[k]) and _is_num(v):
			out[k] = maxi(0, int(v))
	return out


## Which rule of the price table prices card `id`: "basic_unit", "ap" (Units, Spells, Powers, Traps by AP cost),
## "runes" (Arcanes by rune count), "rune_variable" (a "?" rune count), "fusion", "fusion_premium", "spirit", or
## "default" (none applies: prices().buy).
static func base_price_rule(id: int) -> String:
	id = CardDB.current_id(id)
	if not CardDB.has(id):
		return "default"
	var d := CardDB.get_def(id)
	var cost: Variant = d.get("cost")
	match String(d.get("category", "")):
		"basic_unit":
			return "basic_unit"
		"unit", "spell", "power", "trap":
			return "ap" if _is_num(cost) else "default"
		"arcane":
			return "runes" if _is_num(cost) else "rune_variable"
		"fusion":
			var key := String(price_table()["fusion_premium_material"]).to_lower()
			return "fusion_premium" if key != "" and String(d.get("material", "")).to_lower().contains(key) else "fusion"
		"spirit":
			return "spirit" if _is_num(cost) else "default"
	return "default"


## The base gem price of card `id` (its first copy) by the owner's price table (DEFAULT_BASE, base_price_rule).
static func base_price(id: int) -> int:
	var t := price_table()
	var rule := base_price_rule(id)
	var cost := 0
	if rule in ["ap", "runes", "spirit"]:
		cost = maxi(0, int(CardDB.get_def(CardDB.current_id(id))["cost"]))
	match rule:
		"basic_unit", "rune_variable", "fusion", "fusion_premium":
			return int(t[rule])
		"ap":
			return _from_table(t["ap"], cost, func(_top_n: int, _top_p: int, n: int) -> int: return n * int(t["ap_step"]))
		"runes":
			return _from_table(t["runes"], cost, func(top_n: int, top_p: int, n: int) -> int:
				return top_p + int(t["rune_step"]) * (n - top_n))
		"spirit":
			return cost * int(t["spirit_per_cost"])
	return int(prices()["buy"])


## Entry `n` of `table` ({"<n>": price}); above its last entry, `past.call(last_n, last_price, n)`; below its first, the
## first entry's price.
static func _from_table(table: Dictionary, n: int, past: Callable) -> int:
	if table.has(str(n)):
		return int(table[str(n)])
	var keys := table.keys().map(func(k): return int(k))
	keys.sort()
	if keys.is_empty():
		return int(prices()["buy"])
	if n > int(keys[-1]):
		return maxi(0, int(past.call(int(keys[-1]), int(table[str(keys[-1])]), n)))
	for k in keys:   # a gap inside the table: the next entry up
		if int(k) >= n:
			return int(table[str(k)])
	return int(table[str(keys[0])])


## The alt art rarity an alt art copy with finish `finish` gets (Common/Foil -> rare, Gilded -> super, Holo -> ultra).
static func alt_rarity_of(finish: String) -> String:
	var m: Variant = _cfg().get("alt_rarity_of_finish", DEFAULT_ALT_OF_FINISH)
	var r := String((m as Dictionary).get(finish, "")) if m is Dictionary else ""
	return r if ALT_RARITIES.has(r) else String(DEFAULT_ALT_OF_FINISH.get(finish, "rare"))


## The six mastery tier definitions in order: [{"tier", "reward", "label", "plays", "wins"}]. Rewards:
## border_bronze, icon, border_silver, border_gold, summon_anim (placeholder: grants nothing), border_elemental.
static func tiers() -> Array:
	var src: Variant = _cfg().get("tiers", DEFAULT_TIERS)
	if not (src is Array) or (src as Array).is_empty():
		src = DEFAULT_TIERS
	var out := []
	for i in (src as Array).size():
		var t: Variant = src[i]
		if not (t is Dictionary):
			continue
		out.append({"tier": out.size() + 1, "reward": String(t.get("reward", "")), "label": String(t.get("label", "")),
			"plays": maxi(0, int(t.get("plays", 0))) if _is_num(t.get("plays", 0)) else 0,
			"wins": maxi(0, int(t.get("wins", 0))) if _is_num(t.get("wins", 0)) else 0})
	return out


static func _is_num(v: Variant) -> bool:
	return v is int or v is float


# ------------------------------------------------------------------------------------------------------------ storage

static func _empty_state() -> Dictionary:
	return {"copies": [], "mastery": {}, "borders": {}, "won": [], "resets": {}}


static func _st() -> Dictionary:
	if _state is Dictionary and _loaded_path == PATH:
		return _state
	_loaded_path = PATH
	_state = _read(PATH)
	return _state


## Reads and validates a collection file; anything missing, oversized or malformed reads as empty (or is dropped
## entry by entry). Never fails.
static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _empty_state()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return _empty_state()
	if f.get_length() > MAX_FILE_BYTES:
		f.close()
		_set_aside(path)
		return _empty_state()
	var j := JSON.new()
	var text := f.get_as_text()
	f.close()
	if j.parse(text) != OK or not (j.data is Dictionary):
		_set_aside(path)
		return _empty_state()
	return clean(j.data)


## Keeps an unreadable collection file as <path>.corrupt (the next save would overwrite it; the cloud backup merges
## the copies back).
static func _set_aside(path: String) -> void:
	DirAccess.copy_absolute(path, path + ".corrupt")


## A collection dictionary (a file's content or a cloud copy) validated and bounded: unknown keys dropped, copies
## without a valid id/uid dropped, duplicate uids dropped, values clamped. Always returns a full state.
static func clean(d: Variant) -> Dictionary:
	var out := _empty_state()
	if not (d is Dictionary):
		return out
	var seen := {}
	var copies: Variant = d.get("copies", [])
	if copies is Array:
		for c in copies:
			if out["copies"].size() >= MAX_COPIES:
				break
			var cc := _clean_copy(c)
			if cc.is_empty() or seen.has(cc["uid"]):
				continue
			seen[cc["uid"]] = true
			out["copies"].append(cc)
	var m: Variant = d.get("mastery", {})
	if m is Dictionary:
		for k in m:
			if out["mastery"].size() >= MAX_MASTERY:
				break
			var id := _key_id(k)
			var e: Variant = m[k]
			if id <= 0 or not (e is Dictionary):
				continue
			var p := _counter(e.get("plays", 0))
			var w := _counter(e.get("wins", 0))
			if p > 0 or w > 0:
				out["mastery"][str(id)] = {"plays": p, "wins": w}
	var b: Variant = d.get("borders", {})
	if b is Dictionary:
		for k in b:
			if out["borders"].size() >= MAX_MASTERY:
				break
			var id := _key_id(k)
			var e: Variant = b[k]
			if id <= 0 or not (e is Dictionary) or not BORDERS.has(String(e.get("b", ""))):
				continue
			out["borders"][str(id)] = {"b": String(e["b"]), "t": _stamp(e.get("t", 0))}
	var won: Variant = d.get("won", [])
	if won is Array:
		for k in won:
			if (k is String) and String(k).length() <= 128 and out["won"].size() < WON_KEEP:
				out["won"].append(String(k))
	var rs: Variant = d.get("resets", {})
	if rs is Dictionary:
		for k in rs:
			if out["resets"].size() >= MAX_MASTERY:
				break
			var id := _key_id(k)
			var n := _counter(rs[k])
			if id > 0 and n > 0:
				out["resets"][str(id)] = maxi(n, int(out["resets"].get(str(id), 0)))
	return out


static func _key_id(k: Variant) -> int:
	var s := str(k)
	return CardDB.current_id(int(s)) if s.is_valid_int() else 0


## A time stamp (Unix seconds or milliseconds) as read: a non-negative int, 0 for anything else.
static func _stamp(v: Variant) -> int:
	return clampi(int(v), 0, MAX_STAMP) if _is_num(v) else 0


static func _counter(v: Variant) -> int:
	return clampi(int(v), 0, MAX_COUNTER) if _is_num(v) else 0


static func _clean_copy(c: Variant) -> Dictionary:
	if not (c is Dictionary):
		return {}
	var uid: Variant = c.get("uid", "")
	var id: Variant = c.get("id", 0)
	if not (uid is String) or String(uid) == "" or String(uid).length() > MAX_UID_LEN or not _is_num(id) or int(id) <= 0:
		return {}
	var finish := String(c.get("finish", "common")) if c.get("finish") is String else "common"
	if not FINISHES.has(finish):
		finish = "common"
	var art := "alt" if String(c.get("art", "")) == "alt" and alt_allowed(int(id)) else "original"
	var ar := String(c.get("alt_rarity", "")) if c.get("alt_rarity") is String else ""
	if art == "alt":
		if not ALT_RARITIES.has(ar):
			ar = alt_rarity_of(finish)
	else:
		ar = ""
	var src := String(c.get("src", "grant")) if c.get("src") is String else "grant"
	return {"uid": String(uid), "id": CardDB.current_id(int(id)), "finish": finish, "art": art, "alt_rarity": ar,
		"t": _stamp(c.get("t", 0)), "src": src if SOURCES.has(src) else "grant"}


## Saves the loaded state; bumps `revision` and fires events().changed. False when the file cannot be written.
static func _save() -> bool:
	var text := JSON.stringify(_st())
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	# Written whole first, then moved over the old file: a crash mid-write never leaves a half collection.
	if DirAccess.rename_absolute(tmp, PATH) != OK:
		DirAccess.remove_absolute(PATH)
		if DirAccess.rename_absolute(tmp, PATH) != OK:
			return false
	revision += 1
	events().changed.emit()
	return true


## True when a collection file exists on this install (CloudProfile restores the cloud copy when it is missing).
static func has_saved() -> bool:
	return FileAccess.file_exists(PATH)


## The whole collection for the cloud backup (a deep copy of the validated state).
static func snapshot() -> Dictionary:
	return _st().duplicate(true)


## Merges a cloud copy into the local collection and saves when anything changed: copies are a union by uid (a
## purchase is never lost), mastery counters take the larger value per card, a chosen border takes the newer choice.
## Returns true when the local collection changed.
static func merge(remote: Variant) -> bool:
	var r := clean(remote)
	var merged := merge_states(_st(), r)
	if JSON.stringify(merged) == JSON.stringify(_st()):
		return false
	_state = merged
	_loaded_path = PATH
	return _save()


## The merge rule of merge(), pure: `a` and `b` are clean() states.
## A card dev_reset on one side: the side that has seen more resets of the card holds its whole record (copies,
## mastery, border); the other side's record of it is dropped before the union, so a reset is never undone by an older
## backup (max counters and the copy union would bring everything back). Equal reset counts merge as usual.
static func merge_states(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := clean(a).duplicate(true)
	var bb := clean(b)
	var ra: Dictionary = out["resets"]
	var rb: Dictionary = bb["resets"]
	for k in rb:
		if int(rb[k]) > int(ra.get(k, 0)):
			_drop_card(out, int(k))
	for k in ra:
		if int(ra[k]) > int(rb.get(k, 0)):
			_drop_card(bb, int(k))
	for k in rb:
		ra[k] = maxi(int(ra.get(k, 0)), int(rb[k]))
	var seen := {}
	for c in out["copies"]:
		seen[c["uid"]] = true
	for c in bb["copies"]:
		if not seen.has(c["uid"]) and out["copies"].size() < MAX_COPIES:
			seen[c["uid"]] = true
			out["copies"].append(c)
	for k in bb["mastery"]:
		var mine: Dictionary = out["mastery"].get(k, {"plays": 0, "wins": 0})
		var theirs: Dictionary = bb["mastery"][k]
		out["mastery"][k] = {"plays": maxi(int(mine["plays"]), int(theirs["plays"])),
			"wins": maxi(int(mine["wins"]), int(theirs["wins"]))}
	for k in bb["borders"]:
		if not out["borders"].has(k) or int(bb["borders"][k]["t"]) > int(out["borders"][k]["t"]):
			out["borders"][k] = bb["borders"][k].duplicate()
	for k in bb["won"]:
		if not out["won"].has(k):
			out["won"].append(k)
	while out["won"].size() > WON_KEEP:
		out["won"].pop_front()
	return out


## Removes everything state `st` holds about card `id` (its copies, mastery and chosen border); its reset count stays.
static func _drop_card(st: Dictionary, id: int) -> void:
	st["copies"] = (st["copies"] as Array).filter(func(c): return int(c["id"]) != id)
	(st["mastery"] as Dictionary).erase(str(id))
	(st["borders"] as Dictionary).erase(str(id))


# ------------------------------------------------------------------------------------------------------------- copies

## Owned copies of card `id` (oldest first; deep copies).
static func copies_of(id: int) -> Array:
	id = CardDB.current_id(id)
	var out := []
	for c in _st()["copies"]:
		if int(c["id"]) == id:
			out.append((c as Dictionary).duplicate())
	return out


## How many copies of card `id` are owned.
static func owned_count(id: int) -> int:
	id = CardDB.current_id(id)
	var n := 0
	for c in _st()["copies"]:
		if int(c["id"]) == id:
			n += 1
	return n


## Every owned copy (deep copies), for collection screens.
static func all_copies() -> Array:
	return (_st()["copies"] as Array).duplicate(true)


## True for a card every player owns without limit (data "free_categories"; none since the owner's 11 Dec 2026
## "Do not unlock the basics by default").
static func is_free(id: int) -> bool:
	id = CardDB.current_id(id)
	if not CardDB.has(id):
		return false
	var cats: Variant = _cfg().get("free_categories", DEFAULT_FREE)
	if not (cats is Array):
		cats = DEFAULT_FREE
	return (cats as Array).has(String(CardDB.get_def(id).get("category", "")))


## How many copies of card `id` a custom deck may hold: the copies owned, or FREE_LIMIT for a free card.
static func deck_limit(id: int) -> int:
	return FREE_LIMIT if is_free(id) else owned_count(id)


## True when card `id` may take an alt art copy (an Extra Deck card: Fusion / Arcane / Spirit).
static func alt_allowed(id: int) -> bool:
	return DeckStore.is_extra(CardDB.current_id(id))


## The variant key of a copy: the finish for original art ("common", "foil", "gilded", "holo"), "alt_<rarity>" for
## alt art ("alt_rare", "alt_super", "alt_ultra").
static func variant_key(finish: String, art: String, alt_rarity: String) -> String:
	if art == "alt":
		return "alt_" + (alt_rarity if ALT_RARITIES.has(alt_rarity) else alt_rarity_of(finish))
	return finish if FINISHES.has(finish) else "common"


## The cosmetics of variant `key`: {"finish", "art", "alt_rarity"}. An alt key's finish is its rarity's look
## (rare -> foil, super -> gilded, ultra -> holo). An unknown key is the default Common.
static func variant_parts(key: String) -> Dictionary:
	if FINISHES.has(key):
		return {"finish": key, "art": "original", "alt_rarity": ""}
	if key.begins_with("alt_") and ALT_RARITIES.has(key.substr(4)):
		var r := key.substr(4)
		return {"finish": {"rare": "foil", "super": "gilded", "ultra": "holo"}[r], "art": "alt", "alt_rarity": r}
	return {"finish": "common", "art": "original", "alt_rarity": ""}


## True for a known variant key.
static func is_variant_key(key: String) -> bool:
	return FINISHES.has(key) or (key.begins_with("alt_") and ALT_RARITIES.has(key.substr(4)))


## Distinct variants owned of card `id`, in display order (finishes common..holo, then alt rare..ultra):
## [{"finish", "art", "alt_rarity", "count", "key"}]. A free card with no copies lists its Common variant
## (count 0: unlimited).
static func variants(id: int) -> Array:
	var counts := {}
	for c in copies_of(id):
		var k := variant_key(c["finish"], c["art"], c["alt_rarity"])
		counts[k] = int(counts.get(k, 0)) + 1
	if is_free(id) and not counts.has("common"):
		counts["common"] = 0
	var out := []
	for k in variant_order():
		if counts.has(k):
			var p := variant_parts(k)
			p["count"] = counts[k]
			p["key"] = k
			out.append(p)
	return out


## Every variant key in display order.
static func variant_order() -> Array:
	var out: Array = FINISHES.duplicate()
	for r in ALT_RARITIES:
		out.append("alt_" + r)
	return out


## The variant keys a deck holding card `id` `count` times uses, given the keys it asked for (`wanted`, one per copy,
## may be shorter or hold keys no longer owned): each wanted key is kept while an owned copy of it is left, the rest
## take the remaining owned variants (most common first), then Common (free cards, or copies the player lacks).
static func resolve_variants(id: int, count: int, wanted: Array) -> Array:
	var left := {}
	for v in variants(id):
		left[v["key"]] = int(v["count"])
	var free := is_free(id)
	var out := []
	var pending := 0
	for i in count:
		var k := String(wanted[i]) if i < wanted.size() and wanted[i] is String else ""
		if k != "" and (int(left.get(k, 0)) > 0 or (free and k == "common")):
			left[k] = int(left.get(k, 0)) - 1
			out.append(k)
		else:
			out.append("")
			pending += 1
	if pending > 0:
		for i in out.size():
			if out[i] != "":
				continue
			var pick := "common"
			for k in variant_order():
				if int(left.get(k, 0)) > 0:
					pick = k
					break
			left[pick] = int(left.get(pick, 0)) - 1
			out[i] = pick
	return out


static func _new_uid() -> String:
	var used := {}
	for c in _st()["copies"]:
		used[c["uid"]] = true
	var crypto := Crypto.new()
	for _i in 8:
		var u := crypto.generate_random_bytes(8).hex_encode()
		if not used.has(u):
			return u
	return "%x%x" % [Time.get_ticks_usec(), randi()]


static func _add_copy(id: int, finish: String, art: String, alt_rarity: String, src: String) -> Dictionary:
	var c := _clean_copy({"uid": _new_uid(), "id": CardDB.current_id(id), "finish": finish, "art": art,
		"alt_rarity": alt_rarity, "t": int(Time.get_unix_time_from_system()), "src": src})
	_st()["copies"].append(c)
	return c


## Adds a copy of card `id` for free (tests, dev tools; never from player-facing UI in a release build). Unknown
## finish/art/rarity values fall back to the defaults (an alt art on a Main Deck card becomes original art).
## Returns the new copy, {} for an unknown card.
static func grant(id: int, finish: String = "common", art: String = "original", alt_rarity: String = "") -> Dictionary:
	id = CardDB.current_id(id)
	if not CardDB.has(id):
		return {}
	if art == "alt" and not alt_allowed(id):
		art = "original"
	var c := _add_copy(id, finish, art, alt_rarity, "grant")
	if not _save():
		_st()["copies"].pop_back()
		return {}
	return c.duplicate()


## True when card `id` is a Unit for pricing: any unit category (Basic Units, Units and the Extra Deck's Fusions,
## Arcanes and Spirits; CardDB.is_unit_category).
static func is_priced_as_unit(id: int) -> bool:
	id = CardDB.current_id(id)
	return CardDB.has(id) and CardDB.is_unit_category(String(CardDB.get_def(id).get("category", "")))


## The gem price of the next copy of card `id` (owner, 11 Dec 2026: "the price of a unit should go up by 50 for every
## copy you have"): base_price(id), plus prices().buy_unit_step for every copy owned when the card is a Unit
## (is_priced_as_unit); any other card stays at its base_price. Never more than prices().buy_max (owner, 14 Dec 2026:
## "never more than spin at max"). `owned` counts that many copies instead of the copies owned now (-1:
## owned_count), so a run of purchases can be priced ahead (buy_total).
static func buy_price(id: int, owned: int = -1) -> int:
	var pr := prices()
	var price := base_price(id)
	if is_priced_as_unit(id):
		var n := owned_count(id) if owned < 0 else owned
		price += int(pr["buy_unit_step"]) * clampi(n, 0, MAX_COPIES)
	return mini(price, int(pr[BUY_MAX_KEY]))


## The gems `n` more copies of card `id` cost, bought one after another (each at its own buy_price as the copies
## owned rise): what the Missing strip's "Buy missing" charges for this card.
static func buy_total(id: int, n: int) -> int:
	var have := owned_count(id)
	var sum := 0
	for i in maxi(0, n):
		sum += buy_price(id, have + i)
	return sum


## Why card `id` cannot be bought now, or "": unknown, not collectible, free, or not enough gems for its buy_price.
static func buy_block_reason(id: int) -> String:
	id = CardDB.current_id(id)
	if not CardDB.is_collectible(id):
		return "This card can't be bought."
	if is_free(id):
		return "Basic Units are free."
	if GemBank.total() < buy_price(id):
		return NOT_ENOUGH_GEMS
	return ""


## Why card `id` cannot be spun now, or "".
static func spin_block_reason(id: int) -> String:
	id = CardDB.current_id(id)
	if not CardDB.is_collectible(id):
		return "This card can't be spun."
	if GemBank.total() < int(prices()["spin"]):
		return NOT_ENOUGH_GEMS
	return ""


## Buys a Common, original-art copy of card `id` for its buy_price (the price of this copy: a Unit's rises with the
## copies owned). Returns the new copy; {} (nothing charged) when buy_block_reason is not "" or the collection cannot
## be saved.
static func buy_copy(id: int) -> Dictionary:
	if buy_block_reason(id) != "":
		return {}
	id = CardDB.current_id(id)
	return _purchase(id, buy_price(id), {"finish": "common", "art": "original", "alt_rarity": ""}, "buy")


## Spins for a copy of card `id` for prices().spin gems: the finish (and, for Extra Deck cards, the alt art bonus) is
## rolled by roll() with `rng` (a fresh randomised one when null). Returns the new copy; {} (nothing charged) when
## spin_block_reason is not "" or the collection cannot be saved. Free cards may be spun (for their finishes).
static func spin(id: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if spin_block_reason(id) != "":
		return {}
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	id = CardDB.current_id(id)
	return _purchase(id, int(prices()["spin"]), roll(id, rng), "spin")


## Charges `price` and adds the copy as one step: the copy is saved first; if the gems cannot be spent the copy is
## taken back, and if the copy cannot be saved nothing is charged.
static func _purchase(id: int, price: int, look: Dictionary, src: String) -> Dictionary:
	if GemBank.total() < price:
		return {}
	var c := _add_copy(id, look["finish"], look["art"], look["alt_rarity"], src)
	if not _save():
		_st()["copies"].pop_back()
		return {}
	if not GemBank.spend(price):
		_st()["copies"] = (_st()["copies"] as Array).filter(func(x): return x["uid"] != c["uid"])
		_save()
		return {}
	return c.duplicate()


## A spin's result by the odds, pure (draws exactly two numbers from `rng`): {"finish", "art", "alt_rarity"}.
## Alt art only for Extra Deck cards; its rarity follows the finish (alt_rarity_of).
static func roll(id: int, rng: RandomNumberGenerator) -> Dictionary:
	var o := odds()
	var r := rng.randf()
	var finish: String = FINISHES[FINISHES.size() - 1]
	var acc := 0.0
	for f in FINISHES:
		acc += float(o[f])
		if r < acc:
			finish = f
			break
	var alt := rng.randf() < float(o["alt"]) and alt_allowed(id)
	return {"finish": finish, "art": "alt" if alt else "original", "alt_rarity": alt_rarity_of(finish) if alt else ""}


# ------------------------------------------------------------------------------------------------------------ mastery

static func _m(id: int) -> Dictionary:
	return _st()["mastery"].get(str(CardDB.current_id(id)), {"plays": 0, "wins": 0})


## True when plays and wins of card `id` count towards its mastery: the player owns a copy of it (or it is free).
## Owner, 11 Dec 2026: "playing a card in draft you have not unlocked should not get you progress on that cards tier
## upgrades"; held in every mode (draft, campaign and Structure decks alike), so record_play / record_plays /
## record_win skip a card the player has not unlocked. Progress it already has stays.
static func earns_mastery(id: int) -> bool:
	id = CardDB.current_id(id)
	return CardDB.has(id) and (owned_count(id) > 0 or is_free(id))


## Counts one play of card `id` (a summon, cast, set or Power played by the local player in a real game); nothing for
## a card the player has not unlocked (earns_mastery).
static func record_play(id: int) -> void:
	id = CardDB.current_id(id)
	if not earns_mastery(id):
		return
	var m := _m(id).duplicate()
	m["plays"] = mini(MAX_COUNTER, int(m["plays"]) + 1)
	_st()["mastery"][str(id)] = m
	_save()


## Counts several plays at once ({id: plays}) in one save (cards not unlocked skipped, earns_mastery).
static func record_plays(counts: Dictionary) -> void:
	var any := false
	for k in counts:
		var id := CardDB.current_id(int(k))
		if not earns_mastery(id) or int(counts[k]) <= 0:
			continue
		var m := _m(id).duplicate()
		m["plays"] = mini(MAX_COUNTER, int(m["plays"]) + int(counts[k]))
		_st()["mastery"][str(id)] = m
		any = true
	if any:
		_save()


## Counts a won game: +1 win for each distinct card id in `deck_ids` the player has unlocked (earns_mastery). `key`
## (optional) names the game so the same win is counted once (a repeated game-over view; kept even when no card of
## the deck was unlocked, so buying one later never counts an old win); returns false when `key` was already counted
## or nothing counted.
static func record_win(deck_ids: Array, key: String = "") -> bool:
	var st := _st()
	if key != "" and (st["won"] as Array).has(key):
		return false
	var seen := {}
	var any_card := false
	for i in deck_ids:
		if not _is_num(i):
			continue
		var id := CardDB.current_id(int(i))
		if CardDB.has(id):
			any_card = true
			if earns_mastery(id):
				seen[id] = true
	if not any_card:
		return false
	if seen.is_empty() and key == "":
		return false
	for id in seen:
		var m := _m(id).duplicate()
		m["wins"] = mini(MAX_COUNTER, int(m["wins"]) + 1)
		st["mastery"][str(id)] = m
	if key != "":
		st["won"].append(key)
		while st["won"].size() > WON_KEEP:
			st["won"].pop_front()
	_save()
	return not seen.is_empty()


## The mastery tier of card `id`, 0..6: the highest tier whose thresholds, and every earlier tier's, are met.
static func tier(id: int) -> int:
	return _tier_of(_m(id))


static func _tier_of(m: Dictionary) -> int:
	var t := 0
	for d in tiers():
		if int(m["plays"]) >= int(d["plays"]) and int(m["wins"]) >= int(d["wins"]):
			t = int(d["tier"])
		else:
			break
	return t


## Card `id`'s mastery: {"plays", "wins", "tier", "next"}. "next" is the next tier to unlock,
## {"tier", "reward", "label", "needs": [{"what": "plays"|"wins", "label", "have", "need"}]} (only the challenges the
## tier asks for), or {} when every tier is reached.
static func mastery(id: int) -> Dictionary:
	var m := _m(id)
	var t := _tier_of(m)
	var next := {}
	var ts := tiers()
	if t < ts.size():
		var d: Dictionary = ts[t]
		var needs := []
		for what in ["plays", "wins"]:
			if int(d[what]) > 0:
				needs.append({"what": what, "label": NEED_LABELS[what], "have": mini(int(m[what]), int(d[what])),
					"need": int(d[what])})
		next = {"tier": d["tier"], "reward": d["reward"], "label": d["label"], "needs": needs}
	return {"plays": int(m["plays"]), "wins": int(m["wins"]), "tier": t, "next": next}


## The rewards unlocked for card `id` (reward keys of the reached tiers).
static func unlocked_rewards(id: int) -> Array:
	var t := tier(id)
	var out := []
	for d in tiers():
		if int(d["tier"]) <= t:
			out.append(String(d["reward"]))
	return out


## The borders card `id` may wear: "standard" plus each border its mastery unlocked, in BORDERS order.
static func unlocked_borders(id: int) -> Array:
	var r := unlocked_rewards(id)
	return BORDERS.filter(func(b): return b == "standard" or r.has("border_" + b))


## Card `id`'s chosen border ("standard" when none was chosen or the choice is no longer unlocked).
static func border_of(id: int) -> String:
	var e: Variant = _st()["borders"].get(str(CardDB.current_id(id)))
	if not (e is Dictionary):
		return "standard"
	var b := String(e["b"])
	return b if unlocked_borders(id).has(b) else "standard"


## Chooses card `id`'s border; false (nothing saved) when `border` is unknown or not unlocked.
static func set_border(id: int, border: String) -> bool:
	id = CardDB.current_id(id)
	if not CardDB.has(id) or not unlocked_borders(id).has(border):
		return false
	_st()["borders"][str(id)] = {"b": border, "t": int(Time.get_unix_time_from_system() * 1000.0)}
	return _save()


## True when card `id`'s art may be used as a player icon (mastery tier 2, reward "icon").
static func icon_unlocked(id: int) -> bool:
	return unlocked_rewards(id).has("icon")


## Card ids whose player icon is unlocked (for the icon picker).
static func unlocked_icon_ids() -> Array:
	var out := []
	for k in _st()["mastery"]:
		if icon_unlocked(int(k)):
			out.append(int(k))
	out.sort()
	return out


# ---------------------------------------------------------------------------------------------------------- dev tools

## Developer build only (DevMode; owner, 11 Dec 2026: "in the dev build in the card list/deck builder if you hold
## backtick and click on a card it should remove all copies of it and reset all unlock progress"; DevCardReset is the
## click). Takes card `id` back to never owned: every copy, its mastery plays, wins and tier (so its unlocked borders and
## player icon; a profile showing that icon falls back to the default), its chosen border (standard again) and its
## variant choices in the saved decks (DeckStore.drop_variants; the decks keep the card). Its reset count goes up so
## no cloud merge brings the old record back (merge_states), and MasteryWatch forgets its old tier.
## Returns what was removed, {"id", "copies", "plays", "wins", "tier", "border", "decks"}; {} (nothing changed)
## outside the developer build or for an unknown card.
static func dev_reset(id: int) -> Dictionary:
	if not DevMode.enabled():
		return {}
	id = CardDB.current_id(id)
	if not CardDB.has(id):
		return {}
	var st := _st()
	var m := _m(id)
	var out := {"id": id, "copies": owned_count(id), "plays": int(m["plays"]), "wins": int(m["wins"]),
		"tier": tier(id), "border": border_of(id)}
	_drop_card(st, id)
	st["resets"][str(id)] = mini(MAX_COUNTER, int(st["resets"].get(str(id), 0)) + 1)
	_save()
	out["decks"] = DeckStore.drop_variants(id)
	MasteryWatch.forget(id)
	return out


# --------------------------------------------------------------------------------------------------------- card views

## The non-default cosmetic keys for a card view: {"finish", "alt_art": true, "alt_rarity", "border"} with defaults left out
## (a Common original-art copy with the standard border is {}). Unknown values are dropped.
static func view_keys(finish: String, art: String, alt_rarity: String, border: String) -> Dictionary:
	var out := {}
	if FINISHES.has(finish) and finish != "common":
		out["finish"] = finish
	if art == "alt" and ALT_RARITIES.has(alt_rarity):
		out["alt_art"] = true          # not "art": card views already carry "art" (the art's image paths)
		out["alt_rarity"] = alt_rarity
	if BORDERS.has(border) and border != "standard":
		out["border"] = border
	return out


## Most card ids and copies per id a looks map may hold (a hostile peer's map is cut down to these).
const MAX_LOOK_IDS := 200
const MAX_LOOK_COPIES := 99


## The looks a custom deck shows in a match: {"<id>": {"v": [variant key per copy, deck order], "b": border}} for the
## cards whose copies or border are not default, from the deck's variant choices (resolved against the copies owned)
## and the local player's chosen borders. `deck` is a DeckStore deck ({"cards", "variants"}). Sent with the deck
## (the "custom_deck" command's "looks"); the Series keeps each seat's in cfg "looks" and MatchEngine gives every card
## instance its look (look_of), which every card view shows.
static func deck_looks(deck: Dictionary) -> Dictionary:
	var cards: Array = deck.get("cards", []) if deck.get("cards") is Array else []
	var vmap: Dictionary = deck.get("variants", {}) if deck.get("variants") is Dictionary else {}
	var counts := {}
	for i in cards:
		if _is_num(i):
			counts[CardDB.current_id(int(i))] = int(counts.get(CardDB.current_id(int(i)), 0)) + 1
	var out := {}
	for id in counts:
		if not CardDB.has(id):
			continue
		var want: Variant = vmap.get(str(id), [])
		var keys := resolve_variants(id, counts[id], want if want is Array else [])
		var b := border_of(id)
		if b != "standard" or keys.any(func(k): return k != "common"):
			out[str(id)] = {"v": keys, "b": b}
	return out


## A looks map (deck_looks shape) from anywhere (a peer's command, a save) validated: known card ids only, known
## variant keys (anything else is "common"), alt art kept for Extra Deck cards only, known borders (else
## "standard"), bounded sizes; entries left all default are dropped.
static func clean_looks(v: Variant) -> Dictionary:
	var out := {}
	if not (v is Dictionary):
		return out
	for k in v:
		if out.size() >= MAX_LOOK_IDS:
			break
		var ks := str(k)
		var e: Variant = v[k]
		if not ks.is_valid_int() or not (e is Dictionary):
			continue
		var id := CardDB.current_id(int(ks))
		if not CardDB.has(id):
			continue
		var keys: Array = []
		var raw: Variant = e.get("v", [])
		if raw is Array:
			for x in raw:
				if keys.size() >= MAX_LOOK_COPIES:
					break
				var key := String(x) if (x is String and is_variant_key(String(x))) else "common"
				if key.begins_with("alt_") and not alt_allowed(id):
					key = variant_parts(key)["finish"]
				keys.append(key)
		var b := String(e.get("b", "standard")) if e.get("b") is String else "standard"
		if not BORDERS.has(b):
			b = "standard"
		if b != "standard" or keys.any(func(x): return x != "common"):
			out[str(id)] = {"v": keys, "b": b}
	return out


## The view keys (view_keys) of copy number `nth` (0-based, deck order) of card `id` under looks map `looks`
## (clean_looks shape): its variant (Common beyond the listed copies) and the card's border.
static func look_of(looks: Dictionary, id: int, nth: int) -> Dictionary:
	var e: Variant = looks.get(str(id))
	if not (e is Dictionary):
		return {}
	var keys: Array = e.get("v", []) if e.get("v") is Array else []
	var p := variant_parts(String(keys[nth]) if nth >= 0 and nth < keys.size() else "common")
	if p["art"] == "alt" and not alt_allowed(id):
		p = variant_parts(p["finish"])
	return view_keys(p["finish"], p["art"], p["alt_rarity"], String(e.get("b", "standard")))
