extends GdUnitTestSuite
## G6 (owner, 7 Dec 2026): after a series together the friend could not see the host's lobby for the
## second series. The SteamBridge side of the fix, without Steam:
##   - a hosting friend's lobby is the one they publish (legion_lobby); Steam's game info lobby, which
##     can still name the lobby of the series just played, is only a fallback for older builds;
##   - a live network session owns the presence: a menu's "online" / "deck_building" cannot replace
##     its "hosting", and only the owner's release puts "online" back (an older session freed late
##     cannot wipe a newer lobby);
##   - a shown friends list is polled, so a lobby opened after the list was built appears;
##   - a lobby Steam creates for a session that is gone is left at once (no orphan lobby).
## Steam is replaced by FakeSteam (read_friend and lobby_created take the Steam object).

const OLD_LOBBY := 109775241000000001
const NEW_LOBBY := 109775241000000002
const FRIEND := 76561198000000042


## The Steam singleton methods read_friend and lobby_created use, with scripted answers.
class FakeSteam extends RefCounted:
	var game_lobby := 0
	var app := 480
	var persona_state := 1
	var rp := {}
	var left: Array = []
	var requested: Array = []

	func getFriendPersonaName(_id: int) -> String:
		return "mira"

	func getFriendPersonaState(_id: int) -> int:
		return persona_state

	func getFriendGamePlayed(_id: int) -> Dictionary:
		return {"id": app, "ip": 0, "game_port": 0, "query_port": 0, "lobby": game_lobby}

	func getFriendRichPresence(_id: int, key: String) -> String:
		return String(rp.get(key, ""))

	func requestFriendRichPresence(id: int) -> void:
		requested.append(id)

	func getMediumFriendAvatar(_id: int) -> int:
		return 0

	func leaveLobby(id: int) -> void:
		left.append(id)


func before_test() -> void:
	SteamBridge.reset_session_state()
	SteamBridge.fake_friends = []
	SteamBridge.set_presence("online")


func after_test() -> void:
	SteamBridge.reset_session_state()
	SteamBridge.fake_friends = []
	SteamBridge.set_presence("online")


## What a friend running Legion publishes for `state` (the keys SteamBridge.set_presence writes).
func _published(state: String, data: Dictionary = {}) -> Dictionary:
	return SteamBridge.presence_keys(state, data)


# ---------------------------------------------------------------- read_friend: which lobby

func test_a_hosting_friend_is_joined_at_the_lobby_they_publish_not_the_old_one() -> void:
	# Arrange: the host published its new lobby; Steam's game info still names the series' old lobby
	var s := FakeSteam.new()
	s.rp = _published("hosting", {"best_of": 3, "lobby_id": NEW_LOBBY})
	s.game_lobby = OLD_LOBBY
	# Act
	var f := SteamBridge.read_friend(s, FRIEND, 480)
	# Assert: before G6 the old lobby won and the friend joined an empty, closed lobby
	assert_str(String(f["state"])).is_equal("hosting")
	assert_int(int(f["lobby_id"])).is_equal(NEW_LOBBY)
	assert_int(int(f["best_of"])).is_equal(3)


func test_an_older_build_without_a_published_lobby_falls_back_to_steams_lobby() -> void:
	var s := FakeSteam.new()
	s.rp = {SteamBridge.RP_STATE: "hosting", SteamBridge.RP_BEST_OF: "5"}
	s.game_lobby = NEW_LOBBY
	var f := SteamBridge.read_friend(s, FRIEND, 480)
	assert_int(int(f["lobby_id"])).is_equal(NEW_LOBBY)


func test_a_friend_in_a_series_offers_no_lobby_even_if_steam_names_one() -> void:
	var s := FakeSteam.new()
	s.rp = _published("in_series", {"game": 2, "best_of": 3})
	s.game_lobby = OLD_LOBBY
	var f := SteamBridge.read_friend(s, FRIEND, 480)
	assert_str(String(f["state"])).is_equal("in_series")
	assert_int(int(f["lobby_id"])).is_equal(0)


