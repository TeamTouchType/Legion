extends "res://tests/integration/qa/qa_net_base.gd"
## Adversarial QA: drop/reconnect during an optional trigger choice and during
## multi-selects (Spirit materials, Plan B targets); each completes exactly once.

# 2026-12-03: Arcane Sanct (91) is once per turn now; Wukong (72) keeps a start-of-turn choice.
const WUKONG := 72
# 2026-11-17: Flying Sandworm is 1S now; Cliff the Flying Bison (2S, no On Summon) keeps the material total of 2.
const SPIRIT_2 := 174
const PLAN_B := 163


func port() -> int:
	return 24794


func _drop_and_return() -> void:
	client.simulate_drop()
	assert_bool(await _wait(func(): return host.paused)).is_true()
	assert_bool(await _wait(func(): return not host.paused and host.remote_peer != 0, 900)).is_true()
	assert_bool(await _wait(func(): return not client._awaiting_view)).is_true()


func test_reconnect_during_a_start_of_turn_trigger_choice_applies_once() -> void:
	# Arrange
	var m: MatchEngine = await _client_turn2()
	var u := TB.unit(m, 1, TB.WATER, 0)
	TB.unit(m, 1, WUKONG, 1)
	await _end_client_turn(m)
	for i in 3:
		host.local_seat.send({"t": "next_phase"})
	assert_bool(await _await_pending(m, 1, "select")).is_true()
	var pid: int = m.pending["id"]
	# Act
	await _drop_and_return()
	assert_bool(await _wait(func(): return cpend().get("id", -1) == pid)).is_true()
	_client_choose(["your Basic Mage"])
	assert_bool(await _await_idle(m)).is_true()
	var seq := client._seq
	client.send_raw(seq, {"t": "choose", "id": pid, "indices": [1]})   # replayed command
	var n := client_errors.size()
	client.local_seat.send({"t": "choose", "id": pid, "indices": [1]}) # stale id, new seq
	assert_str(await _client_err_after(n)).contains("No such pending choice")
	# Assert
	assert_int(m.status_count(u, "nimble")).is_equal(1)


func test_reconnect_during_spirit_material_multiselect_summons_once() -> void:
	# Arrange
	var m: MatchEngine = await _client_turn2()
	var sp := TB.card(m, 1, SPIRIT_2, "extra")
	var mats := [TB.card(m, 1, TB.WATER, "spent"), TB.card(m, 1, TB.FIRE, "spent"), TB.card(m, 1, TB.EARTH, "spent")]
	var ex_before: int = m.players[1]["exhaust"].size()
	await _sync()
	client.local_seat.send({"t": "spirit", "uid": sp})
	assert_bool(await _await_pending(m, 1, "select")).is_true()
	var pid: int = m.pending["id"]
	# Act
	await _drop_and_return()
	assert_bool(await _wait(func(): return cpend().get("id", -1) == pid)).is_true()
	var n := client_errors.size()
	_client_choose(["Basic Mage (Water)"])
	assert_str(await _client_err_after(n)).contains("required")
	n = client_errors.size()
	client.local_seat.send({"t": "choose", "id": pid, "indices": [0, 0]})
	assert_str(await _client_err_after(n)).contains("Duplicate")
	_client_choose(["Basic Mage (Water)", "Basic Mage (Earth)"])
	assert_bool(await _await_pending(m, 1, "slot")).is_true()
	var seq := client._seq
	client.send_raw(seq, {"t": "choose", "id": pid, "indices": [0, 2]})   # replay
	_client_choose(["column 1"])
	if await _await_pending(m, 1, "stance", 120):
		_client_choose(["Attack"])
	assert_bool(await _await_idle(m)).is_true()
	# Assert
	assert_str(m.cards[sp]["zone"]).is_equal("unit")
	assert_int(m.players[1]["exhaust"].size()).is_equal(ex_before + 2)
	assert_str(m.cards[mats[1]]["zone"]).is_equal("spent")
	assert_int(m.field_units(1).filter(func(x): return m.cards[x]["id"] == SPIRIT_2).size()).is_equal(1)


func test_drop_during_host_plan_b_selection_blocks_host_then_resolves_once() -> void:
	# Arrange
	var m: MatchEngine = await _client_turn2()
	var atk := TB.unit(m, 1, TB.WATER, 0, "atk", 10)
	var h1 := TB.unit(m, 0, TB.EARTH, 0)
	var h2 := TB.unit(m, 0, TB.FIRE, 1)
	TB.set_card(m, 0, PLAN_B, 0)
	await _sync()
	client.local_seat.send({"t": "next_phase"})
	assert_bool(await _wait(func(): return m.phase == "battle")).is_true()
	client.local_seat.send({"t": "attack", "uid": atk})
	assert_bool(await _await_pending(m, 1, "attack_target")).is_true()
	_client_choose(["Basic Mage (Earth)"])
	assert_bool(await _await_pending(m, 0, "trap_response")).is_true()
	_host_choose(["Plan B"])
	assert_bool(await _await_pending(m, 0, "select")).is_true()
	var pd := hpend()
	# Act
	client.simulate_drop()
	assert_bool(await _wait(func(): return host.paused)).is_true()
	host.local_seat.send({"t": "choose", "id": pd["id"], "indices": _idx(pd, ["Basic Mage (Fire)"])})
	assert_str(host_errors[-1]).contains("paused")
	assert_str(m.cards[h2]["zone"]).is_equal("unit")
	assert_bool(await _wait(func(): return not host.paused, 900)).is_true()
	host.local_seat.send({"t": "choose", "id": pd["id"], "indices": _idx(pd, ["Basic Mage (Fire)"])})
	host.local_seat.send({"t": "choose", "id": pd["id"], "indices": _idx(pd, ["Basic Mage (Fire)"])})   # double click
	assert_bool(await _await_idle(m)).is_true()
	# Assert: one destruction, one heal; battle then resolves against Earth (10 vs 8)
	assert_str(m.cards[h2]["zone"]).is_equal("spent")
	assert_int(TB.log_text(m).count("(Plan B, 1 destroyed)")).is_equal(1)
	assert_str(m.cards[h1]["zone"]).is_equal("spent")
	assert_int(m.players[0]["hp"]).is_equal(60 - 2)   # owner, 10 Dec 2026 (b) #12: the +10 heal stops at the 60 max
