extends "res://tests/integration/qa/qa_net_base.gd"
## A guest's name is whatever their program sends. The host cleans it before it is kept, so it reaches the seat, the
## views, the series log and the game log as one line of plain text.


## The guest introduces themselves as `n`, whatever their own game would have sent.
func _join_as(n: String) -> void:
	client.api.connected_to_server.disconnect(client._on_connected)
	client.api.connected_to_server.connect(func(): client._c2s_hello.rpc_id(1, "guest-name-token-0001", n, 0))
	assert_str(host.host_enet(port, {"seed": 99, "best_of": 3})).is_empty()
	assert_str(client.join_enet("127.0.0.1", port)).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and not cview().is_empty())).is_true()


func test_a_guests_name_is_cleaned_before_it_is_kept_or_logged(sent: String, kept: String, test_parameters := [
		["Eve\nGAME OVER: Eve wins", "Eve GAME OVER: Eve wins"],
		["[TAG] Bob", "[TAG] Bob"],
		["E\u200bve\u0007", "E ve"],
		["   ", "Player"],
		["", "Player"],
		["Mira of the Long Northern Winter", "Mira of the Long Norther"]]) -> void:
	await _join_as(sent)
	assert_str(String(host.series.names[1])).is_equal(kept)
	assert_str(String(cview()["names"][1])).is_equal(kept)
	assert_str(host.lobby_state().guest_name).is_equal(kept)
	host.local_seat.send({"t": "pick_starter", "index": 0})
	host._apply(1, 1, {"t": "pick_starter", "index": 2})
	assert_str(host.series.stage).is_equal(Series.STAGE_GAME)
	assert_str(host.series.game.pname(1)).is_equal(kept)
	host.series.game.add_log("%s is here." % host.series.game.pname(1))
	var lines: Array = host.series.series_log + host.series.game.log_entries.map(func(e): return String(e["pub"]))
	assert_bool(lines.any(func(l): return l.contains(kept))).is_true()
	for l: String in lines:
		assert_bool(l.contains("\n") or l.contains("\u200b")).is_false()
