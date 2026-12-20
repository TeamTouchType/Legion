extends SceneTree
## Hammers the bot's multi-threaded race (headless, not a unit test): many short playouts at once from positions of real
## games, to show that nothing the threads share is unsafe. A crash or a script error fails it.
##
##   godot --headless --path legion -s res://tests/perf/bot_race_stress.gd -- --seconds=N --seed=S [--threads=T] [--turns=K]

var opts := {"seconds": 60, "seed": 1, "threads": 8, "turns": 2}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	CardDB.ensure_loaded()
	BotLessons.ensure_loaded()
	BotWeights.tune({"threads": int(opts["threads"]), "time_cap_ms": 0, "race_keep": [12], "race_plays": [8], "replan_keep": [12], "replan_plays": [8],
		"trap_keep": [8], "trap_plays": [24], "playout_turns": int(opts["turns"]), "plan_sims": 200})
	var starters := Series.load_starters()
	var end := Time.get_ticks_msec() + int(opts["seconds"]) * 1000
	var games := 0
	var moves := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opts["seed"])
	while Time.get_ticks_msec() < end:
		var decks := []
		for k in 2:
			var s: Dictionary = starters[rng.randi_range(0, starters.size() - 1)]
			decks.append(s["main"] + s["extra"])
		var m := MatchEngine.new()
		m.setup(decks, 0, rng.randi(), {"start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
		var brains := [BotBrain.new(0, games * 2), BotBrain.new(1, games * 2 + 1)]
		while m.winner == -1 and m.turn < 40 and Time.get_ticks_msec() < end:
			var who := m.active if m.pending.is_empty() else int(m.pending["player"])
			var cmd: Dictionary = brains[who].decide(m)
			moves += 1
			if cmd.is_empty() or m.submit(who, cmd) != "":
				m.submit(who, {"t": "next_phase"})
		games += 1
	print("RACE STRESS OK: %d games, %d moves on %d threads" % [games, moves, int(opts["threads"])])
	quit(0)
