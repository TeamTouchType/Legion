extends SceneTree
## Draft arena (headless, not a unit test): measures the deck building of the current BotDrafter
## against the frozen v1 drafter (tests/perf/bot_baseline_v1/v1_bot_drafter.gd). Every game of every
## series is played by the frozen v1 play brain for BOTH seats, so only the deck choice, draft, draft
## bonus, rewards and upgrades differ. Each seed is played twice with the seats swapped, so seat order
## never confounds the result. Reports the series and game win rates of drafter A.
##
##   godot --headless --path legion -s res://tests/perf/draft_arena.gd -- [options]
##
## Options (all optional):
##   --series=N     seeds to play (each seed is 2 series: A on seat 0, then A on seat 1)
##   --seed=S       base seed (the whole run is deterministic for a seed)
##   --mode=M       draft | starter | both (default both: alternate by seed)
##   --a=new|v3|v1  drafter A (default new)   --b=new|v3|v1  drafter B (default v1; v3 = the drafter of 0.8.27)
##   --play=v1|quick|v3  who plays both seats (default v1; quick = the current bot's quick stand-in, many more games)
##   --best_of=K    games per series (default 3)
##   --out=PATH     write the JSON report there
##   --verbose      one line per series (decks and score)
##   --tune=K=V,... override weights of the current drafter (BotWeights.tune) for this run

## Frozen play brain (8 Dec 2026): plays every game for both seats.
const V1Brain = preload("res://tests/perf/bot_baseline_v1/v1_bot_brain.gd")
## Frozen drafter (8 Dec 2026): the baseline the new drafter must beat.
const V1Drafter = preload("res://tests/perf/bot_baseline_v1/v1_bot_drafter.gd")

const V3Brain = preload("res://tests/perf/bot_baseline_v3/v3_bot_brain.gd")
const V3Drafter = preload("res://tests/perf/bot_baseline_v3/v3_bot_drafter.gd")

## A game past this turn is ended by a concession of the player to move (a safety valve; rare).
const TURN_LIMIT := 150
## Command cap per series (a safety valve against a stall).
const STEP_LIMIT := 40000

