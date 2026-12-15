extends RefCounted
## FROZEN COPY of BotPlanner as of 0.8.23 (bot v2, 14 Dec 2026), for the bot arena only: the baseline the
## smarter bot of the 14 Dec owner feedback is measured against. Never shipped (tests/ is not exported), never edited.
const V2Brain = preload("res://tests/perf/bot_baseline_v2/v2_bot_brain.gd")
const V2Worlds = preload("res://tests/perf/bot_baseline_v2/v2_bot_worlds.gd")
## Whole-turn planning for the bot (owner, 8 Dec 2026: "plan moves ahead ... assess what could happen on
## your opponent's turn ... what their traps could be ... I want this bot to be hard to beat").
##
## 1. Propose. A beam search over the bot's own turn on its belief copy (V2Brain.belief: only what its
##    seat may see): from the position now it tries every legal move (and moving on), resolves each with
##    its own choices, scores the result with V2Brain.evaluate and keeps the best few positions of each
##    phase, step after step, until the turn ends. So it finds plans of any length within the turn:
##    fetch a card from the Draw and play it, sacrifice then summon, buff then attack, attack in the best
##    order. The choices made inside each move (zones, targets, materials) are recorded with it.
## 2. Test. The best few complete plans are each played out in several possible worlds (V2Worlds: the
##    opponent's unseen cards filled from what it remembers of their deck, their face-down cards made
##    Spells and Traps that fire, its own Draw reshuffled). In each world the plan is replayed, the
##    opponent's whole next turn is played through the real rules by a quick stand-in brain (summons,
##    spells, effects, attacks, Trap responses), and the position at the start of the bot's next turn is
##    scored. A plan's value is its mean over the worlds, pulled towards its worst world (RISK), so it
##    plays around likely Traps and never walks into a likely lethal reply.
## 3. Execute. The bot plays the winning plan one move at a time (with the choices it recorded) while the
##    position stays the one it predicted; anything unexpected (a Trap, a random effect, a draw) makes it
##    plan again from the new position.
##
## Budgets are counted in copies of the match (not time), so a seeded bot stays deterministic. They are
## static vars so the arena (and later a difficulty setting) can turn them down.

## Also test the one-move search's own line for the turn (see _greedy_plan).
static var GREEDY := true
## Positions kept per phase at each step of the beam search.
static var BEAM := 3
## Most top-level moves in one plan (moving on counts as a move).
static var MAX_STEPS := 12
## Complete plans tested in possible worlds.
static var PLANS := 4
## Possible worlds each plan is tested in.
static var WORLDS := 8
## Weight of the world test in a plan's value; the rest is its score from the beam search. The worlds
## catch Traps and strong replies the beam's battle forecast cannot see, but a handful of random
## replies is noisy, so they correct the plan's score rather than replace it.
static var BLEND := 0.5
## Cost of each move a plan makes (moving on is free): on a tie the bot does not make pointless moves
## (V2Brain.MARGIN's role in the one-move search).
static var MOVE_COST := 0.4
## Weight of a plan's worst world against its mean.
static var RISK := 0.1
## Copies the beam search may make for one plan.
static var PLAN_SIMS := 1500
## A plan made again later in the same turn (something unexpected happened) tests fewer plans in fewer
## worlds: most of the turn is already decided and the bot should not keep the player waiting.
static var REPLAN_PLANS := 3
static var REPLAN_WORLDS := 3
## Longest a plan may take (ms) before the bot settles for the best plan found so far (0 = no limit):
## the search stops proposing at TIME_CAP_MS * 0.5 and stops testing at TIME_CAP_MS. Normally the copy
## budgets end the search long before; this only catches rare positions with very expensive effects
## (it makes those few decisions depend on the computer's speed).
static var TIME_CAP_MS := 10000
## Most opponent decisions played in one reply (safety valve).
const REPLY_STEPS := 60
## Scores are clamped to this before averaging worlds (a loss is very bad, not infinitely bad).
const SCORE_CAP := 1000.0

## The brain this planner plans for (held weakly: the brain holds its planner).
var brain: V2Brain:
	get:
		return _brain_ref.get_ref() as V2Brain
