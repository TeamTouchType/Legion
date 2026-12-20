extends GdUnitTestSuite
## More seeds of rules_review_batch_2026_10_17_test.gd: bot-vs-bot series of mixed custom decks with the one-move search
## finish with every bot command legal.

const BotBudget := preload("res://tests/helpers/bot_budget.gd")
const BotSeriesProbe := preload("res://tests/helpers/bot_series_probe.gd")


func after_test() -> void:
	BotBudget.restore()


func test_one_move_bots_finish_mixed_custom_deck_series_legally() -> void:
	BotBudget.small()
	BotWeights.tune({"DEEP": false})
	for seed_value in [29, 41, 53]:
		var r := BotSeriesProbe.bot_series(seed_value, 3)
		assert_array(r["refused"]).override_failure_message(str(r["refused"])).is_empty()
		assert_str(r["stage"]).override_failure_message("seed %d steps %d" % [seed_value, r["steps"]]).is_equal(Series.STAGE_OVER)
