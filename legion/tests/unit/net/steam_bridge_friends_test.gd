extends GdUnitTestSuite
## Q2 (owner, 6 Dec 2026): the friends and presence contract of SteamBridge
## (design/ui-feedback-2026-12-06-agent-brief.md), driven through `fake_friends`, so no Steam is needed.

const LOBBY := 109775241012345678


func _friend(id: int, name: String, state: String, extra: Dictionary = {}) -> Dictionary:
	var f := {"id": id, "name": name, "state": state, "online": state != "offline"}
	f.merge(extra, true)
	return f


func before_test() -> void:
	SteamBridge.fake_friends = []
	SteamBridge.join_handler = Callable()


func after_test() -> void:
	SteamBridge.fake_friends = []
	SteamBridge.join_handler = Callable()


# ---------------------------------------------------------------- friends_status_text

func test_status_text_hosting_names_the_series_length() -> void:
	assert_str(SteamBridge.friends_status_text(_friend(1, "Mira", "hosting", {"best_of": 3}))).is_equal("Hosting · Best of 3")
	assert_str(SteamBridge.friends_status_text(_friend(1, "Mira", "hosting", {"best_of": 11}))).is_equal("Hosting · Best of 11")


func test_status_text_in_series_names_the_game() -> void:
	assert_str(SteamBridge.friends_status_text(_friend(2, "Old Tom", "in_series", {"game": 2, "best_of": 5}))).is_equal("In a series · Game 2")


func test_status_text_deck_building_online_and_offline() -> void:
	assert_str(SteamBridge.friends_status_text(_friend(3, "Sable", "deck_building"))).is_equal("Building a deck")
	assert_str(SteamBridge.friends_status_text(_friend(4, "Ren", "online"))).is_equal("Online")
	assert_str(SteamBridge.friends_status_text(_friend(5, "Ash", "offline"))).is_equal("Offline")


func test_status_text_other_game_says_another_game_only_when_one_is_running() -> void:
	assert_str(SteamBridge.friends_status_text(_friend(6, "Kit", "other_game", {"app_id": 730}))).is_equal("In another game")
	assert_str(SteamBridge.friends_status_text(_friend(6, "Kit", "other_game"))).is_equal("Online")


func test_status_text_without_numbers_drops_the_suffix_and_unknown_state_is_offline() -> void:
	assert_str(SteamBridge.friends_status_text(_friend(7, "A", "hosting"))).is_equal("Hosting")
	assert_str(SteamBridge.friends_status_text(_friend(7, "A", "in_series"))).is_equal("In a series")
	assert_str(SteamBridge.friends_status_text({"state": "bogus"})).is_equal("Offline")
	assert_str(SteamBridge.friends_status_text({})).is_equal("Offline")


# ---------------------------------------------------------------- friends()

func test_friends_without_steam_or_fakes_is_empty() -> void:
	# Arrange: no fakes; the unit test runner never initialises Steam.
	if SteamBridge.available():
		return   # a developer machine with Steam initialised: nothing to assert about "no Steam"
	# Act / Assert
	assert_array(SteamBridge.friends()).is_empty()


func test_friends_lists_by_state_then_name() -> void:
	# Arrange: shuffled, mixed case names (the Join Game design lists hosting, series, deck, online)
	SteamBridge.fake_friends = [
		_friend(10, "zed", "offline"),
		_friend(11, "Ren", "online"),
		_friend(12, "Old Tom", "in_series", {"game": 2, "best_of": 3}),
		_friend(13, "bea", "other_game", {"app_id": 570}),
		_friend(14, "Mira", "hosting", {"best_of": 3, "lobby_id": LOBBY}),
		_friend(15, "Sable", "deck_building"),
		_friend(16, "Abe", "online"),
		_friend(17, "Ada", "offline"),
		_friend(18, "Cleo", "hosting", {"best_of": 5, "lobby_id": LOBBY + 1}),
	]
	# Act
	var names: Array = SteamBridge.friends().map(func(f): return f["name"])
	# Assert
	assert_array(names).is_equal(["Cleo", "Mira", "Old Tom", "Sable", "Abe", "Ren", "bea", "Ada", "zed"])


func test_friends_puts_every_online_friend_before_any_offline_one() -> void:
	SteamBridge.fake_friends = [_friend(1, "Aaron", "offline"), _friend(2, "Zoe", "other_game"), _friend(3, "Yan", "online")]
	var list := SteamBridge.friends()
	assert_array(list.map(func(f): return f["online"])).is_equal([true, true, false])


func test_friends_entries_carry_every_contract_key_with_defaults() -> void:
	# Arrange: a sparse fake entry
	SteamBridge.fake_friends = [{"id": 5, "name": "Ren", "state": "online"}]
	# Act
	var f: Dictionary = SteamBridge.friends()[0]
	# Assert
	for k in ["id", "name", "online", "state", "best_of", "game", "lobby_id", "avatar"]:
		assert_bool(f.has(k)).override_failure_message("missing key " + k).is_true()
	assert_bool(f["online"]).is_true()
	assert_int(f["best_of"]).is_equal(0)
	assert_int(f["lobby_id"]).is_equal(0)
	assert_object(f["avatar"]).is_null()


