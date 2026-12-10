class_name BotBrain
extends RefCounted
## Heuristic opponent (no machine learning), reworked for L27 (owner feedback 2026-11-05: "smarter
## logic around positioning, stance, attack targets ... play better").
##
## How it decides. For every legal move it plays the move on a private copy of the match, lets the
## effects resolve (its own choices inside the effect are picked the same way, one level deeper)
## and scores the result with evaluate(). In the Setup and Recovery Phases the best few moves are
## also tried with the best follow-up move, so two-step plans (sacrifice then summon, buff then
## flip, summon a guard then a back-row unit) are found. It makes the best move while that beats
## moving on to the next phase by MARGIN.
##
## evaluate() looks past the move with BotForecast: the rest of the bot's own Battle Phase, the
## opponent's best reply on its next turn (it may change stance, and is expected to summon one
## more unit), then the bot's follow-up. On the board left after those battles it scores HP on a
## danger curve (hp_value: the last HP matter most, and a forecast kill is worth LETHAL_FORECAST),
## units (presence, ATK, DEF, statuses, Runes, effects), Powers, set cards, and AP and Hand
## cards while they can still be used this turn (nothing in the Recovery Phase: unspent AP and
## cards discarded at end of turn are wasted). So it takes lethal, attacks the protector before the
## unit behind it, avoids losing trades, keeps guards in Defense, puts fragile or valuable units
## behind a front unit, and grows its ATK on the Field.
##
## Bot v2 (owner, 8 Dec 2026: "plan moves ahead ... give it knowledge of opponent's cards it's seen ...
## what their traps could be ... I want this bot to be hard to beat"): on its own turn the moves come
## from BotPlanner (a whole-turn plan tested against the opponent's likely reply in possible worlds,
## BotWorlds); Trap responses during the opponent's turn are tested the same way. It remembers the
## opponent's cards it has seen (MatchEngine.seen, and Series.seen_cards across a series via `memory`).
## The search above (best_action) is still the quick mode (`fast`, the opponent's stand-in in the
## worlds) and the fallback when `deep` is off.
##
## Fairness (the bot must never cheat): it thinks on belief(), a copy of the match holding only
## what its own seat may see (MatchView.can_see). Every card hidden from it (the opponent's Hand,
## Draw, Spent, Exhaust, Extra Deck and face-down cards) becomes an effectless placeholder; its own
## Draw is reshuffled (it knows the contents, not the order); the copy's random number generator is
## reseeded from the bot's own, so random effects are not foreseen; and the opponent's Trap prompts
## are off, so the opponent's set cards never act in its look-ahead. Deterministic for a seed.

## Score a move must beat moving on by before the bot makes it.
static var MARGIN := 0.5
## Random jitter added to each score (variety between games; deterministic for a seed).
static var JITTER := 0.3
## Weights of the position score (see evaluate()). Static vars, not consts, so the bot arena can
## try other values (tune()); the game always runs with these defaults.
static var W_HP := 1.0
static var DANGER := 18.0
static var DANGER_SCALE := 14.0
static var LETHAL_FORECAST := 120.0
static var W_POWER := 6.0
static var W_SET := 3.0
static var W_HAND := 0.4
static var W_HAND_OPP := 0.5
static var W_RETAIN := 1.5
static var W_AP := 0.8
## A back-row unit with no unit in front of it (it is as exposed as a front unit and blocks a
## protected zone).
static var W_BACK_EXPOSED := 0.6
## Extra value of each of the bot's own set cards per AP of its cost (it knows them; a dearer
## Trap or Spell is usually a stronger one).
static var W_SET_COST := 0.0
## Weight of the bot's follow-up turn in the forecast (it is further away and less certain).
static var FOLLOW_W := 0.35
## Two-step look-ahead: how many of the best first moves get a follow-up search.
static var TWO_STEP := 5
## Campaign enemies (owner, 9 Dec 2026, batch 4: "if a deck's main card is Underworld King it should prioritise
## bringing that card out"): the card id of the deck's main card (-1: none), worth W_STAR more on the bot's Field
## than its usual value, and W_STAR_HAND in its Hand while that can still be played this turn (so it is not spent as
## a material or discarded). Summoning it, from the Hand or the Extra Deck, searching for it and keeping it alive
## all score higher.
var star_card: int = -1
static var W_STAR := 12.0
static var W_STAR_HAND := 3.0
## Cap on look-ahead copies per decision (keeps every decision fast).
const MAX_SIMS := 260
## Hard brake: past this many copies in one decision every further choice uses the quick rules
## (_cheap_index), so no decision can run long (one took 2.8 s in the arena before this).
const HARD_SIMS := 600
const MAX_OPTIONS := 12
const MAX_RESOLVE_STEPS := 40
const MAX_COMBOS := 20
## Id of the effectless card that stands in for every hidden card in belief().
const PLACEHOLDER_ID := 1

