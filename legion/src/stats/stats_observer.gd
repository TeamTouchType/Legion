class_name StatsObserver
extends RefCounted
## Feeds PlayerStats from a Series run in this process (the campaign, a network host) through the
## read-only `stats_observer` hooks on Series and GameCore, or from a network client's views.
## It only reads; play never depends on it. The tutorial and (G1, owner 7 Dec 2026) practice games against
## the bot are not recorded: no duel, series or draft pick of a bot series reaches the statistics.
## Campaign games are recorded (owner, 10 Dec 2026) as duels of the player's seat 0, mode "campaign";
## a campaign room is a one-game series, so it adds no series row (it would swell "Series won").
## Card mastery (card collection, 10 Dec 2026, design/card-collection.md) is counted here too, in every real game
## (MASTERY_MODES: Versus Bot / bot practice, online, campaign; not the tutorial nor scripted bot-vs-bot runs, nor a
## Versus Bot series whose deck the player chose for the bot: counts_mastery), for the
## seats played from this computer only: CardCollection.record_play for each card the player plays from the Hand or
## summons from the Extra Deck, record_win for each card of the deck when the player wins a game. A network client
## counts its own seat from its views ("mastery_plays", the game history).

## The observer of the series running here, and the one for a network client.
static var current: StatsObserver = null
static var client: StatsObserver = null

var series: Series
var mode := ""
## Seats played from this computer whose results count (the host's own seat, 0).
var seats: Array = [0]
var engine: Object = null
var started_ms := 0
var duel := {}
## Network client: the last game number recorded, and the series score already counted.
var client_game := -1
var client_series_done := false
var client_sid := ""
## Clock in ms (tests inject a fake one).
var now_ms: Callable = func() -> int: return Time.get_ticks_msec()
## Own-turn timing of the current duel: the seat whose turn runs, when it started, and the totals
## of the turns played from this computer.
var turn_seat := -1
var turn_started := 0
var own_ms := 0
var own_turns := 0
## Network client: the last turn number seen in a view.
var client_turn := -1
## False for a mode that counts card mastery but not statistics (a bot series).
var record_stats := true
## Network client: the mastery plays already counted this game (card id -> plays) and that game's number.
var client_mastery := {}
var client_mastery_game := -1


## Starts recording `s` (the player is seat 0). A series that is not a recorded mode (RECORDED_MODES: the tutorial,
## a bot series, ...) is not recorded; it still stops the recording of an earlier series.
static func attach(s: Series, p_mode: String) -> void:
	if s == null:
		return
	if current != null:
		release(current.series)
	if not recorded_mode(p_mode) and not counts_mastery(s, p_mode):
		return
	var o := StatsObserver.new()
	o.series = s
	o.mode = p_mode
	o.record_stats = recorded_mode(p_mode)
	s.stats_observer = o
	current = o


## The session that ran `s` is over: nothing of it is kept (series and observer hold each other). `client` stays: it knows
## which games of a series were recorded, so a guest who leaves and rejoins never counts one twice.
static func release(s: Series) -> void:
	if s == null or current == null or current.series != s:
		return
	if s.stats_observer == current:
		s.stats_observer = null
	if current.engine != null and current.engine.stats_observer == current:
		current.engine.stats_observer = null
	current.engine = null
	current = null


## The modes whose games count in the player's statistics: online (Steam, LAN) and the campaign (owner, 10 Dec 2026).
## Not the tutorial, nor bot practice (G1); a hot-seat series (mode "local", removed 10 Dec 2026) is never run any more.
const RECORDED_MODES := ["lan", "steam", "campaign"]


## The modes whose games count towards card mastery: every real game (owner, 10 Dec 2026), not the tutorial. A
## scripted series (no mode: dev drivers, perf probes with both seats scripted) is not counted.
const MASTERY_MODES := ["bot", "lan", "steam", "campaign"]


## True for the modes whose games count towards card mastery (MASTERY_MODES).
static func mastery_mode(p_mode: String) -> bool:
	return p_mode in MASTERY_MODES


## True when series `s` run in `p_mode` counts towards card mastery: a MASTERY_MODES mode, and not a bot series whose
## deck the player chose (owner, 11 Dec 2026: "playing a bot when you choose there deck should not count towards card
## progress or gems"; Series.bot_deck_pick; the gems side is SeriesGems.pays_view).
static func counts_mastery(s: Series, p_mode: String) -> bool:
	return mastery_mode(p_mode) and not (s != null and s.bot_deck_pick())


