extends GdUnitTestSuite
## Owner, 20 Dec 2026: "when playing a bot, he starts playing before the coin flip, he should wait for the result".
## Driven through the real way into a bot series (SessionLauncher.start_bot: the LocalHost, the BotPlayer on seat 1, the
## GameScreen) on a seed where the bot goes first; its brain answers at once, so only the wait can hold it back.

## The waits of the flow (the coin, the deal, the bot's pauses) run this many times faster than in play; all still run.
const SPEED := 4.0
## A seed where the bot (seat 1) goes first in game 1.
const BOT_FIRST_SEED := 70
const BOT := 1

const DIR := "user://test_saves_bot_coin_1220"
const PROFILE := "user://test_bot_coin_1220.cfg"

var _root: Control
var _launcher: SessionLauncher
var _calm := false


## Ends its turn at once: no thinking time to hide behind.
class InstantBrain extends BotBrain:
	func decide(_m: MatchEngine) -> Dictionary:
		return {"t": "next_phase"}


func before_test() -> void:
	Engine.time_scale = SPEED
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	PlayerProfile.path_override = PROFILE
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	_calm = UIStyle.reduce_motion
	UIStyle.reduce_motion = false
	GameOpening.coin_shown.clear()


func after_test() -> void:
	Engine.time_scale = 1.0
	if _launcher != null:
		_launcher.clear()
	_launcher = null
	if is_instance_valid(_root):
		_root.free()
	UIStyle.reduce_motion = _calm
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(PROFILE)
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _bot_of(host: LocalHost) -> BotPlayer:
	for n in host.get_children():
		if n is BotPlayer:
			return n
	return null


## Polls `cond` every frame for at most `limit` seconds.
func _until(cond: Callable, limit: float) -> bool:
	var until := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < until:
		if bool(cond.call()):
			return true
		await get_tree().process_frame
	return bool(cond.call())


func test_the_bot_going_first_waits_for_the_coin_result_and_the_deal() -> void:
	# Arrange: a bot series in a 1600 x 1000 root; the player picks a Structure deck.
	_root = Control.new()
	_root.size = Vector2(1600, 1000)
	get_tree().root.add_child(_root)
	var opts := SessionOptions.new()
	opts.choose_bot_deck = false
	_launcher = SessionLauncher.new(_root, opts)
	_launcher.start_bot({"seed": BOT_FIRST_SEED, "best_of": 1, "deck_mode": "starter"})
	var host := _launcher.local_host
	var bot := _bot_of(host)
	bot.brain = InstantBrain.new(BOT, 1)
	var gs := _launcher.screen
	# What the player sees when the bot makes its first move of the game.
	var seen := {}
	bot.moved.connect(func(cmd: Dictionary) -> void:
		if seen.is_empty() and String(cmd.get("t", "")) == "next_phase":   # its deck pick does not count
			seen.merge({"coin_shown": GameOpening.coin_shown.has(host.series.save_id),
					"coin_playing": gs.opening.coin_playing(),
					"hand_shown": gs.hand.layer.modulate.a >= 1.0}))
	await await_idle_frame()
	# Act
	host.handle(0, {"t": "pick_starter", "index": 0})
	var moved := await _until(func() -> bool: return not seen.is_empty(), 12.0)
	# Assert
	assert_int(host.series.first_player).is_equal(BOT)
	assert_bool(moved).is_true()
	assert_bool(seen.get("coin_shown", false)).is_true()
	assert_bool(seen.get("coin_playing", true)).is_false()
	assert_bool(seen.get("hand_shown", false)).is_true()
