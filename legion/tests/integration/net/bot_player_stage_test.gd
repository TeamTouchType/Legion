extends GdUnitTestSuite
## The bot's choices outside a game (BotPlayer on a real LocalHost): made on a worker thread from a copy of the series,
## the same ones as on the main thread, and harmless when the player acts, the series ends or the screen closes meanwhile.

const SEED := 77
const BOT := 1

var _dir: String


## Answers from a list, slowly, and notes on which thread it was asked and on which series.
class SlowBrain extends BotBrain:
	var answers: Array = []
	var off_main: Array = []
	var asked: Array = []
	var ms := 60

	func series_command(s: Series) -> Dictionary:
		off_main.append(OS.get_thread_caller_id() != OS.get_main_thread_id())
		asked.append(s)
		OS.delay_msec(ms)
		return answers.pop_front() if not answers.is_empty() else {}


func before_test() -> void:
	_dir = SeriesStore.DIR
	SeriesStore.DIR = "user://test_saves_bot_player"


func after_test() -> void:
	SeriesStore.DIR = _dir


func _host(cfg: Dictionary) -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	cfg.merge({"seed": SEED, "best_of": 3, "names": ["You", "Bot"], "mode": "bot"})
	host.start(cfg)
	return host


## A BotPlayer on `host` that hardly waits between its moves, thinking with `brain`.
func _bot(host: LocalHost, brain: BotBrain) -> BotPlayer:
	var bot := BotPlayer.new()
	host.add_child(bot)
	bot.start(host, BOT, func() -> float: return 0.001)
	bot.brain = brain
	return bot


## Frames until `done` is true (at most `most`).
func _frames_until(done: Callable, most: int = 3000) -> int:
	for i in most:
		if done.call():
			return i
		await get_tree().process_frame
	return most


func test_stage_choices_are_made_off_the_main_thread_on_a_copy() -> void:
	# Arrange
	var host := _host({"deck_mode": "draft"})
	var brain := SlowBrain.new(BOT, 1)
	_bot(host, brain)
	# Act
	var frames := await _frames_until(func() -> bool: return not brain.asked.is_empty())
	# Assert
	assert_int(frames).is_less(3000)
	assert_array(brain.off_main).is_equal([true])
	assert_object(brain.asked[0]).is_not_same(host.series)


func test_the_bot_drafts_the_same_deck_as_its_drafter_asked_directly() -> void:
	# Arrange
	var direct := _host({"deck_mode": "draft"}).series
	var drafter := BotBrain.new(BOT, 5)
	for i in 300:
		var cmd := drafter.series_command(direct)
		if cmd.is_empty():
			break
		assert_str(direct.submit(BOT, cmd)).is_equal("")
	var host := _host({"deck_mode": "draft"})
	# Act
	_bot(host, BotBrain.new(BOT, 5))
	await _frames_until(func() -> bool: return host.series.deck_ready[BOT], 20000)
	# Assert
	assert_bool(direct.deck_ready[BOT]).is_true()
	assert_array(host.series.decks[BOT]).is_equal(direct.decks[BOT])


func test_the_bot_looks_again_when_the_player_acted_while_it_found_nothing_to_do() -> void:
	# Arrange: the bot waits for the player's deck; the player locks one in while it is still thinking.
	var host := _host({"deck_mode": "starter"})
	var brain := SlowBrain.new(BOT, 1)
	brain.answers = [{}, {"t": "pick_starter", "index": 0}]
	_bot(host, brain)
	await _frames_until(func() -> bool: return not brain.asked.is_empty())
	# Act
	host.handle(0, {"t": "pick_starter", "index": 1})
	await _frames_until(func() -> bool: return host.series.stage == Series.STAGE_GAME)
	# Assert
	assert_str(host.series.stage).is_equal(Series.STAGE_GAME)


func test_a_series_that_ends_while_the_bot_thinks_stays_over() -> void:
	# Arrange
	var host := _host({"deck_mode": "draft"})
	var brain := SlowBrain.new(BOT, 1)
	brain.answers = [{"t": "draft_category", "category": "spell"}]
	var bot := _bot(host, brain)
	await _frames_until(func() -> bool: return not brain.asked.is_empty())
	# Act
	host.series.forfeit(0, "left")
	host.broadcast()
	await _frames_until(func() -> bool: return not bot._running)
	# Assert
	assert_bool(bot._running).is_false()
	assert_str(host.series.stage).is_equal(Series.STAGE_OVER)


func test_leaving_while_the_bot_thinks_waits_for_its_thread() -> void:
	# Arrange
	var host := _host({"deck_mode": "draft"})
	var brain := SlowBrain.new(BOT, 1)
	brain.answers = [{"t": "draft_category", "category": "spell"}]
	var bot := _bot(host, brain)
	await _frames_until(func() -> bool: return not brain.asked.is_empty())
	# Act: out of the tree (as a closing screen), then freed.
	host.remove_child(bot)
	await _frames_until(func() -> bool: return not bot._running)
	# Assert
	assert_bool(bot._running).is_false()
	assert_object(bot._thread).is_null()
	assert_str(String(host.series.draft[BOT]["current"])).is_not_equal("spell")
	bot.free()


func test_the_drafter_decides_alike_on_its_snapshot_through_a_whole_series() -> void:
	# Arrange
	for mode: String in ["draft", "starter"]:
		var s := Series.new()
		s.setup({"seed": SEED, "best_of": 3, "deck_mode": mode, "names": ["A", "B"], "mode": "bot"})
		var live := [BotBrain.new(0, 3), BotBrain.new(1, 4)]
		var copy := [BotBrain.new(0, 3), BotBrain.new(1, 4)]
		var stages := {}
		# Act
		for i in 600:
			if s.stage == Series.STAGE_OVER:
				break
			if s.stage == Series.STAGE_GAME:
				s.submit(s.game_no % 2, {"t": "concede"})
				continue
			for p in 2:
				var cmd: Dictionary = live[p].series_command(s)
				# Assert
				assert_dict(copy[p].series_command(BotDrafter.snapshot(s))).is_equal(cmd)
				if not cmd.is_empty():
					stages[s.stage] = true
					assert_str(s.submit(p, cmd)).is_equal("")
					break
		assert_array(stages.keys()).contains([Series.STAGE_DECKS, Series.STAGE_REWARDS, Series.STAGE_FIRST])
