class_name BotPlanner
extends RefCounted
## Whole-turn planning for the bot.
##
## 1. Propose. A beam search over the bot's own turn on its belief copy (BotBrain.belief: only what its
##    seat may see): from the position now it tries every legal move (and moving on), resolves each with
##    its own choices, scores the result with BotBrain.evaluate and keeps the best few positions of each
##    phase, step after step, until the turn ends. So it finds plans of any length within the turn:
##    fetch a card from the Draw and play it, sacrifice then summon, buff then attack, attack in the best
##    order. The choices made inside each move (zones, targets, materials) are recorded with it.
## 2. Race. The best few complete plans are played on many times (BotRace, BotPlayout) for `playout_turns` turns: each time
##    in a possible world (BotWorlds: the opponent's unseen cards filled from what it remembers of their deck, their
##    face-down cards made Spells and Traps that fire, its own Draw reshuffled), both sides played on by quick stand-in
##    brains through the real rules. Weak plans drop out early; the plan with the best chance to win is played. So it
##    plays around likely Traps, and from a losing position it finds the plan with the best chance left.
## 3. Execute. The bot plays the winning plan one move at a time (with the choices it recorded) while the
##    position stays the one it predicted; anything unexpected (a Trap, a random effect, a draw) makes it
##    plan again from the new position.
##
## Budgets (BotWeights) are counted in copies of the match, with a time limit on top (`time_cap_ms`): below it a seeded
## bot always plays alike.

## Position scores count for the tie-break up to this much either way.
const SCORE_BOUND := 400.0
## The brain this planner plans for (held weakly: the brain holds its planner).
var brain: BotBrain:
	get:
		return _brain_ref.get_ref() as BotBrain
var _brain_ref: WeakRef
## The brain's weights.
var w: BotWeights
## The plan being played: [{cmd, sig, choices}], and the next step to play.
var steps: Array = []
var next_step := 0
## Recorded choices of the move just played, answered in order when their prompts come.
var choice_queue: Array = []
## Explanation of the last plan (arena and debugging).
var last_debug := ""
## Debugging: print why a plan is dropped (keeps each step's readable position).
var debug_sig := false
## Copies made by the plan being searched (each move's own search gets BotBrain's usual budget).
var used := 0
## The turn of the last plan: a second plan in it uses the replan budgets.
var _plan_turn := ""
var _rng := RandomNumberGenerator.new()


func _init(b: BotBrain) -> void:
	_brain_ref = weakref(b)
	w = b.w
	_rng.seed = b.rng.randi()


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


## The bot plays `cmd` (the stance guard's change, BotBrain.stance_guard) before the step it was about to play: that
## step is put back and now expects the position after `cmd`, so the plan goes on without planning again.
func defer_step(bel: MatchEngine, cmd: Dictionary) -> void:
	if next_step <= 0 or next_step > steps.size():
		return
	next_step -= 1
	choice_queue = []
	var sim := bel.clone_for_sim()
	if sim.submit(brain.me, cmd) != "":
		return
	var replay := BotPlayout.new(w, brain.me, int(_rng.randi() & 0x7fffffff), brain.star_card)
	# Every later step now meets the position with the change made: replay them on the copy for their new fingerprints.
	for i in range(next_step, steps.size()):
		if sim.winner != -1 or sim.active != brain.me or not sim.pending.is_empty():
			break
		steps[i]["sig"] = signature(sim, brain.me)
		if debug_sig:
			steps[i]["parts"] = signature_parts(sim, brain.me)
		if sim.submit(brain.me, steps[i]["cmd"]) != "":
			steps = steps.slice(0, i)      # no longer possible after the change: the bot plans again from there
			break
		replay.resolve(sim, steps[i]["choices"].duplicate(true))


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
	done.sort_custom(func(x, y): return x["score"] > y["score"])
	var plans := _openings(done, greedy, w.replan_plans if again else w.plans)
	var t1 := Time.get_ticks_usec()
	# A game won at once needs no race.
	for p in plans:
		if p["sim"].winner == me:
			steps = p["steps"]
			last_debug = "plan of %d moves wins now" % steps.size()
			return
	var priors := plans.map(func(p): return BotLessons.chance(float(p["score"]) - w.move_cost * _moves(p), false, false))
	var race := _race(t0)
	var best := race.run(bel, known, plans, priors, w.replan_keep if again else w.race_keep, w.replan_plays if again else w.race_plays, brain.reads.doubts(bel),
		plans.map(func(p): return w.score_tiebreak * clampf(float(p["score"]) - w.move_cost * _moves(p), -SCORE_BOUND, SCORE_BOUND)))
	# A losing trade wins only by beating the best plan without one by the trade margin.
	if plans[best].get("losing", false):
		var free := -1
		for i in plans.size():
			if not plans[i].get("losing", false) and (free == -1 or race.values[i] > race.values[free]):
				free = i
		if free != -1 and race.values[best] <= race.values[free] + w.trade_margin_win:
			best = free
	best = _not_idle(plans, race.values, best)
	steps = plans[best]["steps"]
	var lines := []
	for i in plans.size():
		lines.append("%s%.1f%% (%d)%s %s" % ["> " if i == best else "", 100.0 * race.values[i], race.counts[i],
			" (losing trade)" if plans[i].get("losing", false) else "", ", ".join(plans[i]["steps"].map(func(st): return String(st["cmd"]["t"])))])
	last_debug = "plan of %d moves from %d plans (%d sims, propose %d ms, race %d ms): %s" % [steps.size(), plans.size(), used,
		(t1 - t0) / 1000, (Time.get_ticks_usec() - t1) / 1000, " | ".join(lines)]


