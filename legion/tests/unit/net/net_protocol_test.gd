extends GdUnitTestSuite
## What a player on 0.8.26 and one on this build have to agree on to play together: the session's messages, its node and
## the keys of what it sends. Every value here was read from 0.8.26. A new key is fine; a message added, removed, renamed
## or changed is not, because Godot numbers messages by name and refuses a peer whose list differs.

const ANY := MultiplayerAPI.RPC_MODE_ANY_PEER
const HOST := MultiplayerAPI.RPC_MODE_AUTHORITY
const RELIABLE := MultiplayerPeer.TRANSFER_MODE_RELIABLE
const ORDERED := MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
## Message: [who may send it, transfer mode, argument types].
const MESSAGES := {
	"_c2s_chat": [ANY, RELIABLE, [TYPE_STRING]],
	"_c2s_command": [ANY, RELIABLE, [TYPE_INT, TYPE_DICTIONARY]],
	"_c2s_cosmetics": [ANY, RELIABLE, [TYPE_NIL]],
	"_c2s_cursor": [ANY, ORDERED, [TYPE_FLOAT, TYPE_FLOAT]],
	"_c2s_hello": [ANY, RELIABLE, [TYPE_STRING, TYPE_STRING, TYPE_INT]],
	"_c2s_lobby_deck": [ANY, RELIABLE, [TYPE_NIL]],
	"_c2s_lobby_ready": [ANY, RELIABLE, [TYPE_NIL]],
	"_s2c_chat": [HOST, RELIABLE, [TYPE_DICTIONARY]],
	"_s2c_cursor": [HOST, ORDERED, [TYPE_INT, TYPE_FLOAT, TYPE_FLOAT]],
	"_s2c_error": [HOST, RELIABLE, [TYPE_STRING]],
	"_s2c_spectator": [HOST, RELIABLE, [TYPE_INT]],
	"_s2c_view": [HOST, RELIABLE, [TYPE_PACKED_BYTE_ARRAY, TYPE_INT]],
	"_s2c_welcome": [HOST, RELIABLE, [TYPE_INT]],
}
const LOBBY_VIEW := ["you", "stage", "best_of", "deck_mode", "names", "scores", "game_no", "history", "deck_ready", "series_log", "lobby"]
const LOBBY := ["ready", "guest", "ids", "deck_modes", "icons", "resume"]
const NET := ["paused", "opponent_saved", "opponent_connected", "message", "transport", "is_host", "lobby", "claim_in", "suspended", "spectators"]
const SERIES_VIEW := ["you", "stage", "scores", "game_no", "best_of", "names", "series_log", "history", "last_loser", "deck_mode",
	"deck_modes", "deck_ready", "deck_name", "forfeit_by", "save_id", "at_checkpoint", "tel_ids", "mode", "bot_deck_pick", "cosmetics"]
const MATCH := ["you", "turn", "active", "phase", "winner", "first_turn", "reversal", "players", "battle_blocked", "pending", "log",
	"resolving", "actions", "extra_avail", "mastery_plays"]

var session: NetSession


func before_test() -> void:
	SteamOff.begin()
	session = auto_free(NetSession.new())
	add_child(session)


func after_test() -> void:
	SteamOff.end()
	session.close()


func test_the_session_has_the_messages_of_0826_and_no_other() -> void:
	var config: Dictionary = (session.get_script() as Script).get_rpc_config()
	var names := config.keys().map(func(n): return String(n))
	names.sort()
	assert_array(names).is_equal(MESSAGES.keys())
	for n in MESSAGES:
		var c: Dictionary = config[StringName(n)]
		assert_array([n, c["rpc_mode"], c["transfer_mode"], c["call_local"], c.get("channel", 0)]) \
			.is_equal([n, MESSAGES[n][0], MESSAGES[n][1], false, 0])


func test_the_messages_take_the_arguments_of_0826() -> void:
	var methods := {}
	for m in (session.get_script() as Script).get_script_method_list():
		methods[String(m["name"])] = m
	for n in MESSAGES:
		var types: Array = (methods[n]["args"] as Array).map(func(a): return int(a["type"]))
		assert_array([n] + types).is_equal([n] + MESSAGES[n][2])
		assert_array(methods[n]["default_args"]).is_empty()


func test_messages_are_sent_to_the_session_node_itself() -> void:
	assert_str(String(session.name)).is_equal("NetSession")
	assert_str(String(session.api.root_path)).is_equal(String(session.get_path()))


func test_a_guest_is_sent_every_key_0826_reads() -> void:
	assert_str(session.host_enet(NetTestPorts.one(), {"seed": 1, "best_of": 3}, true)).is_empty()
	var lobby := session.lobby_view(NetSession.CLIENT_SEAT)
	assert_array(lobby.keys()).contains(LOBBY_VIEW)
	assert_array(lobby["lobby"].keys()).contains(LOBBY)
	assert_array(session._net_info(NetSession.CLIENT_SEAT).keys()).contains(NET)
	var s := Series.new()
	s.setup({"seed": 1})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	var view := s.view_for(NetSession.CLIENT_SEAT)
	assert_array(view.keys()).contains(SERIES_VIEW)
	assert_array(view["match"].keys()).contains(MATCH)


func test_a_chat_line_has_the_keys_0826_reads() -> void:
	assert_str(session.host_enet(NetTestPorts.one(), {"seed": 1, "best_of": 3}, true)).is_empty()
	assert_str(session.send_chat("hello")).is_empty()
	assert_array(session.chat_log[0].keys()).contains(["from", "role", "seat", "sid", "text"])
