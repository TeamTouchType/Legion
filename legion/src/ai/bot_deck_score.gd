class_name BotDeckScore
extends RefCounted
## Bot deck building (owner, 8 Dec 2026: "an oppressive bot"): one number for how strong a deck is,
## used for every deck decision (starter deck, draft picks, basic unit, draft bonus, rewards,
## upgrades). Built only from public card data (BotSynergy profiles) and, when given, the bot's own
## memory of the opponent's cards (opponent_profile of Series.seen_cards[me]); it never reads the
## opponent's real deck.
##
## score = TURNS * turn value          what a typical turn plays: a 4-card hand (GameCore.BASE_DRAW)
##                                     drawn from the Main Deck, the best set of it that 2 AP
##                                     (GameCore.BASE_AP) pays for, plus one sacrifice for +1 AP
##       + Extra Deck value            each Extra Deck card's worth times the chance its route is open
##                                     (Fusion: an enabler and materials; Arcane: Runes; Spirit:
##                                     units in Spent), with diminishing returns
##       + synergy                     cards that care about Races, Types, Spells, Basic units ...
##                                     get a bonus when the deck has them (a penalty when it has not)
##       + balance                     too few Units to hold the board is penalised
##       + memory                      answers to what the opponent has shown
##       + upgrades                    each upgrade on a copy, by how often that copy is played
##
## The weights are static vars (tune() overrides them by name for arena experiments) so the bot can
## be toned down later without touching the logic.

## Own turns a game lasts, roughly: the weight of one turn's value in the deck score.
static var TURNS := 6.0
## Value lost when a unit on the Field is sacrificed for the +1 AP that pays for a bigger play.
static var SAC_PENALTY := 9.0
## Sample hands drawn per deck (a fixed, seeded set per deck size: deterministic).
static var HAND_SAMPLES := 64
## Times per game an Extra Deck card is summoned when its route is open.
static var EXTRA_USES := 1.6
## Each further Extra Deck card (in order of worth) adds this fraction of the previous one's share:
## only one or two Extra Deck summons happen per game and they share materials.
static var EXTRA_DECAY := 0.6
## Fusion route: chance an enabler is at hand = 1 - FUSION_MISS ^ (enabler strength in the deck).
static var FUSION_MISS := 0.55
## Matching Main Deck units for a Fusion material to be reliably on the Field.
static var MAT_NEED := 2.5
## Arcane route: chance = 1 - exp(-RUNE_K * Rune supply / Runes needed).
static var RUNE_K := 1.2
## Spirit route: AP-cost units in the Main Deck beyond the Spirit cost for a reliable exact total.
static var SPIRIT_SLACK := 2.0
## Synergy weights (per copy of the caring card) and the count of supporting cards that saturates it.
static var RACE_SYN := 7.0
static var TYPE_SYN := 7.0
static var WANT_SYN := 6.0
static var NAME_SYN := 8.0
## Domain Tesseract (2026-12-10 b): synergy per copy at a one-Type (one-Race) deck, the same penalty at an even split.
static var MONO_SYN := 10.0
static var SYN_SAT := 3.0
## Share of the saturation below which a want is a penalty (a Dragon payoff with no Dragons).
static var WANT_CENTER := 0.35
## Penalty per Basic unit of a card that destroys Basic units.
static var ANTI_BASIC := 4.0
## Share of Mark of Desire's worth kept in a deck with 0 Cost cards (its Ongoing forbids playing them).
static var NO_ZERO_KEEP := 0.5
## Main Deck Unit share below which the deck cannot hold the board, and the penalty per missing share.
static var MIN_UNIT_SHARE := 0.45
static var UNIT_SHORT := 80.0
## Weight of answers to what the opponent has shown (series memory), per answer strength and share.
static var MEMORY_W := 14.0
## Upgrade worth: Innate (per point of the card's play value above the deck's mean), Economy (+1 AP once
## a game), Vitality (Heal 10 once a game), Empower (every unit +4 ATK once a game).
static var UPG_INNATE := 0.35
static var UPG_ECONOMY := 8.0
static var UPG_VITALITY := 4.0
static var UPG_EMPOWER := 10.0
## The owner's CSV upgrades (11 Dec 2026), each per play of its card (a game's worth when it fires once): a card from
## Draw (Tag Team) and a draw-2-discard-1 (Supplies) are card advantage, Replay doubles an effect, Magic Shield and
## Dead Mans Switch trade a Unit's life, Cursed Idol 6 Poison when Tributed, Elemental a Fusion route; Dimension
## Traveller keeps a card in the deck; Gold Stash is campaign Gold (no worth in a duel).
static var UPG_PER_PLAY := {"tag_team": 7.0, "supplies": 5.0, "replay": 7.0, "magic_shield": 6.0, "dead_mans_switch": 5.0,
	"cursed_idol": 3.0, "elemental": 2.0, "dimension_traveller": 1.5, "gold_stash": 0.5}

