class_name HistoryFixtures
extends RefCounted
## Sample game history records (RunHistory's record shape) for the History screen's tests and screenshot drivers:
## seven records like the designs' list (campaign runs won, lost and abandoned, duel series won and lost). Fixed ids,
## times and decks: the same every run. Dev only; the game never shows these.

## 9 Dec 2026, 18:00 UTC, and a day in seconds.
const T0 := 1796839200
const DAY := 86400
## A campaign deck (28 cards) and a duel deck (26 cards); the cards are named in data/cards.json.
const CAMPAIGN_DECK := [72, 35, 18, 13, 33, 189, 216, 99, 68, 24, 39, 214, 17, 29, 38, 187, 20, 207, 135, 102,
	1, 1, 2, 2, 3, 3, 4, 4]
## The fight rooms' map cards, in path order (units named in data/cards.json).
const ROOM_ARTS := [35, 13, 99, 216, 135, 72, 102, 18, 39, 207, 68, 33, 24]
const DUEL_DECK := [13, 18, 205, 60, 216, 97, 33, 34, 27, 32, 78, 31, 162, 73, 71, 28, 69, 70, 76, 100,
	1, 1, 2, 2, 3, 3]


## The seven records, newest first.
static func sample() -> Array:
	return [campaign("victory", 0), series_record("defeat", 1, "The Ashen Court", 3, [0, 1, 0]),
		campaign("defeat", 2), series_record("victory", 3, "Mira", 3, [1, 0, 1]), campaign("abandoned", 4),
		series_record("victory", 5, "Bot", 5, [1, 1, 0, 1], "bot"), campaign("victory", 7)]


## A campaign record `days_ago` days before T0 ending as `result`.
static func campaign(result: String, days_ago: int) -> Dictionary:
	var path := ["combat", "unknown", "combat", "rest", "elite", "combat", "combat", "unknown", "elite", "rest", "combat",
		"elite", "boss"]
	var floor := 12
	match result:
		"defeat":
			path = path.slice(0, 6)
			floor = 6
		"abandoned":
			path = path.slice(0, 3)
			floor = 3
	var elites := path.filter(func(k): return k == "elite").size()
	# The card each room showed on the map (owner, 14 Dec 2026, #30): a fight's deck card, -1 for a ? or rest room.
	var arts: Array = []
	for i in path.size():
		arts.append(-1 if String(path[i]) in ["unknown", "rest"] else int(ROOM_ARTS[i % ROOM_ARTS.size()]))
	return {"id": "c:FIXTURE%d:%d" % [days_ago, T0 - days_ago * DAY], "kind": "campaign", "result": result,
		"t": T0 - days_ago * DAY, "secs": 2520 - days_ago * 60, "title": CampaignRun.TITLE,
		"gems": {"victory": 120, "defeat": 45, "abandoned": 15}[result], "deck": CAMPAIGN_DECK.duplicate(), "upgrades": [],
		"seed": "FIXT%04d" % days_ago, "floor": floor, "floors": 12, "hp": {"victory": 31, "defeat": 0, "abandoned": 52}[result],
		"max_hp": 60, "elites": elites, "path": path, "arts": arts, "boss": "Zorath", "foe": "Rotmaw Brood" if result == "defeat" else ""}


## A duel series record vs `opp` (best of `bo`) whose games went `wins` (1 won, 0 lost), `days_ago` days before T0.
static func series_record(result: String, days_ago: int, opp: String, bo: int, wins: Array, mode: String = "steam") -> Dictionary:
	var games: Array = []
	var me := 0
	var them := 0
	var evs := [["draft"], ["remove"], ["draft", "upgrade"], ["duplicate"]]
	var mvps := [13, 18, 205, 97]
	for i in wins.size():
		var won := int(wins[i]) == 1
		if won:
			me += 1
		else:
			them += 1
		games.append({"won": won, "hp": [18 - i * 4, 0] if won else [0, 22 - i * 8], "turns": 9 + i * 2,
			"mvp": mvps[i % mvps.size()], "events": evs[i % evs.size()] if i < wins.size() - 1 else [], "forfeit": false})
	return {"id": "s:fixture%d" % days_ago, "kind": "series", "result": result, "t": T0 - days_ago * DAY - 3600,
		"secs": 1860 + days_ago * 120, "title": "vs " + opp, "gems": (me * 100 + them * 40) if mode == "bot" else 0,
		"deck": DUEL_DECK.duplicate(), "upgrades": [], "opp": opp, "mode": mode, "best_of": bo, "score": [me, them],
		"art": 78 if result == "defeat" else 27, "deck_name": "Draft deck", "games": games}