## True for the modes whose games count in the player's statistics (RECORDED_MODES).
static func recorded_mode(p_mode: String) -> bool:
	return p_mode in RECORDED_MODES


## A network client received view `v` (records its finished duels and series).
static func client_view(v: Dictionary, transport: String) -> void:
	if client == null:
		client = StatsObserver.new()
	client.mode = "steam" if transport == "steam" else "lan"
	client._on_view(v)


func on_series_event(s: Series, kind: String, data: Dictionary) -> void:
	if s != series:
		return
	match kind:
		"game_create":
			engine = s.game
			engine.stats_observer = self
			started_ms = now_ms.call()
			_reset_turns()
			duel = {"plays": {}, "summons": 0, "spells": 0, "damage": 0, "best_hit": 0}
		"draft_pick":
			if int(data["p"]) in seats and record_stats:
				PlayerStats.record_draft_pick(int(data["picked"]))
		"draft_done":
			if int(data["p"]) in seats and record_stats:
				PlayerStats.record_draft_done()
		"game_over":
			_finish_duel(s)
		"series_over":
			if mode == "campaign" or not record_stats:
				return   # a campaign room is one duel, already recorded; it is not a series
			var w := 0 if s.scores[0] > s.scores[1] else 1
			PlayerStats.record_series(mode, w in seats, s.scores)


func on_core_event(m: Object, kind: String, data: Dictionary) -> void:
	if m != engine or duel.is_empty():
		return
	var local: bool = int(data.get("p", -1)) in seats
	match kind:
		"turn":
			_turn_begins(int(data["p"]))
		"play":
			if not local or not m.cards.has(int(data["uid"])):
				return
			var id := int(m.cards[int(data["uid"])]["id"])
			CardCollection.record_play(id)            # card mastery: a card played from the Hand
			duel["plays"][str(id)] = int(duel["plays"].get(str(id), 0)) + 1
			if CardDB.has(id) and CardDB.get_def(id)["category"] in ["spell", "trap"]:
				duel["spells"] += 1
		"summon":
			if local:
				duel["summons"] += 1
				if String(data.get("from", "")) == "extra" and m.cards.has(int(data.get("uid", -1))):
					CardCollection.record_play(int(m.cards[int(data["uid"])]["id"]))   # card mastery: an Extra Deck summon
		"hp":
			var dmg := -int(data["d"])
			# Damage to the opponent of the seats played from this computer.
			if dmg > 0 and not (int(data["p"]) in seats):
				duel["damage"] += dmg
				duel["best_hit"] = maxi(int(duel["best_hit"]), dmg)


func _finish_duel(s: Series) -> void:
	if duel.is_empty() or s.game == null:
		return
	var w: int = s.game.winner
	var seat: int = seats[0]
	_turn_begins(-1)
	if w == seat:
		# Card mastery: a win for every card of the deck (once per game, keyed by its telemetry id).
		CardCollection.record_win(s.decks[seat], "g:" + String(s.telemetry_ids.get("game", "")) if s.telemetry_ids.get("game", "") != "" else "")
	if not record_stats:
		duel = {}
		return
	PlayerStats.record_duel({"mode": mode, "won": w == seat,
		"turns": int(s.game.turn), "ms": now_ms.call() - started_ms, "tms": own_ms, "tn": own_turns, "deck": _deck_name(s, seat),
		"cards": _multiset(s.decks[seat]), "plays": duel["plays"],
		"summons": duel["summons"], "spells": duel["spells"], "damage": duel["damage"], "best_hit": duel["best_hit"]})
	duel = {}


func _reset_turns() -> void:
	turn_seat = -1
	turn_started = 0
	own_ms = 0
	own_turns = 0
	client_turn = -1


## Closes the running turn (counted when it was played from this computer) and starts seat
## `p`'s (-1: the duel ended).
func _turn_begins(p: int) -> void:
	var now: int = now_ms.call()
	if turn_seat != -1 and turn_seat in seats:
		own_ms += maxi(0, now - turn_started)
		own_turns += 1
	turn_seat = p
	turn_started = now


