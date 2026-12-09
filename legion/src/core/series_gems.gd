class_name SeriesGems
extends RefCounted
## The gems an online multiplayer series pays (owner, 9 Dec 2026, batch 4: "a multiplayer match should give you 100
## for a win, and 40 for a loss ... each game in a series should add the 100 or 40 to your total, then at the end of
## the series award them the total amount"). Amounts: GemBank.amount("mp_win") / ("mp_loss").
##
## The running total is the series' own game history (Series.history: one entry per finished game, saved with the
## series), so it accumulates game by game, survives a save and resume, and both seats (host and guest) read the
## same games from their views. Rules:
## - only online series pay (cfg mode "lan" or "steam"); practice against the bot, hot-seat, the tutorial and the
##   campaign pay nothing here (the campaign pays its run, main.gd);
## - a game the opponent forfeits (they left mid-game) counts as a win for the player who stayed;
## - the player who leaves (forfeit_by) is paid nothing: leaving abandons the series' gems;
## - a series that never ends (a lost connection, saved to be resumed) pays nothing until it ends;
## - each seat is paid once per series (payout key = save id + seat, GemBank.add_once), however often its end is
##   shown.

## The series modes that pay gems: online multiplayer (LAN and Steam).
const PAYING_MODES := ["lan", "steam"]
## Fallback amounts when mode_config.json has no "gems" block.
const WIN_FALLBACK := 100
const LOSS_FALLBACK := 40


## True when a series of `mode` (Series.cfg "mode") pays gems.
static func pays(mode: String) -> bool:
	return mode in PAYING_MODES


## Gems of one finished game: a win or a loss.
static func for_game(won: bool) -> int:
	return GemBank.amount("mp_win", WIN_FALLBACK) if won else GemBank.amount("mp_loss", LOSS_FALLBACK)


## Gems seat `seat` has earned so far from `history` (Series.history entries {"winner": seat, ...}).
static func earned(history: Array, seat: int) -> int:
	var n := 0
	for h in history:
		if h is Dictionary and h.has("winner"):
			n += for_game(int(h["winner"]) == seat)
	return n


## The payout key of seat `seat` in the series saved as `save_id`.
static func key(save_id: String, seat: int) -> String:
	return "series:%s:%d" % [save_id, seat]


## What the end of the series in `view` (Series.view_for of the local seat) pays that seat, as PostGameScreen
## options plus "key" (GemBank.add_once): {"won", "gems", "kicker", "left", "score", "right", "key"}. {} when it pays
## nothing: not over, a spectator, not online, the local seat left, or no game was finished.
static func payout(view: Dictionary) -> Dictionary:
	if String(view.get("stage", "")) != Series.STAGE_OVER or bool(view.get("spectator", false)):
		return {}
	if not pays(String(view.get("mode", ""))) or view.has("campaign"):
		return {}
	var me := int(view.get("you", 0))
	var forfeit := int(view.get("forfeit_by", -1))
	if forfeit == me:
		return {}
	var history: Array = view.get("history", [])
	var gems := earned(history, me)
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
		"key": key(String(view.get("save_id", "")), me)}
