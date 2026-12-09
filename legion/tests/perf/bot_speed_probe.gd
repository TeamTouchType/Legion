extends SceneTree
## Bot speed probe (headless, not a unit test): how long the bot's building blocks take, so the
## look-ahead's budgets can be sized. Plays v1-vs-v1 games to a few mid-game positions, then times
## clone_for_sim, a submit+resolve of each legal move, and a whole turn played by a greedy policy.
##
##   godot --headless --path legion -s res://tests/perf/bot_speed_probe.gd

const V1Brain = preload("res://tests/perf/bot_baseline_v1/v1_bot_brain.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	CardDB.ensure_loaded()
	var clone_us := []
	var move_us := []
	var cands := []
	for g in 4:
		var m := MatchEngine.new()
		var decks := []
		var starters := Series.load_starters()
		for p in 2:
			var st: Dictionary = starters[(g * 2 + p) % starters.size()]
			decks.append(st["main"] + st["extra"])
		m.setup(decks, 0, 500 + g, {"start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
		var brains := [V1Brain.new(0, 1), V1Brain.new(1, 2)]
		var steps := 0
		while m.winner == -1 and m.turn < 7 and steps < 2000:
			steps += 1
			var who := m.active if m.pending.is_empty() else int(m.pending["player"])
			var cmd: Dictionary = brains[who].decide(m)
			if cmd.is_empty() or m.submit(who, cmd) != "":
				m.submit(who, {"t": "next_phase"})
		if m.winner != -1:
			continue
		for i in 30:
			var t := Time.get_ticks_usec()
			m.clone_for_sim()
			clone_us.append(Time.get_ticks_usec() - t)
		if m.pending.is_empty():
			var b = brains[m.active]
			var cs: Array = b.candidates(m)
			cands.append(cs.size())
			for c in cs:
				var t2 := Time.get_ticks_usec()
				var sim := m.clone_for_sim()
				if sim.submit(m.active, c) == "":
					b.resolve(sim, 2)
					b.evaluate(sim)
				move_us.append(Time.get_ticks_usec() - t2)
		print("game %d: turn %d, cards %d" % [g, m.turn, m.cards.size()])
	print("clone ms: ", _mean(clone_us) / 1000.0, "  move+resolve+eval ms: ", _mean(move_us) / 1000.0, "  candidates: ", cands)
	quit()


func _mean(a: Array) -> float:
	var t := 0.0
	for x in a:
		t += float(x)
	return t / maxf(1.0, float(a.size()))
