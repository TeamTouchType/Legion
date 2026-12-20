extends SceneTree
## Bot blunder finder (headless, not a unit test; owner, 14 Dec 2026: "Make bot smarter, sometimes does dumb
## decisions"). Plays seeded bot-vs-bot games like the bot arena and checks every move of brain A for the clear
## blunders a player would notice, printing one line per blunder and a tally:
##
##   exposed_atk     at the end of its turn a unit it did not attack with is still in Attack stance although
##                   Defense would have lost less to the opponent's best attack on it next turn
##   self_debuff     its move applied a Debuff to one of its own units (or a Buff to an opposing one)
##   bad_trade       its move gave up (sacrificed, tributed) a unit worth more than every unit it gained
##   losing_attack   it attacked into a unit that survives while the attacker dies or it takes damage
##   unspent_ap      it ended its turn with AP and a card in Hand it could still have played
##
##   godot --headless --path legion -s res://tests/perf/bot_blunders.gd -- --games=N --seed=S [--a=new|v2] [--b=new|v2]
##       [--nocap] (no plan time cap: repeatable on a loaded machine) [--trace=G:T]  (print the board and A's reasoning for every move of game G, turn T)
##
## Deterministic for a seed. Brain A always plays seat 0 here; the first player alternates.

const V2Brain = preload("res://tests/perf/bot_baseline_v2/v2_bot_brain.gd")
const V2Planner = preload("res://tests/perf/bot_baseline_v2/v2_bot_planner.gd")

const TURN_LIMIT := 150
const STEP_LIMIT := 6000
## Smallest loss difference (unit worth plus weighted HP) that counts as a stance blunder.
const STANCE_MARGIN := 2.0

## The live match records every status op with the frame that ran it (to tell a targeted choice from a forced cost).
class LoggedEngine extends MatchEngine:
	var applied: Array = []

	func _op_status(f: Dictionary, op: Dictionary) -> int:
		var targets := refs(f, op["target"])
		var before := {}
		for u in targets:
			if cards.has(u):
				before[u] = status_count(u, String(op["s"]))
		var r := super._op_status(f, op)
		for u in targets:
			if cards.has(u) and unit_on_field(u) and status_count(u, String(op["s"])) > int(before.get(u, 0)):
				var tg := str(op["target"])
				# Mixed effects (Street Venom: Blind with +10 ATK and Infiltrate) are meant for its own units.
				var mixed := tg.begins_with("$") and BotTargets.polarity(f["ops"], tg.substr(1)) == BotTargets.NONE
				applied.append({"u": u, "s": String(op["s"]), "ctl": int(f["ctl"]), "src": name_of(int(f["src"])) if cards.has(int(f["src"])) else "?",
					"target": tg, "owner": int(cards[u]["ctl"]), "mixed": mixed})
		return r


var forecast := BotForecast.new(BotWeights.new())
var opts := {"games": 6, "seed": 1, "a": "new", "b": "new", "draft": 0.25, "quiet": false}
var tally := {}
var wins := 0
var games := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() == 2 else true
	_run.call_deferred()


func _brain(kind: String, seat: int, seed_value: int):
	return V2Brain.new(seat, seed_value) if kind == "v2" else BotBrain.new(seat, seed_value)


func _run() -> void:
	CardDB.ensure_loaded()
	if opts.get("nocap", false):
		# No time cap on a plan (both brains): decisions independent of the machine's load, so runs are repeatable.
		BotWeights.tune({"TIME_CAP_MS": 0})
		V2Planner.TIME_CAP_MS = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opts["seed"])
	var starters := Series.load_starters()
	var t0 := Time.get_ticks_msec()
	for g in int(opts["games"]):
		var decks := []
		for k in 2:
			var s: Dictionary = starters[rng.randi_range(0, starters.size() - 1)]
			decks.append(s["main"] + s["extra"])
		_play(decks, g % 2, int(opts["seed"]) * 7919 + g, g)
	print("BLUNDERS a=%s b=%s games %d A wins %d (%.0f%%) in %.0f s: %s" % [opts["a"], opts["b"], games, wins,
		100.0 * wins / maxf(1.0, games), (Time.get_ticks_msec() - t0) / 1000.0, JSON.stringify(tally)])
	quit(0)


func _note(kind: String, game: int, m: MatchEngine, text: String) -> void:
	tally[kind] = int(tally.get(kind, 0)) + 1
	if not opts["quiet"]:
		print("[g%d t%d %s] %s: %s" % [game, m.turn, m.phase, kind, text])


