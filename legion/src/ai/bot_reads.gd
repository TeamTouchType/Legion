class_name BotReads
extends RefCounted
## What the bot reads from the opponent's face-down cards: a Trap that could have answered the bot's move and was not
## used is probably not that Trap. Before each move the bot asks the rules, on its belief copy, which Traps would have been
## offered to the opponent had the face-down card been one of them; a card still lying there afterwards becomes
## `missed_trap` times as likely to be each of those (a player may hold a Trap back, so never impossible).
## BotWorlds.sample fills the card with that in mind. Only what the bot's seat can see is used.

## Least a doubt can shrink to.
const FLOOR := 0.02

var w: BotWeights
var me: int
## Face-down card uid -> {trap id: factor}.
var _doubt: Dictionary = {}
## The move just sent: face-down card uid -> the Traps it would have been offered as (many watch only their column).
var _asked: Dictionary = {}


func _init(weights: BotWeights, seat: int) -> void:
	w = weights
	me = seat


## The doubts about the cards still face-down in match copy `m` (BotWorlds.sample).
func doubts(m: MatchEngine) -> Dictionary:
	var out := {}
	for u in _face_down(m):
		if _doubt.has(u):
			out[u] = _doubt[u]
	return out


## Takes in how the last move went: `m` is the match as it is now. A card that is gone or face up is forgotten.
func observe(m: MatchEngine) -> void:
	var there := _face_down(m)
	for u in _doubt.keys():
		if not u in there:
			_doubt.erase(u)
	for u in _asked:
		if not u in there:
			continue
		if not _doubt.has(u):
			_doubt[u] = {}
		for id in _asked[u]:
			_doubt[u][id] = maxf(FLOOR, float(_doubt[u].get(id, 1.0)) * w.missed_trap)
	_asked = {}


## The bot is about to send `cmd` in the position of belief copy `bel`: notes which Traps it gives a chance to.
func ask(bel: MatchEngine, cmd: Dictionary) -> void:
	_asked = {}
	if w.sees_all or w.missed_trap >= 1.0 or cmd.is_empty() or bel.active != me:
		return
	for u in _face_down(bel):
		var traps := []
		for d in CardDB.all():
			var id := int(d["id"])
			if String(d["category"]) == "trap" and CardScripts.is_implemented(id) and _offered(bel, cmd, u, id):
				traps.append(id)
		if not traps.is_empty():
			_asked[u] = traps


## Whether the opponent would be offered Trap `id`, were it the face-down card `u`, when the bot sends `cmd`.
func _offered(bel: MatchEngine, cmd: Dictionary, u: int, id: int) -> bool:
	var sim := bel.clone_for_sim()
	var q := 1 - me
	BotWorlds.make_fresh(sim.cards[u], id)
	sim.players[q]["trap_prompts"] = EffectEngine.TRAP_PROMPT_ELIGIBLE
	if sim.submit(me, cmd) != "" or sim.winner != -1 or sim.pending.is_empty():
		return false
	var pd: Dictionary = sim.pending
	return int(pd["player"]) == q and String(pd["kind"]) == "trap_response" and pd["options"].any(func(o): return int(o["v"]) == u)


## The opponent's cards lying face down that the bot does not know.
func _face_down(m: MatchEngine) -> Array:
	return m.backrow_cards(1 - me).filter(func(u): return not m.is_face_up(u) and not m.seen[me].has(u))
