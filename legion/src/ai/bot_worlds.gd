class_name BotWorlds
extends RefCounted
## Possible worlds for the bot's look-ahead, made only from the opponent's cards it has seen.
##
## BotBrain.belief() gives a copy of the match with every card the bot may not see marked `hidden`
## (an effectless stand-in). A world fills those stand-ins with plausible cards, the way a player
## guesses an opponent's hand:
##   * cards the bot KNOWS the opponent owns but cannot place (seen earlier in this game or in an
##     earlier game of the series, and not on the Field or otherwise seen now) are among them for sure,
##     each equally likely to be in the Hand or anywhere in the Draw,
##   * then cards like the ones it has seen (the same card again, or the same Race / Type),
##   * then any other card of the pool, rarely.
## A face-down set card becomes a Spell or Trap (the Traps it has seen first), so the opponent's
## Traps fire in the look-ahead; Hand and Draw cards become main-deck cards; unseen Extra Deck cards
## stay stand-ins unless the bot knows an Extra Deck card the opponent has not used yet. Both Draws are
## reshuffled in every world (it knows its own Draw's contents, never their order), but not for the Expert bot.
##
## Fair by construction: a world is built from the belief copy only, never from the real match, so a
## hidden card's real identity cannot leak into it. Weights: BotWeights.

## A world from belief copy `b` (see the class notes) for seat `me`. `known`: the opponent's cards the
## bot knows of (card id -> copies). `rng` picks the guesses. `pools`: background(known), when the
## caller already has it (it is the same for every world of a decision). `doubts`: what the bot has read from a face-down
## card (BotReads): its uid -> {card id: factor on how likely that card is}. `b` is not changed.
static func sample(b: MatchEngine, me: int, known: Dictionary, rng: RandomNumberGenerator, weights: BotWeights, pools: Dictionary = {}, doubts: Dictionary = {}) -> MatchEngine:
	var w := b.clone_for_sim()
	var q := 1 - me
	w.rng.seed = rng.randi()
	if not weights.sees_all:
		w.shuffle_array(w.players[me]["draw"])
		w.shuffle_array(w.players[q]["draw"])
	w.players[q]["trap_prompts"] = EffectEngine.TRAP_PROMPT_ELIGIBLE
	var unknown_main := []
	var unknown_set := []
	var unknown_extra := []
	var located := {}
	for uid in w.cards:
		var inst: Dictionary = w.cards[uid]
		if int(inst["owner"]) != q:
			continue
		if not inst.get("hidden", false):
			var id := int(inst["id"])
			located[id] = int(located.get(id, 0)) + 1
			continue
		match String(inst["zone"]):
			"backrow": unknown_set.append(uid)
			"extra": unknown_extra.append(uid)
			_: unknown_main.append(uid)
	# Cards it knows the opponent owns that it cannot place now.
	var k_main := []
	var k_extra := []
	for id in known:
		var left := int(known[id]) - int(located.get(int(id), 0))
		if left <= 0 or CardDB.get_def(int(id)).is_empty():
			continue
		var extra: bool = String(CardDB.get_def(int(id))["category"]) in Series.EXTRA_CATEGORIES
		for i in left:
			(k_extra if extra else k_main).append(int(id))
	_shuffle(k_main, rng)
	_shuffle(k_extra, rng)
	if pools.is_empty():
		pools = background(known, weights)
	# Face-down cards first (only Spells and Traps can be set).
	for uid in unknown_set:
		var pick := -1
		var doubt: Dictionary = doubts.get(uid, {})
		if rng.randf() < weights.known_set_share:
			for i in k_main.size():
				if String(CardDB.get_def(k_main[i])["category"]) in ["spell", "trap"] and rng.randf() < float(doubt.get(k_main[i], 1.0)):
					pick = k_main.pop_at(i)
					break
		if pick == -1:
			pick = _weighted(pools["set"] if doubt.is_empty() else _doubted(pools["set"], doubt), rng)
		_become(w, uid, pick)
	# How many cards of each category the rest of their deck should still hold.
	var total_main := 0
	var have := {}
	for uid in w.cards:
		var inst2: Dictionary = w.cards[uid]
		if int(inst2["owner"]) != q or String(inst2["zone"]) == "extra":
			continue
		total_main += 1
		if not inst2.get("hidden", false):
			var c2 := String(CardDB.get_def(int(inst2["id"])).get("category", ""))
			have[c2] = int(have.get(c2, 0)) + 1
	for id in k_main:
		var c3 := String(CardDB.get_def(id)["category"])
		have[c3] = int(have.get(c3, 0)) + 1
	var need := {}
	for cat in weights.deck_share:
		need[cat] = maxf(weights.share_floor, float(weights.deck_share[cat]) * float(total_main) - float(have.get(cat, 0)))
	var basic := _their_basic(w, q, known, pools, rng)
	# A card it knows they own but cannot place is equally likely to be any of their unknown cards
	# (Hand or Draw): the known copies go to random unknown places, the rest follow the deck shape.
	_shuffle(unknown_main, rng)
	for uid in unknown_main:
		var pick2 := -1
		if not k_main.is_empty():
			pick2 = k_main.pop_back()
		else:
			var cat := _weighted_key(need, rng)
			need[cat] = maxf(weights.share_floor, float(need[cat]) - 1.0)
			pick2 = basic if cat == "basic_unit" else _weighted(pools.get(cat, []), rng)
			if pick2 == -1:
				pick2 = _weighted(pools["main"], rng)
		_become(w, uid, pick2)
	for uid in unknown_extra:
		if k_extra.is_empty():
			break
		_become(w, uid, k_extra.pop_back())
	return w


