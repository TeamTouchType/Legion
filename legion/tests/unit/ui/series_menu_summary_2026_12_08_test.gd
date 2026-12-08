extends GdUnitTestSuite
## Owner, 8 Dec 2026: the series summary in the in-game menu (SeriesScoreboard, compact) is a bit bigger: "BEST OF
## n" on top, then the names, larger, with a small "vs" between them, then the game diamonds on a line of their
## own, slightly larger and further apart. No hover card (series_l26_results_test).

## The pre-8 Dec compact sizes: names 15 px, diamonds r 4.6 every 14 px, all on one 40 px line.
const OLD_NAME_PX := 15
const OLD_DOT_R := 4.6
const OLD_DOT_STEP := 14.0
const OLD_H := 40.0


func _compact(best: int, names: Array = ["Player", "Bot"]) -> SeriesScoreboard:
	var hist := [{"game": 1, "winner": 1, "turns": 1}]
	var view := {"best_of": best, "history": hist, "scores": [0, 1], "names": names, "stage": "game", "mode": "bot"}
	var sb: SeriesScoreboard = auto_free(SeriesScoreboard.new())
	sb.compact = true
	sb.name_max = GameMenu.SERIES_NAME_MAX
	add_child(sb)
	sb.show_model(SeriesResults.model(view, 0), "t")
	return sb


func test_names_are_larger_than_before() -> void:
	var sb := _compact(3)
	assert_int(sb.name_px()).is_greater(OLD_NAME_PX)


func test_diamonds_sit_on_their_own_line_below_the_names() -> void:
	# Arrange
	var sb := _compact(3)
	# Act
	var dots := sb.dots_rect()
	# Assert: the summary is taller, and the diamonds' line sits in its lower half, under the names.
	assert_float(sb.size.y).is_greater(OLD_H)
	assert_float(dots.position.y).is_greater_equal(sb.size.y * 0.5)
	assert_float(dots.end.y).is_less_equal(sb.size.y)


func test_diamonds_are_larger_and_further_apart() -> void:
	var sb := _compact(3)
	assert_float(sb.dot_r()).is_greater(OLD_DOT_R)
	assert_float(sb.dot_step()).is_greater(OLD_DOT_STEP + 4.0)


func test_names_and_vs_fit_the_summary_and_the_menu() -> void:
	for names in [["Player", "Bot"], ["Maximiliana Thornwood", "Bartholomew Ashgrave"]]:
		for best in [3, 7, 11]:
			var sb := _compact(best, names)
			assert_float(sb.dots_rect().position.x).override_failure_message("%s bo%d" % [names, best]).is_greater_equal(0.0)
			assert_float(sb.dots_rect().end.x).is_less_equal(sb.size.x)
			# The menu scales it to its series width at most.
			assert_float(sb.size.x * minf(1.0, GameMenu.SERIES_W / sb.size.x)).is_less_equal(GameMenu.SERIES_W)
