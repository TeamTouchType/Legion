class_name CardQuery
extends RefCounted
## Which cards a list shows and in what order: the search, the filter values and the sorts over CardDB definitions. Pure,
## no nodes; CardBrowser is its screen side.

## True if card def `d` passes the filters. Each filter is an Array of accepted values (empty = any);
## a card passes a filter when it matches ANY of its values, and must pass EVERY filter. A plain String is read as one
## value ("" = any). Cost values are as in
## cost_matches() ("ap:N", "ap:N+", "kind:fusion|arcane|spirit"). The search matches every word against the name, rules
## text, race, type and category name.
static func matches(d: Dictionary, query: String, category: Variant, type: Variant, race: Variant, cost: Variant) -> bool:
	var cats := _values(category)
	if not cats.is_empty() and not cats.has(String(d["category"])):
		return false
	var types := _values(type)
	if not types.is_empty() and not types.has(String(d["type"] if d["type"] != null else "")):
		return false
	var races := _values(race)
	if not races.is_empty() and not races.has(String(d["race"] if d["race"] != null else "")):
		return false
	var costs := _values(cost)
	if not costs.is_empty():
		var any := false
		for c in costs:
			if cost_matches(d, String(c)):
				any = true
				break
		if not any:
			return false
	var q := query.strip_edges().to_lower()
	if q != "":
		return words_match(search_text(d), q.split(" ", false))
	return true


## True when card def `d` has cost `spec`: "ap:N" (its cost number is N, or at least N for "ap:N+"; an
## Arcane rune or Spirit cost counts as its number; a Fusion unit has none) or "kind:fusion|arcane|spirit" (what pays it).
static func cost_matches(d: Dictionary, spec: String) -> bool:
	var parts := spec.split(":")
	if parts.size() < 2:
		return false
	if parts[0] == "kind":
		return d["cost_kind"] == parts[1]
	if d["cost_kind"] == "fusion" or d["cost"] == null:
		return false
	if parts[1].ends_with("+"):
		return int(d["cost"]) >= int(parts[1].trim_suffix("+"))
	return int(d["cost"]) == int(parts[1])


## A filter argument as a list of values: an Array as is, a String as one value ("" = none).
static func _values(v: Variant) -> Array:
	if v is Array:
		return v
	if v is PackedStringArray:
		return Array(v)
	var s := String(v) if v != null else ""
	return [] if s == "" else [s]


## The lower-case text the search looks in for card def `d`: its name, rules text, race, type and
## category name (the browser caches it per card). A transformation-only form also answers to "transformed".
static func search_text(d: Dictionary) -> String:
	var parts := [String(d["name"]), String(MatchView._rules_text(d)),
		String(d["race"] if d["race"] != null else ""), String(d["type"] if d["type"] != null else ""),
		String(UIStyle.CATEGORY_NAMES.get(d["category"], ""))]
	if is_transform_only(int(d["id"])):
		parts.append(TRANSFORM_ONLY_WORD)
	return " ".join(parts).to_lower()


## The search word every transformation-only form carries (search_text).
const TRANSFORM_ONLY_WORD := "transformed"


## True when every search word in `words` (lower case) occurs in `hay`.
static func words_match(hay: String, words: PackedStringArray) -> bool:
	for word in words:
		if not hay.contains(word):
			return false
	return true


## Sort key comparison for `mode` ("index", "name", "cost", "atk", "def"; "qty" is quantity_before); ties fall back to
## catalogue order. Dynamic (null) stats and non-AP costs sort last.
static func sort_before(a: Dictionary, b: Dictionary, mode: String, index_of: Dictionary) -> bool:
	var ia: int = index_of.get(int(a["id"]), 0)
	var ib: int = index_of.get(int(b["id"]), 0)
	match mode:
		"name":
			var na := String(a["name"]).to_lower()
			var nb := String(b["name"]).to_lower()
			if na != nb:
				return na < nb
		"cost":
			return cost_before(a, b, index_of)
		"atk", "def":
			var va: float = float(a[mode]) if a.get(mode) != null else -1.0
			var vb: float = float(b[mode]) if b.get(mode) != null else -1.0
			if va != vb:
				return va > vb
	return ia < ib


## The Quantity order: more copies owned first (`owned`: card id -> copies), ties in `index_of` order.
static func quantity_before(a: Dictionary, b: Dictionary, owned: Dictionary, index_of: Dictionary) -> bool:
	var na: int = owned.get(int(a["id"]), 0)
	var nb: int = owned.get(int(b["id"]), 0)
	if na != nb:
		return na > nb
	return int(index_of.get(int(a["id"]), 0)) < int(index_of.get(int(b["id"]), 0))


## The cost order of card defs (or summaries with "category", "cost_kind"
## and "cost"): Basic units first, then by AP cost (Fusion / Arcane / Spirit costs last), ties in
## `index_of` order (card id -> catalogue position). Shared by the card list and the series deck viewer.
static func cost_before(a: Dictionary, b: Dictionary, index_of: Dictionary) -> bool:
	var ba := String(a.get("category", "")) == "basic_unit"
	var bb := String(b.get("category", "")) == "basic_unit"
	if ba != bb:
		return ba
	var ca: float = float(a["cost"]) if String(a.get("cost_kind", "")) == "ap" and a.get("cost") != null else 1000.0
	var cb: float = float(b["cost"]) if String(b.get("cost_kind", "")) == "ap" and b.get("cost") != null else 1000.0
	if ca != cb:
		return ca < cb
	var ia: int = index_of.get(int(a["id"]), 1 << 30)
	var ib: int = index_of.get(int(b["id"]), 1 << 30)
	return ia < ib if ia != ib else int(a["id"]) < int(b["id"])


## Card id -> position in canonical catalogue order (CardDB.collectible(): no transformation-only forms).
static func catalogue_index() -> Dictionary:
	var out := {}
	var i := 0
	for d in CardDB.collectible():
		out[int(d["id"])] = i
		i += 1
	return out


## True when card `id` is a transformation-only form (never in a deck, a draft or the player's collection).
static func is_transform_only(id: int) -> bool:
	return CardDB.has(id) and not CardDB.is_collectible(id)