## The plan to play when `best` won the race with `values`: one that does all that `best` does and plays more cards, if it
## scores higher and wins nearly as often (`idle_margin`). Cards and AP left over are lost at the end of the turn, and a
## handful of playouts cannot tell so small a difference.
func _not_idle(plans: Array, values: Array, best: int) -> int:
	var did := _plays(plans[best])
	var out := best
	for i in plans.size():
		var does := _plays(plans[i])
		if does.size() > did.size() and did.all(func(c): return c in does) and not plans[i].get("losing", false) \
				and float(plans[i]["score"]) > float(plans[best]["score"]) and values[i] > values[best] - w.idle_margin \
				and (out == best or values[i] > values[out]):
			out = i
	return out


## The plans worth racing among `done` (best score first): the one-move search's line, then the best by score with at
## most `per_idea` of the same idea (the same cards played, in another order, zone or stance), at most `n`; then the best
## of `other_ideas` more ideas; and always one plan without a losing trade, which a losing trade is measured against.
func _openings(done: Array, greedy: Dictionary, n: int) -> Array:
	var plans := []
	var seen := {}
	var ideas := {}
	var add := func(p: Dictionary) -> void:
		seen[p["sig"]] = true
		var k := _idea(p)
		ideas[k] = int(ideas.get(k, 0)) + 1
		plans.append(p)
	if not greedy.is_empty():
		add.call(greedy)
	var same := 0
	for p in done:
		if same >= n:
			break
		if not seen.has(p["sig"]) and int(ideas.get(_idea(p), 0)) < w.per_idea:
			add.call(p)
			same += 1
	var more := 0
	for p in done:
		if more >= w.other_ideas:
			break
		if not seen.has(p["sig"]) and not ideas.has(_idea(p)):
			add.call(p)
			more += 1
	if plans.all(func(p): return p.get("losing", false)):
		for p in done:
			if not p.get("losing", false):
				add.call(p)
				break
	return plans


## What a plan does with its cards, whatever the order, the zones and the stances: the same for plans that differ only in
## those.
static func _idea(p: Dictionary) -> String:
	return ",".join(_plays(p))


## The cards plan `p` plays or uses, each with how, in a fixed order.
static func _plays(p: Dictionary) -> Array:
	var cards := []
	for st in p["steps"]:
		var c: Dictionary = st["cmd"]
		if not (String(c["t"]) in ["stance", "next_phase", "attack", "move"]):
			cards.append("%s%d" % [c["t"], int(c.get("uid", -1))])
	cards.sort()
	return cards


## Moves of plan `p` besides moving on.
static func _moves(p: Dictionary) -> float:
	return float(p["steps"].filter(func(st): return st["cmd"]["t"] != "next_phase").size())


## The rest of the turn as the one-move search (BotBrain.best_action) would play it from `root`, as a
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
	# The material the turn has given up and not got back yet (BotBrain.trade_debt). A plan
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


# ---------------------------------------------------------------- deep answers to prompts

## The bot's answer to a Trap response prompt in belief copy `bel` during the opponent's turn: the answers race
## (BotRace) from here on. {} when there is nothing to choose.
func trap_answer(bel: MatchEngine, known: Dictionary) -> Dictionary:
	var pd: Dictionary = bel.pending
	var answers := []
	for i in pd["options"].size():
		if int(pd["options"][i]["v"]) != EffectEngine.TRAP_V_PASS_TURN:
			answers.append({"answer": {"t": "choose", "id": pd["id"], "indices": [i]}})
	if answers.size() < 2:
		return {}
	var priors := []
	priors.resize(answers.size())
	priors.fill(brain.win_chance(bel))
	var race := _race(Time.get_ticks_usec())
	return answers[race.run(bel, known, answers, priors, w.trap_keep, w.trap_plays, brain.reads.doubts(bel))]["answer"]


## A race for a decision whose thinking started at `t0` (usec).
func _race(t0: int) -> BotRace:
	var race := BotRace.new(w, brain.me, _rng)
	race.star = brain.star_card
	race.deadline = t0 + w.time_cap_ms * 1000 if w.time_cap_ms > 0 else 0
	return race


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