func test_a_friend_back_online_after_the_series_offers_no_lobby() -> void:
	# The host is back in the menus; Steam may still name the lobby of the series just played.
	var s := FakeSteam.new()
	s.rp = _published("online")
	s.game_lobby = OLD_LOBBY
	var f := SteamBridge.read_friend(s, FRIEND, 480)
	assert_str(String(f["state"])).is_equal("online")
	assert_int(int(f["lobby_id"])).is_equal(0)


func test_a_friend_whose_lobby_is_not_created_yet_has_no_join() -> void:
	var s := FakeSteam.new()
	s.rp = _published("hosting", {"best_of": 3, "lobby_id": 0})
	var f := SteamBridge.read_friend(s, FRIEND, 480)
	assert_str(String(f["state"])).is_equal("hosting")
	assert_int(int(f["lobby_id"])).is_equal(0)


func test_a_garbled_published_lobby_falls_back_to_steams_lobby() -> void:
	var s := FakeSteam.new()
	s.rp = {SteamBridge.RP_STATE: "hosting", SteamBridge.RP_LOBBY: "12ab"}
	s.game_lobby = NEW_LOBBY
	assert_int(int(SteamBridge.read_friend(s, FRIEND, 480)["lobby_id"])).is_equal(NEW_LOBBY)


func test_on_the_shared_dev_app_id_a_friend_without_legion_presence_is_in_another_game() -> void:
	var s := FakeSteam.new()
	s.game_lobby = OLD_LOBBY
	var f := SteamBridge.read_friend(s, FRIEND, SteamBridge.DEV_APP_ID)
	assert_str(String(f["state"])).is_equal("other_game")
	assert_int(int(f["lobby_id"])).is_equal(0)


func test_read_friend_asks_steam_for_the_presence_at_most_every_interval() -> void:
	var s := FakeSteam.new()
	s.rp = _published("online")
	SteamBridge.read_friend(s, FRIEND + 1, 480)
	SteamBridge.read_friend(s, FRIEND + 1, 480)
	assert_array(s.requested).is_equal([FRIEND + 1])


# ---------------------------------------------------------------- presence owned by the session

func test_a_menu_cannot_replace_a_hosting_sessions_presence() -> void:
	# Arrange: a session hosts lobby NEW_LOBBY
	var session: Node = auto_free(Node.new())
	SteamBridge.session_presence(session, "hosting", {"best_of": 3, "lobby_id": NEW_LOBBY})
	# Act: the main menu's _ready and the deck builder publish their own state
	SteamBridge.set_presence("online")
	SteamBridge.set_presence("deck_building")
	# Assert: before G6 this left "deck_building" and the lobby vanished from the friends' lists
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_int(int(SteamBridge.presence["lobby_id"])).is_equal(NEW_LOBBY)
	assert_bool(SteamBridge.session_holds_presence()).is_true()


func test_a_session_in_a_series_also_holds_its_presence() -> void:
	var session: Node = auto_free(Node.new())
	SteamBridge.session_presence(session, "in_series", {"game": 2, "best_of": 5})
	SteamBridge.set_presence("online")
	assert_str(String(SteamBridge.presence["state"])).is_equal("in_series")
	assert_int(int(SteamBridge.presence["game"])).is_equal(2)


func test_an_online_session_leaves_the_menus_free_to_publish() -> void:
	var session: Node = auto_free(Node.new())
	SteamBridge.session_presence(session, "online")
	SteamBridge.set_presence("deck_building")
	assert_str(String(SteamBridge.presence["state"])).is_equal("deck_building")


func test_an_older_session_released_late_does_not_wipe_the_newer_lobby() -> void:
	# Arrange: the finished series' session, then the new lobby's session published after it
	var old: Node = auto_free(Node.new())
	var fresh: Node = auto_free(Node.new())
	SteamBridge.session_presence(old, "in_series", {"game": 3, "best_of": 3})
	SteamBridge.session_presence(fresh, "hosting", {"best_of": 3, "lobby_id": NEW_LOBBY})
	# Act: the old session is freed at the end of the frame (NetSession.close)
	var was_owner := SteamBridge.release_session_presence(old)
	# Assert
	assert_bool(was_owner).is_false()
	assert_str(String(SteamBridge.presence["state"])).is_equal("hosting")
	assert_int(int(SteamBridge.presence["lobby_id"])).is_equal(NEW_LOBBY)
	assert_bool(SteamBridge.owns_presence(fresh)).is_true()