## Value-if-played assumed for a future draft pick of a category (BotDrafter fills the unknown picks).
const FILLER_UNIT := {"value": 24.0, "cost": 1, "ap_gain": 0, "unit": true}
const FILLER_OTHER := {"value": 6.0, "cost": 1, "ap_gain": 0, "unit": false}

static var _hand_cache: Dictionary = {}
static var _combo_cache: Dictionary = {}


## Overrides weights by name (arena experiments), e.g. {"TURNS": 5}. Returns the names it did not know.
static func tune(d: Dictionary) -> Array:
	var unknown := []
	for k in d:
		var v := float(d[k])
		match String(k):
			"TURNS": TURNS = v
			"SAC_PENALTY": SAC_PENALTY = v
			"HAND_SAMPLES": HAND_SAMPLES = int(v)
			"EXTRA_USES": EXTRA_USES = v
			"EXTRA_DECAY": EXTRA_DECAY = v
			"FUSION_MISS": FUSION_MISS = v
			"MAT_NEED": MAT_NEED = v
			"RUNE_K": RUNE_K = v
			"SPIRIT_SLACK": SPIRIT_SLACK = v
			"RACE_SYN": RACE_SYN = v
			"TYPE_SYN": TYPE_SYN = v
			"WANT_SYN": WANT_SYN = v
			"NAME_SYN": NAME_SYN = v
			"SYN_SAT": SYN_SAT = v
			"WANT_CENTER": WANT_CENTER = v
			"ANTI_BASIC": ANTI_BASIC = v
			"MIN_UNIT_SHARE": MIN_UNIT_SHARE = v
			"UNIT_SHORT": UNIT_SHORT = v
			"MEMORY_W": MEMORY_W = v
			"UPG_INNATE": UPG_INNATE = v
			"UPG_ECONOMY": UPG_ECONOMY = v
			"UPG_VITALITY": UPG_VITALITY = v
			"UPG_EMPOWER": UPG_EMPOWER = v
			_: unknown.append(k)
	_hand_cache.clear()
	return unknown


## Deck score of `deck` (card ids, Main and Extra Deck together). `ups`: upgrade keys per copy
## (parallel to `deck`, may be shorter). `opp`: opponent_profile() of the bot's memory, or {}.
## `fillers`: virtual Main Deck cards standing for draft picks not made yet (FILLER_*).
static func score(deck: Array, ups: Array = [], opp: Dictionary = {}, fillers: Array = []) -> float:
	return float(evaluate(deck, ups, opp, fillers)["score"])


