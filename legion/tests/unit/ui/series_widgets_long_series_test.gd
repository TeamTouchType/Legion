extends GdUnitTestSuite
## Q1 (owner, 6 Dec 2026: Best of 9 and 11): the series widgets fit every series length in the space the
## game gives them: the sidebar medallion's sockets, the results card's games and win gems, and the
## in-game menu's compact scoreboard. Evidence: production/qa/evidence/2026-12-06-feedback/net/.

const LENGTHS := [1, 3, 5, 7, 9, 11]
## The sidebar series panel's content width: the column less its right margin and the panel's padding.
const SIDEBAR_CONTENT_W := FieldGeo.SIDEBAR_W - FieldGeo.SIDE_RIGHT - 40.0
## Least clear space (px) between neighbouring pieces.
const AIR := 2.0
const LONG_NAMES := ["Maximiliana Thornwood", "Bartholomew Ashgrave"]


func _view(best: int, winners: Array, names: Array = ["Ana", "Ben"]) -> Dictionary:
	var hist := []
	var sc := [0, 0]
	for i in winners.size():
		hist.append({"game": i + 1, "winner": int(winners[i]), "turns": 10 + i})
		sc[int(winners[i])] += 1
	return {"best_of": best, "history": hist, "scores": sc, "names": names, "stage": "game", "mode": "steam"}


## Alternating results up to the last game (the most medallions and gems in play).
func _alternating(best: int) -> Array:
	var out := []
	for i in best - 1:
		out.append(i % 2)
	return out


func _medallion(best: int) -> SeriesMedallion:
	var m: SeriesMedallion = auto_free(SeriesMedallion.new().setup(best, [], 0))
	m.size = Vector2(SIDEBAR_CONTENT_W, m.custom_minimum_size.y)
	return m


func _compact(best: int, names: Array) -> SeriesScoreboard:
	var sb: SeriesScoreboard = auto_free(SeriesScoreboard.new())
	sb.name_max = GameMenu.SERIES_NAME_MAX
	sb.show_model(SeriesResults.model(_view(best, _alternating(best), names), 0), "t")
	return sb


# ---------------------------------------------------------------- SeriesMedallion (sidebar)

func test_medallion_sockets_fit_the_sidebar_for_every_length() -> void:
	for best in LENGTHS:
		var m := _medallion(best)
		var row := m.sockets_rect()
		assert_bool(row.position.x >= 0.0 and row.end.x <= m.size.x) \
			.override_failure_message("bo%d sockets %s in width %.0f" % [best, row, m.size.x]).is_true()


func test_medallion_sockets_and_breathing_ring_never_touch_a_neighbour() -> void:
	for best in [3, 5, 7, 9, 11]:
		var m := _medallion(best)
		var half_diamond := m.socket_r() * 0.7
		var ring := m.socket_r() + SeriesMedallion.BREATH_PAD
		assert_float(m.socket_step() - ring - half_diamond).override_failure_message("bo%d" % best).is_greater_equal(AIR)


func test_medallion_keeps_its_full_size_sockets_up_to_best_of_seven() -> void:
	for best in [3, 5, 7]:
		assert_float(_medallion(best).socket_r()).is_equal(SeriesMedallion.SOCKET_R)
	assert_float(_medallion(3).socket_step()).is_equal(SeriesMedallion.SOCKET_STEP)
	# Best of 11 shrinks, but stays a readable gem.
	assert_float(_medallion(11).socket_r()).is_greater_equal(9.0)


# ---------------------------------------------------------------- SeriesScoreboard (in-game menu)

func test_compact_scoreboard_for_a_long_series_is_no_wider_than_best_of_seven() -> void:
	var w7 := _compact(7, LONG_NAMES).size.x
	for best in [9, 11]:
		assert_float(_compact(best, LONG_NAMES).size.x).override_failure_message("bo%d" % best).is_less_equal(w7 + 1.0)


func test_compact_scoreboard_short_names_keep_their_full_width() -> void:
	var sb := _compact(11, ["Ana", "Ben"])
	assert_float(sb.size.x * minf(1.0, GameMenu.SERIES_W / sb.size.x)).is_less_equal(GameMenu.SERIES_W)
	assert_float(sb.size.x).is_less_equal(GameMenu.SERIES_W)   # no scaling needed at all


func test_compact_scoreboard_dots_stay_inside_and_apart() -> void:
	for best in [3, 5, 7, 9, 11]:
		var sb := _compact(best, LONG_NAMES)
		var dots := sb.dots_rect()
		assert_bool(dots.position.x >= 0.0 and dots.end.x <= sb.size.x).override_failure_message("bo%d" % best).is_true()
		# Compact dots are diamonds 2.3 r wide.
		assert_float(sb.dot_step() - 2.3 * sb.dot_r()).override_failure_message("bo%d" % best).is_greater_equal(AIR)