func test_the_owners_release_puts_online_back() -> void:
	var session: Node = auto_free(Node.new())
	SteamBridge.session_presence(session, "hosting", {"best_of": 3, "lobby_id": NEW_LOBBY})
	assert_bool(SteamBridge.release_session_presence(session)).is_true()
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")
	assert_int(int(SteamBridge.presence["lobby_id"])).is_equal(0)
	assert_bool(SteamBridge.session_holds_presence()).is_false()
	SteamBridge.set_presence("deck_building")
	assert_str(String(SteamBridge.presence["state"])).is_equal("deck_building")


func test_a_session_freed_without_closing_holds_nothing() -> void:
	var session := Node.new()
	SteamBridge.session_presence(session, "hosting", {"best_of": 3, "lobby_id": NEW_LOBBY})
	session.free()
	SteamBridge.set_presence("online")
	assert_str(String(SteamBridge.presence["state"])).is_equal("online")
	assert_bool(SteamBridge.session_holds_presence()).is_false()


# ---------------------------------------------------------------- friends poll

func test_a_shown_list_learns_of_a_lobby_opened_after_it_was_built() -> void:
	# Arrange: the Join Game list is shown while the host is back in the menus
	var calls := [0]
	var cb := func(): calls[0] += 1
	SteamBridge.fake_friends = [{"id": FRIEND, "name": "Mira", "state": "online"}]
	SteamBridge.on_friends_changed(cb)
	SteamBridge.poll_friends()
	calls[0] = 0
	# Act 1: nothing changed
	var changed := SteamBridge.poll_friends()
	# Assert 1
	assert_bool(changed).is_false()
	assert_int(calls[0]).is_equal(0)
	# Act 2: the host opened the lobby for the second series
	SteamBridge.fake_friends = [{"id": FRIEND, "name": "Mira", "state": "hosting", "best_of": 3, "lobby_id": NEW_LOBBY}]
	changed = SteamBridge.poll_friends()
	# Assert 2
	assert_bool(changed).is_true()
	assert_int(calls[0]).is_equal(1)
	assert_int(int(SteamBridge.friends()[0]["lobby_id"])).is_equal(NEW_LOBBY)
	SteamBridge.off_friends_changed(cb)


func test_a_move_to_another_lobby_is_a_change() -> void:
	var a := [{"id": FRIEND, "name": "Mira", "state": "hosting", "best_of": 3, "lobby_id": OLD_LOBBY}]
	var b := [{"id": FRIEND, "name": "Mira", "state": "hosting", "best_of": 3, "lobby_id": NEW_LOBBY}]
	var sa := SteamBridge.friends_signature(a.map(func(f): return SteamBridge.normalised_friend(f)))
	var sb := SteamBridge.friends_signature(b.map(func(f): return SteamBridge.normalised_friend(f)))
	assert_bool(sa == sb).is_false()


# ---------------------------------------------------------------- lobby creation

func test_a_lobby_created_for_a_session_that_is_gone_is_left() -> void:
	# Arrange: the Host Game screen asked for a lobby and was closed before Steam answered
	var s := FakeSteam.new()
	var session := Node.new()
	var got: Array = []
	var cb := func(connect: int, id: int): got.append([connect, id])
	SteamBridge._lobby_waiters.append(Callable(session, "queue_free"))
	session.free()
	SteamBridge._lobby_waiters.append(cb)
	# Act
	SteamBridge.lobby_created(s, 1, OLD_LOBBY)
	SteamBridge.lobby_created(s, 1, NEW_LOBBY)
	# Assert: the orphan is left; the next session gets its own lobby
	assert_array(s.left).is_equal([OLD_LOBBY])
	assert_array(got).is_equal([[1, NEW_LOBBY]])


func test_a_lobby_nobody_here_asked_for_is_left_alone() -> void:
	var s := FakeSteam.new()
	SteamBridge.lobby_created(s, 1, OLD_LOBBY)
	assert_array(s.left).is_empty()
