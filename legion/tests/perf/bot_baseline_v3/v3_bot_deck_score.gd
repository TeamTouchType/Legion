extends RefCounted
## FROZEN COPY of BotDeckScore as of 0.8.27 (bot v3, 19 Dec 2026), for the arenas only: the baseline bot v4 is measured against.
## Never shipped (tests/ is not exported), never edited.
const V3Weights = preload("res://tests/perf/bot_baseline_v3/v3_bot_weights.gd")
const V3Synergy = preload("res://tests/perf/bot_baseline_v3/v3_bot_synergy.gd")
## Bot deck building: one number for how strong a deck is,
## used for every deck decision (starter deck, draft picks, basic unit, draft bonus, rewards,
## upgrades). Built only from public card data (V3Synergy profiles) and, when given, the bot's own
## memory of the opponent's cards (opponent_profile of Series.seen_cards[me]); it never reads the
## opponent's real deck.
##
## score = turns * turn value          what a typical turn plays: a 4-card hand (GameCore.BASE_DRAW)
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
## Weights: V3Weights. Each object keeps the hands and card profiles it has worked out.

var w: V3Weights
## What each card is and wants.
var cards: V3Synergy
var _hand_cache: Dictionary = {}
var _combo_cache: Dictionary = {}


func _init(weights: V3Weights) -> void:
	w = weights
	cards = V3Synergy.new(w)


## Deck score of `deck` (card ids, Main and Extra Deck together). `ups`: upgrade keys per copy
## (parallel to `deck`, may be shorter). `opp`: opponent_profile() of the bot's memory, or {}.
## `fillers`: virtual Main Deck cards standing for draft picks not made yet (V3Weights filler_unit, filler_other).
func score(deck: Array, ups: Array = [], opp: Dictionary = {}, fillers: Array = []) -> float:
	return float(evaluate(deck, ups, opp, fillers)["score"])


## score() with its parts: {score, turn, extra, synergy, balance, memory, upgrades, play_rate: {id: rate},
## route: {id: chance}}.
func evaluate(deck: Array, ups: Array = [], opp: Dictionary = {}, fillers: Array = []) -> Dictionary:
	var profs := []
	var main := []
	var extras := []
	for i in deck.size():
		var p := cards.profile(int(deck[i]))
		profs.append(p)
		if p["extra"]:
			extras.append(p)
		else:
			main.append(p)
	# Main Deck items for the hand simulation; a deck-building condition zeroes out a card that can never
	# be played (The Old Way with Extra Deck cards). Mark of Desire is always playable but stops its
	# controller playing 0 Cost cards, so it keeps `no_zero_keep` of its worth in a deck that has some.
	var has_zero := main.any(func(p): return int(p["cost"]) == 0)
	var items := []
	for p in main:
		var v := float(p["value"])
		if p["restrict"] == "no_extra" and not extras.is_empty():
			v = 0.0
		elif p["restrict"] == "no_zero" and has_zero:
			v *= w.no_zero_keep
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
	for v in worth:
		ex += v * f2 * w.extra_uses
		f2 *= w.extra_decay
	out["extra"] = ex
	out["route"] = route
	# Synergy and memory, per copy (an Extra Deck card counts by its route chance).
	var counts := _counts(profs, main)
	var syn := 0.0
	var mem := 0.0
	for p in profs:
		var w2: float = route.get(int(p["id"]), 1.0) if p["extra"] else 1.0
		syn += w2 * _synergy(p, counts)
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
		if share < w.min_unit_share:
			bal -= w.unit_short * (w.min_unit_share - share)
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
	out["score"] = w.turns * float(out["turn"]) + ex + syn + mem + bal + upg
	return out


## Worth of upgrade `key` on a copy of card `id` in a deck whose evaluate() parts are `ev`
## (`mean_v`: the mean play value of its Main Deck). Upgrades fire once a game, when the card is first
## played, so each is weighted by how often the card is played.
func upgrade_value(id: int, key: String, ev: Dictionary, mean_v: float) -> float:
	var p := cards.profile(id)
	var rate: float = ev["route"].get(id, 0.0) if p["extra"] else ev["play_rate"].get(id, 0.0)
	match key:
		"innate":
			return 0.0 if p["extra"] else w.upg_innate * maxf(0.0, float(p["value"]) - mean_v) + 2.0 * rate
		"economy":
			return w.upg_economy * rate
		"vitality":
			return w.upg_vitality * rate
		"empower":
			return w.upg_empower * rate * (1.2 if p["unit"] else 1.0)
		"elemental":
			# Only a Unit that can be a material: worth more in a deck with Fusion routes (V3Synergy enablers).
			return float(w.upg_per_play["elemental"]) * rate * (1.0 + float(ev.get("extra", 0.0)) / 40.0) if p["unit"] else 0.0
	return float(w.upg_per_play.get(key, 0.0)) * rate


