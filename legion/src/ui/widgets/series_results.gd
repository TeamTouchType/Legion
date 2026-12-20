class_name SeriesResults
extends RefCounted
## The series between and over its games: `model` turns a series view into what the in-game menu's SeriesScoreboard and
## the sidebar show, `game_row` is one finished game as a sidebar row, and the pips are a game won or still to win.
## Display only: everything comes from the series view.

## The colour of each seat (the lobby list and chat use the same, GameChat.SEAT_COLORS).
const SEAT_COLORS := [Color("f0b75e"), Color("79c2f2")]


## The series of `view` as seen by seat `me` (my side drawn on the left):
## {best_of, need, names, scores, results (winner seat per finished game), turns, forfeit (per game),
##  current (index of the game being played or next, -1 once decided), over, winner (seat or -1),
##  leader (seat ahead, -1 when level), me, stage, playing (a game is in progress)}.
static func model(view: Dictionary, me: int) -> Dictionary:
	var best := maxi(1, int(view.get("best_of", 3)))
	var need := int(best / 2.0) + 1
	var hist: Array = view.get("history", [])
	var res := []
	var turns := []
	var forfeits := []
	for h in hist:
		res.append(int(h.get("winner", 0)))
		turns.append(int(h.get("turns", 0)))
		forfeits.append(bool(h.get("forfeit", false)))
	var sc: Array = view.get("scores", [0, 0])
	var scores := [int(sc[0]) if sc.size() > 0 else 0, int(sc[1]) if sc.size() > 1 else 0]
	var stage := String(view.get("stage", ""))
	var forfeit_by := int(view.get("forfeit_by", -1))
	var winner := -1
	if forfeit_by in [0, 1]:
		winner = 1 - forfeit_by
	elif scores[0] >= need or scores[1] >= need:
		winner = 0 if scores[0] > scores[1] else 1
	var over := stage == "over" or winner != -1
	var names: Array = view.get("names", ["Player 1", "Player 2"])
	return {"best_of": best, "need": need, "names": [String(names[0]) if names.size() > 0 else "", String(names[1]) if names.size() > 1 else ""],
		"scores": scores, "results": res, "turns": turns, "forfeit": forfeits,
		"current": -1 if over else mini(res.size(), best - 1), "over": over, "winner": winner,
		"leader": -1 if scores[0] == scores[1] else (0 if scores[0] > scores[1] else 1),
		"me": clampi(me, 0, 1), "stage": stage, "playing": stage == "game"}


## True when `view` is a series worth showing results for (more than one game, not a tutorial).
static func shows_for(view: Dictionary) -> bool:
	return not view.is_empty() and int(view.get("best_of", 1)) > 1 and String(view.get("mode", "")) != "tutorial" \
		and String(view.get("stage", "")) != ""


## One finished game as a sidebar row (between games): its gem in the winner's colour, "Game n",
## the winner and the turns.
static func game_row(game_no: int, winner: int, winner_name: String, turns: int, forfeit: bool, mine: bool) -> Control:
	var row := HBoxContainer.new()
	row.name = "GameRow%d" % game_no
	row.add_theme_constant_override("separation", UIStyle.sp("sm"))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gem := GemDot.new(SEAT_COLORS[clampi(winner, 0, 1)], 9.0)
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(gem)
	var g := UIStyle.label("Game %d" % game_no, 14, Gilt.GOLD, false, true)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(g)
	var w := UIStyle.label(winner_name + (" (you)" if mine else ""), 14, (SEAT_COLORS[clampi(winner, 0, 1)] as Color).lightened(0.3))
	w.add_theme_font_override("font", Gilt.body_font(600))
	w.clip_text = true
	w.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(w)
	var t := UIStyle.label("forfeit" if forfeit else ("turn %d" % turns), 13, Gilt.MUTED)
	t.add_theme_font_override("font", Gilt.label_font(1.0))
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	return row


## A single faceted gem in a small control (sidebar rows).
class GemDot extends Control:
	var col: Color
	var r: float

	func _init(c: Color, radius: float) -> void:
		col = c
		r = radius
		custom_minimum_size = Vector2(radius * 2.0 + 6.0, radius * 2.0 + 4.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		SeriesResults.win_pip(self, size / 2.0, r, col)


## A won game as a gradient diamond in the seat's colour (Gilt redesign, 5 Dec 2026: diamond pips, as the
## designs' score lines; the hexagon is the AP gem's shape). `r` is the pip's half size.
static func win_pip(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var d := r * 2.0
	GiltDraw.diamond(ci, c, d, d, 1.0, [col.lightened(0.45), col, col.darkened(0.45)])


## A game still to win: an empty diamond pip.
static func empty_pip(ci: CanvasItem, c: Vector2, r: float) -> void:
	GiltDraw.empty_pip(ci, c, r * 2.0)
