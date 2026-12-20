extends RefCounted
## FROZEN COPY of BotDrafter as of 0.8.27 (bot v3, 19 Dec 2026), for the arenas only: the baseline bot v4 is measured against.
## Never shipped (tests/ is not exported), never edited.
const V3Weights = preload("res://tests/perf/bot_baseline_v3/v3_bot_weights.gd")
const V3DeckScore = preload("res://tests/perf/bot_baseline_v3/v3_bot_deck_score.gd")
## The bot's choices outside a game: deck choice, draft, draft bonus, basic unit, rewards, upgrades and who goes first.
## Every deck decision is made by one deck score (V3DeckScore), built from public card data and the bot's own memory of
## the opponent's cards (Series.seen_cards[me]); it never reads the opponent's deck or draft (one exception: a Versus Bot
## series matches the player's deck's strength once, before the series starts, matched_starter).
##
## Draft (a small state machine: series_command returns one command per call): it opens every
## category that still has picks and no offer yet (draft_category; a human can do the same on the
## draft screen, it only shows that category's offer, which then stays until a card is taken from it),
## compares every open offer given the cards already picked, switches to the best card's category and
## takes it; then repeats. Once every card is drafted it chooses the draft bonus card and the basic
## unit's Type and Race that score best with the picks, then confirms.
##
## The drafter's rng is only used to break exact ties, so a seeded bot is deterministic.

## Size of a random tie-break added to a choice's score (far below any real difference).
const TIE := 0.001
## Order in which a reward plan is carried out: rewards with a random offer first, so the rest of the
## points are planned again knowing what the offer gave.
const PLAN_ORDER := ["reward_upgrade", "reward_type", "reward_choose", "reward_duplicate", "reward_basic",
	"reward_extra_basic", "reward_remove"]

## Seat this drafter builds for.
var me: int = 1
## Random source (the brain's, so a seeded bot stays deterministic). Tie-breaks only.
var rng: RandomNumberGenerator
var w: V3Weights
## How strong a deck is, and (its `cards`) what each card is and wants.
var decks: V3DeckScore
## The draft pick chosen for the current draft step ({step, category, index}), kept while the bot
## switches to its category so a tie-break never changes the plan half-way.
var _planned := {}


func _init(seat: int = 1, random: RandomNumberGenerator = null, weights: V3Weights = null) -> void:
	me = seat
	rng = random if random != null else RandomNumberGenerator.new()
	w = weights if weights != null else V3Weights.new()
	decks = V3DeckScore.new(w)


## A copy of what series_command reads of series `s` (made on the main thread), so the choice can be made on a worker
## thread while the live series goes on.
static func snapshot(s: Series) -> Series:
	var out := Series.new()
	out.stage = s.stage
	out.cfg = s.cfg.duplicate(true)
	out.campaign = s.campaign.duplicate(true)
	out.starters = s.starters.duplicate(true)
	out.decks = s.decks.duplicate(true)
	out.deck_upgrades = s.deck_upgrades.duplicate(true)
	out.deck_ready = s.deck_ready.duplicate()
	out.duel_ready = s.duel_ready.duplicate()
	out.seen_cards = s.seen_cards.duplicate(true)
	out.drafting.seats = s.draft.duplicate(true)
	out.rewarding.seats = s.rewards.duplicate(true)
	out.last_loser = s.last_loser
	out.first_chosen = s.first_chosen
	return out


## Command for a non-game series stage (deck choice, draft, rewards, first player), or {}.
func series_command(s: Series) -> Dictionary:
	match s.stage:
		Series.STAGE_DECKS:
			if s.deck_ready[me]:
				return {}
			if s.seat_deck_mode(me) == "draft":
				return _draft_command(s)
			if s.bot_deck_pick():
				return {}   # the player chooses this seat's deck (LocalHost "bot_deck")
			if matches_opponent(s, me):
				# Versus the bot, it brings a deck of comparable strength to the player's, so it waits for the player's
				# deck and then matches it.
				if not s.deck_ready[1 - me]:
					return {}
				return {"t": "pick_starter", "index": matched_starter(s.starters, s.decks[1 - me])}
			return {"t": "pick_starter", "index": best_starter(s.starters)}
		Series.STAGE_REWARDS:
			var r: Dictionary = s.rewards[me]
			if r["done"]:
				return {}
			return _reward_command(s, r)
		Series.STAGE_FIRST:
			# Choose (when the bot lost), then press Start next duel at once, so the bot never keeps the player
			# waiting. It goes first itself (in the arena it does better going first).
			if s.last_loser == me and not s.first_chosen:
				return {"t": "first_player", "who": me}
			if not s.duel_ready[me]:
				return {"t": "start_duel"}
	return {}


