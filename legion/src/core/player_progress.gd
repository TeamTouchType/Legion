class_name PlayerProgress
extends RefCounted
## Whether this profile has started a game or the tutorial yet (F04-09). The main menu shows
## "Play tutorial" in place of "Resume" until it has. One flag in the user settings file
## ([progress] has_played); a saved series counts as played too, so existing players never see
## the tutorial entry. Scripted shot runs set `persist` to false (like SeriesStore.DIR), so they
## never flip the real flag.

## The settings file the flag lives in; tests may point it at one of their own.
static var PATH := UserSettings.PATH
const SECTION := "progress"
const KEY := "has_played"

## False in scripted runs and tests: the flag then lives in memory only.
static var persist: bool = true
## In-memory value; read from the file on first use while `persist` is true.
static var _played: bool = false
static var _loaded: bool = false


## True once a game or the tutorial has been started on this profile, or a series is saved.
static func has_played() -> bool:
	if persist and not _loaded:
		_loaded = true
		_played = bool(UserSettings.value(SECTION, KEY, false, PATH))
	return _played or not SeriesStore.list().is_empty()


## Records that a game or the tutorial was started (written only when `persist` is set).
static func mark_played() -> void:
	var was := _played
	has_played()   # loads the stored value first so the write below keeps it
	if was or _played:
		return
	_played = true
	if persist:
		UserSettings.store(SECTION, {KEY: true}, PATH)


## Test hook: forgets the in-memory state (the next `has_played` rereads the file when persisting).
static func reset_cache() -> void:
	_played = false
	_loaded = false