## score() with its parts: {score, turn, extra, synergy, balance, memory, upgrades, play_rate: {id: rate},
## route: {id: chance}}.
static func evaluate(deck: Array, ups: Array = [], opp: Dictionary = {}, fillers: Array = []) -> Dictionary:
	var profs := []
	var main := []
	var extras := []
	for i in deck.size():
		var p := BotSynergy.profile(int(deck[i]))
		profs.append(p)
		if p["extra"]:
			extras.append(p)
		else:
			main.append(p)
	# Main Deck items for the hand simulation; a deck-building condition zeroes out a card that can never
	# be played (The Old Way with Extra Deck cards). 2026-12-10: Mark of Desire is always playable but stops its
	# controller playing 0 Cost cards, so it keeps NO_ZERO_KEEP of its worth in a deck that has some.
	var has_zero := main.any(func(p): return int(p["cost"]) == 0)
	var items := []
	for p in main:
		var v := float(p["value"])
		if p["restrict"] == "no_extra" and not extras.is_empty():
			v = 0.0
		elif p["restrict"] == "no_zero" and has_zero:
			v *= NO_ZERO_KEEP
		items.append({"value": v, "cost": int(p["cost"]), "ap_gain": int(p["ap_gain"]), "id": int(p["id"])})
	for f in fillers:
		items.append({"value": float(f["value"]), "cost": int(f["cost"]), "ap_gain": int(f["ap_gain"]), "id": -1})
	var sim := _hand_value(items)
	var out := {"turn": float(sim["value"]), "play_rate": sim["rate"]}
	# Extra Deck: route chances, then worth with diminishing returns.
	var route := {}
	var worth := []
	for p in extras:
		var ch := route_chance(p, main)
		route[int(p["id"])] = ch
		worth.append(float(p["value"]) * ch)
	worth.sort()
	worth.reverse()
	var ex := 0.0
	var f2 := 1.0
	for w in worth:
		ex += w * f2 * EXTRA_USES
		f2 *= EXTRA_DECAY
	out["extra"] = ex
	out["route"] = route
	# Synergy and memory, per copy (an Extra Deck card counts by its route chance).
	var counts := _counts(profs, main)
	var syn := 0.0
	var mem := 0.0
	for p in profs:
		var w2: float = route.get(int(p["id"]), 1.0) if p["extra"] else 1.0
		syn += w2 * _synergy(p, counts, deck)
		if not opp.is_empty():
			mem += w2 * memory_value(p, opp)
	out["synergy"] = syn
	out["memory"] = mem
	# Balance: enough Units in the Main Deck (fillers included) to hold the board.
	var n_main := main.size() + fillers.size()
	var n_units: int = int(counts["main_units"]) + fillers.filter(func(f): return f["unit"]).size()
	var bal := 0.0
	if n_main > 0:
		var share := float(n_units) / float(n_main)
		if share < MIN_UNIT_SHARE:
			bal -= UNIT_SHORT * (MIN_UNIT_SHARE - share)
	out["balance"] = bal
	# Upgrades.
	var upg := 0.0
	var mean_v := 0.0
	for it in items:
		mean_v += float(it["value"])
	mean_v /= maxf(1.0, float(items.size()))
	for i in mini(ups.size(), deck.size()):
		if ups[i] is Array:
			for key in ups[i]:
				upg += upgrade_value(int(deck[i]), String(key), out, mean_v)
	out["upgrades"] = upg
	out["score"] = TURNS * float(out["turn"]) + ex + syn + mem + bal + upg
	return out


## Worth of upgrade `key` on a copy of card `id` in a deck whose evaluate() parts are `ev`
## (`mean_v`: the mean play value of its Main Deck). Upgrades fire once a game, when the card is first
## played, so each is weighted by how often the card is played.
static func upgrade_value(id: int, key: String, ev: Dictionary, mean_v: float) -> float:
	var p := BotSynergy.profile(id)
	var rate: float = ev["route"].get(id, 0.0) if p["extra"] else ev["play_rate"].get(id, 0.0)
	match key:
		"innate":
			return 0.0 if p["extra"] else UPG_INNATE * maxf(0.0, float(p["value"]) - mean_v) + 2.0 * rate
		"economy":
			return UPG_ECONOMY * rate
		"vitality":
			return UPG_VITALITY * rate
		"empower":
			return UPG_EMPOWER * rate * (1.2 if p["unit"] else 1.0)
		"elemental":
			# Only a Unit that can be a material: worth more in a deck with Fusion routes (BotSynergy enablers).
			return float(UPG_PER_PLAY["elemental"]) * rate * (1.0 + float(ev.get("extra", 0.0)) / 40.0) if p["unit"] else 0.0
	return float(UPG_PER_PLAY.get(key, 0.0)) * rate


## Chance the route of Extra Deck card profile `p` is open in a game with Main Deck profiles `main`.
static func route_chance(p: Dictionary, main: Array) -> float:
	match String(p["cat"]):
		"fusion":
			var enab := 0.0
			var hand_fusion := false
			for q in main:
				enab += float(q["enabler"])
				hand_fusion = hand_fusion or q["hand_fusion"]
			if enab <= 0.0:
				return 0.0
			var route := 1.0 - pow(FUSION_MISS, enab)
			return route * _materials(p["fusion"], main, hand_fusion)
		"arcane":
			var supply := 0.0
			for q in main:
				supply += float(q["gives"].get("rune", 0.0))
			return 1.0 - exp(-RUNE_K * supply / maxf(1.0, float(p["rune_need"])))
		"spirit":
			var units := main.filter(func(q): return q["unit"] and int(q["cost"]) > 0).size()
			return clampf(float(units) / (float(p["spirit_need"]) + SPIRIT_SLACK), 0.0, 1.0)
	return 0.0