# ---------------------------------------------------------------- starter decks

## Index of the Structure deck in `starters` with the best deck score (ties broken by the rng).
func best_starter(starters: Array) -> int:
	var best := 0
	var best_v := -INF
	for i in starters.size():
		var v := decks.score(starters[i]["main"] + starters[i]["extra"]) + TIE * rng.randf()
		if v > best_v:
			best_v = v
			best = i
	return best


## In a Versus Bot series (cfg mode "bot") where the player brings a deck, the bot picks the Structure deck whose
## score (V3DeckScore) is closest to the player's deck's: a fair, paying match (SeriesGems). A draft is matched by
## drafting (seat_deck_mode). This is the one place the drafter reads the opponent's deck, and only as one number for
## matchmaking before the series starts; the play and the draft never see it. Only the bot's seat (1) of the series
## matches (a test driving both seats with bots never waits on itself).
static func matches_opponent(s: Series, seat: int) -> bool:
	return String(s.cfg.get("mode", "")) == "bot" and not s.is_campaign() and seat == 1


## Index of the Structure deck in `starters` of comparable strength to `target` (a deck's card ids): one within
## `match_tolerance` of its score, picked by the rng so the same deck does not always meet the same bot deck, else the
## closest. The very same deck list is skipped when another exists (a Structure deck the player chose is not mirrored).
func matched_starter(starters: Array, target: Array) -> int:
	if starters.is_empty():
		return 0
	var want := decks.score(target)
	var sorted_target := target.duplicate()
	sorted_target.sort()
	var close: Array[int] = []
	var best := -1
	var best_d := INF
	for i in starters.size():
		var ids: Array = starters[i]["main"] + starters[i]["extra"]
		var sorted_ids := ids.duplicate()
		sorted_ids.sort()
		if sorted_ids == sorted_target and starters.size() > 1:
			continue
		var d := absf(decks.score(ids) - want)
		if d <= absf(want) * w.match_tolerance:
			close.append(i)
		if d < best_d:
			best_d = d
			best = i
	if not close.is_empty():
		return close[rng.randi_range(0, close.size() - 1)]
	return maxi(0, best)


# ---------------------------------------------------------------- draft

func _draft_command(s: Series) -> Dictionary:
	var st: Dictionary = s.draft[me]
	var copies := int(s.cfg["draft"]["basic_copies"])
	if s.draft_complete(me):
		# Every card is drafted: the bonus card and the basic unit that fit the picks, then confirm.
		var opts: Array = s.draft_bonus_options()
		var build := best_build(st["picked"], opts, copies, int(st["basic"]))
		if not opts.is_empty() and int(st.get("bonus", -1)) != int(build["bonus"]):
			return {"t": "draft_bonus", "card_id": int(build["bonus"])}
		if copies > 0 and int(build["basic"]) != int(st["basic"]):
			var bd := CardDB.get_def(int(build["basic"]))
			return {"t": "draft_basic", "basic_type": String(bd["type"]), "basic_race": String(bd["race"])}
		return {"t": "draft_confirm"}
	# Look at every category's offer first (opening a category only shows its offer).
	for cat in Series.DRAFT_CATEGORIES:
		if int(st["left"].get(cat, 0)) > 0 and not st["offers"].has(cat):
			return {"t": "draft_category", "category": cat}
	if int(_planned.get("step", -1)) != int(st["step"]) or not _plan_valid(st):
		_planned = best_pick(st, s.draft_bonus_options(), copies)
		_planned["step"] = int(st["step"])
	if String(st["current"]) != String(_planned["category"]):
		return {"t": "draft_category", "category": String(_planned["category"])}
	return {"t": "draft_pick", "index": int(_planned["index"])}


