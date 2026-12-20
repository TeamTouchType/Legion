extends GdUnitTestSuite
## UserSettings, and the classes that keep their choices in it: one file, each writer leaves the others' sections alone,
## and neither an early save nor a damaged file costs the player a setting or a gem.

const FILE := "user://test_user_settings.cfg"

var _was := ""
var _style := []


func before_test() -> void:
	_was = UserSettings.PATH
	_style = [UIStyle.reduce_motion, UIStyle.fast_anim, UIStyle.window_mode, UIStyle.aa_level, UIStyle.aa_explicit, UIStyle._settings_loaded]
	UserSettings.PATH = FILE
	_clean()


func after_test() -> void:
	_clean()
	UserSettings.PATH = _was
	UIStyle.reduce_motion = _style[0]
	UIStyle.fast_anim = _style[1]
	UIStyle.window_mode = _style[2]
	UIStyle.aa_level = _style[3]
	UIStyle.aa_explicit = _style[4]
	UIStyle._settings_loaded = _style[5]
	PlayerProfile.path_override = ""
	for c in [PlayerProfile, Customisation, GemBank, SideTabs, DuelControls]:
		c.reset_cache()


func _clean() -> void:
	AtomicFile.remove(FILE)
	DirAccess.remove_absolute(FILE + ".corrupt")


func _put(text: String) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_values_come_back_and_missing_ones_read_as_the_fallback() -> void:
	assert_int(UserSettings.store("a", {"x": 1, "y": "two"})).is_equal(OK)
	assert_int(UserSettings.value("a", "x", 0)).is_equal(1)
	assert_str(UserSettings.value("a", "y", "")).is_equal("two")
	assert_int(UserSettings.value("a", "z", 7)).is_equal(7)
	assert_bool(UserSettings.has("a", "x")).is_true()
	assert_bool(UserSettings.has("b", "x")).is_false()


func test_a_file_of_its_own_is_kept_apart() -> void:
	var other := "user://test_user_settings_other.cfg"
	UserSettings.store("a", {"x": 1}, other)
	assert_bool(UserSettings.has("a", "x")).is_false()
	assert_int(UserSettings.value("a", "x", 0, other)).is_equal(1)
	AtomicFile.remove(other)


func test_the_classes_share_one_file_without_touching_each_other() -> void:
	_put("[someone_else]\n\nkept=[1, 2]\n")
	Customisation.set_table("storm")
	GemBank.set_total_spent(120, 40)
	SideTabs.store_chosen(SideTabs.LOG)
	DuelControls.store_prompts(DuelControls.PREF_KEY, EffectEngine.TRAP_PROMPT_ALWAYS)
	var cf := UserSettings.read()
	assert_array(cf.get_value("someone_else", "kept")).is_equal([1, 2])
	assert_str(cf.get_value("customise", "table")).is_equal("storm")
	assert_int(cf.get_value("progress", "gems")).is_equal(120)
	assert_int(cf.get_value("progress", "spent")).is_equal(40)
	assert_str(cf.get_value(SideTabs.PREF_SECTION, SideTabs.PREF_KEY)).is_equal(SideTabs.LOG)
	assert_str(cf.get_value(DuelControls.PREF_SECTION, DuelControls.PREF_KEY)).is_equal(EffectEngine.TRAP_PROMPT_ALWAYS)


## A display option set before the file was read must not write the defaults of the others over the player's choices.
func test_an_option_set_before_loading_keeps_the_saved_ones() -> void:
	_put("[ui]\n\nreduce_motion=true\nfast_anim=false\nwindow_mode=\"borderless\"\naa_level=2\naa_explicit=true\n")
	UIStyle._settings_loaded = false
	UIStyle.reduce_motion = false
	UIStyle.window_mode = UIStyle.DEFAULT_WINDOW_MODE
	UIStyle.aa_level = UIStyle.DEFAULT_AA
	UIStyle.aa_explicit = false
	UIStyle.set_fast_anim(true)
	var cf := UserSettings.read()
	assert_bool(cf.get_value("ui", "fast_anim")).is_true()
	assert_bool(cf.get_value("ui", "reduce_motion")).is_true()
	assert_str(cf.get_value("ui", "window_mode")).is_equal("borderless")
	assert_int(cf.get_value("ui", "aa_level")).is_equal(2)


func test_gems_survive_a_file_cut_short_after_them() -> void:
	_put("[progress]\n\ngems=2480\nspent=300\npaid=[\"a\"]\n\n[ui]\n\nwindow_mode=\"bord")
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(2480)
	GemBank.add(20)
	GemBank.reset_cache()
	assert_int(GemBank.total()).is_equal(2500)
	assert_int(GemBank.spent()).is_equal(300)
	assert_bool(GemBank.was_paid("a")).is_true()
	assert_bool(FileAccess.file_exists(FILE + ".corrupt")).is_true()


func test_a_reward_that_can_not_be_written_gives_nothing() -> void:
	GemBank.reset_cache()
	PlayerProfile.path_override = "user://test_settings_folder.cfg"
	GemBank.set_total(100)
	AtomicFile.remove(PlayerProfile.path_override)
	DirAccess.make_dir_recursive_absolute(PlayerProfile.path_override)   # a folder of that name: no write can succeed
	assert_bool(GemBank.add_with_flag(500, "test_flag")).is_false()
	assert_int(GemBank.total()).is_equal(100)
	DirAccess.remove_absolute(PlayerProfile.path_override)
	AtomicFile.remove(PlayerProfile.path_override)
