extends SceneTree
## Campaign deck arena (headless, development only; owner 9 Dec 2026, batch 4): checks the difficulty curve of
## the campaign's enemy decks (data/campaign_decks.json) with bot-vs-bot games.
##
##   godot --headless --path legion -s res://src/dev/campaign_deck_arena.gd -- --suite=player --out=/abs/file.jsonl
##
## Suites (--suite=all runs every one):
##   scores  BotDeckScore of every campaign deck and of the modelled player deck at each floor (no games).
##   player  a modelled player deck at floor N (see player_deck) against every deck of tier N (13 = bosses).
##   ladder  each combat deck of tier N against each combat deck of tier N + 2.
##   elite   each elite deck against each combat deck of its own tier.
##   boss    each boss against each tier 12 deck.
##   pairs   ladder, elite and boss together.
## Options: --decks=res://... (default res://data/campaign_decks.json), --players=K (player decks per floor, default
## 4), --games=G (games per pairing, alternating who goes first, default 2), --seed=S, --part=i --parts=n (split the
## jobs over n processes), --tiers=a-b (player and elite suites: only these floors), --out=PATH (one JSON line per game; printed when absent), --deep (bot v2 planner on; off
## by default: the one-move bot is about 100x faster and plays both seats alike).
##
## The player model: the campaign draft (4 copies of a random basic unit, then 1 of 3 Units, Spells, Traps and
## Powers, each pick the best by BotDeckScore), then for each floor passed a room drawn with the map's weights:
## a fight offers 1 of 3 cards of a beaten deck of that floor (spoils) and its gold buys Draft a card picks (type at
## random, 1 of 3) at 100 each, one Remove (a basic unit, from floor 4 while more than 2 are left) per room; a rest
## duplicates the best card when 200 gold is left. Upgrades and Heal are not modelled; HP starts at 60.

const TURN_LIMIT := 150
const STEP_LIMIT := 6000
const ROOM_W := {"combat": 0.62, "unknown": 0.16, "elite": 0.11, "rest": 0.11}
const GOLD := {"combat": 200, "elite": 400, "unknown": 200}
const DRAFT_W := {"unit": 0.35, "spell": 0.2, "trap": 0.15, "power": 0.1, "extra": 0.2}

var deck_score := BotDeckScore.new(BotWeights.new())
var opts := {"tiers": "1-13", "suite": "all", "decks": "res://data/campaign_decks.json", "players": 4, "games": 2, "seed": 1,
	"part": 0, "parts": 1, "out": "", "deep": false}
var decks: Array = []
var by_tier := {}        # tier -> {"combat": [deck], "elite": [deck], "boss": [deck]}
var pools := {}          # draft category -> offerable ids
var basics: Array = []
var out_file: FileAccess
var job_index := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() == 2 else true
	print("ARENA init")
	_run.call_deferred()


