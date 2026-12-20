class_name BotRace
extends RefCounted
## Picks the best of a few openings (plans for the rest of the turn, or answers to a prompt) by playing each on in
## possible worlds (BotPlayout). It is a race in rounds: every opening is played a few times, the weaker
## ones drop out, and the playouts left go to the best. In a round every opening meets the same worlds with the same
## stand-in randomness, so openings differ only by what they do.
##
## The playouts of a round run on up to `threads` worker threads. Each is independent and seeded, so the result does not
## depend on how many threads there are; only the time limit (`deadline`) can make two runs differ.

var w: BotWeights
var me: int
var rng: RandomNumberGenerator
## The campaign enemy's main card (BotBrain.star_card).
var star := -1
## Time.get_ticks_usec() after which no new playout starts and running ones stop (0 = never).
var deadline := 0
## Chance to win of each opening after the last run(), playouts and prior together, and its number of playouts.
var values: Array = []
var counts: Array = []
## The openings still in the race at its end, best first.
var finalists: Array = []

var _bel: MatchEngine
var _known: Dictionary
var _pools: Dictionary
var _openings: Array
var _jobs: Array = []


func _init(weights: BotWeights, seat: int, random: RandomNumberGenerator) -> void:
	w = weights
	me = seat
	rng = random


## Races `openings` (BotPlayout.run) from belief copy `bel`. `priors`: each opening's chance to win by the position score
## alone, worth `prior_playouts` playouts. `keep` and `plays`: per round, the most openings in it and the playouts each
## gets. `doubts`: BotWorlds.sample's. `bonus`: a little added to each opening's value, so that openings that win (or
## lose) nearly always are still told apart. Returns the index of the best opening.
func run(bel: MatchEngine, known: Dictionary, openings: Array, priors: Array, keep: Array, plays: Array, doubts: Dictionary = {},
		bonus: Array = []) -> int:
	_bel = bel
	_known = known
	_pools = BotWorlds.background(known, w)
	_openings = openings
	if bonus.is_empty():
		bonus = priors.map(func(_p): return 0.0)
	values = range(openings.size()).map(func(i): return float(priors[i]) + float(bonus[i]))
	counts = []
	var sums := []
	for i in openings.size():
		counts.append(0)
		sums.append(0.0)
	finalists = range(openings.size())
	for r in keep.size():
		finalists.sort_custom(func(a, b): return values[a] > values[b])
		finalists = finalists.slice(0, int(keep[r]))
		if finalists.size() < 2 or _late():
			break
		_jobs = []
		for k in int(plays[r]):
			var world_seed := int(rng.randi())
			for i in finalists:
				_jobs.append({"i": i, "seed": world_seed, "doubts": doubts, "v": -1.0})
		_play_jobs()
		for j in _jobs:
			if j["v"] >= 0.0:
				sums[j["i"]] += j["v"]
				counts[j["i"]] += 1
		for i in finalists:
			values[i] = (sums[i] + w.prior_playouts * float(priors[i])) / (float(counts[i]) + w.prior_playouts) + float(bonus[i])
	finalists.sort_custom(func(a, b): return values[a] > values[b])
	return finalists[0]


func _play_jobs() -> void:
	var threads := mini(w.threads, maxi(1, OS.get_processor_count() / 2))
	EffectEngine.fill_shared_tables()      # no thread may be the first to read a table
	BotLessons.ensure_loaded()
	if threads <= 1 or _jobs.size() < 2:
		for i in _jobs.size():
			_play_job(i)
		return
	var group := WorkerThreadPool.add_group_task(_play_job, _jobs.size(), threads, true, "Bot playouts")
	WorkerThreadPool.wait_for_group_task_completion(group)


## Playout `i` of the round (on a worker thread): it reads only what the race shares and writes only its own job.
func _play_job(i: int) -> void:
	if _late():
		return
	var job: Dictionary = _jobs[i]
	var r := RandomNumberGenerator.new()
	r.seed = job["seed"]
	var world := BotWorlds.sample(_bel, me, _known, r, w, _pools, job["doubts"])
	var p := BotPlayout.new(w, me, int(r.randi() & 0x7fffffff), star)
	p.deadline = deadline
	job["v"] = p.run(world, _openings[job["i"]])


func _late() -> bool:
	return deadline > 0 and Time.get_ticks_usec() > deadline
