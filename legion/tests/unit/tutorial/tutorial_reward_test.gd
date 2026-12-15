extends GdUnitTestSuite
## Owner, 14 Dec 2026 (#14, design/owner-feedback-2026-12-14.md): "Give gems for completing the tutorial for the first
## time"; "500 is fine for tutorial". TutorialReward pays mode_config "gems" "tutorial_complete" once per profile, the
## first time every lesson is finished, the gems and the flag in one write of the profile's settings file.
## Runs on its own settings file and an in-memory lesson list (TutorialProgress never persists in tests).

const SETTINGS := "user://test_tutorial_reward.cfg"


func before_test() -> void:
	PlayerProfile.path_override = SETTINGS
	_wipe()


func after_test() -> void:
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(SETTINGS)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()
	TutorialProgress.reset_cache()


func _finish(n: int) -> void:
	var all := TutorialLessons.all()
	for i in mini(n, all.size()):
		TutorialProgress.mark_done(String(all[i]["id"]))


func test_the_reward_is_500_gems_from_the_data() -> void:
	assert_int(TutorialReward.amount()).is_equal(500)
	assert_int(GemBank.amount(TutorialReward.AMOUNT_KEY)).is_equal(500)


func test_nothing_is_paid_while_a_lesson_is_unfinished() -> void:
	_finish(TutorialLessons.count() - 1)
	assert_bool(TutorialReward.tutorial_finished()).is_false()
	assert_bool(TutorialReward.due()).is_false()
	assert_int(TutorialReward.grant()).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)
	assert_bool(TutorialReward.claimed()).is_false()


func test_the_first_completion_pays_500_once() -> void:
	# Arrange: some gems already banked
	GemBank.add(120)
	_finish(TutorialLessons.count())
	assert_bool(TutorialReward.due()).is_true()
	# Act
	assert_int(TutorialReward.grant()).is_equal(500)
	# Assert: banked and flagged; again (a replay, a reload) pays nothing
	assert_int(GemBank.total()).is_equal(620)
	assert_bool(TutorialReward.claimed()).is_true()
	assert_int(TutorialReward.grant()).is_equal(0)
	GemBank.reset_cache()
	PlayerProfile.reset_cache()
	assert_int(GemBank.total()).is_equal(620)
	assert_bool(TutorialReward.claimed()).is_true()
	assert_bool(TutorialReward.due()).is_false()
	assert_int(TutorialReward.grant()).is_equal(0)
	assert_int(GemBank.total()).is_equal(620)


func test_the_payment_keeps_the_other_settings_and_the_gems_spent() -> void:
	GemBank.add(1000)
	assert_bool(GemBank.spend(300)).is_true()
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("profile", "name", "Fergus")
	cf.save(SETTINGS)
	_finish(TutorialLessons.count())
	var rev := GemBank.revision
	assert_int(TutorialReward.grant()).is_equal(500)
	assert_int(GemBank.revision).is_greater(rev)   # the top bars follow
	var back := ConfigFile.new()
	assert_int(back.load(SETTINGS)).is_equal(OK)
	assert_str(String(back.get_value("profile", "name", ""))).is_equal("Fergus")
	assert_int(int(back.get_value("progress", "gems", 0))).is_equal(1200)
	assert_int(GemBank.spent()).is_equal(300)
	assert_bool(bool(back.get_value("progress", "tutorial_reward", false))).is_true()


func test_a_profile_paid_before_is_never_paid_again() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "tutorial_reward", true)
	cf.save(SETTINGS)
	_finish(TutorialLessons.count())
	assert_bool(TutorialReward.due()).is_false()
	assert_int(TutorialReward.grant()).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)
