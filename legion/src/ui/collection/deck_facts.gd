class_name DeckFacts
extends RefCounted
## What the deck screens show about a deck id list (deck-list.png, deck-builder.png): its showcase cards,
## main race and Types, the copies per Type / race / category (DeckCompositionCharts), Main / Extra counts, AP curve and
## average cost, whether it can be played, and the
## record, last game and recent games of the decks the player's statistics name (PlayerStats duels carry
## the deck name). Pure: reads CardDB definitions and a statistics record, never writes anything.

## AP curve buckets: 0, 1, 2, 3, 4+.
const CURVE_N := 5
## Mode names of a recorded duel.
const MODE_NAMES := {"bot": "Bot", "local": "Hot-seat", "lan": "LAN", "steam": "Online"}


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


## The race most of the deck's units have ("" when none).
static func main_race(cards: Array) -> String:
	var tally := {}
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var r = CardDB.get_def(int(id))["race"]
		if r != null and String(r) != "":
			tally[String(r)] = int(tally.get(String(r), 0)) + 1
	var best := ""
	for r in tally:
		if best == "" or tally[r] > tally[best] or (tally[r] == tally[best] and String(r) < best):
			best = String(r)
	return best


## The up-to-`n` most common Types, most frequent first.
static func types(cards: Array, n: int = 2) -> Array:
	return DeckBuilder.dominant_types(cards, n)


## Copies per Type ({"Fire": 10, ...}), most frequent first as [[type, n], ...].
static func type_counts(cards: Array) -> Array:
	var tally := {}
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var t = CardDB.get_def(int(id))["type"]
		if t != null and String(t) != "":
			tally[String(t)] = int(tally.get(String(t), 0)) + 1
	var out: Array = []
	for t in tally:
		out.append([String(t), int(tally[t])])
	out.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else CardDB.ELEMENTS.find(a[0]) < CardDB.ELEMENTS.find(b[0]))
	return out


## Copies per race, most frequent first as [[race, n], ...] (ties in CardDB.RACES order).
static func race_counts(cards: Array) -> Array:
	var tally := {}
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var r = CardDB.get_def(int(id))["race"]
		if r != null and String(r) != "":
			tally[String(r)] = int(tally.get(String(r), 0)) + 1
	var out: Array = []
	for r in tally:
		out.append([String(r), int(tally[r])])
	out.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else _rank(CardDB.RACES, a[0]) < _rank(CardDB.RACES, b[0]))
	return out


## The card categories the deck composition counts, in catalogue order (a Basic unit counts as a Unit).
const CATEGORIES := ["unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]


## The category a card counts under in CATEGORIES ("basic_unit" -> "unit").
static func category_of(id: int) -> String:
	var c := String(CardDB.get_def(id)["category"])
	return "unit" if c == "basic_unit" else c


## Copies per category as [[category, n], ...] in CATEGORIES order, categories the deck has only.
static func category_counts(cards: Array) -> Array:
	var tally := {}
	for id in cards:
		if CardDB.has(int(id)):
			var c := category_of(int(id))
			tally[c] = int(tally.get(c, 0)) + 1
	var out: Array = []
	for c in CATEGORIES:
		if tally.has(c):
			out.append([c, int(tally[c])])
	for c in tally:
		if not (c in CATEGORIES):
			out.append([String(c), int(tally[c])])
	return out


static func _rank(order: Array, v: String) -> int:
	var i := order.find(v)
	return i if i >= 0 else order.size()


## Copies per AP cost bucket [0, 1, 2, 3, 4+] (cards with an AP cost only).
static func curve(cards: Array) -> Array:
	var out := [0, 0, 0, 0, 0]
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var d := CardDB.get_def(int(id))
		if String(d["cost_kind"]) != "ap" or d["cost"] == null:
			continue
		out[mini(int(d["cost"]), CURVE_N - 1)] += 1
	return out


## B5 (owner, 7 Dec 2026): copies per AP cost the deck has, cheapest first, as [[cost, n], ...]: only costs
## that appear (as the Type, race and category counts), each its own value (no "4+" bucket). AP cards only:
## Fusion units have no number cost, and an Arcane / Spirit number is paid in another currency.
static func cost_counts(cards: Array) -> Array:
	var tally := {}
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var d := CardDB.get_def(int(id))
		if String(d["cost_kind"]) != "ap" or d["cost"] == null:
			continue
		tally[int(d["cost"])] = int(tally.get(int(d["cost"]), 0)) + 1
	var keys := tally.keys()
	keys.sort()
	return keys.map(func(k): return [int(k), int(tally[k])])


## The average AP cost of the deck's AP cards (0 when none).
static func avg_cost(cards: Array) -> float:
	var n := 0
	var sum := 0.0
	for id in cards:
		if not CardDB.has(int(id)):
			continue
		var d := CardDB.get_def(int(id))
		if String(d["cost_kind"]) == "ap" and d["cost"] != null:
			n += 1
			sum += float(d["cost"])
	return sum / n if n > 0 else 0.0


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
		# G1 (owner, 7 Dec 2026): games against the bot count in no record (older stored ones are kept).
		if nm == "" or String(x.get("mode", "")) == "bot":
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