var _brain_ref: WeakRef
## The opponent's quick stand-in in the worlds.
var shadow: V2Brain
## The plan being played: [{cmd, sig, choices}], and the next step to play.
var steps: Array = []
var next_step := 0
## Recorded choices of the move just played, answered in order when their prompts come.
var choice_queue: Array = []
## Explanation of the last plan (arena and debugging).
var last_debug := ""
## Debugging: print why a plan is dropped (keeps each step's readable position).
static var DEBUG_SIG := false
## Copies made by the plan being searched (each move's own search gets V2Brain's usual budget).
var used := 0
## The turn of the last plan: a second plan in it uses the REPLAN budgets.
var _plan_turn := ""
var _rng := RandomNumberGenerator.new()
## When the decision being thought about started (usec), for TIME_CAP_MS.
var _t0 := 0


func _init(b: V2Brain) -> void:
	_brain_ref = weakref(b)
	_rng.seed = b.rng.randi()
	shadow = V2Brain.new(1 - b.me, int(_rng.randi() & 0x7fffffff))
	shadow.fast = true


## The next move of the bot's turn in belief copy `bel` ({} never: next_phase at worst). `known`: the
## opponent's cards the bot knows of (card id -> copies).
func next_command(bel: MatchEngine, known: Dictionary) -> Dictionary:
	var sig := signature(bel, brain.me)
	if next_step < steps.size() and steps[next_step]["sig"] == sig:
		return _play_step()
	if DEBUG_SIG and next_step < steps.size():
		var a: Array = steps[next_step]["parts"]
		var b := signature_parts(bel, brain.me)
		for i in maxi(a.size(), b.size()):
			var x = a[i] if i < a.size() else null
			var y = b[i] if i < b.size() else null
			if str(x) != str(y):
				print("PLAN DROPPED: expected ", x, " got ", y)
	_plan(bel, known)
	if steps.is_empty():
		return {"t": "next_phase"}
	return _play_step()


## A recorded answer for the bot's pending prompt in `m` (the plan's choice for it), or {}.
func planned_choice(m: MatchEngine) -> Dictionary:
	if choice_queue.is_empty():
		return {}
	var pd: Dictionary = m.pending
	var rec: Dictionary = choice_queue.pop_front()
	if String(rec["kind"]) != String(pd["kind"]) or int(rec["n"]) != pd["options"].size():
		if DEBUG_SIG:
			print("CHOICE MISMATCH: planned ", rec, " got ", pd["kind"], " n=", pd["options"].size())
		choice_queue.clear()
		return {}
	return {"t": "choose", "id": pd["id"], "indices": rec["indices"].duplicate()}


## Forgets the plan (a new game, or the bot was told to stop).
func reset() -> void:
	steps = []
	next_step = 0
	choice_queue = []


func _play_step() -> Dictionary:
	var st: Dictionary = steps[next_step]
	next_step += 1
	choice_queue = st["choices"].duplicate(true)
	if next_step > 1:
		last_debug = "step %d of %d of the plan" % [next_step, steps.size()]
	if DEBUG_SIG:
		print("STEP ", st["cmd"], " choices ", choice_queue)
	return st["cmd"].duplicate()


# ---------------------------------------------------------------- 1. propose

