extends "res://tests/integration/qa/qa_net_base.gd"
## Owner, 10 Dec 2026 (b), #53: "resuming a multiplayer run should put you into the lobby screen with the options disabled
## apart from invite". The host opens a lobby holding the saved series (NetSession `hold` with "resume"): its Best of
## and decks are the save's and cannot change, the saved opponent alone takes seat 1 (anyone else watches), a guest who
## leaves keeps the seat theirs, and Resume series carries the series on from its save. Over real ENet on localhost
## (the Steam transport shares every lobby path; on Steam the saved opponent is matched by Steam id).


func port() -> int:
	return 24853


## A series between games 1 and 2 (seat 0 won game 1), its seat 1 bound to LAN token `token`; per-seat deck modes.
func _saved(token: String) -> Series:
	var s := Series.new()
	s.setup({"seed": 53, "best_of": 5, "deck_modes": ["starter", "draft"], "mode": "lan", "names": ["Host", "Mira"]})
	s.client_token = token
	return s


## Seat 1's LAN token of this install (NetSession keeps it in its session file; join_enet reuses it).
func _client_token() -> String:
	client._session_key = "enet"
	return client._load_or_make_token()


func _hold(s: Series) -> void:
	assert_str(host.host_enet(port(), {"resume": s}, true)).is_empty()


func test_the_lobby_holds_the_saved_series_settings_locked() -> void:
	# Arrange
	var s := _saved(_client_token())
	s.scores = [1, 0]
	# Act
	_hold(s)
	# Assert: a lobby (no series under way), the saved settings and score, the save itself held
	assert_bool(host.in_lobby).is_true()
	assert_bool(host.resume_lobby).is_true()
	assert_bool(host.is_active()).is_false()
	var st := host.lobby_state()
	assert_bool(st["resume"]).is_true()
	assert_int(int(st["best_of"])).is_equal(5)
	assert_array(st["deck_modes"]).is_equal(["starter", "draft"])
	assert_array(st["scores"]).is_equal([1, 0])
	assert_object(host.series).is_same(s)
	# The host cannot change them.
	host.set_lobby_config({"best_of": 7, "deck_mode": "draft"})
	assert_int(int(host.lobby_state()["best_of"])).is_equal(5)
	assert_array(host.lobby_deck_modes()).is_equal(["starter", "draft"])


func test_the_saved_opponent_is_seated_and_resume_carries_the_series_on() -> void:
	# Arrange
	var s := _saved(_client_token())
	s.scores = [1, 0]
	_hold(s)
	assert_str(client.join_enet("127.0.0.1", port())).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and client.in_lobby)).is_true()
	# The guest sees the saved series' lobby: locked settings, the score.
	var cst := client.lobby_state()
	assert_bool(cst["resume"]).is_true()
	assert_bool(cst["spectator"]).is_false()
	assert_array(cst["scores"]).is_equal([1, 0])
	assert_array(cst["deck_modes"]).is_equal(["starter", "draft"])
	# The guest's own deck choice does not change the save's.
	client.set_lobby_deck_mode("starter")
	client.set_lobby_ready(true)
	assert_bool(await _wait(func(): return host.guest_ready)).is_true()
	assert_array(host.lobby_deck_modes()).is_equal(["starter", "draft"])
	# Act
	assert_str(host.start_lobby_series()).is_empty()
	# Assert: the same series goes on (its score), both players get its view, it is saved at checkpoints again
	assert_bool(host.in_lobby).is_false()
	assert_bool(host.resume_lobby).is_false()
	assert_object(host.series).is_same(s)
	assert_array(host.series.scores).is_equal([1, 0])
	assert_bool(await _wait(func(): return String(cview().get("stage", "")) == s.stage)).is_true()
	assert_array(cview().get("scores", [])).is_equal([1, 0])
	assert_bool(host.series.checkpoint.get_connections().size() > 0).is_true()


func test_another_player_only_watches_a_saved_series_lobby() -> void:
	# Arrange: the save belongs to someone else's token
	_hold(_saved("0123456789abcdef01234567"))
	# Act
	assert_str(client.join_enet("127.0.0.1", port())).is_empty()
	# Assert: seated as a spectator, the seat stays free for the saved opponent
	assert_bool(await _wait(func(): return client.is_spectator and client.in_lobby)).is_true()
	assert_int(host.remote_peer).is_equal(0)
	var cst := client.lobby_state()
	assert_bool(cst["spectator"]).is_true()
	assert_bool(cst["resume"]).is_true()
	assert_str(String(cst["guest_name"])).is_equal("Mira")


func test_a_guest_who_leaves_keeps_the_saved_seat_theirs() -> void:
	# Arrange
	var tok := _client_token()
	var s := _saved(tok)
	_hold(s)
	assert_str(client.join_enet("127.0.0.1", port())).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0)).is_true()
	var seated_name := String(s.names[1])
	# Act
	client.close()
	assert_bool(await _wait(func(): return host.remote_peer == 0)).is_true()
	# Assert: the saved opponent's token and name stay; nothing is wiped from the save
	assert_str(s.client_token).is_equal(tok)
	assert_str(String(s.names[1])).is_equal(seated_name)
	assert_str(String(s.names[1])).is_not_equal(NetSession.WAITING_NAME)
	assert_bool(host.resume_lobby).is_true()
	assert_array(host.lobby_deck_modes()).is_equal(["starter", "draft"])