## How reliably the Main Deck supplies Fusion requirements `reqs` (0..1): each requirement by its
## matching units, a group needing a shared Type by the largest same-Type group, and the whole by
## whether enough different units exist.
static func _materials(reqs: Array, main: Array, hand_fusion: bool) -> float:
	if reqs.is_empty():
		return 0.0
	var cov := 1.0
	var distinct := {}
	var same_type := false
	for req in reqs:
		if req.has("same_type_as"):
			same_type = true
	if same_type:
		# "N units with the same Type": the largest group of units sharing a Type that meet the rest.
		var by_type := {}
		for q in main:
			if BotSynergy.meets(int(q["id"]), reqs[0]):
				by_type[q["type"]] = int(by_type.get(q["type"], 0)) + 1
		var best := 0
		for t in by_type:
			best = maxi(best, int(by_type[t]))
		cov = clampf(float(best) / (float(reqs.size()) + 1.0), 0.0, 1.0)
		if best < reqs.size():
			cov *= 0.3
	else:
		for req in reqs:
			var m := 0
			for i in main.size():
				if BotSynergy.meets(int(main[i]["id"]), req):
					m += 1
					distinct[i] = true
			if req.has("has_buff") or req.has("has_debuff"):
				m = int(m * 0.4)       # a buffed / debuffed unit depends on the game
			cov *= clampf(float(m) / MAT_NEED, 0.0, 1.0)
		if distinct.size() < reqs.size():
			cov *= 0.3
	if hand_fusion:
		cov = minf(1.0, cov * 1.25)
	return cov


## Counts the synergy rules read: units by Race / Type, Main Deck cards by category, what cards give.
static func _counts(profs: Array, main: Array) -> Dictionary:
	var c := {"race": {}, "type": {}, "cat": {}, "gives": {}, "main_units": 0, "basic": 0, "zero": 0, "extra": 0, "ids": {}}
	for p in profs:
		c["ids"][int(p["id"])] = int(c["ids"].get(int(p["id"]), 0)) + 1
		if p["unit"]:
			c["race"][p["race"]] = int(c["race"].get(p["race"], 0)) + 1
			c["type"][p["type"]] = int(c["type"].get(p["type"], 0)) + 1
		if p["extra"]:
			c["extra"] += 1
		for g in p["gives"]:
			c["gives"][g] = float(c["gives"].get(g, 0.0)) + 1.0
	for p in main:
		c["cat"][p["cat"]] = int(c["cat"].get(p["cat"], 0)) + 1
		if p["unit"]:
			c["main_units"] += 1
		if p["basic"]:
			c["basic"] += 1
		if int(p["cost"]) == 0:
			c["zero"] += 1
	return c


## Synergy of one copy of profile `p` in a deck with `counts` (itself excluded from its own support).
static func _synergy(p: Dictionary, counts: Dictionary, deck: Array) -> float:
	var v := 0.0
	for race in p["wants_race"]:
		var n := int(counts["race"].get(race, 0)) - (1 if p["unit"] and p["race"] == race else 0)
		v += RACE_SYN * _want(n)
	for t in p["wants_type"]:
		var n2 := int(counts["type"].get(t, 0)) - (1 if p["unit"] and p["type"] == t else 0)
		v += TYPE_SYN * _want(n2)
	for k in p["wants"]:
		var n3 := 0.0
		match String(k):
			"spell", "trap", "power":
				n3 = float(counts["cat"].get(k, 0)) - (1.0 if p["cat"] == k else 0.0)
			"basic":
				n3 = float(counts["basic"])
			"sacrifice":
				n3 = float(counts["gives"].get("sacrifice", 0.0)) + 0.5 * float(counts["gives"].get("fodder", 0.0))
			"extra":
				n3 = float(counts["extra"])
			"zero":
				n3 = float(counts["zero"])
			"mono_type", "mono_race":
				# 2026-12-10 (b), Domain Tesseract: the deck's units in its most common Type (Race), as a share of its
				# units; a one-Type deck turns the Tesseract on, a mixed one hardly ever.
				var by: Dictionary = counts["type" if k == "mono_type" else "race"]
				var top := 0
				var all := 0
				for x in by:
					top = maxi(top, int(by[x]))
					all += int(by[x])
				v += MONO_SYN * (2.0 * (float(top) / float(maxi(all, 1))) - 1.0)
				continue
			_:
				n3 = float(counts["gives"].get(k, 0.0)) - (1.0 if p["gives"].has(k) else 0.0)
		v += WANT_SYN * _want(int(n3))
	for ref in p["names"]:
		if int(counts["ids"].get(int(ref), 0)) > 0:
			v += NAME_SYN
	if p["anti_basic"]:
		v -= ANTI_BASIC * float(counts["basic"])
	return v


