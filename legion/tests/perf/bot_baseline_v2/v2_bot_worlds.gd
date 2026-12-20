extends RefCounted
## FROZEN COPY of BotWorlds as of 0.8.23 (bot v2, 14 Dec 2026), for the bot arena only: the baseline the
## smarter bot of the 14 Dec owner feedback is measured against. Never shipped (tests/ is not exported), never edited.
const V2Brain = preload("res://tests/perf/bot_baseline_v2/v2_bot_brain.gd")
## Possible worlds for the bot's look-ahead (owner, 8 Dec 2026: "it should only know the cards of your
## opponent's it's already seen, and should be aware of ... what their traps could be").
##
## V2Brain.belief() gives a copy of the match with every card the bot may not see marked `hidden`
## (an effectless stand-in). A world fills those stand-ins with plausible cards, the way a player
## guesses an opponent's hand:
##   * cards the bot KNOWS the opponent owns but cannot place (seen earlier in this game or in an
##     earlier game of the series, and not on the Field or otherwise seen now) are among them for sure,
##     each equally likely to be in the Hand or anywhere in the Draw,
##   * then cards like the ones it has seen (the same card again, or the same Race / Type),
##   * then any other card of the pool, rarely.
## A face-down set card becomes a Spell or Trap (the Traps it has seen first), so the opponent's
## Traps fire in the look-ahead; Hand and Draw cards become main-deck cards; unseen Extra Deck cards
## stay stand-ins unless the bot knows an Extra Deck card the opponent has not used yet. The bot's own
## Draw is reshuffled in every world (it knows its contents, never their order).
##
## Fair by construction: a world is built from the belief copy only, never from the real match, so a
## hidden card's real identity cannot leak into it.

## Chance a face-down card is one of the known Spells / Traps the opponent has not shown again.
const KNOWN_SET_SHARE := 0.75
## Share of each category in a Main Deck (owner's Structure decks, 8 Dec 2026: about 12 cards, three copies
## of one basic unit, 4-5 Units, 1-2 each of Spells, Traps and Powers; a draft has the same shape). The
## opponent's unknown cards are filled to make their deck look like this, after the cards it knows of.
const DECK_SHARE := {"basic_unit": 0.25, "unit": 0.38, "spell": 0.12, "trap": 0.13, "power": 0.12}
## Floor of a category's weight once its expected count is used up (decks vary).
const SHARE_FLOOR := 0.15
## Background weights: a card id the opponent has used (decks hold copies), a card sharing a Race or
## Type with its seen cards, any other card, and its seen basic unit (decks hold several).
const W_SEEN_ID := 6.0
const W_SHARED_TRAIT := 1.5
const W_OTHER := 0.25
const W_BASIC_SEEN := 12.0
## A Trap the opponent has shown, as a guess for a face-down card (Traps are what it must fear).
const W_TRAP_SEEN := 10.0
## Any other Trap / Spell for a face-down card.
const W_TRAP := 1.0
const W_SPELL := 0.6


## A world from belief copy `b` (see the class notes) for seat `me`. `known`: the opponent's cards the
## bot knows of (card id -> copies). `rng` picks the guesses. `pools`: background(known), when the
## caller already has it (it is the same for every world of a decision). `b` is not changed.
static func sample(b: MatchEngine, me: int, known: Dictionary, rng: RandomNumberGenerator, pools: Dictionary = {}) -> MatchEngine:
	var w := b.clone_for_sim()
	var q := 1 - me
	w.rng.seed = rng.randi()
	w.shuffle_array(w.players[me]["draw"])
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
		pools = background(known)
	# Face-down cards first (only Spells and Traps can be set).
	for uid in unknown_set:
		var pick := -1
		if rng.randf() < KNOWN_SET_SHARE:
			for i in k_main.size():
				if String(CardDB.get_def(k_main[i])["category"]) in ["spell", "trap"]:
					pick = k_main.pop_at(i)
					break
		if pick == -1:
			pick = _weighted(pools["set"], rng)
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
	for cat in DECK_SHARE:
		need[cat] = maxf(SHARE_FLOOR, float(DECK_SHARE[cat]) * float(total_main) - float(have.get(cat, 0)))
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
			need[cat] = maxf(SHARE_FLOOR, float(need[cat]) - 1.0)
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
static func background(known: Dictionary) -> Dictionary:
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
		var wv := W_OTHER
		if cat == "basic_unit":
			wv = W_BASIC_SEEN if seen else (W_SHARED_TRAIT if shared else W_OTHER)
		elif seen:
			wv = W_SEEN_ID
		elif shared and cat == "unit":
			wv = W_SHARED_TRAIT
		elif not CardOffers.is_offerable(id):
			continue
		main.append([id, wv])
		if not by_cat.has(cat):
			by_cat[cat] = []
		by_cat[cat].append([id, wv])
		if cat == "trap":
			set.append([id, W_TRAP_SEEN if seen else W_TRAP])
		elif cat == "spell":
			set.append([id, W_SEEN_ID if seen else W_SPELL])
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
	inst["id"] = id
	inst.erase("hidden")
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
