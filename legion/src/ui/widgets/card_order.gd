class_name CardOrder
extends RefCounted
## The one listing order of every pile and deck viewer (owner, 9 Dec 2026, batch 4: "when viewing deck/exhaust etc
## instead of ordering randomly it should order them by index (same as we do for card list)"): the card list's own
## order, CardDB.catalogue_rank (the sheet's index, then id; CardBrowser's "index" sort), then a card's plainer copies
## first (fewer upgrade stamps), then the original position, so equal cards keep a stable order.
##
## Listing a pile in this order shows only which cards it holds, never their real order: the Draw pile's true order
## stays hidden, and only piles the viewer may already see are ever passed in.
##   CardOrder.views(cards)            card views (match views, summaries) sorted
##   CardOrder.positions(ids, ups)     the indices of `ids` in that order (for parallel arrays: a run's deck)


## `cards` (card views: "id", optional "upgrades") in catalogue order; a new array. A view without an id sorts last.
static func views(cards: Array) -> Array:
	var rank := CardDB.catalogue_rank()
	var keyed: Array = []
	for i in cards.size():
		var c = cards[i]
		var id := int(c.get("id", -1)) if c is Dictionary and c.get("id") != null else -1
		var ups: int = (c.get("upgrades", []) as Array).size() if c is Dictionary and c.get("upgrades") is Array else 0
		keyed.append([int(rank.get(id, 1 << 30)), id, ups, i])
	keyed.sort_custom(_key_before)
	var out: Array = []
	for k in keyed:
		out.append(cards[int(k[3])])
	return out


## The indices 0..ids.size()-1 of card ids `ids` in catalogue order; `upgrades` (optional, parallel to `ids`: each
## copy's stamps) puts a card's plainer copies first.
static func positions(ids: Array, upgrades: Array = []) -> Array:
	var rank := CardDB.catalogue_rank()
	var keyed: Array = []
	for i in ids.size():
		var id := int(ids[i])
		var ups: int = (upgrades[i] as Array).size() if i < upgrades.size() and upgrades[i] is Array else 0
		keyed.append([int(rank.get(id, 1 << 30)), id, ups, i])
	keyed.sort_custom(_key_before)
	return keyed.map(func(k): return int(k[3]))


static func _key_before(a: Array, b: Array) -> bool:
	for j in 4:
		if a[j] != b[j]:
			return a[j] < b[j]
	return false
