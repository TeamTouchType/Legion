extends RefCounted
## FROZEN COPY of BotTargets as of 0.8.27 (bot v3, 19 Dec 2026), for the arenas only: the baseline bot v4 is measured against.
## Never shipped (tests/ is not exported), never edited.
const V3Forecast = preload("res://tests/perf/bot_baseline_v3/v3_bot_forecast.gd")
## Side-aware targeting for the bot. It normally tries every option of a prompt on a copy and keeps the best, but deep
## in a look-ahead (and past its copy budget) it answers by quick rules. This reads what the effect will do to the card
## it is choosing and rules out the wrong side outright:
##
##   harmful  (a Debuff, lost ATK/DEF, Destroy, a Buff or Rune taken away): never one of its own cards while an
##            opposing card (or Skip / Cancel) is on offer
##   helpful  (a Buff, a Rune, gained ATK/DEF, a Debuff removed): never an opposing card while one of its own (or Skip /
##            Cancel) is on offer
##   mixed or unknown (Street Venom: Blind with Infiltrate and +10 ATK; a choice of Cleanse or Burn): no rule; the
##            usual search decides, and the later Buff-or-Debuff choice is checked against the side then chosen
##
## When the effect forces the wrong side it cancels where it may (a target picked before anything is paid), else takes
## the least valuable card there (V3Forecast.worth for units, the current cost for other cards). A "destroy one of
## your units: ..." price is the exception: that is a trade, and V3Brain's value-trade rule judges it. Reads only the
## effect's own ops and the public Field; deterministic.

const HARM := -1
const NONE := 0
const HELP := 1


## The frame waiting on match `m`'s pending prompt, or {}.
static func waiting_frame(m: MatchEngine) -> Dictionary:
	for i in range(m.stack.size() - 1, -1, -1):
		var f: Dictionary = m.stack[i]
		if f.get("_waiting", false):
			return f
	return {}


## What the ops in `ops` do to the cards in variable `var_name` ("u" for "$u"): HARM, HELP or NONE (mixed / unknown).
## `reversed`: Sneaky Snunday reverses ATK/DEF gains and losses this turn (GameCore.reversal_active).
static func polarity(ops: Array, var_name: String, reversed: bool = false) -> int:
	var acc := {"harm": 0, "help": 0, "mixed": false, "reversed": reversed}
	_scan(ops, "$" + var_name, acc)
	return _verdict(acc)


## Whether the only harm the ops do to variable `var_name` is destroying it (a cost-like "destroy one of your units:
## ..." effect, which the value-trade rule judges, V3Brain.trade, rather than this one).
static func destroy_only(ops: Array, var_name: String) -> bool:
	var acc := {"harm": 0, "help": 0, "mixed": false}
	_scan(ops, "$" + var_name, acc)
	return int(acc["harm"]) > 0 and int(acc.get("destroy", 0)) == int(acc["harm"])


static func _verdict(acc: Dictionary) -> int:
	if acc["mixed"] or (int(acc["harm"]) > 0 and int(acc["help"]) > 0):
		return NONE
	if int(acc["harm"]) > 0:
		return HARM
	if int(acc["help"]) > 0:
		return HELP
	return NONE


static func _scan(ops: Array, ref: String, acc: Dictionary) -> void:
	for op in ops:
		if not (op is Dictionary):
			continue
		if op.get("target", null) is String and String(op["target"]) == ref:
			match String(op.get("op", "")):
				"status":
					var s := String(op.get("s", ""))
					if CardDB.is_debuff(s):
						acc["harm"] += 1
					elif CardDB.is_buff(s) or s == "rune":
						acc["help"] += 1
				"unstatus":
					var s2 := String(op.get("s", ""))
					if CardDB.is_debuff(s2):
						acc["help"] += 1
					elif CardDB.is_buff(s2) or s2 == "rune":
						acc["harm"] += 1
				"stat":
					var d := 0
					for k in ["atk", "def"]:
						if op.get(k, null) is int or op.get(k, null) is float:
							d += int(op[k])
					if d != 0 and acc.get("reversed", false):
						if String(op.get("until", "field")) == "turn":
							d = -d
						else:
							acc["mixed"] = true   # a loss this turn and a gain from the next one, or the other way round
					if d < 0:
						acc["harm"] += 1
					elif d > 0:
						acc["help"] += 1
				"destroy":
					acc["harm"] += 1
					acc["destroy"] = int(acc.get("destroy", 0)) + 1
		for key in ["then", "else", "ops"]:
			if op.get(key, null) is Array:
				_scan(op[key], ref, acc)
		if op.get("options", null) is Array:
			# A choice of effects: counts only when every option does the same kind of thing to the card.
			var seen := NONE
			var first := true
			for o in op["options"]:
				if not (o is Dictionary) or not (o.get("ops", null) is Array):
					continue
				var a := {"harm": 0, "help": 0, "mixed": false, "reversed": acc.get("reversed", false)}
				_scan(o["ops"], ref, a)
				var v := _verdict(a)
				if v == NONE and int(a["harm"]) + int(a["help"]) == 0:
					continue                  # this option leaves the card alone
				if first:
					seen = v
					first = false
				elif v != seen:
					seen = NONE
					acc["mixed"] = true
			if seen == HARM:
				acc["harm"] += 1
			elif seen == HELP:
				acc["help"] += 1
			elif not first:
				acc["mixed"] = true