## True while the kept plan still names the same card of an open offer (a brain kept for another
## series, or an offer that changed, makes a new plan).
func _plan_valid(st: Dictionary) -> bool:
	var cat := String(_planned.get("category", ""))
	var i := int(_planned.get("index", -1))
	return st["offers"].has(cat) and i >= 0 and i < st["offers"][cat].size() \
		and int(st["offers"][cat][i]) == int(_planned.get("id", -2)) and int(st["left"].get(cat, 0)) > 0


## The best card across every open offer of draft state `st`: {category, index, id, score}. Each
## candidate is scored as the deck it would make (the picks so far, the candidate, the best basic unit
## and bonus card for them, and stand-ins for the picks still to come).
func best_pick(st: Dictionary, bonus_opts: Array, copies: int) -> Dictionary:
	var best := {"category": String(st["current"]), "index": 0, "id": -1, "score": -INF}
	for cat in Series.DRAFT_CATEGORIES:
		if int(st["left"].get(cat, 0)) <= 0 or not st["offers"].has(cat):
			continue
		var fillers := _fillers(st["left"], cat)
		var offer: Array = st["offers"][cat]
		for i in offer.size():
			var cards: Array = st["picked"] + [int(offer[i])]
			var v := float(best_build(cards, bonus_opts, copies, int(st["basic"]), fillers)["score"]) + TIE * rng.randf()
			if v > float(best["score"]):
				best = {"category": cat, "index": i, "id": int(offer[i]), "score": v}
	return best


## Stand-ins for the draft picks still to come after one pick from `cat`:
## a typical Unit per Unit pick, a typical Spell / Trap / Power per other Main Deck pick.
func _fillers(left: Dictionary, cat: String) -> Array:
	var out := []
	for c in left:
		var n := int(left[c]) - (1 if String(c) == cat else 0)
		if String(c) == "extra":
			continue
		for i in maxi(0, n):
			out.append(w.filler_unit if String(c) == "unit" else w.filler_other)
	return out


## The best finished draft deck from the drafted `cards`: which bonus card (of `bonus_opts`, -1 when
## there is none) and which basic unit (`copies` copies; `current` is kept on a tie). Returns
## {basic, bonus, score}.
func best_build(cards: Array, bonus_opts: Array, copies: int, current: int, fillers: Array = []) -> Dictionary:
	var basics := basic_candidates(cards, current) if copies > 0 else [current]
	var bonuses: Array = bonus_opts if not bonus_opts.is_empty() else [-1]
	var best := {"basic": current, "bonus": int(bonuses[0]), "score": -INF}
	for bonus in bonuses:
		for b in basics:
			var deck := []
			for k in copies:
				deck.append(int(b))
			deck.append_array(cards)
			if int(bonus) != -1:
				deck.append(int(bonus))
			var v := decks.score(deck, [], {}, fillers)
			if v > float(best["score"]):
				best = {"basic": int(b), "bonus": int(bonus), "score": v}
	return best


## Basic units worth trying for `cards`: `current` first, then every Type x Race among the Races and
## Types the cards care about (Fusion materials, Race / Type payoffs), up to three of each.
func basic_candidates(cards: Array, current: int) -> Array:
	var races := {}
	var types := {}
	for id in cards:
		var p := decks.cards.profile(int(id))
		for r in p["wants_race"]:
			races[r] = float(races.get(r, 0.0)) + 1.0
		for t in p["wants_type"]:
			types[t] = float(types.get(t, 0.0)) + 1.0
		for req in p["fusion"]:
			if req.has("race"):
				races[req["race"]] = float(races.get(req["race"], 0.0)) + 2.0
			if req.has("type"):
				types[req["type"]] = float(types.get(req["type"], 0.0)) + 2.0
			if req.has("type_in"):
				for t2 in req["type_in"]:
					types[t2] = float(types.get(t2, 0.0)) + 1.0
		if p["unit"] and not p["basic"]:
			# Units that share a Race / Type with the basics feed the same Fusions and payoffs.
			races[p["race"]] = float(races.get(p["race"], 0.0)) + 0.5
			types[p["type"]] = float(types.get(p["type"], 0.0)) + 0.5
	var cur := CardDB.get_def(current) if current != -1 else {}
	var race_list := _top(races, 3, String(cur.get("race", "")))
	var type_list := _top(types, 3, String(cur.get("type", "")))
	var out := [current] if current != -1 else []
	for t in type_list:
		for r in race_list:
			var id := Series.basic_for(String(t), String(r))
			if id != -1 and not (id in out):
				out.append(id)
	if out.is_empty():
		out.append(Series.default_basic())
	return out


