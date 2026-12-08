extends GdUnitTestSuite
## Owner, 8 Dec 2026: Legion-dev 0.8.11 froze in the main menu after hours of play. Steam answered
## getFriendCount with a count far past the real friends list, and SteamBridge.friends() asked for
## every index up to it: each one past the end came back as an invalid Steam id (Steam's log:
## "Overflowed friends list in GetFriendByIndex() call") and the frame never ended. read_friends now
## stops at the end of the real list, caps the count, and reads nothing while Steam is not logged on.
## Steam is replaced by ListSteam (read_friends takes the Steam object).

const OURS := 480
const FIRST_ID := 76561198000000100


## The Steam singleton methods read_friends uses: `real` friends, then the invalid id 0 past the end
## of the list (what GodotSteam's getFriendByIndex returns there), and a scripted count.
class ListSteam extends RefCounted:
	var count := 0
	var real := 0
	var logged_on := true
	var index_calls := 0

	func loggedOn() -> bool:
		return logged_on

	func getFriendCount(_flags: int) -> int:
		return count

	func getFriendByIndex(i: int, _flags: int) -> int:
		index_calls += 1
		return FIRST_ID + i if i < real else 0

	func getFriendPersonaName(_id: int) -> String:
		return "mira"

	func getFriendPersonaState(_id: int) -> int:
		return SteamBridge.PERSONA_OFFLINE

	func getMediumFriendAvatar(_id: int) -> int:
		return 0


func before_test() -> void:
	SteamBridge.fake_friends = []


func test_a_count_past_the_real_list_reads_only_the_real_friends() -> void:
	# Arrange: three friends, but Steam claims far more (the freeze of 8 Dec)
	var s := ListSteam.new()
	s.real = 3
	s.count = 50000
	# Act
	var got := SteamBridge.read_friends(s, OURS)
	# Assert: the list ends at the first invalid id; before the fix every index up to the count was read
	assert_int(got.size()).is_equal(3)
	assert_array(got.map(func(f): return int(f["id"]))).contains_exactly([FIRST_ID, FIRST_ID + 1, FIRST_ID + 2])
	assert_int(s.index_calls).is_less_equal(4)


func test_a_huge_count_of_valid_ids_is_capped() -> void:
	# Arrange: Steam's -1 read as an unsigned count, every index answering with a valid id
	var s := ListSteam.new()
	s.real = 4294967295
	s.count = 4294967295
	# Act
	var got := SteamBridge.read_friends(s, OURS)
	# Assert
	assert_int(got.size()).is_equal(SteamBridge.MAX_FRIENDS)
	assert_int(s.index_calls).is_equal(SteamBridge.MAX_FRIENDS)


func test_a_negative_count_reads_no_friends() -> void:
	# Arrange: Steamworks returns -1 when the user is not logged on
	var s := ListSteam.new()
	s.real = 3
	s.count = -1
	# Act
	var got := SteamBridge.read_friends(s, OURS)
	# Assert
	assert_array(got).is_empty()
	assert_int(s.index_calls).is_equal(0)


func test_nothing_is_read_while_steam_is_not_logged_on() -> void:
	# Arrange
	var s := ListSteam.new()
	s.real = 3
	s.count = 3
	s.logged_on = false
	# Act
	var got := SteamBridge.read_friends(s, OURS)
	# Assert
	assert_array(got).is_empty()
	assert_int(s.index_calls).is_equal(0)


func test_a_normal_list_is_read_whole() -> void:
	# Arrange
	var s := ListSteam.new()
	s.real = 5
	s.count = 5
	# Act
	var got := SteamBridge.read_friends(s, OURS)
	# Assert
	assert_int(got.size()).is_equal(5)
	assert_int(s.index_calls).is_equal(5)