## Seat this brain plays.
var me: int = 1
## Random source.
var rng := RandomNumberGenerator.new()
## Explanation of the last best_action decision (move, margin, stance score breakdown).
var last_debug := ""
## Look-ahead copies made by the current decision.
var _sims := 0
## Deck choice, draft, rewards and first player (outside a game).
var drafter: BotDrafter
## Whole-turn planning and deep Trap answers (bot v2). Off: the one-move search of best_action.
var deep := DEEP
## Default of `deep` for new brains (the arena can compare both).
static var DEEP := true
## Quick mode for the opponent's stand-in in the planner's worlds: one move deep, cheap choices.
var fast := false
## The opponent's cards remembered from earlier games of the series (Series.seen_cards[me]): card id
## -> copies. Set by BotPlayer before each decision.
var memory: Dictionary = {}
## While an Array, resolve() records the bot's own answers into it (BotPlanner keeps them with a move).
var recording = null
## The planner (made on first use).
var planner: BotPlanner


func _init(seat: int = 1, seed_value: int = -1) -> void:
	me = seat
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## Overrides tuning weights by name, e.g. {"FOLLOW_W": 0.5, "VIRTUAL_ATK": 10} (bot arena
## experiments only). Returns the names it did not know.
static func tune(d: Dictionary) -> Array:
	var unknown := []
	for k in d:
		var v := float(d[k])
		match String(k):
			"MARGIN": MARGIN = v
			"JITTER": JITTER = v
			"W_HP": W_HP = v
			"DANGER": DANGER = v
			"DANGER_SCALE": DANGER_SCALE = v
			"LETHAL_FORECAST": LETHAL_FORECAST = v
			"W_POWER": W_POWER = v
			"W_SET": W_SET = v
			"W_HAND": W_HAND = v
			"W_HAND_OPP": W_HAND_OPP = v
			"W_RETAIN": W_RETAIN = v
			"W_AP": W_AP = v
			"W_BACK_EXPOSED": W_BACK_EXPOSED = v
			"W_SET_COST": W_SET_COST = v
			"FOLLOW_W": FOLLOW_W = v
			"TWO_STEP": TWO_STEP = int(v)
			"W_STAR": W_STAR = v
			"W_STAR_HAND": W_STAR_HAND = v
			"HPW": BotForecast.HPW = v
			"EXPOSE_W": BotForecast.EXPOSE_W = v
			"ECONOMY": BotForecast.ECONOMY = v
			"MIN_GAIN": BotForecast.MIN_GAIN = v
			"VIRTUAL_ATK": BotForecast.VIRTUAL_ATK = int(v)
			"VIRTUAL_DEF": BotForecast.VIRTUAL_DEF = int(v)
			"VIRTUAL_WORTH": BotForecast.VIRTUAL_WORTH = v
			"VIRTUAL_COUNT": BotForecast.VIRTUAL_COUNT = int(v)
			"W_UNIT": BotForecast.W_UNIT = v
			"W_ATK": BotForecast.W_ATK = v
			"W_DEF": BotForecast.W_DEF = v
			"W_STATUS": BotForecast.W_STATUS = v
			"W_EFFECT": BotForecast.W_EFFECT = v
			"DEEP": DEEP = v != 0.0
			"BEAM": BotPlanner.BEAM = int(v)
			"MAX_STEPS": BotPlanner.MAX_STEPS = int(v)
			"PLANS": BotPlanner.PLANS = int(v)
			"WORLDS": BotPlanner.WORLDS = int(v)
			"RISK": BotPlanner.RISK = v
			"BLEND": BotPlanner.BLEND = v
			"TIME_CAP_MS": BotPlanner.TIME_CAP_MS = int(v)
			"MOVE_COST": BotPlanner.MOVE_COST = v
			"GREEDY": BotPlanner.GREEDY = v != 0.0
			"PLAN_SIMS": BotPlanner.PLAN_SIMS = int(v)
			_: unknown.append(k)
	return unknown