func _plan(bel: MatchEngine, known: Dictionary) -> void:
	reset()
	used = 0
	var t0 := Time.get_ticks_usec()
	_t0 = t0
	var me := brain.me
	var root := {"sim": bel, "steps": [], "score": brain.evaluate(bel), "sig": signature(bel, me)}
	if DEBUG_SIG:
		root["parts"] = signature_parts(bel, me)
	var done := []
	var frontier := [root]
	for depth in MAX_STEPS:
		var kids := []
		for node in frontier:
			var moves: Array = brain.candidates(node["sim"])
			moves.append({"t": "next_phase"})
			for c in moves:
				if used > PLAN_SIMS or _late(t0, 0.5):
					break
				var kid := _expand(node, c)
				if kid.is_empty():
					continue
				var s: MatchEngine = kid["sim"]
				if s.winner != -1 or s.active != me:
					done.append(kid)
				elif s.pending.is_empty():
					kids.append(kid)
		if kids.is_empty() or used > PLAN_SIMS or _late(t0, 0.5):
			frontier = kids
			break
		frontier = _select(kids)
	# Plans still under way when the budget ran out: finish the turn by moving on.
	for node in frontier:
		var n: Dictionary = node
		for i in 4:
			if n.is_empty() or n["sim"].winner != -1 or n["sim"].active != me:
				break
			n = _expand(n, {"t": "next_phase"})
		if not n.is_empty():
			done.append(n)
	# The one-move search's own line for the rest of the turn (L27, tuned in the arena) is always a
	# candidate: the plans are then never worse than its choice, and better where the worlds show it.
	var greedy := _greedy_plan(root, t0) if GREEDY else {}
	if not greedy.is_empty():
		done.append(greedy)
	if done.is_empty():
		return
	var again := _plan_turn == str(bel.turn)
	_plan_turn = str(bel.turn)
	var n_plans := REPLAN_PLANS if again else PLANS
	var n_worlds := REPLAN_WORLDS if again else WORLDS
	done.sort_custom(func(a, b): return a["score"] > b["score"])
	var plans := []
	var seen := {}
	if not greedy.is_empty():
		plans.append(greedy)
		seen[greedy["sig"]] = true
	for n in done:
		if seen.has(n["sig"]):
			continue
		seen[n["sig"]] = true
		plans.append(n)
		if plans.size() >= n_plans + (1 if not greedy.is_empty() else 0):
			break
	var t1 := Time.get_ticks_usec()
	# 2. test each plan in possible worlds (a won game needs no test).
	var best: Dictionary = plans[0]
	var best_v := -INF
	var pools := V2Worlds.background(known)
	var seeds := []
	for i in n_worlds:
		seeds.append(_rng.randi())
	var lines := []
	for p in plans:
		var v: float
		if p["sim"].winner == me:
			v = SCORE_CAP * 2.0
		elif _late(t0, 1.0):
			v = float(p["score"])         # out of time: its beam score alone
		else:
			v = lerpf(float(p["score"]), _test(bel, p["steps"], known, pools, seeds), BLEND)
		v -= MOVE_COST * float(p["steps"].filter(func(st): return st["cmd"]["t"] != "next_phase").size())
		lines.append("%.1f %s" % [v, ", ".join(p["steps"].map(func(s): return String(s["cmd"]["t"])))])
		if v > best_v:
			best_v = v
			best = p
	steps = best["steps"]
	next_step = 0
	last_debug = "plan of %d moves from %d plans (%d sims, propose %d ms, test %d ms): %s" % [steps.size(), plans.size(), used,
		(t1 - t0) / 1000, (Time.get_ticks_usec() - t1) / 1000, " | ".join(lines)]


## The rest of the turn as the one-move search (V2Brain.best_action) would play it from `root`, as a
## complete plan node, or {}.
func _greedy_plan(root: Dictionary, t0: int) -> Dictionary:
	var node := root
	for i in MAX_STEPS:
		var s: MatchEngine = node["sim"]
		if s.winner != -1 or s.active != brain.me or not s.pending.is_empty() or _late(t0, 0.75):
			break
		var cmd := brain.best_action(s)
		var kid := _expand(node, cmd)
		if kid.is_empty():
			kid = _expand(node, {"t": "next_phase"})
			if kid.is_empty():
				break
		node = kid
	var e: MatchEngine = node["sim"]
	if node == root or (e.winner == -1 and e.active == brain.me):
		return {}
	return node


## True once the plan started at `t0` (usec) has used `share` of TIME_CAP_MS.
static func _late(t0: int, share: float) -> bool:
	return TIME_CAP_MS > 0 and float(Time.get_ticks_usec() - t0) > float(TIME_CAP_MS) * 1000.0 * share


