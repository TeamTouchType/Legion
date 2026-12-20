extends RefCounted
## FROZEN COPY of BotPlanner as of 0.8.27 (bot v3, 19 Dec 2026), for the arenas only: the baseline bot v4 is measured against.
## Never shipped (tests/ is not exported), never edited.
const V3Brain = preload("res://tests/perf/bot_baseline_v3/v3_bot_brain.gd")
const V3Worlds = preload("res://tests/perf/bot_baseline_v3/v3_bot_worlds.gd")
const V3Weights = preload("res://tests/perf/bot_baseline_v3/v3_bot_weights.gd")
## Whole-turn planning for the bot.
##
## 1. Propose. A beam search over the bot's own turn on its belief copy (V3Brain.belief: only what its
##    seat may see): from the position now it tries every legal move (and moving on), resolves each with
##    its own choices, scores the result with V3Brain.evaluate and keeps the best few positions of each
##    phase, step after step, until the turn ends. So it finds plans of any length within the turn:
##    fetch a card from the Draw and play it, sacrifice then summon, buff then attack, attack in the best
##    order. The choices made inside each move (zones, targets, materials) are recorded with it.
## 2. Test. The best few complete plans are each played out in several possible worlds (V3Worlds: the
##    opponent's unseen cards filled from what it remembers of their deck, their face-down cards made
##    Spells and Traps that fire, its own Draw reshuffled). In each world the plan is replayed, the
##    opponent's whole next turn is played through the real rules by a quick stand-in brain (summons,
##    spells, effects, attacks, Trap responses), and the position at the start of the bot's next turn is
##    scored. A plan's value is its mean over the worlds, pulled towards its worst world (`risk`), so it
##    plays around likely Traps and never walks into a likely lethal reply.
## 3. Execute. The bot plays the winning plan one move at a time (with the choices it recorded) while the
##    position stays the one it predicted; anything unexpected (a Trap, a random effect, a draw) makes it
##    plan again from the new position.
##
## Budgets (V3Weights) are counted in copies of the match, with a time limit on top (`time_cap_ms`): below it a seeded
## bot always plays alike.

## Most opponent decisions played in one reply (safety valve).
const REPLY_STEPS := 60
## The brain this planner plans for (held weakly: the brain holds its planner).
var brain: V3Brain:
	get:
		return _brain_ref.get_ref() as V3Brain
var _brain_ref: WeakRef
## The brain's weights.
var w: V3Weights
## The opponent's quick stand-in in the worlds.
var shadow: V3Brain
## The plan being played: [{cmd, sig, choices}], and the next step to play.
var steps: Array = []
var next_step := 0
## Recorded choices of the move just played, answered in order when their prompts come.
var choice_queue: Array = []
## Explanation of the last plan (arena and debugging).
var last_debug := ""
## Debugging: print why a plan is dropped (keeps each step's readable position).
var debug_sig := false
## Copies made by the plan being searched (each move's own search gets V3Brain's usual budget).
var used := 0
## The turn of the last plan: a second plan in it uses the replan budgets.
var _plan_turn := ""
var _rng := RandomNumberGenerator.new()
## When the decision being thought about started (usec), for `time_cap_ms`.
var _t0 := 0


func _init(b: V3Brain) -> void:
	_brain_ref = weakref(b)
	w = b.w
	_rng.seed = b.rng.randi()
	shadow = V3Brain.new(1 - b.me, int(_rng.randi() & 0x7fffffff), w)
	shadow.fast = true


## The next move of the bot's turn in belief copy `bel` ({} never: next_phase at worst). `known`: the
## opponent's cards the bot knows of (card id -> copies).
func next_command(bel: MatchEngine, known: Dictionary) -> Dictionary:
	var sig := signature(bel, brain.me)
	if next_step < steps.size() and steps[next_step]["sig"] == sig:
		return _play_step()
	if debug_sig and next_step < steps.size():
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
		if debug_sig:
			print("CHOICE MISMATCH: planned ", rec, " got ", pd["kind"], " n=", pd["options"].size())
		choice_queue.clear()
		return {}
	return {"t": "choose", "id": pd["id"], "indices": rec["indices"].duplicate()}


## The units the plan still means to attack with this turn (its attack steps not played yet).
func planned_attackers() -> Array:
	var out := []
	for i in range(next_step, steps.size()):
		var c: Dictionary = steps[i]["cmd"]
		if String(c.get("t", "")) == "attack":
			out.append(int(c["uid"]))
	return out


