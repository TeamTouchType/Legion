class_name UserSettings
extends RefCounted
## The player's settings file, user://ui_settings.cfg, and the only way to read or write it: display, customisation,
## profile, gems and progress, key binds, sort orders, the privacy choice. Each class owns its section and keys; this
## class owns the file. Writes are atomic (AtomicFile) and leave every key that is not named as it was.
##
##     UserSettings.value("ui", "fast_anim", false)
##     UserSettings.store("progress", {"gems": 120, "spent": 40})   # one write
##
## Automated runs use TEST_PATH, so a test never touches the player's settings. Every function takes a file of its own as
## the last argument, for tests that keep one per class ("" = PATH). Nothing is cached here: the classes that ask every
## frame keep what they read. Not thread-safe.

const PLAYER_PATH := "user://ui_settings.cfg"
const TEST_PATH := "user://test_ui_settings.cfg"
static var PATH := RunMode.user_path(PLAYER_PATH, TEST_PATH)


## The saved value of `key` in `section`, or `fallback`.
static func value(section: String, key: String, fallback: Variant, file: String = "") -> Variant:
	return read(file).get_value(section, key, fallback)


## True when `key` was ever saved in `section`.
static func has(section: String, key: String, file: String = "") -> bool:
	return read(file).has_section_key(section, key)


## The whole file, for reading several keys at once (empty when there is none). Saving the copy is not the way to write:
## use store().
static func read(file: String = "") -> ConfigFile:
	return AtomicFile.read_config(PATH if file == "" else file)


## Saves `values` ({key: value}) in `section`, in one write.
static func store(section: String, values: Dictionary, file: String = "") -> Error:
	return AtomicFile.update_config(PATH if file == "" else file, section, values)