var opts := {"series": 20, "seed": 1, "mode": "both", "a": "new", "b": "v1", "best_of": 3, "out": "", "verbose": false, "play": "v1"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
		else:
			opts[kv[0]] = true
	_run.call_deferred()


## A drafter of kind `kind` for `seat` with its own seeded rng.
func _drafter(kind: String, seat: int, seed_value: int):
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	if kind == "v1":
		return V1Drafter.new(seat, r)
	if kind == "v3":
		return V3Drafter.new(seat, r)
	return BotDrafter.new(seat, r)


func _player(seat: int, seed_value: int):
	match String(opts["play"]):
		"v3": return V3Brain.new(seat, seed_value)
		"quick":
			var b := BotBrain.new(seat, seed_value)
			b.deep = false
			b.fast = true
			return b
	return V1Brain.new(seat, seed_value)


func _run() -> void:
	CardDB.ensure_loaded()
	SeriesStore.DIR = "user://test_saves"
	if String(opts.get("tune", "")) != "":
		var d := {}
		for pair in String(opts["tune"]).split(","):
			var kv := pair.split("=")
			d[kv[0]] = float(kv[1])
		var bad := BotWeights.tune(d)
		print("TUNE %s%s" % [d, "  unknown: %s" % [bad] if not bad.is_empty() else ""])
	var base_seed := int(opts["seed"])
	var n := int(opts["series"])
	var res := {"series": 0, "a_series_wins": 0, "games": 0, "a_game_wins": 0, "refused": 0, "stalled": 0,
		"by_mode": {"draft": [0, 0], "starter": [0, 0]}, "a_first_games": 0, "a_first_wins": 0, "samples": []}
	var t0 := Time.get_ticks_msec()
	for i in n:
		var mode := String(opts["mode"])
		if mode == "both":
			mode = "draft" if i % 2 == 0 else "starter"
		for a_seat in 2:
			var seed_value := base_seed * 7919 + i
			var out := _series(seed_value, mode, a_seat)
			res["series"] += 1
			res["refused"] += int(out["refused"])
			res["samples"].append_array(out["samples"])
			if out["stalled"]:
				res["stalled"] += 1
			res["games"] += int(out["games"])
			res["a_game_wins"] += int(out["a_games"])
			res["a_first_games"] += int(out["a_first_games"])
			res["a_first_wins"] += int(out["a_first_wins"])
			var won := int(out["winner"]) == a_seat
			if won:
				res["a_series_wins"] += 1
			res["by_mode"][mode][0] += 1 if won else 0
			res["by_mode"][mode][1] += 1
			if opts["verbose"]:
				print("seed %d %s A=seat %d -> %s %d-%d  A deck %s | B deck %s" % [seed_value, mode, a_seat,
					"A" if won else "B", out["scores"][a_seat], out["scores"][1 - a_seat], out["deck_a"], out["deck_b"]])
	res["elapsed_s"] = (Time.get_ticks_msec() - t0) / 1000.0
	res["a_series_rate"] = float(res["a_series_wins"]) / maxf(1.0, float(res["series"]))
	res["a_game_rate"] = float(res["a_game_wins"]) / maxf(1.0, float(res["games"]))
	print("DRAFT ARENA %s vs %s: %d series, A wins %d (%.1f%%); games %d, A wins %.1f%%; draft %d/%d, starter %d/%d; refused %d, stalled %d" % [
		opts["a"], opts["b"], res["series"], res["a_series_wins"], 100.0 * res["a_series_rate"], res["games"],
		100.0 * res["a_game_rate"], res["by_mode"]["draft"][0], res["by_mode"]["draft"][1],
		res["by_mode"]["starter"][0], res["by_mode"]["starter"][1], res["refused"], res["stalled"]])
	if not res["samples"].is_empty():
		print("  refusals: %s" % str(res["samples"].slice(0, 5)))
	if String(opts["out"]) != "":
		var f := FileAccess.open(String(opts["out"]), FileAccess.WRITE)
		f.store_string(JSON.stringify(res, "  "))
		f.close()
	print("DRAFT ARENA DONE in %.1f s" % res["elapsed_s"])
	quit(0)


## One series: drafter A on seat `a_seat`, drafter B on the other, the same kind of brain (`play`) on both seats.
func _series(seed_value: int, mode: String, a_seat: int) -> Dictionary:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": int(opts["best_of"]), "deck_mode": mode, "names": ["Seat 0", "Seat 1"]})
	var drafters := []
	var brains := []
	for p in 2:
		var kind := String(opts["a"]) if p == a_seat else String(opts["b"])
		drafters.append(_drafter(kind, p, seed_value * 2 + p))
		brains.append(_player(p, seed_value * 2 + p + 1000003))
	var out := {"refused": 0, "samples": [], "stalled": false, "games": 0, "a_games": 0, "a_first_games": 0, "a_first_wins": 0}
	var steps := 0
	var deck_a := ""
	var deck_b := ""
	var turn_key := ""
	var per_turn := 0
	while s.stage != Series.STAGE_OVER and steps < STEP_LIMIT:
		steps += 1
		if s.stage == Series.STAGE_GAME and deck_a == "":
			deck_a = _deck_text(s.decks[a_seat])
			deck_b = _deck_text(s.decks[1 - a_seat])
		var acted := false
		for p in 2:
			var cmd: Dictionary = drafters[p].series_command(s) if s.stage != Series.STAGE_GAME else brains[p].decide(s.game)
			if cmd.is_empty():
				continue
			if s.stage == Series.STAGE_GAME:
				var key := "%d:%d" % [s.game_no, s.game.turn]
				if key != turn_key:
					turn_key = key
					per_turn = 0
				per_turn += 1
				if s.game.turn > TURN_LIMIT:
					cmd = {"t": "concede"}
				elif per_turn > 80 and s.game.pending.is_empty():
					cmd = {"t": "next_phase"}      # the BotPlayer's per-turn safety valve
			var first_before := s.first_player
			var err := s.submit(p, cmd)
			if err != "":
				out["refused"] += 1
				if out["samples"].size() < 3:
					out["samples"].append("seat %d %s -> %s" % [p, cmd, err])
				if s.stage == Series.STAGE_GAME:
					_recover(s.game, p)
				else:
					out["stalled"] = true
					s.stage = Series.STAGE_OVER
			elif s.history.size() > out["games"]:
				_count_game(s, out, a_seat, first_before)
			acted = true
			break
		if not acted:
			out["stalled"] = true
			break
	out["winner"] = 0 if s.scores[0] > s.scores[1] else 1
	out["scores"] = s.scores.duplicate()
	out["deck_a"] = deck_a
	out["deck_b"] = deck_b
	return out


## Counts the game that just ended (A won it? A went first?).
func _count_game(s: Series, out: Dictionary, a_seat: int, first: int) -> void:
	var h: Dictionary = s.history[-1]
	out["games"] += 1
	if int(h["winner"]) == a_seat:
		out["a_games"] += 1
	if first == a_seat:
		out["a_first_games"] += 1
		if int(h["winner"]) == a_seat:
			out["a_first_wins"] += 1


## Short deck list (card names) for the verbose line.
func _deck_text(deck: Array) -> String:
	var names := []
	for id in deck:
		names.append(String(CardDB.get_def(int(id))["name"]).substr(0, 14))
	return ", ".join(names)


## A refused in-game command (should not happen): answer or leave the choice simply, else move on.
func _recover(m: MatchEngine, who: int) -> void:
	if not m.pending.is_empty() and int(m.pending["player"]) == who:
		if m.pending["cancellable"] and m.submit(who, {"t": "cancel", "id": m.pending["id"]}) == "":
			return
		var k: int = clampi(int(m.pending["min"]), 1, maxi(1, m.pending["options"].size()))
		m.submit(who, {"t": "choose", "id": m.pending["id"], "indices": range(k)})
	elif m.pending.is_empty() and m.active == who:
		m.submit(who, {"t": "next_phase"})
