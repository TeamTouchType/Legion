extends GdUnitTestSuite
## GemBank (owner, 9 Dec 2026, batch 4): the gem total starts at 0, add() saves and bumps the revision, the
## total survives a reload and keeps the profile's other sections, and the amounts come from mode_config.json.

const PATH := "user://test_gem_bank.cfg"


func before_test() -> void:
	PlayerProfile.path_override = PATH
	_wipe()


func after_test() -> void:
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


func test_a_new_player_has_no_gems() -> void:
	assert_int(GemBank.total()).is_equal(0)


func test_add_saves_the_total_and_bumps_the_revision() -> void:
	var rev := GemBank.revision
	assert_int(GemBank.add(50)).is_equal(50)
	assert_int(GemBank.add(80)).is_equal(130)
	assert_int(GemBank.revision).is_equal(rev + 2)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(130)


func test_adding_nothing_or_less_changes_nothing() -> void:
	GemBank.add(10)
	var rev := GemBank.revision
	GemBank.add(0)
	GemBank.add(-5)
	assert_int(GemBank.total()).is_equal(10)
	assert_int(GemBank.revision).is_equal(rev)


func test_gems_keep_the_profile_section() -> void:
	PlayerProfile.save("Aster", PlayerProfile.default_icon())
	GemBank.add(250)
	PlayerProfile.reset_cache()
	assert_str(PlayerProfile.custom_name()).is_equal("Aster")
	PlayerProfile.save("Briar", PlayerProfile.default_icon())
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(250)


func test_amounts_come_from_mode_config() -> void:
	# Owner, 14 Dec 2026: "Double all gem rewards" ("double everything"): was 100, 40, 50, 80, 250, 10, 10 and 10.
	assert_int(GemBank.amount("mp_win")).is_equal(200)
	assert_int(GemBank.amount("mp_loss")).is_equal(80)
	assert_int(GemBank.amount("combat")).is_equal(100)
	assert_int(GemBank.amount("elite")).is_equal(160)
	assert_int(GemBank.amount("boss")).is_equal(500)
	assert_int(GemBank.amount("rest")).is_equal(20)
	assert_int(GemBank.amount("unknown")).is_equal(20)
	assert_int(GemBank.amount("spare_gold_gems")).is_equal(20)
	assert_int(GemBank.amount("spare_gold_per")).is_equal(100)
	# Owner, 14 Dec 2026: the first tutorial completion pays 500 (TutorialReward).
	assert_int(GemBank.amount("tutorial_complete")).is_equal(500)
	assert_int(GemBank.amount("nope", 7)).is_equal(7)


func test_text_groups_thousands() -> void:
	assert_str(GemBank.text(0)).is_equal("0")
	assert_str(GemBank.text(316)).is_equal("316")
	assert_str(GemBank.text(2480)).is_equal("2,480")
	assert_str(GemBank.text(1234567)).is_equal("1,234,567")


## Owner, 9 Dec 2026, batch 4: a campaign's gems grow for each 100 gold left unspent when it ends: 10 then, 20 since
## the owner's 14 Dec 2026 "Double all gem rewards".
func test_a_run_pays_20_gems_per_100_spare_gold() -> void:
	var run := CampaignRun.new()
	run.gems = 130
	run.gold = 0
	assert_int(run.final_gems()).is_equal(130)
	run.gold = 99
	assert_int(run.final_gems()).is_equal(130)
	run.gold = 350
	assert_int(run.final_gems()).is_equal(190)
	run.gems = 0
	run.gold = 200
	assert_int(run.final_gems()).is_equal(40)