func test_friends_keeps_a_lobby_only_for_a_hosting_friend() -> void:
	SteamBridge.fake_friends = [_friend(1, "Mira", "hosting", {"best_of": 3, "lobby_id": LOBBY}),
		_friend(2, "Tom", "in_series", {"game": 1, "lobby_id": LOBBY + 7})]
	var list := SteamBridge.friends()
	assert_int(list[0]["lobby_id"]).is_equal(LOBBY)
	assert_int(list[1]["lobby_id"]).is_equal(0)


func test_friends_does_not_change_the_fake_list() -> void:
	SteamBridge.fake_friends = [_friend(2, "B", "online"), _friend(1, "A", "hosting", {"best_of": 3})]
	SteamBridge.friends()
	assert_array(SteamBridge.fake_friends.map(func(f): return f["name"])).is_equal(["B", "A"])


func test_friends_passes_an_avatar_texture_through() -> void:
	var tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	SteamBridge.fake_friends = [_friend(1, "A", "online", {"avatar": tex})]
	assert_object(SteamBridge.friends()[0]["avatar"]).is_same(tex)


# ---------------------------------------------------------------- join_friend

func test_join_friend_hands_the_lobby_and_friend_to_the_join_path() -> void:
	# Arrange
	var got := []
	SteamBridge.join_handler = func(lobby: int, friend: int): got.append([lobby, friend])
	# Act
	var ok := SteamBridge.join_friend(_friend(42, "Mira", "hosting", {"best_of": 3, "lobby_id": LOBBY}))
	# Assert
	assert_bool(ok).is_true()
	assert_array(got).is_equal([[LOBBY, 42]])


func test_join_friend_without_a_lobby_does_nothing() -> void:
	var got := []
	SteamBridge.join_handler = func(lobby: int, friend: int): got.append([lobby, friend])
	assert_bool(SteamBridge.join_friend(_friend(42, "Ren", "online"))).is_false()
	assert_array(got).is_empty()


# ---------------------------------------------------------------- presence

func test_presence_keys_hosting_publish_length_lobby_and_join_command() -> void:
	var k := SteamBridge.presence_keys("hosting", {"best_of": 9, "lobby_id": LOBBY})
	assert_str(k[SteamBridge.RP_STATE]).is_equal("hosting")
	assert_str(k[SteamBridge.RP_BEST_OF]).is_equal("9")
	assert_str(k[SteamBridge.RP_LOBBY]).is_equal(str(LOBBY))
	assert_str(k[SteamBridge.RP_CONNECT]).is_equal("+connect_lobby %d" % LOBBY)
	assert_str(k[SteamBridge.RP_STATUS]).is_equal("Hosting · Best of 9")
	assert_str(k[SteamBridge.RP_DISPLAY]).is_equal("#Status_hosting")


func test_presence_keys_in_series_clear_the_join_command() -> void:
	var k := SteamBridge.presence_keys("in_series", {"game": 4, "best_of": 7, "lobby_id": LOBBY})
	assert_str(k[SteamBridge.RP_GAME]).is_equal("4")
	assert_str(k[SteamBridge.RP_BEST_OF]).is_equal("7")
	assert_str(k[SteamBridge.RP_CONNECT]).is_empty()
	assert_str(k[SteamBridge.RP_LOBBY]).is_empty()
	assert_str(k[SteamBridge.RP_STATUS]).is_equal("In a series · Game 4")


func test_presence_keys_every_state_writes_the_same_keys_so_nothing_lingers() -> void:
	var keys := SteamBridge.presence_keys("hosting", {"best_of": 3, "lobby_id": LOBBY}).keys()
	keys.sort()
	for st in ["online", "deck_building", "in_series", "nonsense"]:
		var other := SteamBridge.presence_keys(st).keys()
		other.sort()
		assert_array(other).is_equal(keys)
	assert_str(SteamBridge.presence_keys("nonsense")[SteamBridge.RP_STATE]).is_equal("online")


func test_set_presence_without_steam_records_the_state() -> void:
	# Act
	SteamBridge.set_presence("hosting", {"best_of": 11, "lobby_id": LOBBY})
	var hosting := SteamBridge.presence.duplicate()
	SteamBridge.set_presence("deck_building")
	# Assert
	assert_dict(hosting).is_equal({"state": "hosting", "best_of": 11, "game": 0, "lobby_id": LOBBY})
	assert_str(SteamBridge.presence["state"]).is_equal("deck_building")
	assert_int(SteamBridge.presence["lobby_id"]).is_equal(0)
	SteamBridge.set_presence("online")


func test_connect_lobby_parses_the_join_command() -> void:
	assert_int(SteamBridge.connect_lobby("+connect_lobby %d" % LOBBY)).is_equal(LOBBY)
	assert_int(SteamBridge.connect_lobby("  +connect_lobby   %d " % LOBBY)).is_equal(LOBBY)
	assert_int(SteamBridge.connect_lobby("+connect_lobby")).is_equal(0)
	assert_int(SteamBridge.connect_lobby("+connect_lobby abc")).is_equal(0)
	assert_int(SteamBridge.connect_lobby("")).is_equal(0)
