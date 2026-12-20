extends RefCounted
## Search budgets for whole bot-vs-bot games in tests. The deep planner stays on and runs every step (beam, greedy line,
## possible worlds, the race, replans), with fewer plans and shorter, fewer playouts, so a game takes seconds. For tests of legal commands and
## finished games; a test of how well the bot plays keeps the product's budgets.
## The time cap is off: the same seed gives the same game however busy the computer is.
## They hold for the bots made after the call.

const SMALL := {"BEAM": 2, "PLANS": 2, "OTHER_IDEAS": 0, "PLAN_SIMS": 200, "REPLAN_PLANS": 1, "RACE_KEEP": [3, 2], "RACE_PLAYS": [1, 1],
	"REPLAN_KEEP": [2], "REPLAN_PLAYS": [1], "TRAP_KEEP": [4], "TRAP_PLAYS": [1], "PLAYOUT_TURNS": 2, "TIME_CAP_MS": 0}


## The product's search with shorter and fewer playouts, for tests of plainly good moves (a kill that is there, a unit
## that would be lost): a decision that needs the full budget to come out right is no plain good move.
const BRISK := {"RACE_PLAYS": [2, 2, 3], "REPLAN_PLAYS": [2, 3], "TRAP_PLAYS": [3, 2], "PLAYOUT_TURNS": 4, "TIME_CAP_MS": 0}


## Turns the planner's budgets down to BRISK until restore().
static func brisk() -> void:
	BotWeights.tune(BRISK)


## Turns the planner's budgets down until restore().
static func small() -> void:
	BotWeights.tune(SMALL)


## Only turns the time cap off (the product's budgets otherwise) until restore().
static func no_time_cap() -> void:
	BotWeights.tune({"TIME_CAP_MS": 0})


## Puts back every weight a test changed. Call it from after_test.
static func restore() -> void:
	BotWeights.untune()