## The `n` keys of `tally` with the highest counts (in alphabetical order on ties), plus `always`.
static func _top(tally: Dictionary, n: int, always: String) -> Array:
	var keys := tally.keys().filter(func(k): return String(k) != "" and (String(k) in CardDB.RACES or String(k) in CardDB.ELEMENTS))
	keys.sort_custom(func(a, b): return float(tally[a]) > float(tally[b]) if float(tally[a]) != float(tally[b]) else String(a) < String(b))
	var out := keys.slice(0, n)
	if always != "" and not (always in out):
		out.push_front(always)
	return out


# ---------------------------------------------------------------- rewards

## Rewards v2 (design/quick-specs/rewards-v2-upgrades.md): the bot's next reward. It answers a pending
## offer with the option that scores best; otherwise it plans the points left: every affordable reward
## is scored as the deck it would make (a random offer by its expected best card), the best set of
## rewards that fits the points is chosen, and its first step is taken (the next call plans again).
func _reward_command(s: Series, r: Dictionary) -> Dictionary:
	var deck: Array = s.decks[me]
	var ups: Array = s.deck_upgrades[me]
	var opp := decks.opponent_profile(s.seen_cards[me])
	var kind := String(r.get("pending_kind", "draft" if r.get("pending", false) else ""))
	if kind == "draft":
		return {"t": "reward_add", "index": _best_offer_card(r["offer"], deck, ups, opp)}
	if kind == "upgrade":
		return {"t": "reward_upgrade_pick", "index": _best_upgrade_key(r["upgrade_offer"], int(r["upgrade_index"]), deck, ups, opp)}
	var options := reward_options(s, deck, ups, opp, int(r["left"]))
	var plan := best_plan(options, int(r["left"]))
	if plan.is_empty():
		return {"t": "reward_finish"}
	return plan[0]["cmd"]


## Index in `offer` (card ids) of the card that makes the best deck.
func _best_offer_card(offer: Array, deck: Array, ups: Array, opp: Dictionary) -> int:
	var best := 0
	var best_v := -INF
	for i in offer.size():
		var v := decks.score(deck + [int(offer[i])], ups + [[]], opp) + TIE * rng.randf()
		if v > best_v:
			best_v = v
			best = i
	return best


## Index in `offer` (upgrade keys or {key, ...}) of the upgrade that makes copy `ti` best.
func _best_upgrade_key(offer: Array, ti: int, deck: Array, ups: Array, opp: Dictionary) -> int:
	var best := 0
	var best_v := -INF
	for i in offer.size():
		var key := String(offer[i]["key"]) if offer[i] is Dictionary else String(offer[i])
		var u2 := ups.duplicate(true)
		if ti >= 0 and ti < u2.size():
			u2[ti] = u2[ti] + [key]
		var v := decks.score(deck, u2, opp) + TIE * rng.randf()
		if v > best_v:
			best_v = v
			best = i
	return best


