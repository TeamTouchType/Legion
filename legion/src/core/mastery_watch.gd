class_name MasteryWatch
extends RefCounted
## Which cards reached a new card-mastery tier since the player was last told (owner, 10 Dec 2026, evening,
## design/card-collection.md: the "mastery_tier" moment). CardCollection.record_play / record_win raise the tiers during
## play; nothing is announced mid-game. At the end of a game (the series pages between games and at its end, the
## campaign's rewards, the post-game gem screen) take() returns each card whose tier went up since the baseline, once,
## and moves the baseline on, so a tier-up is announced exactly once whichever end screen comes first.
##
## The baseline is the tiers when prime() first ran (app start; or the first take(), which then announces nothing).
## A different collection file (tests, dev drivers) re-primes. Pure data: MasteryNotice shows the results.
## Owner, 11 Dec 2026 (no progress on cards not unlocked): a card the player owns no copy of is never announced
## (CardCollection.earns_mastery; a tier it reached through a cloud merge only moves the baseline on, so buying it
## later announces nothing old either).

static var _base: Dictionary = {}
static var _primed := false
static var _path := ""


## Records the current tiers as the baseline (once; `force` records them again).
static func prime(force: bool = false) -> void:
	if _primed and not force and _path == CardCollection.PATH:
		return
	_base = current()
	_primed = true
	_path = CardCollection.PATH


## Forgets the baseline (tests).
static func reset() -> void:
	_base = {}
	_primed = false
	_path = ""


## Forgets card `id`'s tier in the baseline (CardCollection.dev_reset took it back to 0: a new climb is announced
## from the start).
static func forget(id: int) -> void:
	_base.erase(id)


## Every card with a reached tier: {id: tier}.
static func current() -> Dictionary:
	var out := {}
	var st := CardCollection.snapshot()
	var m: Variant = st.get("mastery", {})
	if not (m is Dictionary):
		return out
	for k in m:
		var id := int(k)
		var t := CardCollection.tier(id)
		if t > 0:
			out[id] = t
	return out


## The cards whose tier rose since the baseline, each once, highest tier per card, in card-id order:
## [{"id", "tier", "from", "reward", "label"}] (the reward and label of the tier reached). Moves the baseline on.
static func take() -> Array:
	if not _primed or _path != CardCollection.PATH:
		prime(true)
		return []
	var now := current()
	var defs := CardCollection.tiers()
	var out := []
	var ids := now.keys()
	ids.sort()
	for id in ids:
		var t := int(now[id])
		var was := int(_base.get(id, 0))
		if t > was and t >= 1 and t <= defs.size() and CardCollection.earns_mastery(int(id)):
			var d: Dictionary = defs[t - 1]
			out.append({"id": int(id), "tier": t, "from": was, "reward": String(d["reward"]), "label": String(d["label"])})
	_base = now
	return out


## True when some card's tier rose since the baseline (without taking it).
static func has_pending() -> bool:
	if not _primed or _path != CardCollection.PATH:
		return false
	var now := current()
	for id in now:
		if int(now[id]) > int(_base.get(id, 0)) and CardCollection.earns_mastery(int(id)):
			return true
	return false
