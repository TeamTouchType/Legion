extends SceneTree
## Fingerprint of the game's rules, headless: seeded games whose every command, log line and both seats' views are hashed.
## Two versions of the code that print the same lines play exactly alike, so a refactor can prove it changed nothing.
##
##   godot --headless --path legion -s res://tests/perf/behaviour_fingerprint.gd -- [--games=N] [--from=I] [--bots=N] [--series=N] [--out=PATH]
##
## - games: random legal play with random decks over every implemented card (wide coverage of effects and choices);
## - bots: the bot against itself with no time cap (its decisions);
## - series: full best-of-3 series, deck choice and drafts through rewards (both seats' series views and the save);
## - then the campaign's maps, rooms and series settings, and a summary of every card.
## One line per game: kind, index, result, hash. Identical on every run of the same code.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")
const TURNS := 60
const STEPS := 1500

var opts := {"games": 200, "from": 0, "bots": 12, "series": 8, "out": ""}
var lines: PackedStringArray = []
var played := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	SeriesStore.DIR = "user://test_saves_fingerprint"
	PlayerProgress.persist = false
	CardDB.ensure_loaded()
	BotBudget.no_time_cap()
	var from := int(opts["from"])
	for i in range(from, from + int(opts["games"])):
		_random_game(i)
	for i in range(from, from + int(opts["bots"])):
		_bot_game(i)
	for i in range(from, from + int(opts["series"])):
		_series(i)
	if from == 0:
		_campaign()
		_cards()
	if String(opts["out"]) != "":
		var f := FileAccess.open(String(opts["out"]), FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("FINGERPRINT %d lines, %d cards seen, all %s" % [lines.size(), played.size(), "\n".join(lines).md5_text()])
	quit(0)


## Values drawn from the clock or at random for each run, never from the rules.
const CLOCK_KEYS := ["save_id", "tel_ids", "telemetry_series_id", "saved_at", "client_token"]


func _plain(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			if not (k in CLOCK_KEYS):
				out[k] = _plain(v[k])
		return out
	if v is Array:
		return (v as Array).map(_plain)
	return v


func _h(prev: String, v: Variant) -> String:
	return (prev + var_to_str(_plain(v))).md5_text()


func _line(kind: String, i: int, res: String, hash_text: String) -> void:
	lines.append("%s %d %s %s" % [kind, i, res, hash_text])


func _deck(rng: RandomNumberGenerator) -> Array:
	var by := {}
	for d in CardDB.all():
		if CardScripts.is_implemented(d["id"]) and not CardDB.is_disabled(int(d["id"])):
			var c := String(d["category"])
			if not by.has(c):
				by[c] = []
			by[c].append(int(d["id"]))
	var deck := []
	for c in by:
		var n := 6 if c == "unit" else 3 if c in ["basic_unit", "spell", "trap"] else 2
		for k in n:
			deck.append(by[c][rng.randi_range(0, by[c].size() - 1)])
	return deck


func _who(m: MatchEngine) -> int:
	return int(m.pending["player"]) if not m.pending.is_empty() else m.active


## A random legal command for the seat to move, from its own view (what a player could click).
func _random_command(m: MatchEngine, v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pd: Dictionary = v.get("pending", {})
	if not pd.is_empty():
		var opts_n: Array = pd.get("options", [])
		if bool(pd.get("cancellable", false)) and rng.randf() < 0.1:
			return {"t": "cancel", "id": pd["id"]}
		for attempt in 12:
			var n := rng.randi_range(int(pd.get("min", 1)), mini(int(pd.get("max", 1)), maxi(opts_n.size(), 0)))
			var idx := opts_n.map(func(o): return int(o["i"]))
			var pick := []
			for k in n:
				pick.append(idx.pop_at(rng.randi_range(0, idx.size() - 1)))
			if MatchView.multi_pick_error(pd, pick) == "":
				return {"t": "choose", "id": pd["id"], "indices": pick}
		return {"t": "cancel", "id": pd["id"]} if bool(pd.get("cancellable", false)) else {"t": "choose", "id": pd["id"], "indices": range(maxi(1, int(pd.get("min", 1))))}
	var acts: Array = v.get("actions", []).filter(func(a): return bool(a.get("ok", false)))
	var plays := acts.filter(func(a): return String(a["t"]) != "next_phase")
	if not plays.is_empty() and rng.randf() < 0.82:
		var a: Dictionary = plays[rng.randi_range(0, plays.size() - 1)]
		var cmd := {}
		for k in ["t", "uid", "idx", "stance", "mode", "target", "id"]:
			if a.has(k):
				cmd[k] = a[k]
		return cmd
	return {"t": "next_phase"}


func _random_game(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77003 + i * 101
	var m := MatchEngine.new()
	m.setup([_deck(rng), _deck(rng)], i % 2, 9001 + i, {"names": ["A", "B"], "start_hp": 60, "hidden_response_windows": i % 3 == 0, "fatigue_damage": 2})
	var h := ""
	var steps := 0
	var refused := 0
	while m.winner == -1 and m.turn <= TURNS and steps < STEPS:
		steps += 1
		var who := _who(m)
		for p in 2:
			m.players[p]["ap"] = maxi(int(m.players[p]["ap"]), 4) if i % 4 == 1 and m.pending.is_empty() else m.players[p]["ap"]
		var v := MatchView.build(m, who)
		var cmd := _random_command(m, v, rng)
		var err := m.submit(who, cmd)
		h = _h(h, [who, cmd, err, MatchView.build(m, 0), MatchView.build(m, 1)])
		if err != "":
			refused += 1
			if not m.pending.is_empty():
				var pd := m.pending
				var k: int = clampi(int(pd["min"]), 0, (pd["options"] as Array).size())
				if m.submit(_who(m), {"t": "choose", "id": pd["id"], "indices": range(k)}) != "" and m.submit(_who(m), {"t": "cancel", "id": pd["id"]}) != "":
					break
			else:
				m.submit(m.active, {"t": "next_phase"})
	for u in m.cards:
		var inst: Dictionary = m.cards[u] if m.cards is Dictionary else u
		played[int(inst["id"])] = true
	h = _h(h, [MatchView.build_spectator(m, 0), MatchView.build_spectator(m, 1, 1), m.log_entries])
	_line("random", i, "w%d t%d s%d r%d hp%d/%d" % [m.winner, m.turn, steps, refused, m.players[0]["hp"], m.players[1]["hp"]], h)


func _bot_game(i: int) -> void:
	var starters := Series.load_starters()
	var m := MatchEngine.new()
	var a: Dictionary = starters[i % starters.size()]
	var b: Dictionary = starters[(i * 5 + 3) % starters.size()]
	m.setup([a["main"] + a["extra"], b["main"] + b["extra"]], i % 2, 4200 + i, {"names": ["A", "B"], "start_hp": 60, "hidden_response_windows": false, "fatigue_damage": 2})
	var bots := [BotBrain.new(0, i * 2), BotBrain.new(1, i * 2 + 1)]
	var h := ""
	var steps := 0
	while m.winner == -1 and m.turn <= TURNS and steps < STEPS:
		steps += 1
		var who := _who(m)
		var cmd: Dictionary = bots[who].decide(m)
		if cmd.is_empty():
			break
		var err := m.submit(who, cmd)
		h = _h(h, [who, cmd, err])
		if err != "":
			break
	h = _h(h, [MatchView.build(m, 0), MatchView.build(m, 1), m.log_entries])
	_line("bot", i, "w%d t%d s%d hp%d/%d" % [m.winner, m.turn, steps, m.players[0]["hp"], m.players[1]["hp"]], h)


func _series(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555 + i
	var s := Series.new()
	s.setup({"seed": 310 + i, "best_of": 3, "deck_mode": "draft" if i % 2 == 1 else "starter", "names": ["A", "B"], "mode": ["", "bot", "steam"][i % 3]})
	var bots := [BotBrain.new(0, i * 2 + 1), BotBrain.new(1, i * 2 + 2)]
	var h := ""
	var steps := 0
	while s.stage != Series.STAGE_OVER and steps < 4000:
		steps += 1
		var acted := false
		for p in 2:
			var cmd := {}
			if s.stage == Series.STAGE_GAME:
				if _who(s.game) != p:
					continue
				cmd = _random_command(s.game, MatchView.build(s.game, p), rng) if s.game.turn <= 14 else {"t": "concede"}
			else:
				cmd = bots[p].series_command(s)
			if cmd.is_empty():
				continue
			var err := s.submit(p, cmd)
			h = _h(h, [p, cmd, err])
			if s.stage != Series.STAGE_GAME or steps % 25 == 0:
				h = _h(h, [s.view_for(0), s.view_for(1), s.spectator_view(0), s.to_save() if s.at_checkpoint() else {}])
			if err != "" and s.stage == Series.STAGE_GAME:
				s.submit(p, {"t": "concede"})
			acted = true
			break
		if not acted:
			break
	_line("series", i, "%s %s g%d s%d" % [s.stage, s.scores, s.history.size(), steps], h)


func _campaign() -> void:
	for i in 12:
		var run := CampaignRun.create("RUNABC%d" % (i + 2))
		var h := _h("", [run.map, run.hp, run.gold, run.deck])
		for id in (run.map["rooms"] as Array).size():
			var kind := String(run.room(id).get("kind", ""))
			if kind in ["combat", "elite", "boss", "rest", "draft"]:
				h = _h(h, run.series_config(kind, id))
		_line("campaign", i, run.seed_code, h)


func _cards() -> void:
	var h := ""
	for d in CardDB.all():
		h = _h(h, [Series.card_summary(int(d["id"])), CardScripts.is_implemented(int(d["id"]))])
	_line("cards", 0, str(CardDB.all().size()), h)