func _play(decks: Array, first: int, seed_value: int, game: int) -> void:
	var m := LoggedEngine.new()
	m.setup(decks.duplicate(true), first, seed_value, {"names": ["Seat 0", "Seat 1"], "start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
	var brains := [_brain(String(opts["a"]), 0, seed_value * 2), _brain(String(opts["b"]), 1, seed_value * 2 + 1)]
	var steps := 0
	var per_turn := 0
	var last_turn := -1
	var turn_left := []           # A's units given up this turn: [[name, worth]]
	var turn_gained := []
	var turn_cmds := []           # what A did this turn (readable)
	while m.winner == -1 and m.turn <= TURN_LIMIT and steps < STEP_LIMIT:
		steps += 1
		var who := m.active if m.pending.is_empty() else int(m.pending["player"])
		if m.turn != last_turn:
			last_turn = m.turn
			per_turn = 0
		per_turn += 1
		var cmd: Dictionary = brains[who].decide(m)
		if cmd.is_empty():
			print("STALL g%d" % game)
			break
		if per_turn > 80 and m.pending.is_empty():
			cmd = {"t": "next_phase"}
		var before := _units(m)
		var pd: Dictionary = m.pending.duplicate(true)
		var was_turn := m.turn
		var was_active := m.active
		var in_battle := m.phase == MatchEngine.PHASE_BATTLE
		if who == 0 and String(cmd.get("t", "")) == "choose" and String(pd.get("kind", "")) == "attack_target":
			_check_attack(m, pd, cmd, game)
		if who == 0 and was_active == 0 and cmd.get("t", "") == "next_phase" and m.phase == MatchEngine.PHASE_MAIN2 and m.pending.is_empty():
			_check_unspent(m, game)
		if who == 0 and was_active == 0 and cmd.get("t", "") == "next_phase" and (m.phase == MatchEngine.PHASE_BATTLE or (m.phase == MatchEngine.PHASE_MAIN1 and m.turn <= 1)):
			_check_end_turn(m, game)
		if who == 0 and m.active == 0:
			turn_cmds.append(_cmd_text(m, cmd, pd))
		if String(opts.get("trace", "")) == "%d:%d" % [game, m.turn]:
			print("TRACE seat %d %s :: %s\n   %s" % [who, _cmd_text(m, cmd, pd), brains[who].last_debug.substr(0, 900), _board_text(m)])
		var err := m.submit(who, cmd)
		if err != "":
			_recover(m, who)
			continue
		for e in m.applied:
			# A status its own effect put on a chosen target ("$var"): a Debuff on its own unit, a Buff on an opposing one.
			if int(e["ctl"]) == 0 and String(e["target"]).begins_with("$") and String(e["target"]) != "$all" and not e["mixed"]:
				var bad: bool = (int(e["owner"]) == 0 and CardDB.is_debuff(String(e["s"]))) or (int(e["owner"]) == 1 and CardDB.is_buff(String(e["s"])))
				if bad:
					_note("self_debuff", game, m, "%s on %s (%s) by %s" % [e["s"], m.name_of(int(e["u"])), "own" if int(e["owner"]) == 0 else "opp", e["src"]])
		m.applied.clear()
		if who == 0:
			var after := _units(m)
			if not in_battle and was_active == 0:
				for u in before:
					var b: Dictionary = before[u]
					if b["ctl"] == 0 and not after.has(u) and not (m.cards[u]["zone"] in ["unit"]):
						turn_left.append([b["name"], b["worth"]])
				for u in after:
					if after[u]["ctl"] == 0 and (not before.has(u) or before[u]["ctl"] != 0):
						turn_gained.append([after[u]["name"], after[u]["worth"]])
		if m.turn != was_turn or m.active != was_active:
			if was_active == 0 and not turn_left.is_empty():
				var lost := 0.0
				for e in turn_left:
					lost = maxf(lost, float(e[1]))
				var got := 0.0
				for e in turn_gained:
					got = maxf(got, float(e[1]))
				if lost > got + 1.0:
					_note("bad_trade", game, m, "gave up %s, gained %s :: %s" % [str(turn_left), str(turn_gained), "; ".join(turn_cmds)])
			turn_left = []
			turn_cmds = []
			turn_gained = []
	games += 1
	if m.winner == 0:
		wins += 1
	if not opts["quiet"]:
		print("GAME %d winner %d turns %d hp %s" % [game, m.winner, m.turn, [m.players[0]["hp"], m.players[1]["hp"]]])


func _cmd_text(m: MatchEngine, cmd: Dictionary, pd: Dictionary) -> String:
	var t := String(cmd.get("t", ""))
	if t == "choose":
		var picks := []
		for i in cmd.get("indices", []):
			if int(i) < pd["options"].size():
				picks.append(String(pd["options"][int(i)].get("label", "?")))
		return "choose[%s: %s]" % [String(pd.get("label", "")), ",".join(picks)]
	if cmd.has("uid") and m.cards.has(int(cmd["uid"])):
		return "%s %s%s" % [t, m.name_of(int(cmd["uid"])), " " + String(cmd["stance"]) if cmd.has("stance") else ""]
	return t


func _board_text(m: MatchEngine) -> String:
	var parts := []
	for p in 2:
		var us := []
		for u in m.field_units(p):
			us.append("%s %d/%d %s s%d %s" % [m.name_of(u), m.atk_of(u), m.def_of(u), m.cards[u]["stance"], int(m.cards[u]["slot"]), JSON.stringify(m.cards[u]["st"])])
		parts.append("P%d hp %d ap %d: %s | set %d" % [p, int(m.players[p]["hp"]), int(m.players[p]["ap"]), ", ".join(us), m.backrow_cards(p).size()])
	return " || ".join(parts)


## uid -> {ctl, st, name, worth} for every unit on the Field.
func _units(m: MatchEngine) -> Dictionary:
	var out := {}
	for p in 2:
		for u in m.field_units(p):
			out[u] = {"ctl": p, "st": m.cards[u]["st"].duplicate(), "name": m.name_of(u), "worth": snappedf(forecast.worth(m, u), 0.1)}
	return out


func _check_attack(m: MatchEngine, pd: Dictionary, cmd: Dictionary, game: int) -> void:
	var o: Dictionary = pd["options"][int(cmd["indices"][0])]
	var pv: Dictionary = o.get("preview", {})
	if pv.is_empty() or int(o["v"]) == -1:
		return
	if not pv.get("t_dies", false) and (pv.get("a_dies", false) or int(pv.get("dmg_you", 0)) > 0):
		_note("losing_attack", game, m, "%s into %s: %s" % [m.name_of(int(pd.get("source", -1))) if m.cards.has(int(pd.get("source", -1))) else "?",
			m.name_of(int(o["v"])), JSON.stringify({"a_dies": pv.get("a_dies"), "dmg_you": pv.get("dmg_you"), "outcome": pv.get("outcome")})])


## A moving from the Battle Phase to the Recovery Phase: units it left in Attack stance without attacking.
func _check_end_turn(m: MatchEngine, game: int) -> void:
	var s := forecast.snapshot(m)
	for r in s["units"]:
		if int(r["p"]) != 0 or String(r["stance"]) != "atk" or r["attacked"]:
			continue
		if r["no_def"]:
			continue
		var la := _loss(s, r, "atk")
		var ld := _loss(s, r, "def")
		if la > ld + STANCE_MARGIN:
			var why := "paralysed" if int(r["para"]) > 0 else ("locked" if r["locked"] else "no attack made")
			_note("exposed_atk", game, m, "%s %d/%d (%s) loss in ATK %.1f vs DEF %.1f" % [m.name_of(int(r["u"])), int(r["atk"]), int(r["def"]), why, la, ld])
	var ap := int(m.players[0]["ap"])
	if ap > 0:
		pass


## A ending its turn with AP and a card in Hand it could still play (summon, cast, Power, set).
func _check_unspent(m: MatchEngine, game: int) -> void:
	if int(m.players[0]["ap"]) <= 0:
		return
	var playable := []
	for u in m.players[0]["hand"]:
		for t in ["summon", "cast", "power", "set"]:
			if m.validate(0, {"t": t, "uid": u}) == "":
				playable.append("%s %s (%d AP)" % [t, m.name_of(u), m.current_cost(u)])
				break
	if not playable.is_empty():
		_note("unspent_ap", game, m, "%d AP left, could %s" % [int(m.players[0]["ap"]), ", ".join(playable)])


## The most the opponent's best single attack next turn costs record `t` in stance `st`.
func _loss(s: Dictionary, t: Dictionary, st: String) -> float:
	var keep := String(t["stance"])
	t["stance"] = st
	var worst := 0.0
	for a in s["units"]:
		if int(a["p"]) == int(t["p"]) or not a["alive"] or a["locked"] or int(a["para"]) > 1:
			continue
		if not (t in BotForecast.targets(s, a)):
			continue
		var r := BotForecast.outcome(s, a, t)
		var l := (float(t["worth"]) if r["t_dies"] else 0.0) + forecast.w.hpw * float(r["dmg_def"])
		worst = maxf(worst, l)
	t["stance"] = keep
	return worst


func _recover(m: MatchEngine, who: int) -> void:
	if not m.pending.is_empty() and int(m.pending["player"]) == who:
		if m.pending["cancellable"] and m.submit(who, {"t": "cancel", "id": m.pending["id"]}) == "":
			return
		var k: int = clampi(int(m.pending["min"]), 1, maxi(1, m.pending["options"].size()))
		m.submit(who, {"t": "choose", "id": m.pending["id"], "indices": range(k)})
	elif m.pending.is_empty() and m.active == who:
		m.submit(who, {"t": "next_phase"})