## The command the bot wants to send now in match `m`, or {} when it has nothing to do (not its
## turn, or the human is deciding). `m` is never changed.
func decide(m: MatchEngine) -> Dictionary:
	if m.winner != -1:
		return {}
	_sims = 0
	if not m.pending.is_empty():
		if int(m.pending["player"]) != me:
			return {}
		var b := belief(m)
		if deep:
			var pl := _planner()
			if b.active == me:
				var planned := pl.planned_choice(b)
				if not planned.is_empty():
					return planned
			else:
				pl.choice_queue.clear()
			if String(b.pending["kind"]) == "trap_response" and b.active != me:
				var ans := pl.trap_answer(b, known_cards(m))
				if not ans.is_empty():
					return ans
		return choose(b, 0)
	if m.active != me or not m.stack.is_empty():
		return {}
	var tess_move := domain_transform_command(m)
	if not tess_move.is_empty():
		return tess_move
	var star_move := star_command(m)
	if not star_move.is_empty():
		return star_move
	if deep:
		var cmd := _planner().next_command(belief(m), known_cards(m))
		last_debug = "%s :: %s" % [cmd.get("t", "?"), planner.last_debug]
		return cmd
	return best_action(belief(m))


## The opponent's cards the bot knows of in match `m`: card id -> copies, from earlier games of the
## series (memory) and this game (MatchEngine.seen_ever: every card of theirs it has seen).
func known_cards(m: MatchEngine) -> Dictionary:
	return Series.merged_seen(memory, m.seen_ever[me])


func _planner() -> BotPlanner:
	if planner == null:
		planner = BotPlanner.new(self)
	return planner


# ---------------------------------------------------------------- fair information

## A copy of `m` holding only what seat `me` may see (see the class notes). The bot plays its
## look-ahead on it.
func belief(m: MatchEngine) -> MatchEngine:
	var b := m.clone_for_sim()
	var q := 1 - me
	var known: Dictionary = m.seen[me]
	for uid in b.cards:
		if MatchView.can_see(m, uid, me):
			continue
		var inst: Dictionary = b.cards[uid]
		# A card of the opponent's it saw and can still place (e.g. destroyed into their Spent, or
		# returned to their Hand): it remembers what it is, as a player would. Anything else is a
		# stand-in marked hidden (BotWorlds fills it in its possible worlds).
		if known.has(uid):
			inst["id"] = int(known[uid])
		else:
			inst["id"] = PLACEHOLDER_ID
			inst["hidden"] = true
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
	b.rng.seed = rng.randi()
	b.shuffle_array(b.players[me]["draw"])
	b.players[q]["trap_prompts"] = EffectEngine.TRAP_PROMPT_OFF
	return b


func _clone(m: MatchEngine) -> MatchEngine:
	_sims += 1
	return m.clone_for_sim()


# ---------------------------------------------------------------- moves

## Best legal action in `m` (a belief copy, or any match: it is not changed), or next_phase when
## nothing improves the position enough.
func best_action(m: MatchEngine) -> Dictionary:
	_sims = 0
	var base := _phase_end_score(m)
	var best := {"t": "next_phase"}
	var best_s := base + MARGIN
	var best_sim: MatchEngine = null
	var scored := []
	for c in candidates(m):
		var sim := _clone(m)
		if sim.submit(me, c) != "":
			continue
		resolve(sim, 2 if fast else 1)
		var s := evaluate(sim) + rng.randf_range(0.0, JITTER)
		scored.append([s, c, sim])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	# Two-step plans in the Setup and Recovery Phases: the best first moves with their best follow-up.
	if m.phase != MatchEngine.PHASE_BATTLE and not fast:
		for i in mini(TWO_STEP, scored.size()):
			if _sims > MAX_SIMS:
				break
			var first: MatchEngine = scored[i][2]
			if first.winner != -1 or not first.pending.is_empty() or first.active != me or first.phase != m.phase:
				continue
			var follow := -INF
			for c2 in candidates(first):
				if _sims > MAX_SIMS:
					break
				var sim2 := _clone(first)
				if sim2.submit(me, c2) != "":
					continue
				resolve(sim2, 2)
				follow = maxf(follow, evaluate(sim2))
			if follow > scored[i][0]:
				scored[i][0] = lerpf(scored[i][0], follow, 0.85)
	for e in scored:
		if e[0] > best_s:
			best_s = e[0]
			best = e[1]
			best_sim = e[2]
	last_debug = _debug_text(best, best_sim, best_s - base)
	return best