func _run() -> void:
	print("ARENA run start")
	CardDB.ensure_loaded()
	if not opts["deep"]:
		BotWeights.tune({"DEEP": 0})
	var f := FileAccess.open(String(opts["decks"]), FileAccess.READ)
	decks = JSON.parse_string(f.get_as_text())["decks"]
	for d in decks:
		var t := int(d["tier"])
		if not by_tier.has(t):
			by_tier[t] = {"combat": [], "elite": [], "boss": []}
		by_tier[t][String(d["kind"])].append(d)
	for cat in ["unit", "spell", "trap", "power", "extra"]:
		pools[cat] = []
	for d in CardDB.all():
		var id := int(d["id"])
		var c := String(d["category"])
		if c == "basic_unit":
			basics.append(id)
		elif CardOffers.is_offerable(id):
			pools["extra" if CardDB.is_extra_category(c) else c].append(id)
	if String(opts["out"]) != "":
		out_file = FileAccess.open(String(opts["out"]), FileAccess.WRITE)
	var suite := String(opts["suite"])
	var t0 := Time.get_ticks_msec()
	print("ARENA loaded %d decks, suite %s" % [decks.size(), suite])
	if suite in ["scores", "all"]:
		_suite_scores()
	if suite in ["player", "all"]:
		_suite_player()
	if suite in ["ladder", "pairs", "all"]:
		_suite_ladder()
	if suite in ["elite", "pairs", "all"]:
		_suite_elite()
	if suite in ["boss", "pairs", "all"]:
		_suite_boss()
	if out_file != null:
		out_file.close()
	print("CAMPAIGN ARENA DONE part %s/%s in %.1f s" % [opts["part"], opts["parts"], (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


func _ids(d: Dictionary) -> Array:
	return (d["main"] + d["extra"]).map(func(i): return int(i))


func _emit(rec: Dictionary) -> void:
	var line := JSON.stringify(rec)
	if out_file != null:
		out_file.store_line(line)
		out_file.flush()
	else:
		print(line)


## True when this process owns the next job (jobs are dealt round-robin over --parts processes).
func _mine() -> bool:
	var ok := job_index % int(opts["parts"]) == int(opts["part"])
	job_index += 1
	return ok


func _suite_scores() -> void:
	if int(opts["part"]) != 0:
		return
	for d in decks:
		_emit({"suite": "scores", "deck": d["id"], "tier": int(d["tier"]), "kind": d["kind"], "score": deck_score.score(_ids(d)),
			"size": _ids(d).size()})
	for fl in range(1, 14):
		for k in int(opts["players"]):
			var pd := player_deck(fl, _player_seed(fl, k))
			_emit({"suite": "scores", "deck": "player-f%02d-%d" % [fl, k], "tier": fl, "kind": "player", "score": deck_score.score(pd),
				"size": pd.size(), "cards": pd})


## True when tier `t` is inside --tiers=a-b (default 1-13; the player and elite suites only).
func _in_tiers(t: int) -> bool:
	var ab := String(opts["tiers"]).split("-")
	return t >= int(ab[0]) and t <= int(ab[ab.size() - 1])


func _player_seed(fl: int, k: int) -> int:
	return int(opts["seed"]) * 7919 + fl * 101 + k


func _suite_player() -> void:
	for fl in range(1, 14):
		if not _in_tiers(fl):
			continue
		var foes: Array = by_tier[fl]["combat"] + by_tier[fl]["elite"] + by_tier[fl]["boss"]
		for k in int(opts["players"]):
			var pd: Array = []
			for foe in foes:
				for g in int(opts["games"]):
					if not _mine():
						continue
					if pd.is_empty():
						pd = player_deck(fl, _player_seed(fl, k))
					var seed_value := _player_seed(fl, k) * 1000 + foes.find(foe) * 10 + g
					var r := play(pd, _ids(foe), (g + k + foes.find(foe)) % 2, seed_value, [-1, int(foe["main_card"])])
					_emit({"suite": "player", "tier": fl, "player": k, "foe": foe["id"], "kind": foe["kind"], "game": g,
						"player_won": r["winner"] == 0, "draw": r["winner"] == -1, "turns": r["turns"], "hp": r["hp"]})


func _pair_suite(name: String, pairs: Array) -> void:
	for pr in pairs:
		for g in int(opts["games"]):
			if not _mine():
				continue
			var a: Dictionary = pr[0]
			var b: Dictionary = pr[1]
			var seed_value := int(opts["seed"]) * 100003 + job_index * 7 + g
			var r := play(_ids(a), _ids(b), (g + job_index) % 2, seed_value, [int(a["main_card"]), int(b["main_card"])])
			_emit({"suite": name, "a": a["id"], "b": b["id"], "tier_a": int(a["tier"]), "tier_b": int(b["tier"]), "game": g,
				"a_won": r["winner"] == 0, "draw": r["winner"] == -1, "turns": r["turns"]})


func _suite_ladder() -> void:
	var pairs := []
	for t in range(1, 11):
		for a in by_tier[t]["combat"]:
			for b in by_tier[t + 2]["combat"]:
				pairs.append([a, b])
	_pair_suite("ladder", pairs)


func _suite_elite() -> void:
	var pairs := []
	for t in range(1, 13):
		if not _in_tiers(t):
			continue
		for a in by_tier[t]["elite"]:
			for b in by_tier[t]["combat"]:
				pairs.append([a, b])
	_pair_suite("elite", pairs)


func _suite_boss() -> void:
	var pairs := []
	for a in by_tier[13]["boss"]:
		for b in by_tier[12]["combat"] + by_tier[12]["elite"]:
			pairs.append([a, b])
	_pair_suite("boss", pairs)


# ---------------------------------------------------------------- the player model

## A modelled player deck on arriving at floor `fl` (1 = the first fight; 13 = the boss).
func player_deck(fl: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: int = basics[rng.randi_range(0, basics.size() - 1)]
	var deck := [b, b, b, b]
	for cat in ["unit", "spell", "trap", "power"]:
		deck.append(_best(deck, _offer(pools[cat], 3, rng)))
	var gold := 0
	for f in range(1, fl):
		var kind := _room_kind(f, rng)
		gold += int(GOLD.get(kind, 0))
		if kind in ["combat", "elite"]:
			var beaten: Array = by_tier[f][kind]
			var foe: Dictionary = beaten[rng.randi_range(0, beaten.size() - 1)]
			var spoil_pool := []
			for id in _ids(foe):
				if CardDB.get_def(id)["category"] != "basic_unit" and CardOffers.is_offerable(id) and not (id in spoil_pool):
					spoil_pool.append(id)
			if not spoil_pool.is_empty():
				deck.append(_best(deck, _offer(spoil_pool, 3, rng)))
		elif kind == "rest" and gold >= 200:
			var cands := deck.filter(func(i): return CardDB.get_def(int(i))["category"] != "basic_unit")
			if not cands.is_empty():
				deck.append(_best(deck, cands))
				gold -= 200
		if kind == "rest":
			continue
		var removed := false
		while gold >= 100:
			gold -= 100
			if not removed and f >= 4 and deck.count(b) > 2:
				deck.erase(b)
				removed = true
				continue
			var cat := _weighted(DRAFT_W, rng)
			deck.append(_best(deck, _offer(pools[cat], 3, rng)))
	return deck


func _room_kind(f: int, rng: RandomNumberGenerator) -> String:
	if f == 1:
		return "combat"
	var w := ROOM_W.duplicate()
	if f < 4:
		w.erase("elite")
		w.erase("rest")
	return _weighted(w, rng)


func _weighted(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var tot := 0.0
	for k in w:
		tot += float(w[k])
	var x := rng.randf() * tot
	for k in w:
		x -= float(w[k])
		if x <= 0.0:
			return String(k)
	return String(w.keys()[-1])


func _offer(pool: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var p := pool.duplicate()
	var out := []
	while out.size() < n and not p.is_empty():
		out.append(p.pop_at(rng.randi_range(0, p.size() - 1)))
	return out


func _best(deck: Array, offer: Array) -> int:
	var best := int(offer[0])
	var best_s := -INF
	for id in offer:
		var s := deck_score.score(deck + [int(id)])
		if s > best_s:
			best_s = s
			best = int(id)
	return best


# ---------------------------------------------------------------- one game

## Plays decks[0] (seat 0) against decks[1] (seat 1) with seat `first` to start. Returns {winner, turns, hp}.
## `stars`: each seat's main card (BotBrain.star_card, as the campaign's enemy bot plays it); -1 for none.
func play(deck0: Array, deck1: Array, first: int, seed_value: int, stars: Array = [-1, -1]) -> Dictionary:
	var m := MatchEngine.new()
	m.setup([deck0.duplicate(), deck1.duplicate()], first, seed_value, {"names": ["Player", "Enemy"], "start_hp": 60,
		"hidden_response_windows": false, "fatigue_damage": 2})
	var brains := [BotBrain.new(0, seed_value * 2 + 1), BotBrain.new(1, seed_value * 2 + 2)]
	for p in 2:
		brains[p].star_card = int(stars[p])
	var steps := 0
	var per_turn := 0
	var last_turn := -1
	while m.winner == -1 and m.turn <= TURN_LIMIT and steps < STEP_LIMIT:
		steps += 1
		var who := m.active if m.pending.is_empty() else int(m.pending["player"])
		if m.turn != last_turn:
			last_turn = m.turn
			per_turn = 0
		per_turn += 1
		var cmd: Dictionary = brains[who].decide(m)
		if cmd.is_empty():
			break
		if per_turn > 80 and m.pending.is_empty():
			cmd = {"t": "next_phase"}
		if m.submit(who, cmd) != "":
			_recover(m, who)
	return {"winner": m.winner, "turns": m.turn, "hp": [m.players[0]["hp"], m.players[1]["hp"]]}


func _recover(m: MatchEngine, who: int) -> void:
	if not m.pending.is_empty() and int(m.pending["player"]) == who:
		if m.pending["cancellable"] and m.submit(who, {"t": "cancel", "id": m.pending["id"]}) == "":
			return
		var k: int = clampi(int(m.pending["min"]), 1, maxi(1, m.pending["options"].size()))
		m.submit(who, {"t": "choose", "id": m.pending["id"], "indices": range(k)})
	elif m.pending.is_empty() and m.active == who:
		m.submit(who, {"t": "next_phase"})
