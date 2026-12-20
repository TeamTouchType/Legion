class_name BotLessons
extends RefCounted
## What the bot learned from thousands of its own games (data/bot_lessons.json, made by tools/fit_bot_lessons.py from
## tests/perf/bot_lessons.gd): what the hand-written position score misses, in its points, and how much a copy of a card
## helps a deck win. The score counts every set card and every Power alike; here each has its own worth.
##
## These are for judging who is winning (a playout that stops before the game ends: BotBrain.win_chance), never for
## choosing between single moves: they hold what winning boards look like, not what makes a board win, and a bot that
## picks its moves by them plays clearly worse (19 Dec 2026: 36 to 52% of 960 games against the same bot without them).

const PATH := "res://data/bot_lessons.json"
## HP scale of the danger curve the lesson "low_hp" was fitted on (tools/fit_bot_lessons.py, low_hp).
const LOW_HP_SCALE := 14.0

static var _board: Dictionary = {}
static var _plain: Dictionary = {}
## Card id -> points on the Field; card id -> log-odds of winning per copy in a deck.
static var _cards: Dictionary = {}
static var _deck: Dictionary = {}
static var _facts: Dictionary = {}


## Reads the data file (once). Called before worker threads read the lessons.
static func ensure_loaded() -> void:
	if not _board.is_empty():
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not (raw is Dictionary):
		push_error("bot_lessons.json is missing or malformed")
		raw = {"board": {"points_per_e": 61.0, "even": 54.0, "to_move": 0.0, "facts": {}, "cards": {}},
			"score": {"points_per_e": 61.0, "even": 54.0, "to_move": 0.0}, "deck": {}}
	var cards := {}
	for id: String in raw["board"]["cards"]:
		cards[int(id)] = float(raw["board"]["cards"][id])
	var deck := {}
	for id: String in raw["deck"]:
		deck[int(id)] = float(raw["deck"][id])
	_cards = cards
	_deck = deck
	_facts = raw["board"]["facts"]
	_plain = raw["score"]
	_board = raw["board"]


## Points to add to the position score of `m` to judge who is winning, from seat `me`'s side. `units`: the records of
## the units on the Field (BotForecast.snapshot).
static func points(m: MatchEngine, me: int, units: Array) -> float:
	ensure_loaded()
	return _side(m, me, units) - _side(m, 1 - me, units)


## Chance to win (0..1) a position score with its lessons (`learned`) or without them stands for; `to_move`: it is that
## seat's turn.
static func chance(score: float, to_move: bool, learned: bool) -> float:
	ensure_loaded()
	var fit: Dictionary = _board if learned else _plain
	var x: float = (score + float(fit["even"]) + (float(fit["to_move"]) if to_move else 0.0)) / float(fit["points_per_e"])
	return 1.0 / (1.0 + exp(clampf(-x, -30.0, 30.0)))


## Log-odds of winning a copy of card `id` adds to its deck (0: unknown).
static func deck_worth(id: int) -> float:
	ensure_loaded()
	return _deck.get(id, 0.0)


static func _side(m: MatchEngine, p: int, records: Array) -> float:
	var pl: Dictionary = m.players[p]
	var v := 0.0
	var units := 0
	var atk := 0
	var def := 0
	var best := 0
	var guarded := 0
	for r in records:
		if int(r["p"]) != p:
			continue
		units += 1
		atk += int(r["atk"])
		def += int(r["def"])
		best = maxi(best, int(r["atk"]))
		guarded += int(m.is_protected(r["u"]))
		v += _cards.get(int(m.cards[r["u"]]["id"]), 0.0)
	for zone in ["powers", "backrow"]:
		for u in pl[zone]:
			if u != -1 and not m.cards[u].get("hidden", false):
				v += _cards.get(int(m.cards[u]["id"]), 0.0)
	var cards := 0
	var worth := 0.0
	for zone in ["hand", "draw", "spent"]:
		for u in pl[zone]:
			cards += 1
			if not m.cards[u].get("hidden", false):
				worth += _deck.get(int(m.cards[u]["id"]), 0.0)
	var hp := maxf(0.0, float(pl["hp"]))
	v += _fact("hp") * float(pl["hp"]) + _fact("low_hp") * (1.0 - exp(-hp / LOW_HP_SCALE)) + _fact("units") * units
	v += _fact("atk") * atk + _fact("def") * def + _fact("best_atk") * best + _fact("guarded") * guarded
	v += _fact("extra") * pl["extra"].size() + _fact("cards") * cards + _fact("deck") * worth / maxf(1.0, float(cards))
	return v


static func _fact(name: String) -> float:
	return _facts.get(name, 0.0)