## The quick stand-in's move in `m` (a full match it may read: a possible world), for the planner's
## replies: best_action in fast mode.
func quick_action(m: MatchEngine) -> Dictionary:
	return best_action(m)


## Score of moving on now: the position after next_phase from the Setup or Battle Phase (so the
## attacks the forecast expects are only credited once they are made), the position itself in the
## Recovery Phase (its end of turn). Moving on to the Recovery Phase does not spend AP or Hand
## cards, so they keep the value they have now (on turn 1 the Setup Phase leads straight to it).
func _phase_end_score(m: MatchEngine) -> float:
	if m.phase == MatchEngine.PHASE_MAIN2:
		return evaluate(m)
	var sim := _clone(m)
	if sim.submit(me, {"t": "next_phase"}) != "":
		return evaluate(m)
	resolve(sim, 2)
	if sim.winner != -1 or sim.active != me:
		return evaluate(sim)
	return evaluate(sim) - _resources(sim) + _resources(m)


## Debug string for the last decision of best_action: the move, its margin over moving on and,
## for stance moves and summons, the stance score breakdown of the unit (F11).
func _debug_text(cmd: Dictionary, sim: MatchEngine, margin: float) -> String:
	var s := "%s margin %+.2f (%d sims)" % [cmd.get("t", "?"), margin, _sims]
	if sim != null and cmd.has("uid") and (cmd["t"] in ["stance", "summon", "arcane", "spirit"]):
		var u: int = int(cmd["uid"])
		if sim.unit_on_field(u):
			s += " :: " + BotStance.compare_text(sim, u, me)
	return s


## Legal actions of the bot right now, as commands (next_phase excluded).
func candidates(m: MatchEngine) -> Array:
	var out := []
	for a in MatchView.actions_for(m, me):
		# Arcane Tribute is the Extra Deck Arcane summon started from its material: already covered.
		# The plate's Sacrifice Unit button (J11) is the per-unit "sacrifice" with a pick: covered too.
		if not a.get("ok", false) or a["t"] in ["next_phase", "arcane_tribute", "sacrifice_pick"]:
			continue
		# A unit whose stance was already changed this turn is not flipped back (no flip loops).
		if a["t"] == "stance" and int(m.cards[a["uid"]].get("stance_turn", -1)) == m.turn:
			continue
		var cmd := {"t": a["t"], "uid": a["uid"]}
		if a.has("idx"):
			cmd["idx"] = a["idx"]
		if a.has("stance"):
			cmd["stance"] = a["stance"]
		if a.has("mode"):
			cmd["mode"] = a["mode"]          # G07: Attack / Attack Direct
		out.append(cmd)
	return out


# ---------------------------------------------------------------- choices

## Answer to the bot's pending choice in `m`. depth 0 = the real decision; deeper levels are
## look-ahead. Any kind of prompt is answered (also kinds added after this was written): every
## option is tried on a copy and the best legal one is taken; if none can be tried, a legal
## default (the first options, or Cancel when nothing can be chosen).
func choose(m: MatchEngine, depth: int) -> Dictionary:
	var pd: Dictionary = m.pending
	var opts: Array = pd["options"]
	var n := opts.size()
	if n == 0:
		if pd.get("cancellable", false):
			return {"t": "cancel", "id": pd["id"]}
		return {"t": "choose", "id": pd["id"], "indices": []}
	# L23 (owner, 2026-11-05): the bot always transforms: the Transform prompt's Transform answer, or any
	# option labelled "Transform..." should the prompt change shape.
	for i in n:
		var label := String(opts[i].get("label", ""))
		if (String(pd["kind"]) == "transform" and label == MatchEngine.TRANSFORM_YES) or label.strip_edges().to_lower().begins_with("transform"):
			return {"t": "choose", "id": pd["id"], "indices": [i]}
	# 2026-12-09 batch 4: which version a Domain Tesseract base becomes (MatchEngine._op_transform).
	if pd.get("transform_versions", false):
		return {"t": "choose", "id": pd["id"], "indices": [domain_version_index(m, opts)]}
	# D13 (owner feedback 2026-12-07c): Man's Best Friend's Yes/No (EffectEngine.ask_guards). The bot uses it whenever
	# the Eternal can save its Warrior, and keeps the dog when the Eternal would fail (Curse, no Buffs).
	if pd.has("guard"):
		var v: int = int(pd.get("victim", -1))
		var helps: bool = m.cards.has(v) and not m.has_flag(v, "no_buffs") and m.status_count(v, "curse") == 0
		var want: int = EffectEngine.GUARD_YES if helps else EffectEngine.GUARD_NO
		for i in n:
			if int(opts[i]["v"]) == want:
				return {"t": "choose", "id": pd["id"], "indices": [i]}
	if pd.get("declare_name", false):
		return {"t": "choose", "id": pd["id"], "indices": [_likely_name(m, opts)]}
	if int(pd["max"]) > 1:
		return {"t": "choose", "id": pd["id"], "indices": _multi_pick(m, depth)}
	if n == 1 or depth >= 2 or _sims > HARD_SIMS:
		return {"t": "choose", "id": pd["id"], "indices": [_cheap_index(m, pd)]}
	var best_i := -1
	var best_s := -INF
	for i in mini(n, MAX_OPTIONS):
		# D13: the bot never stops responding for the rest of a turn; Skip covers one window.
		if pd["kind"] == "trap_response" and int(opts[i]["v"]) == EffectEngine.TRAP_V_PASS_TURN:
			continue
		var sim := _clone(m)
		if sim.submit(me, {"t": "choose", "id": pd["id"], "indices": [i]}) != "":
			continue
		resolve(sim, depth + 1)
		var s := evaluate(sim) + rng.randf_range(0.0, JITTER * 0.5)
		if s > best_s:
			best_s = s
			best_i = i
	if best_i == -1:
		return {"t": "choose", "id": pd["id"], "indices": [_first_legal(pd)]}
	return {"t": "choose", "id": pd["id"], "indices": [best_i]}


