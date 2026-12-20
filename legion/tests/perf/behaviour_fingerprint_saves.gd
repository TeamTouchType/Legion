extends "res://tests/perf/behaviour_fingerprint.gd"
## The second fingerprint of the game's rules: what behaviour_fingerprint.gd leaves out. Two versions of the code that
## print the same lines save, load and decide alike.
##
##   godot --headless --path legion -s res://tests/perf/behaviour_fingerprint_saves.gd -- [--series=N] [--runs=N] [--bots=N]
##       [--from=I] [--coverage=N] [--out=PATH]
##
## - saved_series: whole series, rebuilt from their JSON save at every checkpoint and played on from the copy;
## - saved_run: campaign runs (draft, fights, rests, ? rooms, rewards), rebuilt from their JSON save after every room;
##   both are played once more without saving, and the line says "same" when the two end alike, "DIFFERS" when a save
##   lost something;
## - bot_mid: the bot's answer in positions from the middle of random games, choices and Trap prompts included;
## - coverage: the implemented cards no random game of either script ever held and the ops none ever ran (--coverage
##   random games, the same ones behaviour_fingerprint.gd plays). What is listed there, a matching fingerprint says
##   nothing about.
## One line each, identical on every run of the same code. --from splits the work over several processes; coverage is
## only printed by the one that starts at 0. Sort the joined lines with `sort -V`.
##
## production/refactor-2026-12-19/baseline/README.md has the command and the lines of release 0.8.26.

## Values that depend on the clock besides CLOCK_KEYS, and the log line of a resumed series, which holds a time.
const RUN_CLOCK := ["play_secs", "started_at"]
const RESUMED := "Series resumed from save"
const ROOMS := 14
const ASK_EVERY := 23


## A match that notes which ops it runs.
class WatchedMatch extends MatchEngine:
	var ran := {}

	func _exec(f: Dictionary, op: Dictionary) -> int:
		ran[String(op["op"])] = true
		return super(f, op)


func _initialize() -> void:
	opts = {"series": 12, "runs": 8, "bots": 12, "from": 0, "coverage": 240, "out": ""}
	super()


