extends SceneTree
## Lessons for the bot (headless, not a unit test): quick bot-against-bot games whose positions and results teach it how
## much a position and a card are worth (tools/fit_bot_lessons.py turns them into data/bot_lessons.json).
##
##   godot --headless --path legion -s res://tests/perf/bot_lessons.gd -- --games=N --seed=S --out=PATH [--draft=F] [--slow=F]
##
## --draft: share of random draft decks (default 0.7; the rest are Structure decks). --slow: share of games played by the
## one-move search with its follow-ups instead of the quick stand-in (default 0.3). One JSON line per game:
##   {"w": winning seat, "k": "draft"/"structure" per seat, "d": decks, "t": [positions at each turn start]}
## A position: [turn, seat to move, score of seat 0, score of seat 1, side 0, side 1]; a side: see _side.

const TURN_LIMIT := 60
const STEP_LIMIT := 3000
## Chance of a random legal move instead of the bot's, so every card is seen played well and badly.
const EXPLORE := 0.04

const Arena = preload("res://tests/perf/bot_arena.gd")

var opts := {"games": 100, "seed": 1, "out": "", "draft": 0.7, "slow": 0.3}
var _judges := [BotBrain.new(0, 1), BotBrain.new(1, 2)]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() == 2 else true
	_run.call_deferred()


func _run() -> void:
	CardDB.ensure_loaded()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opts["seed"])
	var starters := Series.load_starters()
	var f := FileAccess.open(String(opts["out"]), FileAccess.WRITE)
	for g in int(opts["games"]):
		var decks := []
		var kinds := []
		for k in 2:
			if rng.randf() < float(opts["draft"]):
				decks.append(Arena.random_draft(rng))
				kinds.append("draft")
			else:
				var s: Dictionary = starters[rng.randi_range(0, starters.size() - 1)]
				decks.append(s["main"] + s["extra"])
				kinds.append("structure")
		var out := _play(decks, rng, rng.randf() < float(opts["slow"]))
		if not out.is_empty():
			out["k"] = kinds
			out["d"] = decks
			f.store_line(JSON.stringify(out))
	f.close()
	print("LESSONS DONE")
	quit(0)


func _play(decks: Array, rng: RandomNumberGenerator, slow: bool) -> Dictionary:
	var m := MatchEngine.new()
	m.setup(decks.duplicate(true), rng.randi_range(0, 1), rng.randi(), {"start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
	var brains := []
	for p in 2:
		var b := BotBrain.new(p, int(rng.randi() & 0x7fffffff))
		b.deep = false
		b.fast = not slow
		brains.append(b)
	var turns := []
	var last := -1
	for step in STEP_LIMIT:
		if m.winner != -1 or m.turn > TURN_LIMIT:
			break
		var who := m.active if m.pending.is_empty() else int(m.pending["player"])
		if m.turn != last and m.pending.is_empty():
			last = m.turn
			turns.append([m.turn, m.active, snappedf(_judges[0].evaluate(m), 0.1), snappedf(_judges[1].evaluate(m), 0.1), _side(m, 0), _side(m, 1)])
		var cmd := {}
		if m.pending.is_empty() and rng.randf() < EXPLORE:
			var can: Array = brains[who].candidates(m)
			if not can.is_empty():
				cmd = can[rng.randi_range(0, can.size() - 1)]
		if cmd.is_empty():
			cmd = brains[who].decide(m)
		if cmd.is_empty() or m.submit(who, cmd) != "":
			if m.submit(who, {"t": "next_phase"}) != "" and not BotBrain.answer_simply(m, who):
				return {}
	if m.winner == -1:
		return {}
	return {"w": m.winner, "t": turns}


## What seat `p` has: [HP, units [[id, ATK, DEF]], Powers [id], set cards [id], Hand [id], Draw and Spent [id],
## Extra Deck [id], units protected].
func _side(m: MatchEngine, p: int) -> Array:
	var pl: Dictionary = m.players[p]
	var ids := func(uids: Array) -> Array: return uids.map(func(u): return int(m.cards[u]["id"]))
	var units := []
	var guarded := 0
	for u in m.field_units(p):
		var s := m.stats_of(u)
		units.append([int(m.cards[u]["id"]), s.x, s.y])
		guarded += int(m.is_protected(u))
	return [int(pl["hp"]), units, ids.call(m.power_cards(p)), ids.call(m.backrow_cards(p)), ids.call(pl["hand"]), ids.call(pl["draw"] + pl["spent"]),
		ids.call(pl["extra"]), guarded]