## Deep in a look-ahead (no more copies): a quick rule instead of trying every option.
## Unit zone: behind one of its own front units, else in front of one of its back units, else
## the front row. Attack target: the best battle preview. Otherwise the first legal option.
func _cheap_index(m: MatchEngine, pd: Dictionary) -> int:
	var opts: Array = pd["options"]
	if opts.size() <= 1:
		return 0
	if pd["kind"] == "slot" and String(opts[0].get("zone", "")) == "unit":
		var units: Array = m.players[me]["units"]
		var best := 0
		var best_v := -1
		for i in opts.size():
			var s: int = int(opts[i]["slot"])
			var v := 0
			if s >= 3 and units[s - 3] != -1:
				v = 3
			elif s < 3 and units[s + 3] != -1:
				v = 2
			elif s < 3:
				v = 1
			if v > best_v:
				best_v = v
				best = i
		return best
	# Owner, 10 Dec 2026: an effect or Extra Deck summon asks the stance; deep in a look-ahead the bot takes the
	# stance BotStance.summon_stance gives (the shallow levels try both answers, like a normal summon's two actions).
	if pd["kind"] == "stance":
		var want := BotStance.summon_stance(m, int(pd.get("placing", -1)), me)
		for i in opts.size():
			if SummonOps.STANCE_DEF_LABEL == String(opts[i].get("label", "")) and want == "def":
				return i
			if SummonOps.STANCE_ATK_LABEL == String(opts[i].get("label", "")) and want == "atk":
				return i
		return _first_legal(pd)
	if pd["kind"] == "attack_target":
		var a: int = int(pd.get("source", -1))
		var best2 := 0
		var best_v2 := -INF
		for i in opts.size():
			var pv: Dictionary = opts[i].get("preview", {})
			if pv.is_empty():
				continue
			var t: int = int(opts[i]["v"])
			var v2 := BotForecast.HPW * float(int(pv.get("dmg_opp", 0)) - int(pv.get("dmg_you", 0)))
			if pv.get("t_dies", false) and m.unit_on_field(t):
				v2 += BotForecast.worth(m, t)
			if pv.get("a_dies", false) and m.unit_on_field(a):
				v2 -= BotForecast.worth(m, a)
			if v2 > best_v2:
				best_v2 = v2
				best2 = i
		return best2
	return _first_legal(pd)


## An Auspicious Premonition (235): "Declare a card name, then draw a card". The draw order is hidden, so trying each
## name on a copy only measures a reshuffle; the bot declares the name it is most likely to draw: the one with the
## most copies in its Draw (its Spent too when the Draw is empty, as that is shuffled back in to draw).
func _likely_name(m: MatchEngine, opts: Array) -> int:
	var pool: Array = m.players[me]["draw"]
	if pool.is_empty():
		pool = m.players[me]["spent"]
	var counts := {}
	for u in pool:
		var nm := String(m.d(u)["name"])
		counts[nm] = int(counts.get(nm, 0)) + 1
	var best := 0
	for i in opts.size():
		if int(counts.get(String(opts[i]["label"]), 0)) > int(counts.get(String(opts[best]["label"]), 0)):
			best = i
	return best