## Every affordable reward with `left` points, scored: [{cmd, cost, gain, target}] where gain is the
## deck score it adds (expected, for a random offer) and target the deck copy it uses (-1: none).
## Only the `plan_top` best of each kind are kept.
func reward_options(s: Series, deck: Array, ups: Array, opp: Dictionary, left: int) -> Array:
	var costs: Dictionary = s.reward_costs()
	var base := decks.score(deck, ups, opp)
	var by_kind := {}
	var main_size := deck.filter(func(id): return not decks.cards.profile(int(id))["extra"]).size()
	# Card gains for Add a card and Draft a card (every offerable card once).
	var gains := {}
	if left >= int(costs["add"]) or left >= int(costs["draft"]):
		for id in CardOffers.choose_pool():
			gains[int(id)] = decks.score(deck + [int(id)], ups + [[]], opp) - base
	if left >= int(costs["add"]):
		for id in gains:
			_keep(by_kind, "reward_choose", {"cmd": {"t": "reward_choose", "card_id": int(id)}, "cost": int(costs["add"]), "gain": float(gains[id]), "target": -1})
	if left >= int(costs["draft"]):
		var n := int(s.cfg.get("reward_add_offer_count", 3))
		for cat in Series.REWARD_TYPES:
			var pool := CardOffers.pool(cat)
			if pool.is_empty():
				continue
			var e := 0.0
			if cat == "extra":
				var groups := []
				var pools := CardOffers.extra_pools()
				for k in Series.EXTRA_CATEGORIES:
					groups.append(pools[k].map(func(id): return float(gains.get(int(id), 0.0))))
				e = V3DeckScore.expected_best_groups(groups)
			else:
				e = V3DeckScore.expected_best(pool.map(func(id): return float(gains.get(int(id), 0.0))), n)
			_keep(by_kind, "reward_type", {"cmd": {"t": "reward_type", "category": cat}, "cost": int(costs["draft"]), "gain": e, "target": -1})
	# Per copy: Duplicate, Upgrade, Remove (one copy of each card id and upgrade set).
	var seen := {}
	for i in deck.size():
		var have: Array = ups[i] if i < ups.size() else []
		var sig := "%d:%s" % [int(deck[i]), ",".join(have)]
		if seen.has(sig):
			continue
		seen[sig] = true
		if left >= int(costs["duplicate"]):
			var g := decks.score(deck + [int(deck[i])], ups + [have.duplicate()], opp) - base
			_keep(by_kind, "reward_duplicate", {"cmd": {"t": "reward_duplicate", "deck_index": i}, "cost": int(costs["duplicate"]), "gain": g, "target": i})
		var avail := CardUpgrades.available(int(deck[i]), have, s.is_campaign())
		if left >= int(costs["upgrade"]) and not avail.is_empty():
			var kg := []
			for key in avail:
				var u2 := ups.duplicate(true)
				u2[i] = have + [key]
				kg.append(decks.score(deck, u2, opp) - base)
			var eu := V3DeckScore.expected_best(kg, CardUpgrades.offer_count())
			_keep(by_kind, "reward_upgrade", {"cmd": {"t": "reward_upgrade", "deck_index": i}, "cost": int(costs["upgrade"]), "gain": eu, "target": i})
		var extra := bool(decks.cards.profile(int(deck[i]))["extra"])
		if left >= int(costs["remove"]) and deck.size() > 1 and (extra or main_size > w.min_main):
			var d2 := deck.duplicate()
			var u3 := ups.duplicate(true)
			d2.remove_at(i)
			if i < u3.size():
				u3.remove_at(i)
			_keep(by_kind, "reward_remove", {"cmd": {"t": "reward_remove", "deck_index": i}, "cost": int(costs["remove"]), "gain": decks.score(d2, u3, opp) - base, "target": i})
	# Basic units: change them all, or add one more.
	var basic := Series.deck_basic(deck)
	if basic != -1:
		if left >= int(costs["basic"]):
			for d in Series.basic_options():
				var to := int(d["id"])
				if deck.all(func(id): return int(id) == to or not decks.cards.profile(int(id))["basic"]):
					continue
				var d3 := deck.map(func(id): return to if decks.cards.profile(int(id))["basic"] else int(id))
				_keep(by_kind, "reward_basic", {"cmd": {"t": "reward_basic", "to_type": String(d["type"]), "to_race": String(d["race"])},
					"cost": int(costs["basic"]), "gain": decks.score(d3, ups, opp) - base, "target": -2})
		if left >= int(costs["extra_basic"]):
			_keep(by_kind, "reward_extra_basic", {"cmd": {"t": "reward_extra_basic"}, "cost": int(costs["extra_basic"]),
				"gain": decks.score(deck + [basic], ups + [[]], opp) - base, "target": -1})
	var out := []
	for k in PLAN_ORDER:
		out.append_array(by_kind.get(k, []))
	return out


