extends GdUnitTestSuite
## Campaign gems on every way out (owner, 10 Dec 2026: "Make sure gems are awarded even if they don't click claim, if
## they quit a series or campaign it should still award them gems they have accumulated before they do so"). A run
## being left (the main menu, quitting) banks the gems it has earned and remembers it in its save; an abandoned run
## (the menus' Abandon campaign) pays its gems before its save is deleted; the end of a run pays only what is still
## owed (spare gold included); nothing is ever paid twice.

const GEMS_FILE := "user://test_campaign_gems_bank.cfg"


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_gems"
	PlayerProfile.path_override = GEMS_FILE
	_wipe()
	CampaignRun.delete_save()


func after_test() -> void:
	CampaignRun.delete_save()
	_wipe()
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()


func _wipe() -> void:
	if FileAccess.file_exists(GEMS_FILE):
		DirAccess.remove_absolute(GEMS_FILE)
	PlayerProfile.reset_cache()
	GemBank.reset_cache()


## A run on its map with `gems` earned and `gold` in hand, saved.
func _run(gems: int, gold: int = 0) -> CampaignRun:
	var run := CampaignRun.create("GEMBANK")
	run.state = "map"
	run.deck = [1, 2, 3, 4, 5]
	run.gems = gems
	run.gold = gold
	run.save()
	return run


func test_leaving_a_run_banks_its_gems_so_far_and_saves_that() -> void:
	# Arrange
	var run := _run(120)
	# Act: the player leaves for the main menu
	assert_int(run.bank_gems()).is_equal(120)
	# Assert: paid, recorded in the save; leaving again pays nothing
	assert_int(GemBank.total()).is_equal(120)
	assert_int(CampaignRun.load_saved().gems_banked).is_equal(120)
	assert_int(run.bank_gems()).is_equal(0)
	assert_int(GemBank.total()).is_equal(120)


func test_a_continued_run_pays_only_what_it_earns_after() -> void:
	# Arrange: 120 banked on leaving, then continued and 60 more earned
	var run := _run(120)
	run.bank_gems()
	var back := CampaignRun.load_saved()
	back.gems += 60
	# Act
	assert_int(back.owed_gems()).is_equal(60)
	assert_int(back.bank_gems()).is_equal(60)
	# Assert
	assert_int(GemBank.total()).is_equal(180)


func test_abandoning_a_saved_run_pays_its_gems_then_deletes_it() -> void:
	# Arrange
	_run(90)
	# Act
	assert_int(CampaignRun.abandon_saved()).is_equal(90)
	# Assert
	assert_bool(CampaignRun.has_saved()).is_false()
	assert_int(GemBank.total()).is_equal(90)
	assert_int(CampaignRun.abandon_saved()).is_equal(0)   # nothing saved any more
	assert_int(GemBank.total()).is_equal(90)


func test_abandoning_after_leaving_pays_nothing_twice() -> void:
	var run := _run(90)
	run.bank_gems()
	assert_int(CampaignRun.abandon_saved()).is_equal(0)
	assert_int(GemBank.total()).is_equal(90)


func test_a_left_run_banks_room_gems_but_not_the_end_of_run_spare_gold_bonus() -> void:
	# Spare gold pays only at a run's end (won or lost).
	var run := _run(50, 300)
	assert_int(run.owed_gems()).is_equal(50)
	run.bank_gems()
	# The run ends (lost): the spare-gold gems are what is still owed
	run.state = "lost"
	var bonus := run.final_gems() - 50
	assert_int(bonus).is_greater(0)
	assert_int(run.owed_gems()).is_equal(bonus)
	assert_int(run.bank_gems()).is_equal(bonus)
	assert_bool(run.gems_paid).is_true()
	assert_int(GemBank.total()).is_equal(50 + bonus)


func test_an_ended_run_banked_without_its_screen_pays_once() -> void:
	var run := _run(70)
	run.state = "won"
	var all := run.final_gems()
	assert_int(run.bank_gems()).is_equal(all)
	assert_int(run.bank_gems()).is_equal(0)
	assert_int(GemBank.total()).is_equal(all)


func test_gems_banked_survive_a_save_and_never_exceed_the_gems() -> void:
	var run := _run(40)
	run.gems_banked = 40
	run.save()
	assert_int(CampaignRun.load_saved().gems_banked).is_equal(40)
	var d := run.to_save()
	d["gems_banked"] = 999
	assert_int(CampaignRun.from_save(d).gems_banked).is_equal(40)
	d.erase("gems_banked")   # a save from before 10 Dec 2026
	assert_int(CampaignRun.from_save(d).gems_banked).is_equal(0)


