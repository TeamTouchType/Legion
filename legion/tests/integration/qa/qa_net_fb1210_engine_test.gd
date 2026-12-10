extends "res://tests/integration/qa/qa_net_base.gd"
## Owner feedback of 10 Dec 2026 over the network (the remote client is seat 1): an effect summon's Attack / Defense
## prompt reaches the client, names the summoned unit and its answer is honoured; a pick from the opponent's Spent
## (Into the Void) reaches the client with no Cancel, and a Cancel sent anyway is refused.

const TAG_TEAM_X := 12             # once per turn: lose 1 AP to summon a unit with 20 ATK or less from Spent in this column
const INTO_THE_VOID := 101


func port() -> int:
	return 24812


func test_client_effect_summon_offers_the_stance_and_honours_defense() -> void:
	# Arrange
	var m: MatchEngine = await _client_turn2()
	var x := TB.unit(m, 1, TAG_TEAM_X, 3)
	m.players[1]["spent"].clear()
	var dead := TB.card(m, 1, TB.WATER, "spent")
	m.players[1]["ap"] = 5
	await _sync()
	# Act
	client.local_seat.send({"t": "ability", "uid": x, "idx": 0})
	assert_bool(await _await_pending(m, 1, "select")).is_true()
	client.local_seat.send({"t": "choose", "id": cpend()["id"], "indices": [0]})   # the only unit in Spent (a remote seat answers by index)
	if await _await_pending(m, 1, "slot", 120):
		client.local_seat.send({"t": "choose", "id": cpend()["id"], "indices": [0]})
	assert_bool(await _await_pending(m, 1, "stance")).is_true()
	# Assert: the client sees both stances and the unit being summoned
	assert_array(_labels(cpend())).contains_exactly([SummonOps.STANCE_ATK_LABEL, SummonOps.STANCE_DEF_LABEL])
	assert_int(int(cpend().get("placing_uid", -1))).is_equal(dead)
	_client_choose(["Defense"])
	assert_bool(await _wait(func(): return m.unit_on_field(dead))).is_true()
	assert_str(m.cards[dead]["stance"]).is_equal("def")


func test_client_pick_from_the_opponents_spent_cannot_be_cancelled() -> void:
	# Arrange
	var m: MatchEngine = await _client_turn2()
	m.players[0]["spent"].clear()
	var theirs := TB.card(m, 0, TB.WATER, "spent")
	var v := TB.card(m, 1, INTO_THE_VOID)
	await _sync()
	# Act
	client.local_seat.send({"t": "cast", "uid": v})
	assert_bool(await _await_pending(m, 1, "select")).is_true()
	# Assert
	assert_bool(bool(cpend()["cancellable"])).is_false()
	var n := client_errors.size()
	client.local_seat.send({"t": "cancel", "id": cpend()["id"]})
	assert_str(await _client_err_after(n)).is_not_empty()
	assert_str(m.pending.get("kind", "")).is_equal("select")
	client.local_seat.send({"t": "choose", "id": cpend()["id"], "indices": [0]})   # the only card in their Spent
	assert_bool(await _wait(func(): return m.cards[theirs]["zone"] == "exhaust")).is_true()
