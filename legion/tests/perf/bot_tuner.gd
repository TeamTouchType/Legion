extends SceneTree
## Tunes the weights of the bot's position score (headless, not a unit test): quick bot-against-bot games in which one
## side's weights are all nudged at random at once, so a few thousand games say for every weight at the same time which
## way it should move (tools/fit_bot_tuning.py reads them).
##
##   godot --headless --path legion -s res://tests/perf/bot_tuner.gd -- --games=N --seed=S --out=PATH [--spread=F]
##
## --spread: how far a weight is nudged, as a power of 2 either way (default 0.8). One line per game:
## {"x": {weight: nudge}, "w": 1 when the nudged side won}. Each nudge plays two games, once from each seat.

const Arena = preload("res://tests/perf/bot_arena.gd")
const WEIGHTS := ["margin", "w_hp", "danger", "danger_scale", "lethal_forecast", "w_power", "w_set", "w_hand", "w_hand_opp", "w_ap", "w_back_exposed",
	"follow_w", "destroyed_unit_share", "w_unit", "w_atk", "w_def", "w_status", "w_rune", "w_effect", "hpw", "expose_w", "open_field_w",
	"virtual_atk", "virtual_def", "virtual_worth", "jitter"]
## A longer game is given to the side with more HP.
const TURN_LIMIT := 30
const STEP_LIMIT := 3000

var opts := {"games": 100, "seed": 1, "out": "", "spread": 0.8}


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
	for g in int(opts["games"]) / 2:
		var nudge := {}
		var w := BotWeights.new()
		for key: String in WEIGHTS:
			nudge[key] = snappedf(rng.randf_range(-1.0, 1.0) * float(opts["spread"]), 0.001)
			w.set(key, float(w.get(key)) * pow(2.0, nudge[key]))
		var decks := []
		for k in 2:
			if rng.randf() < 0.5:
				decks.append(Arena.random_draft(rng))
			else:
				var s: Dictionary = starters[rng.randi_range(0, starters.size() - 1)]
				decks.append(s["main"] + s["extra"])
		var sd := rng.randi()
		for seat in 2:
			var won := _play(decks, sd, seat, w)
			if won != -1:
				f.store_line(JSON.stringify({"x": nudge, "w": won}))
	f.close()
	print("TUNER DONE")
	quit(0)


## One game with the nudged side on `seat`: 1 when it won, 0 when it lost, -1 when neither did.
func _play(decks: Array, sd: int, seat: int, w: BotWeights) -> int:
	var m := MatchEngine.new()
	m.setup(decks.duplicate(true), 0, sd, {"start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
	var brains := []
	for p in 2:
		var b := BotBrain.new(p, int((sd + p * 7) & 0x7fffffff), w if p == seat else BotWeights.new())
		b.deep = false
		b.fast = true
		brains.append(b)
	for step in STEP_LIMIT:
		if m.winner != -1 or m.turn > TURN_LIMIT:
			break
		var who := m.active if m.pending.is_empty() else int(m.pending["player"])
		var cmd: Dictionary = brains[who].decide(m)
		if cmd.is_empty() or m.submit(who, cmd) != "":
			if m.submit(who, {"t": "next_phase"}) != "" and not BotBrain.answer_simply(m, who):
				return -1
	if m.winner != -1:
		return int(m.winner == seat)
	var lead := int(m.players[seat]["hp"]) - int(m.players[1 - seat]["hp"])
	return -1 if lead == 0 else int(lead > 0)