static func _deck_name(s: Series, seat: int) -> String:
	if s.seat_deck_mode(seat) == "draft":   # per seat: a hosted lobby may mix a draft and a deck
		return "Draft deck"
	var names = s.get("deck_names")
	if names is Array and seat < names.size() and String(names[seat]) != "":
		return String(names[seat])
	return ""


static func _multiset(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		out[str(int(id))] = int(out.get(str(int(id)), 0)) + 1
	return out


# ------------------------------------------------------------------ network client

## The card ids of the deck in view `v`, those of cards that exist only: the view comes from another player's program. An id
## of a card since replaced counts (CardDB.current_id).
static func deck_of(v: Dictionary) -> Array:
	var out := []
	if v.get("deck") is Array:
		for c in v["deck"]:
			var id = c.get("id") if c is Dictionary else c
			if (id is int or id is float) and CardDB.has(CardDB.current_id(int(id))):
				out.append(int(id))
	return out


func _on_view(v: Dictionary) -> void:
	var tel = v.get("tel_ids", {})
	var sid := String(tel.get("series", "")) if tel is Dictionary else ""
	if sid != client_sid:
		client_sid = sid
		client_game = -1
		client_series_done = false
		client_mastery_game = -1
		client_mastery = {}
		started_ms = 0
		_reset_turns()
	var you := int(v.get("you", 1)) if (v.get("you") is int or v.get("you") is float) else 1
	if not you in [0, 1]:
		return
	_client_mastery(v)
	var hist = v.get("history", [])
	if not (hist is Array) or String(v.get("stage", "")) == "game":
		if String(v.get("stage", "")) == "game":
			if started_ms == 0:
				started_ms = now_ms.call()
				_reset_turns()
			_client_turn(v, you)
		return
	for h in hist:
		if not (h is Dictionary):
			continue
		var g := int(h.get("game", -1))
		if g <= client_game:
			continue
		client_game = g
		var deck := deck_of(v)
		if started_ms > 0:
			_turn_begins(-1)
		if int(h.get("winner", -1)) == you:
			CardCollection.record_win(deck, "g:%s:%d" % [sid, g] if sid != "" else "")   # card mastery
		PlayerStats.record_duel({"mode": mode, "won": int(h.get("winner", -1)) == you, "turns": int(h.get("turns", 0)),
			"ms": (now_ms.call() - started_ms) if started_ms > 0 else 0, "tms": own_ms, "tn": own_turns, "cards": _multiset(deck),
			"deck": "Draft deck" if String(v.get("deck_mode", "")) == "draft" else String(v.get("deck_name", ""))})
		started_ms = 0
		_reset_turns()
	if String(v.get("stage", "")) == "over" and not client_series_done and v.get("scores") is Array:
		var sc: Array = v["scores"]
		if sc.size() == 2:
			client_series_done = true
			PlayerStats.record_series(mode, int(sc[you]) > int(sc[1 - you]), sc)


## Network client: counts the plays of this seat's cards that view `v` shows beyond those already counted this game
## (MatchView "mastery_plays" only ever grows within a game; a new game number starts again from nothing).
func _client_mastery(v: Dictionary) -> void:
	var mv = v.get("match", null)
	if not (mv is Dictionary) or not (mv.get("mastery_plays") is Dictionary):
		return
	var g := int(v.get("game_no", 0)) if (v.get("game_no") is int or v.get("game_no") is float) else 0
	if g != client_mastery_game:
		client_mastery_game = g
		client_mastery = {}
	var fresh := {}
	var mp: Dictionary = mv["mastery_plays"]
	for k in mp:
		var n = mp[k]
		if not (n is int or n is float) or not String(k).is_valid_int():
			continue
		var d := int(n) - int(client_mastery.get(String(k), 0))
		if d > 0 and d <= 100:
			fresh[int(String(k))] = d
		client_mastery[String(k)] = maxi(int(n), int(client_mastery.get(String(k), 0)))
	if not fresh.is_empty():
		CardCollection.record_plays(fresh)


## Network client: a new turn number in the match view starts that seat's turn (only this
## seat's own turns are counted).
func _client_turn(v: Dictionary, you: int) -> void:
	seats = [you]
	var mv = v.get("match", null)
	if not (mv is Dictionary) or not (mv.get("turn") is int or mv.get("turn") is float):
		return
	var t := int(mv["turn"])
	if t != client_turn and (mv.get("active") is int or mv.get("active") is float):
		client_turn = t
		_turn_begins(int(mv["active"]))