## First option that is not "Skip for the rest of this turn" (D13).
func _first_legal(pd: Dictionary) -> int:
	for i in pd["options"].size():
		if not (pd["kind"] == "trap_response" and int(pd["options"][i]["v"]) == EffectEngine.TRAP_V_PASS_TURN):
			return i
	return 0


## Multi-select. Exact-total selections (Spirit materials) take a combination hitting the total.
## Otherwise, when there are few combinations of the minimum size, each is tried on a copy and
## the best is taken; with many, options are tried one at a time (as the only extra pick) and the
## best ones are taken until the minimum is met.
func _multi_pick(m: MatchEngine, depth: int) -> Array:
	var pd: Dictionary = m.pending
	var n: int = pd["options"].size()
	if pd.get("total_exact", false):
		var vals := []
		for o in pd["options"]:
			vals.append(int(o.get("value", 0)))
		return SummonOps.exact_subset(vals, int(pd["total_required"]))
	var need: int = clampi(int(pd["min"]), 1, n)
	var combos := _combinations(n, need, MAX_COMBOS + 1)
	if depth < 2 and combos.size() <= MAX_COMBOS and _sims < HARD_SIMS:
		var best: Array = []
		var best_s := -INF
		for cmb in combos:
			var sim := _clone(m)
			if sim.submit(me, {"t": "choose", "id": pd["id"], "indices": cmb}) != "":
				continue
			resolve(sim, depth + 1)
			var s := evaluate(sim) + rng.randf_range(0.0, JITTER * 0.5)
			if s > best_s:
				best_s = s
				best = cmb
		if not best.is_empty():
			return best
	# Many combinations (or deep in a look-ahead): rank options alone, keep the first legal set.
	var scored := []
	for i in n:
		scored.append([i, _option_rank(m, pd["options"][i])])
	scored.sort_custom(func(a, b): return a[1] > b[1])
	var picks := []
	for e in scored:
		picks.append(e[0])
		if picks.size() >= need:
			var sim2 := _clone(m)
			if sim2.submit(me, {"t": "choose", "id": pd["id"], "indices": picks.duplicate()}) == "":
				return picks
		if picks.size() >= int(pd["max"]):
			break
	return picks


## Cheap preference of one option of a multi-select: own cards it gives up are better cheap
## (materials, costs), the opponent's cards it hits are better valuable.
func _option_rank(m: MatchEngine, o: Dictionary) -> float:
	var u: int = int(o.get("uid", o.get("v", -1)))
	if not m.cards.has(u):
		return 0.0
	var v := float(m.current_cost(u)) if m.cards[u]["zone"] != "unit" else BotForecast.worth(m, u)
	return v if int(m.cards[u]["ctl"]) != me else -v


## Index combinations of size k out of n (at most `limit`).
static func _combinations(n: int, k: int, limit: int) -> Array:
	var out := []
	var idx := []
	for i in k:
		idx.append(i)
	if k > n:
		return out
	while out.size() < limit:
		out.append(idx.duplicate())
		var i := k - 1
		while i >= 0 and idx[i] == n - k + i:
			i -= 1
		if i < 0:
			break
		idx[i] += 1
		for j in range(i + 1, k):
			idx[j] = idx[j - 1] + 1
	return out


## Plays out pending choices in a look-ahead copy: the bot chooses for itself; the opponent takes
## the first options (its Traps are off in belief(), so it never responds).
func resolve(sim: MatchEngine, depth: int) -> void:
	for step in MAX_RESOLVE_STEPS:
		if sim.winner != -1 or sim.pending.is_empty():
			return
		var pd: Dictionary = sim.pending
		var who: int = int(pd["player"])
		var cmd: Dictionary
		if who == me:
			cmd = choose(sim, maxi(depth, 2) if _sims > MAX_SIMS else depth)
			if recording is Array and depth == 1 and cmd.get("t", "") == "choose":
				recording.append({"kind": String(pd["kind"]), "n": pd["options"].size(), "indices": cmd["indices"].duplicate()})
		else:
			var k: int = clampi(int(pd["min"]), 0, pd["options"].size())
			if pd["kind"] == "trap_response":
				k = 1
			cmd = {"t": "choose", "id": pd["id"], "indices": range(k)}
		if sim.submit(who, cmd) != "":
			if pd["cancellable"] and sim.submit(who, {"t": "cancel", "id": pd["id"]}) == "":
				continue
			var k2: int = clampi(int(pd["min"]), 1, maxi(1, pd["options"].size()))
			if sim.submit(who, {"t": "choose", "id": pd["id"], "indices": range(k2)}) != "":
				return


