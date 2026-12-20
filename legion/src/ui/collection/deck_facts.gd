class_name DeckFacts
extends RefCounted
## What the deck screens show about a deck id list: its showcase cards, Main / Extra counts, the copies per AP cost, Type,
## race and category (DeckCompositionCharts) with the average cost, whether it can be played, and the record, last game and
## recent games of the decks the player's statistics name (PlayerStats duels carry the deck name). Pure: reads CardDB
## definitions and a statistics record, never writes anything.

## Mode names of a recorded duel.
const MODE_NAMES := {"bot": "Bot", "lan": "LAN", "steam": "Online"}


## {main, extra} copies.
static func counts(cards: Array) -> Dictionary:
	return DeckStore.split_counts(cards)


## Up to `n` distinct ids to show the deck by (the Decks page's three fanned cards and every deck tile's cover; owner,
## 10 Dec 2026 (b) #46: "the default three-card preview for decks should default to the three highest
## attackers/defenders"): the units (cards with ATK and DEF, Basic units aside) with the highest max(ATK, DEF) first,
## ties by the higher ATK, then the dearer, then the lower id; then the cards without stats (spells, traps, powers),
## the most copied and the dearest first; Basic units last (B32: a real card leads them), by the units' rule.
static func showcase(cards: Array, n: int = 3) -> Array:
	var tally := {}
	for id in cards:
		if CardDB.has(int(id)):
			tally[int(id)] = int(tally.get(int(id), 0)) + 1
	var ids := tally.keys()
	ids.sort_custom(func(a, b): return showcase_before(CardDB.get_def(int(a)), CardDB.get_def(int(b)),
		int(tally[a]), int(tally[b])))
	return ids.slice(0, n)


## The showcase order's tier of card `d`: 0 a unit (has ATK and DEF; not Basic), 1 a card without stats, 2 a Basic unit.
static func showcase_tier(d: Dictionary) -> int:
	if String(d.get("category", "")) == "basic_unit":
		return 2
	return 0 if d.get("atk") != null and d.get("def") != null else 1


## True when card `da` (held `na` times) shows before card `db` (held `nb` times) in showcase().
static func showcase_before(da: Dictionary, db: Dictionary, na: int = 1, nb: int = 1) -> bool:
	var ta := showcase_tier(da)
	var tb := showcase_tier(db)
	if ta != tb:
		return ta < tb
	var ca := float(da["cost"]) if da.get("cost") != null else 0.0
	var cb := float(db["cost"]) if db.get("cost") != null else 0.0
	if ta == 1:
		if na != nb:
			return na > nb
	else:
		var aa := _stat(da, "atk")
		var ab := _stat(db, "atk")
		var pa := maxi(aa, _stat(da, "def"))
		var pb := maxi(ab, _stat(db, "def"))
		if pa != pb:
			return pa > pb
		if aa != ab:
			return aa > ab
	if ca != cb:
		return ca > cb
	return int(da["id"]) < int(db["id"])


static func _stat(d: Dictionary, key: String) -> int:
	return int(d[key]) if d.get(key) != null else 0


## What `cards` hold, counted in one pass: {"cost": [[AP cost, n], ...] cheapest first (cards with an AP cost: a Fusion unit
## has no number, an Arcane or Spirit number is paid in another currency), "avg": the average AP cost (0 when none), "type" and
## "race": [[name, n], ...] most first (ties in CardDB's order), "category": [[category, n], ...] in CATEGORIES order}. Only
## what the deck has; ids CardDB does not know are left out.
static func composition(cards: Array) -> Dictionary:
	var tally := {"cost": {}, "type": {}, "race": {}, "category": {}}
	var paid := 0
	var sum := 0
	for c in cards:
		var id := int(c)
		if not CardDB.has(id):
			continue
		var d := CardDB.get_def(id)
		_add(tally["category"], category_of(id))
		for key in ["type", "race"]:
			if d[key] != null and String(d[key]) != "":
				_add(tally[key], String(d[key]))
		if String(d["cost_kind"]) == "ap" and d["cost"] != null:
			_add(tally["cost"], int(d["cost"]))
			paid += 1
			sum += int(d["cost"])
	var costs: Array = tally["cost"].keys()
	costs.sort()
	return {"cost": _by_key(tally["cost"], costs), "avg": float(sum) / paid if paid > 0 else 0.0,
		"type": _most_first(tally["type"], CardDB.ELEMENTS), "race": _most_first(tally["race"], CardDB.RACES),
		"category": _by_key(tally["category"], CATEGORIES)}


static func _add(tally: Dictionary, key: Variant) -> void:
	tally[key] = int(tally.get(key, 0)) + 1


## The card categories the deck composition counts, in catalogue order (a Basic unit counts as a Unit).
const CATEGORIES := ["unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]


## The category a card counts under in CATEGORIES ("basic_unit" -> "unit").
static func category_of(id: int) -> String:
	var c := String(CardDB.get_def(id)["category"])
	return "unit" if c == "basic_unit" else c


## `tally` as [[key, n], ...] in the order of `order`, then any key it does not list.
static func _by_key(tally: Dictionary, order: Array) -> Array:
	var keys := order.filter(func(k): return tally.has(k)) + tally.keys().filter(func(k): return not (k in order))
	return keys.map(func(k): return [k, int(tally[k])])


## `tally` as [[name, n], ...] with the most first, ties in the order of `order`.
static func _most_first(tally: Dictionary, order: Array) -> Array:
	var out := _by_key(tally, order)
	var rank := func(e: Array) -> int:
		var i := order.find(e[0])
		return i if i >= 0 else order.size()
	out.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else rank.call(a) < rank.call(b))
	return out


## Why the deck cannot be played as it is, short ("" when it can): "Empty", "3 over" (past the cap),
## "2 disabled" (cards a game plays without).
static func problem(cards: Array) -> String:
	if cards.is_empty():
		return "Empty"
	var c := counts(cards)
	var total: int = c["main"] + c["extra"]
	if total > DeckStore.MAX_CARDS:
		return "%d over" % (total - DeckStore.MAX_CARDS)
	if c["extra"] > DeckStore.MAX_EXTRA:
		return "%d extra over" % (int(c["extra"]) - DeckStore.MAX_EXTRA)
	var off := cards.filter(func(i): return CardDB.is_disabled(int(i))).size()
	if off > 0:
		return "%d disabled" % off
	return ""


## The player's duels by deck name, bot games left out: name -> {w, l, last, recent: [{won, mode, turns, t}]
## newest first}.
static func by_deck(data: Dictionary = {}) -> Dictionary:
	var d := data if not data.is_empty() else PlayerStats.load_data()
	var out := {}
	var duels: Array = d.get("duels", [])
	for x in duels:
		var nm := String(x.get("deck", ""))
		# Games against the bot count in no record (older stored ones are kept).
		if nm == "" or String(x.get("mode", "")) in PlayerStats.IGNORED_MODES:
			continue
		if not out.has(nm):
			out[nm] = {"w": 0, "l": 0, "last": 0, "recent": []}
		var e: Dictionary = out[nm]
		var won = x.get("won")
		if won == true:
			e["w"] += 1
		elif won == false:
			e["l"] += 1
		e["last"] = maxi(int(e["last"]), int(x.get("t", 0)))
		(e["recent"] as Array).append({"won": won, "mode": String(x.get("mode", "")), "turns": int(x.get("turns", 0)), "t": int(x.get("t", 0))})
	for nm in out:
		var r: Array = out[nm]["recent"]
		r.sort_custom(func(a, b): return a["t"] > b["t"])
		out[nm]["recent"] = r.slice(0, 3)
	return out