## The bot plays `cmd` (the stance guard's change, V3Brain.stance_guard) before the step it was about to play: that
## step is put back and now expects the position after `cmd`, so the plan goes on without planning again.
func defer_step(bel: MatchEngine, cmd: Dictionary) -> void:
	if next_step <= 0 or next_step > steps.size():
		return
	next_step -= 1
	choice_queue = []
	var sim := bel.clone_for_sim()
	if sim.submit(brain.me, cmd) != "":
		return
	# Every later step now meets the position with the change made: replay them on the copy for their new fingerprints.
	for i in range(next_step, steps.size()):
		if sim.winner != -1 or sim.active != brain.me or not sim.pending.is_empty():
			break
		steps[i]["sig"] = signature(sim, brain.me)
		if debug_sig:
			steps[i]["parts"] = signature_parts(sim, brain.me)
		if sim.submit(brain.me, steps[i]["cmd"]) != "":
			break
		_resolve(sim, steps[i]["choices"].duplicate(true))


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
	if debug_sig:
		print("STEP ", st["cmd"], " choices ", choice_queue)
	return st["cmd"].duplicate()


# ---------------------------------------------------------------- 1. propose

func _plan(bel: MatchEngine, known: Dictionary) -> void:
	reset()
	used = 0
	var t0 := Time.get_ticks_usec()
	_t0 = t0
	var me := brain.me
	var root := {"sim": bel, "steps": [], "score": brain.evaluate(bel), "sig": signature(bel, me), "debt": 0.0, "losing": false}
	if debug_sig:
		root["parts"] = signature_parts(bel, me)
	var done := []
	var frontier := [root]
	for depth in w.max_steps:
		var kids := []
		for node in frontier:
			var moves: Array = brain.candidates(node["sim"])
			moves.append({"t": "next_phase"})
			for c in moves:
				if used > w.plan_sims or _late(t0, 0.5):
					break
				var kid := _expand(node, c)
				if kid.is_empty():
					continue
				var s: MatchEngine = kid["sim"]
				if s.winner != -1 or s.active != me:
					done.append(kid)
				elif s.pending.is_empty():
					kids.append(kid)
		if kids.is_empty() or used > w.plan_sims or _late(t0, 0.5):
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
	# The one-move search's own line for the rest of the turn is always a
	# candidate: the plans are then never worse than its choice, and better where the worlds show it.
	var greedy := _greedy_plan(root, t0) if w.greedy else {}
	if not greedy.is_empty():
		done.append(greedy)
	if done.is_empty():
		return
	var again := _plan_turn == str(bel.turn)
	_plan_turn = str(bel.turn)
	var n_plans := w.replan_plans if again else w.plans
	var n_worlds := w.replan_worlds if again else w.worlds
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
	# The best plan without a losing trade is always tested too: a losing trade is measured against it.
	if plans.all(func(pn): return pn.get("losing", false)):
		for n in done:
			if not n.get("losing", false) and not seen.has(n["sig"]):
				plans.append(n)
				break
	var t1 := Time.get_ticks_usec()
	# 2. test each plan in possible worlds (a won game needs no test).
	var best: Dictionary = plans[0]
	var best_v := -INF
	var pools := V3Worlds.background(known, w)
	var seeds := []
	for i in n_worlds:
		seeds.append(_rng.randi())
	var lines := []
	var tested := 0
	var valued := []
	for p in plans:
		var v: float
		if p["sim"].winner == me:
			v = w.score_cap * 2.0
		elif _late(t0, 1.0) and tested > 0:
			# Out of time: the plans not tested yet are left out. Their beam score alone is on another scale than a
			# tested plan's blend (the worlds score the start of the bot's next turn), so the two cannot be compared.
			lines.append("untested %s" % ", ".join(p["steps"].map(func(s): return String(s["cmd"]["t"]))))
			continue
		else:
			v = lerpf(float(p["score"]), _test(bel, p["steps"], known, pools, seeds), w.blend)
			tested += 1
		v -= w.move_cost * float(p["steps"].filter(func(st): return st["cmd"]["t"] != "next_phase").size())
		lines.append("%.1f%s %s" % [v, " (losing trade)" if p.get("losing", false) else "", ", ".join(p["steps"].map(func(s): return String(s["cmd"]["t"])))])
		valued.append([v, p])
	# A losing trade wins only by beating the best tested plan without one by the trade margin.
	var free_v := -INF
	for e in valued:
		if not e[1].get("losing", false):
			free_v = maxf(free_v, float(e[0]))
	for e in valued:
		var v2 := float(e[0])
		if e[1].get("losing", false) and free_v > -INF and v2 <= free_v + w.trade_margin:
			continue
		if v2 > best_v:
			best_v = v2
			best = e[1]
	steps = best["steps"]
	next_step = 0
	last_debug = "plan of %d moves from %d plans (%d sims, propose %d ms, test %d ms): %s" % [steps.size(), plans.size(), used,
		(t1 - t0) / 1000, (Time.get_ticks_usec() - t1) / 1000, " | ".join(lines)]


## The rest of the turn as the one-move search (V3Brain.best_action) would play it from `root`, as a
## complete plan node, or {}.
func _greedy_plan(root: Dictionary, t0: int) -> Dictionary:
	var node := root
	for i in w.max_steps:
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