# ---------------------------------------------------------------- position score

## HP on a danger curve: every HP counts, the last ones count more, and none left is a loss.
static func hp_value(hp: float) -> float:
	if hp <= 0.0:
		return -LETHAL_FORECAST + hp
	return hp + DANGER * (1.0 - exp(-hp / DANGER_SCALE))


## Position score from the bot's point of view (higher is better for the bot). It looks past the
## position with BotForecast (see the class notes): the rest of the side to move's Battle Phase,
## the other side's reply, and the follow-up, then scores the board those battles leave.
##
## B6 (owner feedback 2026-10-20): an attack the bot could still make is credited through the
## forecast only, and best_action compares against the position after moving on, so the bot never
## prefers keeping an attack's potential to making it.
func evaluate(m: MatchEngine) -> float:
	if m.winner == me:
		return 100000.0
	if m.winner != -1:
		return -100000.0
	var q := 1 - me
	var s := BotForecast.snapshot(m)
	var mover := m.active
	var follow := 0.0
	if m.phase == MatchEngine.PHASE_BATTLE or (m.phase == MatchEngine.PHASE_MAIN1 and m.turn > 1):
		BotForecast.battle(s, mover, true, false, true)          # the rest of this Battle Phase
	s["active"] = 1 - mover                                        # Paralyse counts down at end of turn
	BotForecast.battle(s, 1 - mover, false, true, true)           # the other side's next turn
	s["active"] = mover
	var f := BotForecast.battle(s, mover, false, true, false)     # the mover's follow-up
	follow = float(f["value"]) if mover == me else -float(f["value"])
	var hp: Array = s["hp"]
	var v := W_HP * (hp_value(float(hp[me])) - hp_value(float(hp[q])))
	v += FOLLOW_W * clampf(follow, -60.0, 60.0)
	for r in s["units"]:
		if r["alive"]:
			v += float(r["worth"]) if int(r["p"]) == me else -float(r["worth"])
	for p in 2:
		var sign := 1.0 if p == me else -1.0
		# Placement as it stands now: a back-row unit with nothing in front of it is as exposed
		# as a front unit and wastes a protected zone.
		for u in m.field_units(p):
			if int(m.cards[u]["slot"]) >= 3 and not m.is_protected(u):
				v -= sign * W_BACK_EXPOSED
		v += sign * W_POWER * float(m.power_cards(p).size())
		v += sign * W_SET * float(m.backrow_cards(p).size())
	if W_SET_COST != 0.0:
		for u in m.backrow_cards(me):
			v += W_SET_COST * float(maxi(0, m.current_cost(u)))
	v += _resources(m)
	v += star_value(m)
	return v


## 2026-12-09 batch 4 (Domain Tesseract, 236-250): the order the bot prefers a base's versions in when more than one
## condition holds. Damage first (Fire, Lightning, Dark), then the one-sided locks and gains, then the locks that bind
## both players. A version is only ever offered while its condition holds, so this is a tie-break.
const DOMAIN_VERSION_RANK := [238, 240, 243, 237, 250, 239, 241, 242, 249, 247, 245, 246, 248]


## 2026-12-09 batch 4: the on-card Transform of one of the bot's Domain Tesseract bases whose version condition holds
## now (in its Setup or Recovery Phase), or {}. A version is free and only exists while it holds, so the bot always
## takes it as soon as it can.
func domain_transform_command(m: MatchEngine) -> Dictionary:
	if m.active != me or m.phase == MatchEngine.PHASE_BATTLE or not m.pending.is_empty():
		return {}
	for u in m.power_cards(me):
		var abs: Array = m.script_of(u).get("abilities", [])
		for i in abs.size():
			if abs[i].get("transform", false) and abs[i].get("cond", {}).has("domain_any"):
				var cmd := {"t": "ability", "uid": u, "idx": i}
				if m.validate(me, cmd) == "":
					return cmd
	return {}