## Background guesses for `known` (see the class notes): {"main": [[id, weight], ...], "set": [...]}.
static func background(known: Dictionary, weights: BotWeights) -> Dictionary:
	var races := {}
	var types := {}
	for id in known:
		var d := CardDB.get_def(int(id))
		if d.is_empty():
			continue
		races[String(d.get("race", ""))] = true
		types[String(d.get("type", ""))] = true
	races.erase("")
	types.erase("")
	var main := []
	var set := []
	var by_cat := {}
	for d in CardDB.all():
		var id := int(d["id"])
		var cat := String(d["category"])
		if cat in Series.EXTRA_CATEGORIES or not CardScripts.is_implemented(id):
			continue
		var seen := known.has(id)
		var shared: bool = races.has(String(d.get("race", ""))) or types.has(String(d.get("type", "")))
		var wv := weights.guess_other
		if cat == "basic_unit":
			wv = weights.guess_basic_seen if seen else (weights.guess_shared if shared else weights.guess_other)
		elif seen:
			wv = weights.guess_seen
		elif shared and cat == "unit":
			wv = weights.guess_shared
		elif not CardOffers.is_offerable(id):
			continue
		main.append([id, wv])
		if not by_cat.has(cat):
			by_cat[cat] = []
		by_cat[cat].append([id, wv])
		if cat == "trap":
			set.append([id, weights.guess_trap_seen if seen else weights.guess_trap])
		elif cat == "spell":
			set.append([id, weights.guess_seen if seen else weights.guess_spell])
	var out := {"main": main, "set": set}
	for cat in by_cat:
		out[cat] = by_cat[cat]
	return out


## The basic unit their deck holds in this world: the one it has seen, else one drawn from the basic
## units (weighted towards the Races and Types it has seen).
static func _their_basic(w: MatchEngine, q: int, known: Dictionary, pools: Dictionary, rng: RandomNumberGenerator) -> int:
	for uid in w.cards:
		var inst: Dictionary = w.cards[uid]
		if int(inst["owner"]) == q and not inst.get("hidden", false) and String(CardDB.get_def(int(inst["id"])).get("category", "")) == "basic_unit":
			return int(inst["id"])
	for id in known:
		if String(CardDB.get_def(int(id)).get("category", "")) == "basic_unit":
			return int(id)
	return _weighted(pools.get("basic_unit", []), rng)


static func _weighted_key(d: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in d:
		total += float(d[k])
	var r := rng.randf() * total
	for k in d:
		r -= float(d[k])
		if r <= 0.0:
			return String(k)
	return String(d.keys()[-1])


## Turns stand-in `uid` of world `w` into a fresh copy of card `id`.
static func _become(w: MatchEngine, uid: int, id: int) -> void:
	if id <= 0:
		return
	var inst: Dictionary = w.cards[uid]
	inst.erase("hidden")
	make_fresh(inst, id)


## Makes card instance `inst` a fresh copy of card `id` where it lies: nothing of what it was is left (statuses,
## changes, costs, upgrades), only its place. The one definition of what a stand-in must not give away.
static func make_fresh(inst: Dictionary, id: int) -> void:
	inst["id"] = id
	inst["st"] = {}
	inst["mods"] = []
	inst["runes"] = 0
	inst["cost_p"] = 0
	inst["cost_t"] = []
	inst["base_atk"] = null
	inst["base_def"] = null
	inst["type_o"] = null
	inst["race_o"] = null
	inst["upgrades"] = []
	inst["upgrades_used"] = []
	inst["art_o"] = null


static func _doubted(pool: Array, doubt: Dictionary) -> Array:
	return pool.map(func(e): return [e[0], float(e[1]) * float(doubt.get(int(e[0]), 1.0))])


static func _weighted(pool: Array, rng: RandomNumberGenerator) -> int:
	if pool.is_empty():
		return -1
	var total := 0.0
	for e in pool:
		total += float(e[1])
	var r := rng.randf() * total
	for e in pool:
		r -= float(e[1])
		if r <= 0.0:
			return int(e[0])
	return int(pool[-1][0])


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