func test_banking_a_run_never_writes_another_runs_save() -> void:
	var run := _run(30)
	var other := CampaignRun.create("OTHERRUN")
	other.state = "map"
	other.deck = [1]
	other.save()
	run.bank_gems()
	assert_str(CampaignRun.load_saved().seed_code).is_equal(other.seed_code)
	assert_int(CampaignRun.load_saved().gems_banked).is_equal(0)


# ---------------------------------------------------------------- a crash between the two files

## The gems are paid in one file and the run's save records it in another: the crash in between is the run's save as it was
## before the payment, beside the gems already paid.
func _crash_before_the_save_is_marked(run: CampaignRun) -> int:
	var before := AtomicFile.read_text(CampaignRun.path())
	var paid := run.bank_gems()
	AtomicFile.write_text(CampaignRun.path(), before)
	GemBank.reset_cache()
	return paid


func test_a_crash_while_a_left_run_is_paid_pays_once() -> void:
	assert_int(_crash_before_the_save_is_marked(_run(120))).is_equal(120)
	var back := CampaignRun.load_saved()
	assert_int(back.owed_gems()).is_equal(0)
	assert_int(back.bank_gems()).is_equal(0)
	assert_int(GemBank.total()).is_equal(120)
	# What it earns after the crash is paid in full.
	back.gems += 60
	assert_int(back.bank_gems()).is_equal(60)
	assert_int(GemBank.total()).is_equal(180)


func test_a_crash_while_a_run_is_abandoned_pays_once() -> void:
	_crash_before_the_save_is_marked(_run(90))
	assert_int(CampaignRun.abandon_saved()).is_equal(0)
	assert_int(GemBank.total()).is_equal(90)


func test_a_run_that_ended_and_crashed_before_its_save_was_removed_is_not_paid_again() -> void:
	# Arrange: the last fight is lost and paid, and the save is still the one from before that fight
	var run := _run(100, 300)
	var due := 0
	run.state = "lost"
	due = run.bank_gems()
	assert_int(due).is_greater(100)
	# Act: the run goes on from that save and is lost again the same way
	var back := CampaignRun.load_saved()
	assert_int(back.bank_gems()).is_equal(0)
	back.state = "lost"
	# Assert
	assert_int(back.bank_gems()).is_equal(0)
	assert_int(GemBank.total()).is_equal(due)


func test_a_payment_that_can_not_be_written_stays_owed() -> void:
	# Arrange: a folder stands where the settings file's temporary file goes, so no write succeeds
	var run := _run(70)
	DirAccess.make_dir_recursive_absolute(GEMS_FILE + AtomicFile.TEMP)
	# Act
	var paid := run.bank_gems()
	DirAccess.remove_absolute(GEMS_FILE + AtomicFile.TEMP)
	# Assert: nothing counted, nothing marked; the next way out pays it
	assert_int(paid).is_equal(0)
	assert_int(GemBank.total()).is_equal(0)
	assert_int(CampaignRun.load_saved().gems_banked).is_equal(0)
	assert_int(run.bank_gems()).is_equal(70)
	assert_int(GemBank.total()).is_equal(70)


func test_an_abandoned_runs_gems_are_not_lost_when_they_can_not_be_written() -> void:
	# Arrange: the settings file can not be written while the run is abandoned (its save goes either way)
	_run(70)
	DirAccess.make_dir_recursive_absolute(GEMS_FILE + AtomicFile.TEMP)
	# Act
	var paid := CampaignRun.abandon_saved()
	DirAccess.remove_absolute(GEMS_FILE + AtomicFile.TEMP)
	# Assert: they count now, and reach the disk with the next change
	assert_int(paid).is_equal(70)
	assert_bool(CampaignRun.has_saved()).is_false()
	GemBank.add(5)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(75)


func test_a_save_of_an_older_release_is_paid_only_what_it_still_owes() -> void:
	# Its save says what was banked; the gems' file knows nothing of the run.
	var run := _run(150)
	run.gems_banked = 100
	run.save()
	var back := CampaignRun.load_saved()
	assert_int(back.bank_gems()).is_equal(50)
	assert_int(GemBank.total()).is_equal(50)
	assert_int(back.bank_gems()).is_equal(0)


func test_two_runs_of_one_seed_are_paid_each() -> void:
	var first := _run(40)
	first.bank_gems()
	var second := CampaignRun.create("GEMBANK")
	second.started_at = first.started_at + 60
	second.state = "map"
	second.gems = 40
	second.save()
	assert_int(second.bank_gems()).is_equal(40)
	assert_int(GemBank.total()).is_equal(80)
	# The first run's payment is not written into the second one's save.
	first.gems += 5
	first.bank_gems()
	assert_int(CampaignRun.load_saved().gems_banked).is_equal(40)