## Chance the route of Extra Deck card profile `p` is open in a game with Main Deck profiles `main`.
func route_chance(p: Dictionary, main: Array) -> float:
	match String(p["cat"]):
		"fusion":
			var enab := 0.0
			var hand_fusion := false
			for q in main:
				enab += float(q["enabler"])
				hand_fusion = hand_fusion or q["hand_fusion"]
			if enab <= 0.0:
				return 0.0
			var route := 1.0 - pow(w.fusion_miss, enab)
			return route * _materials(p["fusion"], main, hand_fusion)
		"arcane":
			var supply := 0.0
			for q in main:
				supply += float(q["gives"].get("rune", 0.0))
			return 1.0 - exp(-w.rune_k * supply / maxf(1.0, float(p["rune_need"])))
		"spirit":
			var units := main.filter(func(q): return q["unit"] and int(q["cost"]) > 0).size()
			return clampf(float(units) / (float(p["spirit_need"]) + w.spirit_slack), 0.0, 1.0)
	return 0.0


## How reliably the Main Deck supplies Fusion requirements `reqs` (0..1): each requirement by its
## matching units, a group needing a shared Type by the largest same-Type group, and the whole by
## whether enough different units exist.
func _materials(reqs: Array, main: Array, hand_fusion: bool) -> float:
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
			if cards.meets(int(q["id"]), reqs[0]):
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
				if cards.meets(int(main[i]["id"]), req):
					m += 1
					distinct[i] = true
			if req.has("has_buff") or req.has("has_debuff"):
				m = int(m * 0.4)       # a buffed / debuffed unit depends on the game
			cov *= clampf(float(m) / w.mat_need, 0.0, 1.0)
		if distinct.size() < reqs.size():
			cov *= 0.3
	if hand_fusion:
		cov = minf(1.0, cov * 1.25)
	return cov


## Counts the synergy rules read: units by Race / Type, Main Deck cards by category, what cards give.
static func _counts(profs: Array, main: Array) -> Dictionary:
	var c := {"race": {}, "type": {}, "cat": {}, "gives": {}, "main_units": 0, "basic": 0, "zero": 0, "extra": 0}
	for p in profs:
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
func _synergy(p: Dictionary, counts: Dictionary) -> float:
	var v := 0.0
	for race in p["wants_race"]:
		var n := int(counts["race"].get(race, 0)) - (1 if p["unit"] and p["race"] == race else 0)
		v += w.race_syn * _want(n)
	for t in p["wants_type"]:
		var n2 := int(counts["type"].get(t, 0)) - (1 if p["unit"] and p["type"] == t else 0)
		v += w.type_syn * _want(n2)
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
				# Domain Tesseract: the deck's units in its most common Type (Race), as a share of its
				# units; a one-Type deck turns the Tesseract on, a mixed one hardly ever.
				var by: Dictionary = counts["type" if k == "mono_type" else "race"]
				var top := 0
				var all := 0
				for x in by:
					top = maxi(top, int(by[x]))
					all += int(by[x])
				v += w.mono_syn * (2.0 * (float(top) / float(maxi(all, 1))) - 1.0)
				continue
			_:
				n3 = float(counts["gives"].get(k, 0.0)) - (1.0 if p["gives"].has(k) else 0.0)
		v += w.want_syn * _want(int(n3))
	if p["anti_basic"]:
		v -= w.anti_basic * float(counts["basic"])
	return v


## A want's worth for `n` supporting cards: below `want_center` of the saturation it is a penalty.
func _want(n: int) -> float:
	return clampf(float(n) / w.syn_sat, 0.0, 1.0) - w.want_center


# ---------------------------------------------------------------- hand simulation

## Mean value of the best affordable set of a hand drawn from `items` ({value, cost, ap_gain, id}), and
## per card id the share of its draws in which it is played. Cached by the items' values and costs.
func _hand_value(items: Array) -> Dictionary:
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
				v -= w.sac_penalty            # one sacrifice for +1 AP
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


## `hand_samples` index sets of `k` different cards out of `n`, from a fixed seed per (n, k): every
## deck of the same size is judged on the same hands, so comparisons are fair and deterministic.
func _combos(n: int, k: int) -> Array:
	var key := "%d:%d:%d" % [n, k, w.hand_samples]
	if _combo_cache.has(key):
		return _combo_cache[key]
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 7919 * n + k
	for s in w.hand_samples:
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
func opponent_profile(seen: Dictionary) -> Dictionary:
	var total := 0.0
	var c := {"big": 0.0, "small": 0.0, "unit": 0.0, "backrow": 0.0, "spell": 0.0, "power": 0.0, "extra": 0.0,
		"spirit": 0.0, "rune": 0.0, "swarm": 0.0, "effects": 0.0, "recursion": 0.0}
	var races := {}
	var types := {}
	for id in seen:
		if not CardDB.has(int(id)):
			continue
		var n := float(seen[id])
		var p := cards.profile(int(id))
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
func memory_value(p: Dictionary, opp: Dictionary) -> float:
	var v := 0.0
	for k in p["answers"]:
		v += float(p["answers"][k]) * float(opp.get(k, 0.0))
	for k in p["fears"]:
		v -= 2.0 * float(p["fears"][k]) * float(opp.get(k, 0.0))
	return w.memory_w * v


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
