extends GdUnitTestSuite
## An automated run leaves the player's Steam alone: the main scene asks for Steam, and a test that opens it must not sign
## in as the person at the computer or show them to their friends as playing.

var _was: Array = []


func before_test() -> void:
	_was = [SteamBridge._tried, SteamBridge._ok, SteamBridge._message]
	SteamBridge._tried = false
	SteamBridge._ok = false


func after_test() -> void:
	SteamBridge._tried = _was[0]
	SteamBridge._ok = _was[1]
	SteamBridge._message = _was[2]


func test_init_in_an_automated_run_leaves_steam_off() -> void:
	SteamBridge.init()
	assert_bool(SteamBridge.available()).is_false()
	assert_str(SteamBridge.describe()).is_equal(SteamBridge.OFF_NOTICE)
