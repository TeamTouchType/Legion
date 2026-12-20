class_name SeriesGems
extends RefCounted
## The gems a series pays, per game: GemBank.amount("mp_win") for a win and "mp_loss" for a loss (their names are from the
## time online series paid too). They are added up game by game and awarded at the end of the series.
##
## Only a series against the bot pays, and only when the bot picked its own deck to match the player's (BotDrafter), so the
## player can not choose an easy opponent. Series against a friend (LAN, Steam), the tutorial and the campaign's rooms pay
## nothing here (a campaign pays its run: CampaignRun). Only the player's seat is paid.
##
## The running total is the series' own game history (Series.history: one entry per finished game, saved with the
## series), so it accumulates game by game and survives a save and resume. Rules:
## - a game the opponent forfeits (they left mid-game) counts as a win for the player who stayed;
## - every finished game is banked on any way out (`bank`: the game screen closing, leaving or quitting mid-series, Save and
##   quit, closing the window), the game the leaver walked out of excepted; the end of the series shows the post-game
##   screen for what is still owed;
## - each game is paid once per seat (payout key = save id + seat + game, GemBank.add_once_many), however often it is
##   banked or its end shown; a series paid whole under the older one-key rule (`key`) pays nothing more.

## The seat a bot series pays: the player's (the bot plays seat 1).
const BOT_PLAYER_SEAT := 0
## The warning of the Versus Bot panel while "Choose the bot's deck" is on (owner's words, 10 Dec 2026, #19; owner,
## 11 Dec 2026: such a duel gives no card mastery progress either, StatsObserver.counts_mastery, "make sure the tooltip
## thing says so").
const NO_GEMS_WARNING := "You will not earn gems or card progress from this duel"
## Fallback amounts when mode_config.json has no "gems" block.
const WIN_FALLBACK := 200
const LOSS_FALLBACK := 80


## True when series view `view` (Series.view_for of the local seat) pays that seat: a series against the bot, whose deck
## the bot picked itself, seen from the player's own seat (not a campaign room, not a spectator).
static func pays_view(view: Dictionary) -> bool:
	return String(view.get("mode", "")) == "bot" and not bool(view.get("bot_deck_pick", false)) \
		and int(view.get("you", -1)) == BOT_PLAYER_SEAT and not view.has("campaign") and not bool(view.get("spectator", false))


## Gems of one finished game: a win or a loss.
static func for_game(won: bool) -> int:
	return GemBank.amount("mp_win", WIN_FALLBACK) if won else GemBank.amount("mp_loss", LOSS_FALLBACK)


## Gems seat `seat` has earned so far from `history` (Series.history entries {"winner": seat, ...}); a game this seat
## forfeited (left mid-game) earns it nothing.
static func earned(history: Array, seat: int) -> int:
	var n := 0
	for h in history:
		if _counts(h, seat):
			n += for_game(int(h["winner"]) == seat)
	return n


## True when history entry `h` pays seat `seat`: a finished game it did not walk out of.
static func _counts(h: Variant, seat: int) -> bool:
	if not (h is Dictionary and h.has("winner")):
		return false
	return not (bool(h.get("forfeit", false)) and int(h["winner"]) != seat)


## The payout key of game `i` (its index in Series.history) for seat `seat` of the series saved as `save_id`.
static func game_key(save_id: String, seat: int, i: int) -> String:
	return "series:%s:%d:g%d" % [save_id, seat, i]


## What series view `view` (Series.view_for of the local seat) owes that seat now: {game key: gems} for every finished
## game not yet paid. {} for a series that does not pay that seat (pays_view), a view without a save id or a seat, or a
## series already paid whole under the older one-key rule.
static func owed(view: Dictionary) -> Dictionary:
	if not pays_view(view):
		return {}
	var me := int(view.get("you", -1))
	var sid := String(view.get("save_id", ""))
	if me < 0 or me > 1 or sid == "":
		return {}
	var paid := GemBank.paid_keys()
	if paid.has(key(sid, me)):
		return {}
	var out := {}
	var history: Array = view.get("history", [])
	for i in history.size():
		if not _counts(history[i], me):
			continue
		var k := game_key(sid, me, i)
		if not paid.has(k):
			out[k] = for_game(int(history[i]["winner"]) == me)
	return out


## Banks what `view` owes its seat (owed) with no screen; returns the gems added. Safe to call on every way out: a game
## is never paid twice.
static func bank(view: Dictionary) -> int:
	var o := owed(view)
	return 0 if o.is_empty() else GemBank.add_once_many(o)


## True when the series in `view` ended with gems for the local seat (whether paid yet or not): over, paying that seat
## (pays_view), this seat stayed, and a game it did not walk out of was finished. The series result's head follows it.
static func ends_with_gems(view: Dictionary) -> bool:
	if String(view.get("stage", "")) != Series.STAGE_OVER or not pays_view(view):
		return false
	var me := int(view.get("you", 0))
	return int(view.get("forfeit_by", -1)) != me and earned(view.get("history", []), me) > 0


## The payout key of seat `seat` in the series saved as `save_id`.
static func key(save_id: String, seat: int) -> String:
	return "series:%s:%d" % [save_id, seat]


## What the end of the series in `view` (Series.view_for of the local seat) pays that seat, as PostGameScreen
## options plus "key" (the series' key) and "keys" (owed: the games still unpaid, which the screen pays):
## {"won", "gems", "kicker", "left", "score", "right", "key", "keys"}. {} when it pays nothing: not over, a series that
## does not pay this seat (pays_view), the local seat left (its games were banked as it left), or nothing is owed (no
## game finished, or every game already banked).
static func payout(view: Dictionary) -> Dictionary:
	if String(view.get("stage", "")) != Series.STAGE_OVER or not pays_view(view):
		return {}
	var me := int(view.get("you", 0))
	var forfeit := int(view.get("forfeit_by", -1))
	if forfeit == me:
		return {}
	var history: Array = view.get("history", [])
	var keys := owed(view)
	var gems := 0
	for k in keys:
		gems += int(keys[k])
	if gems <= 0:
		return {}
	var scores: Array = view.get("scores", [0, 0])
	var names: Array = view.get("names", ["", ""])
	var won: bool = forfeit == 1 - me or (forfeit == -1 and int(scores[me]) > int(scores[1 - me]))
	var bo := int(view.get("best_of", 3))
	# A single game (best of 1): no kicker and "You VS <opponent>" (design review 1, M2: "GAME 1 · BEST OF 1" and a
	# "0 — 1" under DEFEAT only repeat the title).
	return {"won": won, "gems": gems,
		"kicker": "" if bo <= 1 else "GAME %d · BEST OF %d" % [history.size(), bo],
		"left": "You", "score": "vs" if bo <= 1 else "%d — %d" % [int(scores[me]), int(scores[1 - me])],
		"right": String(names[1 - me]) if names.size() == 2 else "",
		"key": key(String(view.get("save_id", "")), me), "keys": keys}