## True once the plan started at `t0` (usec) has used `share` of `time_cap_ms`.
func _late(t0: int, share: float) -> bool:
	return w.time_cap_ms > 0 and float(Time.get_ticks_usec() - t0) > float(w.time_cap_ms) * 1000.0 * share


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
	# A move that changed nothing it can see (an attack or effect it called off at the prompt) is no move: kept, a
	# plan could repeat it forever without its position changing.
	var sig_now := signature(s, brain.me)
	if sig_now == int(node["sig"]) and String(cmd.get("t", "")) != "next_phase":
		return {}
	var st := {"cmd": cmd, "sig": node["sig"], "choices": rec}
	if debug_sig:
		st["parts"] = node["parts"]
	var kid_steps: Array = node["steps"].duplicate()
	kid_steps.append(st)
	# The material the turn has given up and not got back yet (V3Brain.trade_debt). A plan
	# that ends its turn owing is a losing trade, chosen only when its look-ahead beats the best plan without one.
	var debt := brain.trade_debt(node["sim"], s, float(node.get("debt", 0.0)))
	var kid := {"sim": s, "steps": kid_steps, "score": brain.evaluate(s) + brain.rng.randf_range(0.0, w.jitter),
		"sig": sig_now, "debt": debt, "losing": brain.losing_trade(debt)}
	if debug_sig:
		kid["parts"] = signature_parts(s, brain.me)
	return kid


## The best `beam` positions of each phase among `kids` (distinct positions only).
func _select(kids: Array) -> Array:
	kids.sort_custom(func(a, b): return a["score"] > b["score"])
	var per_phase := {}
	var seen := {}
	var out := []
	for k in kids:
		if seen.has(k["sig"]):
			continue
		var ph := String(k["sim"].phase)
		if int(per_phase.get(ph, 0)) >= w.beam:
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
		var world := V3Worlds.sample(bel, brain.me, known, wr, w, pools)
		var v := clampf(_play_out(world, plan), -w.score_cap, w.score_cap)
		total += v
		worst = minf(worst, v)
	var mean := total / float(played)
	return lerpf(mean, worst, w.risk)


## Plays `plan` in world `world`, then the opponent's whole reply, and scores the position the bot's next
## turn starts from.
func _play_out(world: MatchEngine, plan: Array) -> float:
	var me := brain.me
	for st in plan:
		if world.winner != -1 or world.active != me:
			break
		if world.submit(me, st["cmd"]) != "":
			continue                   # e.g. the attacker fell to a Trap: the rest of the plan goes on
		_resolve(world, st["choices"].duplicate(true))
	finish_turn(world, me)
	reply(world)
	return brain.evaluate(world)


## Moves on until seat `p`'s turn ends (or the game does).
func finish_turn(world: MatchEngine, p: int) -> void:
	for i in 6:
		if world.winner != -1 or world.active != p:
			return
		_resolve(world, [])
		if world.submit(p, {"t": "next_phase"}) != "":
			return
		_resolve(world, [])


## Plays the opponent's turn in world `world` with the stand-in brain, until the bot's turn begins.
func reply(world: MatchEngine) -> void:
	var q := 1 - brain.me
	for i in REPLY_STEPS:
		if world.winner != -1 or world.active != q or (_t0 > 0 and _late(_t0, 1.05)):
			break
		_resolve(world, [])
		if world.winner != -1 or world.active != q:
			break
		var cmd := shadow.quick_action(world)
		if world.submit(q, cmd) != "" and world.submit(q, {"t": "next_phase"}) != "":
			break
	_resolve(world, [])


## Answers every pending prompt in world `world`: the bot's from `queue` (its recorded choices) while they
## fit, else by its quick rules; Trap responses (both seats) by trying each answer once.
func _resolve(world: MatchEngine, queue: Array) -> void:
	for i in V3Brain.MAX_RESOLVE_STEPS:
		if world.winner != -1 or world.pending.is_empty():
			return
		var pd: Dictionary = world.pending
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
				cmd = brain.choose(world, 1 if pd["kind"] == "trap_response" else 2)
		else:
			cmd = shadow.choose(world, 1 if pd["kind"] == "trap_response" else 2)
		if world.submit(who, cmd) != "":
			if not V3Brain.answer_simply(world, who):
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
	var pools := V3Worlds.background(known, w)
	var seeds := []
	for i in maxi(2, w.worlds / 2):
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
			var world := V3Worlds.sample(bel, brain.me, known, wr, w, pools)
			var v := -w.score_cap
			if world.submit(brain.me, {"t": "choose", "id": pd["id"], "indices": [i]}) == "":
				_resolve(world, [])
				reply(world)
				v = clampf(brain.evaluate(world), -w.score_cap, w.score_cap)
			total += v
			worst = minf(worst, v)
		var val := lerpf(total / float(seeds.size()), worst, w.risk)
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
