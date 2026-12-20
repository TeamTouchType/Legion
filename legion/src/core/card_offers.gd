class_name CardOffers
extends RefCounted
## The cards a series may offer, and how an offer is drawn from them. Shared by the draft (SeriesDraft) and the rewards
## between games (SeriesRewards), so a card is offered in both or in neither.
##
## A category is "unit", "spell", "trap", "power" or "extra" (every Fusion, Arcane and Spirit card). Every draw comes from
## the generator the caller passes, the series' own, in a fixed order: a seed gives the same offers.

## The kinds of Extra Deck card, in the order an offer shows them.
const EXTRA_CATEGORIES := ["fusion", "arcane", "spirit"]


## True when card `id` may be offered: it is implemented, not disabled (CardDB.is_disabled), and a card players can own
## (not a form that exists only by transforming).
static func is_offerable(id: int) -> bool:
	return CardScripts.is_implemented(id) and CardDB.is_collectible(id) and not CardDB.is_disabled(id)


## The offerable card ids of `category`, in catalogue order.
static func pool(category: String) -> Array:
	var cats: Array = EXTRA_CATEGORIES if category == "extra" else [category]
	var out := []
	for d in CardDB.all():
		if d["category"] in cats and is_offerable(int(d["id"])):
			out.append(d["id"])
	return out


## The offerable Extra Deck cards by kind: {"fusion": [ids], "arcane": [...], "spirit": [...]}.
static func extra_pools() -> Dictionary:
	var out := {}
	for k in EXTRA_CATEGORIES:
		out[k] = pool(k)
	return out


## The cards the Add a card reward may take: every offerable card but the basic units, in catalogue order.
static func choose_pool() -> Array:
	var out := []
	for d in CardDB.collectible():
		var id := int(d["id"])
		if String(d["category"]) != "basic_unit" and is_offerable(id):
			out.append(id)
	return out


## An offer of `n` cards of `category`.
static func offer(category: String, n: int, rng: RandomNumberGenerator) -> Array:
	return draw_extra(extra_pools(), n, rng) if category == "extra" else draw(pool(category), n, rng)


## `n` different entries drawn at random from `from` (fewer when it is smaller), which loses them.
static func draw(from: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var out := []
	for i in mini(n, from.size()):
		var j := rng.randi_range(0, from.size() - 1)
		out.append(from[j])
		from.remove_at(j)
	return out


## An Extra Deck offer of `n` cards from `pools` (extra_pools()): one card of each kind, in kind order. A kind with no card
## left gives its slot to the other kinds, and slots beyond three are filled the same way; the offer stays in kind order.
## With fewer cards than slots it is shorter.
static func draw_extra(pools: Dictionary, n: int, rng: RandomNumberGenerator) -> Array:
	var chosen := {}
	for k in EXTRA_CATEGORIES:
		chosen[k] = []
	var count := 0
	for k in EXTRA_CATEGORIES:
		var of_kind: Array = pools.get(k, [])
		if count >= n or of_kind.is_empty():
			continue
		var j := rng.randi_range(0, of_kind.size() - 1)
		chosen[k].append(of_kind[j])
		of_kind.remove_at(j)
		count += 1
	var rest := []   # [kind, id] of every card still unoffered, in kind order
	for k in EXTRA_CATEGORIES:
		for id in pools.get(k, []):
			rest.append([k, id])
	while count < n and not rest.is_empty():
		var j := rng.randi_range(0, rest.size() - 1)
		chosen[rest[j][0]].append(rest[j][1])
		rest.remove_at(j)
		count += 1
	var out := []
	for k in EXTRA_CATEGORIES:
		out.append_array(chosen[k])
	return out