## Keeps option `o` among the `plan_top` best of its kind (only options that improve the deck).
func _keep(by_kind: Dictionary, kind: String, o: Dictionary) -> void:
	if float(o["gain"]) <= 0.0:
		return
	o["gain"] = float(o["gain"]) + TIE * rng.randf()
	var arr: Array = by_kind.get(kind, [])
	arr.append(o)
	arr.sort_custom(func(a, b): return float(a["gain"]) > float(b["gain"]))
	if arr.size() > w.plan_top:
		arr.resize(w.plan_top)
	by_kind[kind] = arr


## The set of `options` (reward_options) with the most total gain that fits `left` points, in the order
## to carry it out (PLAN_ORDER, then by gain). Each option is used once, except a Draft a card type,
## which may repeat (each repeat worth `draft_repeat` of the last); two options never use the same copy,
## and only one Change basic units is taken. [] when nothing improves the deck.
func best_plan(options: Array, left: int) -> Array:
	var best := {"gain": 0.0, "plan": []}
	_plan_search(options, 0, left, [], 0.0, {}, {}, best)
	var plan: Array = best["plan"]
	plan.sort_custom(func(a, b):
		var ra := PLAN_ORDER.find(String(a["cmd"]["t"]))
		var rb := PLAN_ORDER.find(String(b["cmd"]["t"]))
		return ra < rb if ra != rb else float(a["gain"]) > float(b["gain"]))
	return plan


func _plan_search(options: Array, from: int, left: int, plan: Array, gain: float, used: Dictionary,
		repeats: Dictionary, best: Dictionary) -> void:
	if gain > float(best["gain"]):
		best["gain"] = gain
		best["plan"] = plan.duplicate()
	for i in range(from, options.size()):
		var o: Dictionary = options[i]
		if int(o["cost"]) > left:
			continue
		var target := int(o["target"])
		if target != -1 and used.has(target):
			continue
		var t := String(o["cmd"]["t"])
		var g := float(o["gain"])
		# A Draft a card type may be taken again (a new offer); a free one never, or it would repeat forever.
		var again := i if t == "reward_type" and int(o["cost"]) > 0 else i + 1
		if t == "reward_type":
			var cat := String(o["cmd"]["category"])
			g *= pow(w.draft_repeat, float(repeats.get(cat, 0)))
			repeats[cat] = int(repeats.get(cat, 0)) + 1
		if target != -1:
			used[target] = true
		plan.append(o)
		_plan_search(options, again, left - int(o["cost"]), plan, gain + g, used, repeats, best)
		plan.pop_back()
		if target != -1:
			used.erase(target)
		if t == "reward_type":
			repeats[String(o["cmd"]["category"])] = int(repeats[String(o["cmd"]["category"])]) - 1


## Rewards v2: the deck index of the copy whose best available upgrade adds the most to the deck score
## (V3DeckScore.upgrade_value); -1 when no copy can gain an upgrade. Not used in play: reward_options weighs upgrades
## against every other reward. The frozen bot of the arena (tests/perf/bot_baseline_v2) names it.
static func upgrade_target(deck: Array, ups: Array) -> int:
	var score := V3DeckScore.new(V3Weights.new())
	var ev := score.evaluate(deck, ups)
	var mean_v := 0.0
	var n := 0
	for id in deck:
		var p := score.cards.profile(int(id))
		if not p["extra"]:
			mean_v += float(p["value"])
			n += 1
	mean_v /= maxf(1.0, float(n))
	var best := -1
	var best_v := -INF
	for i in deck.size():
		var have: Array = ups[i] if i < ups.size() else []
		for key in CardUpgrades.available(int(deck[i]), have):
			var v := score.upgrade_value(int(deck[i]), String(key), ev, mean_v)
			if v > best_v:
				best_v = v
				best = i
	return best