func _run() -> void:
	SeriesStore.DIR = "user://test_saves_fingerprint"
	PlayerProgress.persist = false
	CardDB.ensure_loaded()
	BotBudget.no_time_cap()
	var from := int(opts["from"])
	for i in range(from, from + int(opts["series"])):
		_saved_series(i)
	for i in range(from, from + int(opts["runs"])):
		_saved_run(i)
	for i in range(from, from + int(opts["bots"])):
		_bot_mid_game(i)
	if from == 0 and int(opts["coverage"]) > 0:
		_coverage(int(opts["coverage"]))
	if String(opts["out"]) != "":
		var f := FileAccess.open(String(opts["out"]), FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("FINGERPRINT SAVES %d lines, all %s" % [lines.size(), "\n".join(lines).md5_text()])
	quit(0)


## `v` without clock values and resumed lines, as JSON holds it: whole numbers as floats, and floats to four decimals (a
## save writes the map's tilts and offsets with other last digits), so a value read from a save and the same value never
## saved hash alike.
func _clean(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			if not (str(k) in CLOCK_KEYS) and not (str(k) in RUN_CLOCK):
				out[str(k)] = _clean(v[k])
		return out
	if v is Array:
		return (v as Array).filter(func(x): return not (x is String and x.begins_with(RESUMED))).map(_clean)
	return snappedf(float(v), 0.0001) if v is int or v is float else v


func _saved(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


# ---------------------------------------------------------------- series

func _saved_series(i: int) -> void:
	var a := _play_series(i, true)
	var b := _play_series(i, false)
	_line("saved_series", i, "%s saves%d %s" % [a[0], a[2], "same" if a[3] == b[3] else "DIFFERS"], a[1])


## Plays series `i`: [result, hash, saves, how it ended]. With `reload`, every checkpoint replaces it with its own save
## read back. A seat's "ready" for the next duel is not saved (both seats are asked again), so only the other commands
## count as checkpoints.
func _play_series(i: int, reload: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 + i
	var s := Series.new()
	s.setup({"seed": 620 + i, "best_of": [3, 5][i % 2], "deck_mode": "draft" if i % 3 == 1 else "starter", "names": ["A", "B"], "mode": ["bot", "", "steam"][i % 3]})
	var bots := [BotBrain.new(0, i * 2 + 1), BotBrain.new(1, i * 2 + 2)]
	var h := ""
	var games := ""
	var steps := 0
	var saves := 0
	while s.stage != Series.STAGE_OVER and steps < 6000:
		steps += 1
		var acted := false
		for p in 2:
			var cmd := {}
			if s.stage == Series.STAGE_GAME:
				if _who(s.game) != p:
					continue
				cmd = _random_command(s.game, MatchView.build(s.game, p), rng) if s.game.turn <= 10 else {"t": "concede"}
			else:
				cmd = bots[p].series_command(s)
			if cmd.is_empty():
				continue
			var playing := s.stage == Series.STAGE_GAME
			var err := s.submit(p, cmd)
			if err != "" and playing:
				s.submit(p, {"t": "concede"})
			h = _h(h, [p, cmd, err])
			if playing:
				games = _h(games, [p, cmd, err])
			if s.at_checkpoint() and String(cmd.get("t", "")) != "start_duel":
				h = _h(h, _clean([s.to_save(), s.view_for(0), s.view_for(1), s.spectator_view(0)]))
				if reload and s.stage != Series.STAGE_OVER:
					s = Series.from_save(_saved(s.to_save()))
					saves += 1
					h = _h(h, _clean([s.to_save(), s.view_for(0), s.view_for(1)]))
			acted = true
			break
		if not acted:
			break
	var end: Variant = _clean([s.stage, s.scores, s.history, s.decks, s.deck_upgrades, s.seen_cards, s.rewards, str(s.rng.state), games])
	return ["%s %s g%d s%d" % [s.stage, s.scores, s.history.size(), steps], h, saves, var_to_str(end)]


# ---------------------------------------------------------------- campaign

func _saved_run(i: int) -> void:
	var a := _play_run(i, true)
	var b := _play_run(i, false)
	_line("saved_run", i, "%s %s" % [a[0], "same" if a[2] == b[2] else "DIFFERS"], a[1])


func _play_run(i: int, reload: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + i
	var run := CampaignRun.create("SAVERUN%d" % (i % 8 + 2) if i < 8 else "SAVE%sRN" % "ABCDEFGHJKMNPQRSTUVWXYZ"[i % 23])
	var h := ""
	var s := Series.new()
	s.setup(run.series_config("draft"))
	var bot := BotBrain.new(0, i + 1)
	for k in 200:
		if s.stage != Series.STAGE_DECKS:
			break
		s.submit(0, bot.series_command(s))
	run.finish_series(s)
	var kinds := ""
	for k in ROOMS:
		h = _h(h, _clean([run.to_save(), run.reachable(), run.floor_no(), run.final_gems()]))
		if reload:
			run = CampaignRun.from_save(_saved(run.to_save()))
			h = _h(h, _clean([run.to_save(), run.reachable()]))
		var next := run.reachable()
		if next.is_empty():
			break
		var id := int(next[rng.randi_range(0, next.size() - 1)])
		run.enter(id)
		var kind := String(run.room(id)["kind"])
		kinds += kind[0]
		if kind == "unknown":
			run.finish_unknown()
			continue
		s = Series.new()
		s.setup(run.series_config(kind, id))
		h = _h(h, _clean([s.cfg, s.view_for(0)]))
		h = _room(s, rng, h)
		run.finish_series(s)
	h = _h(h, _clean([run.to_save(), run.state, run.owed_gems()]))
	var end: Dictionary = _clean(run.to_save())
	end.erase("current")   # the room a lost fight was in: read back as none, the room is played again from the map
	return ["%s %s hp%d gold%d gems%d" % [run.state, kinds, run.hp, run.gold, run.gems], h, var_to_str(end)]


## Plays campaign room `s` to its end: random play, the enemy giving up after a few turns, then every reward on offer.
func _room(s: Series, rng: RandomNumberGenerator, h: String) -> String:
	var steps := 0
	while s.stage == Series.STAGE_GAME and steps < 900:
		steps += 1
		var p := _who(s.game)
		var cmd := _random_command(s.game, MatchView.build(s.game, p), rng) if s.game.turn <= 5 else {"t": "concede"}
		if String(cmd["t"]) == "concede":
			p = 1
		var err := s.submit(p, cmd)
		h = _h(h, [p, cmd, err])
		if err != "":
			s.submit(1, {"t": "concede"})
	if s.stage == Series.STAGE_REWARDS:
		for cmd in [{"t": "reward_claim", "index": rng.randi_range(0, 2)}, {"t": "reward_type", "category": Series.REWARD_TYPES[rng.randi_range(0, 4)]},
				{"t": "reward_add", "index": rng.randi_range(0, 2)}, {"t": "reward_heal"}, {"t": "reward_upgrade", "deck_index": rng.randi_range(0, 9)},
				{"t": "reward_upgrade_pick", "index": rng.randi_range(0, 2)}, {"t": "reward_duplicate", "deck_index": rng.randi_range(0, 9)},
				{"t": "reward_remove", "deck_index": 0}, {"t": "reward_finish"}]:
			var err := s.submit(0, cmd)
			h = _h(h, _clean([cmd, err, s.view_for(0).get("rewards", {})]))
	return h


# ---------------------------------------------------------------- the bot in mid-game positions

## A random game in which the bot is asked now and then, for whichever seat has to move, and its answer is noted but not
## played, so the positions stay the random game's.
func _bot_mid_game(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61001 + i * 37
	var m := _random_match(rng, 51000 + i, i, MatchEngine.new())
	var h := ""
	var asked := {}
	var steps := 0
	while m.winner == -1 and m.turn <= 16 and steps < 400:
		steps += 1
		var who := _who(m)
		var kind := String(m.pending.get("kind", "move"))
		# Every ASK_EVERY steps, and the first time each kind of prompt comes up.
		if steps % ASK_EVERY == 0 or not asked.has(kind):
			asked[kind] = int(asked.get(kind, 0)) + 1
			var before := m.log_entries.size()
			var cmd := BotBrain.new(who, i * 100 + steps).decide(m)
			h = _h(h, [steps, who, kind, cmd, m.log_entries.size() - before])
		_step(m, who, rng)
	var kinds := asked.keys()
	kinds.sort()
	_line("bot_mid", i, "t%d s%d asked%d %s" % [m.turn, steps, asked.values().reduce(func(a, b): return a + b, 0), ",".join(kinds)], h)


## Sets `m` up as behaviour_fingerprint.gd does its random games.
func _random_match(rng: RandomNumberGenerator, seed_value: int, i: int, m: MatchEngine) -> MatchEngine:
	m.setup([_deck(rng), _deck(rng)], i % 2, seed_value, {"names": ["A", "B"], "start_hp": 60, "hidden_response_windows": i % 3 == 0, "fatigue_damage": 2})
	return m


## One random command of seat `who`; a refused one is replaced by a plain legal one. False when nothing could be played.
func _step(m: MatchEngine, who: int, rng: RandomNumberGenerator) -> bool:
	if m.submit(who, _random_command(m, MatchView.build(m, who), rng)) == "":
		return true
	if m.pending.is_empty():
		return m.submit(m.active, {"t": "next_phase"}) == ""
	var pd := m.pending
	var k: int = clampi(int(pd["min"]), 0, (pd["options"] as Array).size())
	return m.submit(_who(m), {"t": "choose", "id": pd["id"], "indices": range(k)}) == "" or m.submit(_who(m), {"t": "cancel", "id": pd["id"]}) == ""


# ---------------------------------------------------------------- what neither script reaches

## Plays the first `n` random games of behaviour_fingerprint.gd again, watching which cards they hold and which ops run.
func _coverage(n: int) -> void:
	var ran := {}
	for i in n:
		var rng := RandomNumberGenerator.new()
		rng.seed = 77003 + i * 101
		var m := WatchedMatch.new()
		_random_match(rng, 9001 + i, i, m)
		var steps := 0
		while m.winner == -1 and m.turn <= TURNS and steps < STEPS:
			steps += 1
			for p in 2:
				m.players[p]["ap"] = maxi(int(m.players[p]["ap"]), 4) if i % 4 == 1 and m.pending.is_empty() else m.players[p]["ap"]
			if not _step(m, _who(m), rng):
				break
		for u in m.cards:
			played[int(m.cards[u]["id"])] = true
		ran.merge(m.ran)
	var unseen := []
	for d in CardDB.all():
		var id := int(d["id"])
		if CardScripts.is_implemented(id) and not CardDB.is_disabled(id) and not played.has(id):
			unseen.append(id)
	var never := []
	for method in MatchEngine.new().get_method_list():
		var op := String(method["name"]).trim_prefix("_op_")
		if String(method["name"]).begins_with("_op_") and not ran.has(op) and not (op in never):
			never.append(op)
	never.sort()
	_line("coverage", 0, "cards_never_seen %d" % unseen.size(), ",".join(unseen.map(func(x): return str(x))))
	_line("coverage", 1, "ops_never_run %d of %d" % [never.size(), never.size() + ran.size()], ",".join(never))
