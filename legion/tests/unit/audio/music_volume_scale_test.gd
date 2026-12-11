extends GdUnitTestSuite
## Owner, 11 Dec 2026: "the music in the game is quite loud, having the setting on about 15 is comfortable, can we make
## whatever that volume is be the max volume". 100 on the slider now plays as the old 15; older saves keep their loudness.


func after_test() -> void:
	Music._loaded = false
	Music._volume = Music.DEFAULT_VOLUME


func test_full_slider_is_the_old_fifteen() -> void:
	Music._volume = 1.0
	Music._muted = false
	Music._apply()
	var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Music.BUS))
	assert_float(db).is_equal_approx(linear_to_db(0.15), 0.01)


func test_an_old_save_keeps_how_loud_it_sounds() -> void:
	assert_float(Music.rescaled(0.15)).is_equal_approx(1.0, 0.001)
	assert_float(Music.rescaled(0.075)).is_equal_approx(0.5, 0.001)
	assert_float(Music.rescaled(0.6)).is_equal(1.0)   # louder than the new maximum: the maximum


func test_an_old_settings_file_is_converted_once() -> void:
	var cf := ConfigFile.new()
	cf.set_value("music", "volume", 0.15)
	cf.save(Music.settings_path())
	Music._loaded = false
	Music.load_settings()
	assert_float(Music.get_volume()).is_equal_approx(1.0, 0.001)
	var back := ConfigFile.new()
	back.load(Music.settings_path())
	assert_bool(bool(back.get_value("music", Music.SCALE_KEY, false))).is_true()
	Music._loaded = false
	Music.load_settings()                                  # a second load does not divide again
	assert_float(Music.get_volume()).is_equal_approx(1.0, 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Music.settings_path()))


# ---------------------------------------------------------------- effects (owner, 11 Dec 2026: "I run the sfx about 50,
# can we make whatever that volume is the default at 80")

func test_the_effects_default_plays_as_the_old_fifty() -> void:
	assert_float(Sfx.DEFAULT_VOLUME).is_equal(0.8)
	assert_float(Sfx.DEFAULT_VOLUME * Sfx.MAX_GAIN).is_equal_approx(0.5, 0.001)
	assert_float(Sfx.rescaled(0.5)).is_equal_approx(0.8, 0.001)


func test_an_old_effects_save_is_converted_once() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "volume", 0.5)
	cf.set_value("audio", "muted", false)
	cf.save(Sfx.settings_path())
	Sfx.load_settings()
	assert_float(Sfx.get_volume()).is_equal_approx(0.8, 0.001)
	Sfx.load_settings()                                  # already converted: unchanged
	assert_float(Sfx.get_volume()).is_equal_approx(0.8, 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sfx.settings_path()))
	Sfx.load_settings()