## The node after the bot plays `cmd` in `node`'s position (its own choices resolved and recorded), or
## {} when the move is refused.
func _expand(node: Dictionary, cmd: Dictionary) -> Dictionary:
	brain._sims = 0
	var s := brain._clone(node["sim"])
	if s.submit(brain.me, cmd) != "":
		used += 1
		return {}
	brain.recording = []
	brain.resolve(s, 1)
	var rec: Array = brain.recording
	brain.recording = null
	used += brain._sims
	var st := {"cmd": cmd, "sig": node["sig"], "choices": rec}
	if DEBUG_SIG:
		st["parts"] = node["parts"]
	var kid_steps: Array = node["steps"].duplicate()
	kid_steps.append(st)
	var kid := {"sim": s, "steps": kid_steps, "score": brain.evaluate(s) + brain.rng.randf_range(0.0, V2Brain.JITTER),
		"sig": signature(s, brain.me)}
	if DEBUG_SIG:
		kid["parts"] = signature_parts(s, brain.me)
	return kid


## The best BEAM positions of each phase among `kids` (distinct positions only).
func _select(kids: Array) -> Array:
	kids.sort_custom(func(a, b): return a["score"] > b["score"])
	var per_phase := {}
	var seen := {}
	var out := []
	for k in kids:
		if seen.has(k["sig"]):
			continue
		var ph := String(k["sim"].phase)
		if int(per_phase.get(ph, 0)) >= BEAM:
			continue
		seen[k["sig"]] = true
		per_phase[ph] = int(per_phase.get(ph, 0)) + 1
		out.append(k)
	return out


# ---------------------------------------------------------------- 2. test

## A plan's value over the possible worlds (see the class notes).
func _test(bel: MatchEngine, plan: Array, known: Dictionary, pools: Dictionary, seeds: Array) -> float:
	var total := 0.0
	var worst := INF
	var played := 0
	var wr := RandomNumberGenerator.new()
	for sd in seeds:
		if played > 0 and _late(_t0, 1.0):
			break
		played += 1
		wr.seed = sd
		# The same world and the same stand-in randomness for every plan, so plans differ only by
		# what they do (common random numbers).
		shadow.rng.seed = int(sd) ^ 0x5bd1e995
		var w := V2Worlds.sample(bel, brain.me, known, wr, pools)
		var v := clampf(_play_out(w, plan), -SCORE_CAP, SCORE_CAP)
		total += v
		worst = minf(worst, v)
	var mean := total / float(played)
	return lerpf(mean, worst, RISK)


## Plays `plan` in world `w`, then the opponent's whole reply, and scores the position the bot's next
## turn starts from.
func _play_out(w: MatchEngine, plan: Array) -> float:
	var me := brain.me
	for st in plan:
		if w.winner != -1 or w.active != me:
			break
		if w.submit(me, st["cmd"]) != "":
			continue                   # e.g. the attacker fell to a Trap: the rest of the plan goes on
		_resolve(w, st["choices"].duplicate(true))
	finish_turn(w, me)
	reply(w)
	return brain.evaluate(w)


## Moves on until seat `p`'s turn ends (or the game does).
func finish_turn(w: MatchEngine, p: int) -> void:
	for i in 6:
		if w.winner != -1 or w.active != p:
			return
		_resolve(w, [])
		if w.submit(p, {"t": "next_phase"}) != "":
			return
		_resolve(w, [])


## Plays the opponent's turn in world `w` with the stand-in brain, until the bot's turn begins.
func reply(w: MatchEngine) -> void:
	var q := 1 - brain.me
	for i in REPLY_STEPS:
		if w.winner != -1 or w.active != q or (_t0 > 0 and _late(_t0, 1.05)):
			break
		_resolve(w, [])
		if w.winner != -1 or w.active != q:
			break
		var cmd := shadow.quick_action(w)
		if w.submit(q, cmd) != "" and w.submit(q, {"t": "next_phase"}) != "":
			break
	_resolve(w, [])


