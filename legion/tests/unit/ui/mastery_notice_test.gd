extends GdUnitTestSuite
## The card-mastery tier-up notice (owner, 10 Dec 2026 evening, design/card-collection.md): MasteryWatch finds the
## cards whose tier rose since the player was last told, each once; MasteryNotice shows one plate per card, queued, on
## the end screens (the post-game gem screen here), never when nothing changed.

const GEMS := "user://test_mastery_notice.cfg"
const UNIT := 7       # Tag Team - B
const SPELL := 80     # Wings of Aurenthor
const FUSION := 59    # Abysslord the Tidecaller

var _saved_reduce := false
var _saved_auto := false


func before_test() -> void:
	_saved_reduce = UIStyle.reduce_motion
	_saved_auto = MasteryNotice.auto_show
	UIStyle.reduce_motion = true
	MasteryNotice.auto_show = true
	PlayerProfile.path_override = GEMS
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	CollectionFx.begin()
	CollectionFx.own([UNIT, SPELL, FUSION])   # owner, 11 Dec 2026: only cards the player owns are announced
	MasteryWatch.reset()


func after_test() -> void:
	var a := MasteryNotice.active()
	if a != null:
		a.free()
	MasteryWatch.reset()
	CollectionFx.end()
	if FileAccess.file_exists(GEMS):
		DirAccess.remove_absolute(GEMS)
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	MasteryNotice.auto_show = _saved_auto
	UIStyle.reduce_motion = _saved_reduce


## Plays and wins that reach tier `t` by the data.
func _reach(id: int, t: int) -> void:
	var d: Dictionary = CardCollection.tiers()[t - 1]
	CollectionFx.set_mastery(id, int(d["plays"]), int(d["wins"]))


func test_a_tier_up_is_detected_once() -> void:
	# Arrange
	MasteryWatch.prime()
	# Act: the card reaches tier 3 during a game
	_reach(UNIT, 3)
	var first := MasteryWatch.take()
	var again := MasteryWatch.take()
	# Assert: announced once, with the tier reached and its reward
	assert_int(first.size()).is_equal(1)
	assert_int(int(first[0]["id"])).is_equal(UNIT)
	assert_int(int(first[0]["tier"])).is_equal(3)
	assert_int(int(first[0]["from"])).is_equal(0)
	assert_str(String(first[0]["reward"])).is_equal(String(CardCollection.tiers()[2]["reward"]))
	assert_array(again).is_empty()


func test_no_notice_when_no_tier_changed() -> void:
	# Arrange: tier 1 already reached before the game
	_reach(UNIT, 1)
	MasteryWatch.prime()
	# Act: one more play, short of tier 2
	var t1: Dictionary = CardCollection.tiers()[0]
	CollectionFx.set_mastery(UNIT, int(t1["plays"]) + 1, int(t1["wins"]))
	assert_int(CardCollection.tier(UNIT)).is_equal(1)
	var layer := MasteryNotice.show_pending(self)
	# Assert
	assert_object(layer).is_null()
	assert_object(MasteryNotice.active()).is_null()
	assert_bool(MasteryWatch.has_pending()).is_false()


func test_a_first_look_without_a_baseline_announces_nothing() -> void:
	# Arrange: tiers reached before anything watched
	_reach(UNIT, 2)
	# Act / Assert: the first take only sets the baseline
	assert_array(MasteryWatch.take()).is_empty()
	_reach(UNIT, 3)
	assert_int(MasteryWatch.take().size()).is_equal(1)


func test_several_tier_ups_queue_one_notice_per_card() -> void:
	# Arrange
	MasteryWatch.prime()
	_reach(UNIT, 3)
	_reach(SPELL, 1)
	_reach(FUSION, 5)
	# Act
	var layer := MasteryNotice.show_pending(self)
	await await_idle_frame()
	# Assert: one showing, two waiting, in card-id order; the plate names the card and the reward
	assert_object(layer).is_not_null()
	assert_int(layer.shown.size()).is_equal(1)
	assert_int(layer.queue.size()).is_equal(2)
	assert_int(int(layer.showing["id"])).is_equal(UNIT)
	var plate := layer.plate
	assert_str((plate.find_child("Eyebrow", true, false) as Label).text).is_equal("MASTERY  ·  TIER 3")
	assert_str((plate.find_child("CardName", true, false) as Label).text).is_equal(String(CardDB.get_def(UNIT)["name"]))
	assert_str((plate.find_child("Reward", true, false) as Label).text) \
		.is_equal("%s unlocked" % String(CardCollection.tiers()[2]["label"]))
	# A later tier-up joins the same queue
	_reach(UNIT, 4)
	assert_object(MasteryNotice.show_pending(self)).is_same(layer)
	assert_int(layer.queue.size()).is_equal(3)
	# Act: the shown one is sent on (a click); the next comes
	layer.advance()
	await get_tree().create_timer(UIStyle.dur(MasteryNotice.OUT_S + MasteryNotice.GAP_S) + 0.2).timeout
	assert_int(layer.shown.size()).is_equal(2)
	assert_int(int(layer.showing["id"])).is_equal(FUSION)   # card-id order: 7, 59, 80


func test_the_summon_animation_placeholder_says_it_is_coming() -> void:
	var t5: Dictionary = CustomiseParts.tier_of_reward(MasteryTrack.PLACEHOLDER)
	assert_str(MasteryNotice.reward_line({"reward": MasteryTrack.PLACEHOLDER, "label": String(t5["label"])})) \
		.is_equal("%s · coming soon" % String(t5["label"]))
	assert_str(MasteryNotice.reward_line({"reward": "border_gold", "label": "Gold border"})).is_equal("Gold border unlocked")


func test_the_post_game_screen_shows_the_notices() -> void:
	# Arrange
	MasteryWatch.prime()
	_reach(UNIT, 2)
	# Act
	var pg := PostGameScreen.open(self, {"won": true, "gems": 0, "kicker": "", "left": "You", "score": "1 — 0", "right": "Bot"})
	await await_idle_frame()
	# Assert: the layer is up (its first plate after the screen's own entrance), above the post-game screen
	var layer := MasteryNotice.active()
	assert_object(layer).is_not_null()
	assert_int(layer.z_index).is_greater(UiLayers.POST_GAME)
	assert_int(layer.queue.size() + layer.shown.size()).is_equal(1)
	assert_bool(MasteryWatch.has_pending()).is_false()
	pg.free()


func test_nothing_is_announced_while_auto_show_is_off() -> void:
	# Arrange
	MasteryNotice.auto_show = false
	MasteryWatch.prime()
	_reach(UNIT, 2)
	# Act / Assert: nothing shown and nothing taken
	assert_object(MasteryNotice.show_pending(self)).is_null()
	assert_bool(MasteryWatch.has_pending()).is_true()