## Index of the preferred version (DOMAIN_VERSION_RANK) among a Transform choice's options (each "v" a card id).
static func domain_version_index(_m: MatchEngine, opts: Array) -> int:
	var best := 0
	var best_r := 999
	for i in opts.size():
		var r := DOMAIN_VERSION_RANK.find(int(opts[i]["v"]))
		if r == -1:
			r = 998
		if r < best_r:
			best_r = r
			best = i
	return best


## Most units the bot sacrifices in one turn to afford its main card (star_command).
const STAR_MAX_SACRIFICES := 2


## The campaign rule (owner, 9 Dec 2026, batch 4: "prioritise bringing that card out"): in the bot's Setup or Recovery
## Phase, with its main card (star_card) in Hand and none on its Field, the move that brings it out: summon it when
## that is legal now; else, when only AP is short by at most STAR_MAX_SACRIFICES and the bot has that many units it may
## sacrifice (each gives 1 AP), sacrifice the least valuable one first. {} otherwise (the usual search decides). The
## summon's own choices (zone, stance) are then the usual search's. Uses only the bot's own Hand and Field.
func star_command(m: MatchEngine) -> Dictionary:
	if star_card < 0 or m.active != me or not m.pending.is_empty() or not (m.phase in [MatchEngine.PHASE_MAIN1, MatchEngine.PHASE_MAIN2]):
		return {}
	for u in m.field_units(me):
		if int(m.cards[u]["id"]) == star_card:
			return {}
	var star := -1
	for u in m.players[me]["hand"]:
		if int(m.cards[u]["id"]) == star_card and m.is_unit(u) and not m.is_extra(u):
			star = u
			break
	if star == -1:
		return {}
	for st in ["atk", "def"]:
		var cmd := {"t": "summon", "uid": star, "stance": st}
		if m.validate(me, cmd) == "":
			return cmd
	var short := m.current_cost(star) - int(m.players[me]["ap"])
	if short <= 0 or short > STAR_MAX_SACRIFICES:
		return {}
	var can := m.field_units(me).filter(func(u): return m.sacrifice_check(me, u) == "")
	if can.size() < short:
		return {}
	can.sort_custom(func(a, b): return BotForecast.worth(m, a) < BotForecast.worth(m, b))
	var cmd := {"t": "sacrifice", "uid": int(can[0])}
	return cmd if m.validate(me, cmd) == "" else {}


## The bonus for the deck's main card (star_card): W_STAR for each copy on the bot's Field, W_STAR_HAND for each in its
## Hand while that can still be played this turn.
func star_value(m: MatchEngine) -> float:
	if star_card < 0:
		return 0.0
	var v := 0.0
	for u in m.field_units(me):
		if int(m.cards[u]["id"]) == star_card:
			v += W_STAR
	if m.active == me and m.phase != MatchEngine.PHASE_MAIN2:
		for u in m.players[me]["hand"]:
			if int(m.cards[u]["id"]) == star_card:
				v += W_STAR_HAND
	return v


## Value of the bot's Hand and AP while they can still be used this turn (none in the Recovery
## Phase but for retained cards), and of the opponent's Hand size.
func _resources(m: MatchEngine) -> float:
	var v := -W_HAND_OPP * float(m.players[1 - me]["hand"].size())
	var live := m.active == me and m.phase != MatchEngine.PHASE_MAIN2
	for u in m.players[me]["hand"]:
		if m.status_count(u, "retain") > 0:
			v += W_RETAIN
		elif live:
			v += W_HAND
		elif m.active != me:
			v += W_HAND_OPP
	if live:
		v += W_AP * float(m.players[me]["ap"])
	return v


## True while the bot is attacking (its own Battle Phase). Kept for callers of the pre-L27 API.
func realized_only(m: MatchEngine) -> bool:
	return m.active == me and m.phase == MatchEngine.PHASE_BATTLE


## Value of one unit on the Field (BotForecast.worth). `realized` is kept for the pre-L27 API.
func unit_value(m: MatchEngine, u: int, _realized: bool = false) -> float:
	return BotForecast.worth(m, u)


# ---------------------------------------------------------------- series stages

## Command for a non-game series stage (deck choice, draft, rewards, first player), or {}: BotDrafter's.
func series_command(s: Series) -> Dictionary:
	if drafter == null:
		drafter = BotDrafter.new(me, rng)
	return drafter.series_command(s)


## The deck index a "upgrade a card" reward should take (BotDrafter.upgrade_target; kept for callers).
static func upgrade_target(deck: Array, ups: Array) -> int:
	return BotDrafter.upgrade_target(deck, ups)