## Answers every pending prompt in world `w`: the bot's from `queue` (its recorded choices) while they
## fit, else by its quick rules; Trap responses (both seats) by trying each answer once.
func _resolve(w: MatchEngine, queue: Array) -> void:
	for i in V2Brain.MAX_RESOLVE_STEPS:
		if w.winner != -1 or w.pending.is_empty():
			return
		var pd: Dictionary = w.pending
		var who := int(pd["player"])
		var cmd := {}
		if who == brain.me:
			if not queue.is_empty():
				var rec: Dictionary = queue.pop_front()
				if String(rec["kind"]) == String(pd["kind"]) and int(rec["n"]) == pd["options"].size():
					cmd = {"t": "choose", "id": pd["id"], "indices": rec["indices"].duplicate()}
				else:
					queue.clear()
			if cmd.is_empty():
				cmd = brain.choose(w, 1 if pd["kind"] == "trap_response" else 2)
		else:
			cmd = shadow.choose(w, 1 if pd["kind"] == "trap_response" else 2)
		if w.submit(who, cmd) != "":
			if pd["cancellable"] and w.submit(who, {"t": "cancel", "id": pd["id"]}) == "":
				continue
			var k: int = clampi(int(pd["min"]), 1, maxi(1, pd["options"].size()))
			if w.submit(who, {"t": "choose", "id": pd["id"], "indices": range(k)}) != "":
				return


# ---------------------------------------------------------------- deep answers to prompts

## The bot's answer to a Trap response prompt in belief copy `bel` during the opponent's turn: each
## answer is tried in the possible worlds, the rest of the opponent's turn is played out, and the answer
## leaving the best position (mean pulled towards the worst world) is taken. {} when it cannot judge.
func trap_answer(bel: MatchEngine, known: Dictionary) -> Dictionary:
	var pd: Dictionary = bel.pending
	var n: int = pd["options"].size()
	if n <= 1:
		return {}
	var pools := V2Worlds.background(known)
	var seeds := []
	for i in maxi(2, WORLDS / 2):
		seeds.append(_rng.randi())
	var best_i := -1
	var best_v := -INF
	var wr := RandomNumberGenerator.new()
	var t0 := Time.get_ticks_usec()
	_t0 = t0
	for i in n:
		if int(pd["options"][i]["v"]) == EffectEngine.TRAP_V_PASS_TURN:
			continue
		if best_i != -1 and _late(t0, 1.0):
			break
		var total := 0.0
		var worst := INF
		for sd in seeds:
			wr.seed = sd
			var w := V2Worlds.sample(bel, brain.me, known, wr, pools)
			var v := -SCORE_CAP
			if w.submit(brain.me, {"t": "choose", "id": pd["id"], "indices": [i]}) == "":
				_resolve(w, [])
				reply(w)
				v = clampf(brain.evaluate(w), -SCORE_CAP, SCORE_CAP)
			total += v
			worst = minf(worst, v)
		var val := lerpf(total / float(seeds.size()), worst, RISK)
		if val > best_v:
			best_v = val
			best_i = i
	if best_i == -1:
		return {}
	return {"t": "choose", "id": pd["id"], "indices": [best_i]}


# ---------------------------------------------------------------- positions

## A fingerprint of what seat `me` can see of `m` (two copies of the same position match even when
## hidden cards or the order of its own Draw differ).
static func signature(m: MatchEngine, me: int) -> int:
	return hash(str(signature_parts(m, me)))


## The parts signature() hashes (readable, for debugging a plan that is dropped).
static func signature_parts(m: MatchEngine, me: int) -> Array:
	var parts := [m.turn, m.phase, m.active, m.winner, not m.pending.is_empty()]
	for p in 2:
		var pl: Dictionary = m.players[p]
		parts.append([pl["hp"], pl["ap"], pl["hand"].size(), pl["draw"].size(), pl["spent"].size(), pl["exhaust"].size()])
	var keys := m.cards.keys()
	keys.sort()
	for uid in keys:
		var inst: Dictionary = m.cards[uid]
		var z := String(inst["zone"])
		if z == "draw":
			continue
		if inst.get("hidden", false):
			parts.append([uid, z])
			continue
		parts.append([uid, z, inst["slot"], inst["ctl"], inst["id"], inst.get("stance", ""), inst["face_up"], inst["st"], inst["runes"], inst["mods"].size()])
	return parts
