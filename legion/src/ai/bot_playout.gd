class_name BotPlayout
extends RefCounted
## One possible future: a world (BotWorlds), the bot's plan or answer in it, then both sides' whole turns by quick
## stand-in brains through the real rules until the game ends or `playout_turns` turns have passed. Its result is the
## bot's chance to win from there: 1 or 0 for a finished game, else BotBrain.win_chance of the position.
##
## Every playout has its own two brains, so many can run at once on worker threads (BotRace); they share only the
## weights, which nothing changes.

## Most decisions played in one turn of a playout (safety valve).
const TURN_STEPS := 60

var w: BotWeights
var me: int
## The bot's and the opponent's quick stand-ins.
var mine: BotBrain
var theirs: BotBrain
## Time.get_ticks_usec() after which the playout stops where it is (0 = never).
var deadline := 0


func _init(weights: BotWeights, seat: int, seed_value: int, star: int = -1) -> void:
	w = weights
	me = seat
	mine = BotBrain.new(me, seed_value, w)
	theirs = BotBrain.new(1 - me, seed_value ^ 0x5bd1e995, w)
	mine.fast = true
	theirs.fast = true
	theirs.sees_next_hand = false
	mine.star_card = star


## Plays `opening` ({"steps": a plan's steps} or {"answer": the command answering the pending prompt}) in `world`, then
## on from there. `world` is used up.
func run(world: MatchEngine, opening: Dictionary) -> float:
	if opening.has("answer"):
		if world.submit(me, opening["answer"]) != "":
			return 0.0
		resolve(world, [])
	for st in opening.get("steps", []):
		if world.winner != -1 or world.active != me:
			break
		if world.submit(me, st["cmd"]) != "":
			continue                   # e.g. the attacker fell to a Trap: the rest of the plan goes on
		resolve(world, st["choices"].duplicate(true))
	if opening.has("steps"):
		finish_turn(world, me)
	var last := world.turn + w.playout_turns
	while world.winner == -1 and world.turn < last and not _late():
		play_turn(world)
	return mine.win_chance(world)


## Moves on until seat `p`'s turn ends (or the game does).
func finish_turn(world: MatchEngine, p: int) -> void:
	for i in 6:
		if world.winner != -1 or world.active != p:
			return
		resolve(world, [])
		if world.submit(p, {"t": "next_phase"}) != "":
			return
		resolve(world, [])


## Plays the rest of the turn of the side to move with its stand-in.
func play_turn(world: MatchEngine) -> void:
	var p := world.active
	var b := mine if p == me else theirs
	for i in TURN_STEPS:
		if world.winner != -1 or world.active != p or _late():
			break
		resolve(world, [])
		if world.winner != -1 or world.active != p:
			break
		if world.submit(p, b.best_action(world)) != "" and world.submit(p, {"t": "next_phase"}) != "":
			break
	resolve(world, [])
	if world.winner == -1 and world.active == p:
		finish_turn(world, p)


## Answers every pending prompt in `world`: the bot's from `queue` (its recorded choices) while they fit, else each
## side's stand-in by its quick rules; Trap responses (both sides) by trying each answer once.
func resolve(world: MatchEngine, queue: Array) -> void:
	for i in BotBrain.MAX_RESOLVE_STEPS:
		if world.winner != -1 or world.pending.is_empty():
			return
		var pd: Dictionary = world.pending
		var who := int(pd["player"])
		var cmd := {}
		if who == me and not queue.is_empty():
			var rec: Dictionary = queue.pop_front()
			if String(rec["kind"]) == String(pd["kind"]) and int(rec["n"]) == pd["options"].size():
				cmd = {"t": "choose", "id": pd["id"], "indices": rec["indices"].duplicate()}
			else:
				queue.clear()
		if cmd.is_empty():
			var b := mine if who == me else theirs
			b.forget_search()
			cmd = b.choose(world, 1 if pd["kind"] == "trap_response" else 2)
		if world.submit(who, cmd) != "" and not BotBrain.answer_simply(world, who):
			return


func _late() -> bool:
	return deadline > 0 and Time.get_ticks_usec() > deadline