## A want's worth for `n` supporting cards: below WANT_CENTER of the saturation it is a penalty.
static func _want(n: int) -> float:
	return clampf(float(n) / SYN_SAT, 0.0, 1.0) - WANT_CENTER


# ---------------------------------------------------------------- hand simulation

## Mean value of the best affordable set of a hand drawn from `items` ({value, cost, ap_gain, id}), and
## per card id the share of its draws in which it is played. Cached by the items' values and costs.
static func _hand_value(items: Array) -> Dictionary:
	var keys := []
	for it in items:
		keys.append("%d:%d:%d:%d" % [roundi(float(it["value"]) * 10.0), int(it["cost"]), int(it["ap_gain"]), int(it["id"])])
	keys.sort()
	var key := ",".join(keys)
	if _hand_cache.has(key):
		return _hand_cache[key]
	var n := items.size()
	var budget := GameCore.BASE_AP
	var hand := mini(GameCore.BASE_DRAW, n)
	var total := 0.0
	var drawn := {}
	var played := {}
	var combos := _combos(n, hand)
	for combo in combos:
		var best := 0.0
		var best_mask := 0
		for mask in range(1, 1 << hand):
			var cost := 0
			var gain := 0
			var v := 0.0
			for j in hand:
				if mask & (1 << j):
					var it: Dictionary = items[combo[j]]
					cost += int(it["cost"])
					gain += int(it["ap_gain"])
					v += float(it["value"])
			if cost <= budget + gain:
				pass
			elif cost <= budget + gain + 1:
				v -= SAC_PENALTY            # one sacrifice for +1 AP
			else:
				continue
			if v > best:
				best = v
				best_mask = mask
		total += best
		for j in hand:
			var id: int = int(items[combo[j]]["id"])
			drawn[id] = int(drawn.get(id, 0)) + 1
			if best_mask & (1 << j):
				played[id] = int(played.get(id, 0)) + 1
	var rate := {}
	for id in drawn:
		rate[id] = float(played.get(id, 0)) / float(drawn[id])
	var res := {"value": total / maxf(1.0, float(combos.size())), "rate": rate}
	if _hand_cache.size() > 20000:
		_hand_cache.clear()
	_hand_cache[key] = res
	return res


## HAND_SAMPLES index sets of `k` different cards out of `n`, from a fixed seed per (n, k): every
## deck of the same size is judged on the same hands, so comparisons are fair and deterministic.
static func _combos(n: int, k: int) -> Array:
	var key := "%d:%d:%d" % [n, k, HAND_SAMPLES]
	if _combo_cache.has(key):
		return _combo_cache[key]
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 7919 * n + k
	for s in HAND_SAMPLES:
		var pool := range(n)
		var pick := []
		for j in k:
			var i := r.randi_range(0, pool.size() - 1)
			pick.append(pool[i])
			pool.remove_at(i)
		out.append(pick)
	_combo_cache[key] = out
	return out


# ---------------------------------------------------------------- series memory

