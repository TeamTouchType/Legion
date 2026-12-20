extends GdUnitTestSuite
## Join Game's one list of Steam friends and LAN games (FriendsPanel.merge and its rows).

const LOBBY := 109775243409823771


func after_test() -> void:
	SteamBridge.fake_friends = []


func _friend(id: int, n: String, state: String, over: Dictionary = {}) -> Dictionary:
	var f := {"id": id, "name": n, "state": state}
	f.merge(over, true)
	return SteamBridge.normalised_friend(f)


func _game(session: String, n: String, over: Dictionary = {}) -> Dictionary:
	var g := {"lan": true, "id": 0, "session": session, "address": "192.168.1.20", "port": 24680, "name": n, "online": true,
		"state": "hosting", "best_of": 3, "game": 0, "lobby_id": 0, "seat_open": true, "full": false,
		"version": SteamBridge.build_version(), "joinable": true}
	g.merge(over, true)
	return g


func _names(list: Array) -> Array:
	return list.map(func(f): return String(f["name"]))


func test_friends_and_lan_games_share_one_order() -> void:
	var list := FriendsPanel.merge([_friend(1, "Tom", "in_series"), _friend(2, "Mira", "hosting", {"lobby_id": LOBBY})],
		[_game("a", "Aldric"), _game("b", "Zed", {"state": "in_series"})])
	assert_array(_names(list)).is_equal(["Aldric", "Mira", "Zed", "Tom"])   # what can be joined first


func test_a_host_seen_both_ways_is_listed_once_over_steam() -> void:
	var mira := _friend(2, "Mira", "hosting", {"lobby_id": LOBBY, "lan_session": "aa"})
	var list := FriendsPanel.merge([mira], [_game("aa", "Mira on LAN"), _game("bb", "Aldric")])
	assert_array(_names(list)).is_equal(["Aldric", "Mira"])


func test_a_host_in_a_series_seen_both_ways_is_listed_once_where_it_can_be_joined() -> void:
	# Steam offers no lobby during a series; the LAN game still takes spectators and its returning player.
	var mira := _friend(2, "Mira", "in_series", {"lan_session": "aa"})
	var list := FriendsPanel.merge([mira], [_game("aa", "Mira", {"state": "in_series", "game": 1, "seat_open": false})])
	assert_int(list.size()).is_equal(1)
	assert_bool(bool(list[0].get("lan", false))).is_true()


func test_rows_show_where_a_game_is_and_join_or_watch() -> void:
	SteamBridge.fake_friends = [_friend(2, "Mira", "hosting", {"lobby_id": LOBBY})]
	var joined := []
	var fp: FriendsPanel = auto_free(FriendsPanel.new(func(f): joined.append(f)))
	fp.discovery.version = SteamBridge.build_version()
	var b := {"session": "0000000000000001", "version": SteamBridge.build_version(), "port": 25000, "name": "Aldric",
		"best_of": 3, "game": 0, "state": "hosting", "seat_open": true}
	fp.discovery.take("192.168.1.20", LanBeacon.encode(b))
	b.merge({"session": "0000000000000002", "name": "Briar", "seat_open": false}, true)
	fp.discovery.take("192.168.1.21", LanBeacon.encode(b))
	b.merge({"session": "0000000000000003", "name": "Cleo", "version": "0.1.0"}, true)
	fp.discovery.take("192.168.1.22", LanBeacon.encode(b))
	assert_array(fp.rows.map(func(r): return [String(r.friend["name"]), r.via])).is_equal(
		[["Aldric", "lan"], ["Briar", "lan"], ["Mira", "steam"], ["Cleo", "lan"]])
	assert_str(fp.rows[0].join_button.text).is_equal("Join")
	assert_str(fp.rows[1].join_button.text).is_equal("Watch")
	assert_object(fp.rows[3].join_button).is_null()
	assert_object(FriendsPanel.dot_color(fp.rows[3].friend)).is_equal(FriendsPanel.DOT_AWAY)
	assert_str(FriendsPanel.status_text(fp.rows[3].friend)).is_equal("v0.1.0")
	fp.rows[0].join_button.pressed.emit()
	assert_str(joined[0]["address"]).is_equal("192.168.1.20")
	assert_int(joined[0]["port"]).is_equal(25000)
	for n in ["lan", "steam"]:
		assert_object(Gilt.icon(n)).is_not_null()


func test_lan_games_alone_fill_the_list_without_steam() -> void:
	SteamBridge.fake_friends = []
	var was_ok := SteamBridge._ok
	SteamBridge._ok = false
	var fp: FriendsPanel = auto_free(FriendsPanel.new(func(_f): pass))
	assert_bool(fp.empty.visible).is_true()
	fp.discovery.take("10.0.0.2", LanBeacon.encode({"session": "0000000000000001", "version": "0.1.0", "port": 1, "name": "Ana",
		"best_of": 1, "state": "hosting", "seat_open": true}))
	SteamBridge._ok = was_ok
	assert_bool(fp.empty.visible).is_false()
	assert_int(fp.rows.size()).is_equal(1)
	assert_str(fp.count_label.text).is_empty()


func test_presence_carries_the_lan_id_while_hosting_and_playing_only() -> void:
	for st in ["hosting", "in_series"]:
		assert_str(SteamBridge.presence_keys(st, {"lan": "aa"})[SteamBridge.RP_LAN]).is_equal("aa")
	assert_str(SteamBridge.presence_keys("online", {"lan": "aa"})[SteamBridge.RP_LAN]).is_empty()