## Which options of `m`'s pending prompt (answered by seat `me`) are allowed. Returns {"allowed": [option indices],
## "forced": option index the bot must take (-1: none), "cancel": true when it should cancel, "pol": HARM / HELP / NONE}.
## With no rule to apply every option is allowed. `forecast` gives the units' worth.
static func check(m: MatchEngine, me: int, forecast: V3Forecast) -> Dictionary:
	var pd: Dictionary = m.pending
	var opts: Array = pd.get("options", [])
	var all := range(opts.size())
	var out := {"allowed": all, "forced": -1, "cancel": false, "pol": NONE}
	if opts.is_empty():
		return out
	var f := waiting_frame(m)
	if f.is_empty() or int(f.get("pc", -1)) < 0 or int(f["pc"]) >= f["ops"].size():
		return out
	var op: Dictionary = f["ops"][int(f["pc"])]
	match String(op.get("op", "")):
		"choose":
			return _check_choose(m, me, forecast, pd, f, op, out)
		"mode":
			return _check_mode(m, me, pd, f, op, out)
	return out


static func _check_choose(m: MatchEngine, me: int, forecast: V3Forecast, pd: Dictionary, f: Dictionary, op: Dictionary, out: Dictionary) -> Dictionary:
	var rest: Array = f["ops"].slice(int(f["pc"]) + 1)
	var pol := polarity(rest, String(op.get("as", "")), m.reversal_active())
	out["pol"] = pol
	if pol == NONE:
		return out
	var opts: Array = pd["options"]
	var right := []
	var wrong := []
	var neutral := []
	for i in opts.size():
		var u := int(opts[i].get("v", -1))
		if not m.cards.has(u) or not m.on_field(u):
			neutral.append(i)           # Skip, or a card off the Field (no side to get wrong)
			continue
		var own := int(m.cards[u]["ctl"]) == me
		if (pol == HARM and own) or (pol == HELP and not own):
			wrong.append(i)
		else:
			right.append(i)
	if wrong.is_empty():
		return out
	if not right.is_empty() or not neutral.is_empty():
		out["allowed"] = right + neutral
		out["allowed"].sort()
		return out
	if pol == HARM and destroy_only(rest, String(op.get("as", ""))):
		return out                      # destroying one of its own units as the price of an effect: a trade, judged as one
	if pd.get("cancellable", false):
		out["cancel"] = true
		return out
	if int(pd.get("max", 1)) <= 1:
		out["forced"] = least_valuable(m, forecast, opts, wrong)
	return out


static func _check_mode(m: MatchEngine, me: int, pd: Dictionary, f: Dictionary, op: Dictionary, out: Dictionary) -> Dictionary:
	var opts: Array = pd["options"]
	var allowed := []
	var wrong := 0
	for i in opts.size():
		var k := int(opts[i].get("v", -1))
		if k < 0 or k >= op.get("options", []).size():
			allowed.append(i)           # Skip
			continue
		var o_ops: Array = op["options"][k].get("ops", [])
		var bad := false
		for var_name in f["vars"]:
			var chosen = f["vars"][var_name]
			if not (chosen is Array) or chosen.is_empty():
				continue
			var pol := polarity(o_ops, String(var_name), m.reversal_active())
			if pol == NONE:
				continue
			for u in chosen:
				if not (u is int) or not m.cards.has(u) or not m.on_field(u):
					continue
				var own := int(m.cards[u]["ctl"]) == me
				if (pol == HARM and own) or (pol == HELP and not own):
					bad = true
		if bad:
			wrong += 1
		else:
			allowed.append(i)
	if wrong > 0 and not allowed.is_empty():
		out["allowed"] = allowed
	elif wrong > 0 and pd.get("cancellable", false):
		out["cancel"] = true
	return out


## The option (index into `opts`, among `among`) holding the least valuable card.
static func least_valuable(m: MatchEngine, forecast: V3Forecast, opts: Array, among: Array) -> int:
	var best := int(among[0])
	var best_v := INF
	for i in among:
		var v := value(m, forecast, int(opts[i].get("v", -1)))
		if v < best_v:
			best_v = v
			best = int(i)
	return best


## The option (index into `opts`, among `among`) holding the most valuable card.
static func most_valuable(m: MatchEngine, forecast: V3Forecast, opts: Array, among: Array) -> int:
	var best := int(among[0])
	var best_v := -INF
	for i in among:
		var v := value(m, forecast, int(opts[i].get("v", -1)))
		if v > best_v:
			best_v = v
			best = int(i)
	return best


## Worth of card `u` for these comparisons: a unit's V3Forecast.worth, another card's current cost, -1 for none.
static func value(m: MatchEngine, forecast: V3Forecast, u: int) -> float:
	if not m.cards.has(u):
		return -1.0
	if m.unit_on_field(u):
		return forecast.worth(m, u)
	return float(maxi(0, m.current_cost(u)))