## What the bot remembers of the opponent's deck (`seen`: card id -> copies, Series.seen_cards[me]),
## as shares of the cards seen: {n, big, small, unit, backrow, spell, power, extra, spirit, rune,
## swarm, effects, race, type, recursion}. {} when nothing was seen.
static func opponent_profile(seen: Dictionary) -> Dictionary:
	var total := 0.0
	var c := {"big": 0.0, "small": 0.0, "unit": 0.0, "backrow": 0.0, "spell": 0.0, "power": 0.0, "extra": 0.0,
		"spirit": 0.0, "rune": 0.0, "swarm": 0.0, "effects": 0.0, "recursion": 0.0}
	var races := {}
	var types := {}
	for id in seen:
		if not CardDB.has(int(id)):
			continue
		var n := float(seen[id])
		var p := BotSynergy.profile(int(id))
		total += n
		if p["unit"]:
			c["unit"] += n
			if p["atk"] >= 20.0:
				c["big"] += n
			if p["def"] <= 14.0 and not p["extra"]:
				c["small"] += n
			if not p["extra"]:
				c["swarm"] += n
			races[p["race"]] = float(races.get(p["race"], 0.0)) + n
			types[p["type"]] = float(types.get(p["type"], 0.0)) + n
		if p["cat"] in ["spell", "trap"]:
			c["backrow"] += n
		if p["cat"] == "spell":
			c["spell"] += n
		if p["cat"] == "power":
			c["power"] += n
		if p["extra"]:
			c["extra"] += n
		if p["cat"] == "spirit":
			c["spirit"] += n
		if p["cat"] == "arcane" or p["gives"].has("rune"):
			c["rune"] += n
		if float(p["effect"]) > 5.0:
			c["effects"] += n
		if p["basic"] or float(p["effect"]) > 8.0:
			c["recursion"] += 0.3 * n
	if total <= 0.0:
		return {}
	var out := {"n": total}
	for k in c:
		out[k] = c[k] / total
	# A swarm is many cheap units; a dominant Race / Type is what the lock cards punish.
	out["swarm"] = clampf((out["swarm"] - 0.35) * 2.0, 0.0, 1.0)
	out["race"] = _dominance(races, total)
	out["type"] = _dominance(types, total)
	return out


## Share of the largest group in `groups` (Race or Type -> copies) beyond an even spread, 0..1.
static func _dominance(groups: Dictionary, total: float) -> float:
	var best := 0.0
	for g in groups:
		if String(g) != "":
			best = maxf(best, float(groups[g]))
	return clampf(best / total * 1.5 - 0.2, 0.0, 1.0)


## Worth of one copy of profile `p` against opponent memory `opp` (answers minus what it fears).
static func memory_value(p: Dictionary, opp: Dictionary) -> float:
	var v := 0.0
	for k in p["answers"]:
		v += float(p["answers"][k]) * float(opp.get(k, 0.0))
	for k in p["fears"]:
		v -= 2.0 * float(p["fears"][k]) * float(opp.get(k, 0.0))
	return MEMORY_W * v


# ---------------------------------------------------------------- offers

## Expected best of an offer of `k` different cards drawn uniformly from options worth `gains`.
static func expected_best(gains: Array, k: int) -> float:
	if gains.is_empty():
		return 0.0
	var g := gains.duplicate()
	g.sort()
	g.reverse()
	var n := g.size()
	if n <= k:
		return float(g[0])
	# P(the i-th best is the offer's best) = C(n-1-i, k-1) / C(n, k).
	var total := 0.0
	var denom := _choose(n, k)
	for i in n - k + 1:
		total += float(g[i]) * _choose(n - 1 - i, k - 1) / denom
	return total


## Expected best of an offer of one card from each of `groups` (Arrays of worths), e.g. the Extra Deck
## offer (one Fusion, one Arcane, one Spirit).
static func expected_best_groups(groups: Array) -> float:
	var vals := []
	for g in groups:
		if not g.is_empty():
			vals.append(g)
	if vals.is_empty():
		return 0.0
	# E[max] = sum over every value x of x * P(max is x), from the sorted union and each group's CDF.
	var pts := []
	for gi in vals.size():
		for x in vals[gi]:
			pts.append(float(x))
	pts.sort()
	var total := 0.0
	var prev_cdf := 0.0
	var last := -INF
	for x in pts:
		if x == last:
			continue
		last = x
		var cdf := 1.0
		for g in vals:
			var below := 0
			for y in g:
				if float(y) <= x:
					below += 1
			cdf *= float(below) / float(g.size())
		total += x * (cdf - prev_cdf)
		prev_cdf = cdf
	return total


static func _choose(n: int, k: int) -> float:
	if k < 0 or k > n:
		return 0.0
	var r := 1.0
	for i in k:
		r = r * float(n - i) / float(i + 1)
	return r
