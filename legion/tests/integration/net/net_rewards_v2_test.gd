extends GdUnitTestSuite
## Rewards v2 over a real ENet connection (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md):
## a network client sends the new reward commands (reward_upgrade + reward_upgrade_pick, reward_choose,
## reward_duplicate, reward_remove by deck_index) and draft_bonus, the host accepts them, and the new
## view fields (costs, choose_ids, pending_kind, upgrade_offer, deck upgrades, draft bonus) reach it.

const PORT := 24811
const SMALL := {"unit": 2, "spell": 1, "trap": 0, "power": 0, "extra": 0}
const DraftHelper := preload("res://tests/helpers/draft_helper.gd")

var host: NetSession
var client: NetSession
var roots: Array = []
var client_errors: Array = []


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves"
	client_errors = []
	var hroot := Node.new()
	hroot.name = "H"
	add_child(hroot)
	var croot := Node.new()
	croot.name = "C"
	add_child(croot)
	roots = [hroot, croot]
	host = NetSession.new()
	hroot.add_child(host)
	client = NetSession.new()
	croot.add_child(client)
	client.local_seat.status_changed.connect(func(t): if t != "": client_errors.append(t))


func after_test() -> void:
	for n in roots:
		n.queue_free()
	roots = []
	for i in 5:
		await get_tree().process_frame


func _wait(cond: Callable, frames: int = 600) -> bool:
	var deadline := Time.get_ticks_msec() + frames * 1000 / 60
	while Time.get_ticks_msec() < deadline:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _cview() -> Dictionary:
	return client.local_seat.last_view


func _connect(overrides: Dictionary) -> void:
	assert_str(host.host_enet(PORT, overrides)).is_empty()
	assert_str(client.join_enet("127.0.0.1", PORT)).is_empty()
	assert_bool(await _wait(func(): return host.remote_peer != 0 and not _cview().is_empty())).is_true()


func test_client_uses_every_new_reward_over_the_network(timeout := 60000) -> void:
	# Arrange: game 1 conceded by the client, both seats at the rewards stage.
	await _connect({"seed": 41, "best_of": 3})
	host.local_seat.send({"t": "pick_starter", "index": 0})
	client.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_GAME)).is_true()
	client.local_seat.send({"t": "concede"})
	assert_bool(await _wait(func(): return String(_cview().get("stage", "")) == Series.STAGE_REWARDS)).is_true()
	var r: Dictionary = _cview()["rewards"]
	assert_dict(r["costs"]).is_equal(host.series.reward_costs())
	assert_bool(r["choose_ids"].has(13)).is_true()
	assert_int(int(_cview()["deck"][4]["deck_index"])).is_equal(4)
	client_errors.clear()
	# Act 1: Upgrade the copy at index 4, then pick from the offer the client sees.
	client.local_seat.send({"t": "reward_upgrade", "deck_index": 4})
	assert_bool(await _wait(func(): return String(_cview()["rewards"].get("pending_kind", "")) == "upgrade")).is_true()
	var offer: Array = _cview()["rewards"]["upgrade_offer"]
	assert_int(offer.size()).is_equal(3)
	client.local_seat.send({"t": "reward_upgrade_pick", "index": 2})
	assert_bool(await _wait(func(): return String(_cview()["rewards"].get("pending_kind", "x")) == "")).is_true()
	# Assert 1
	assert_array(_cview()["deck"][4]["upgrades"]).is_equal([String(offer[2]["key"])])
	assert_array(host.series.deck_upgrades[1][4]).is_equal([String(offer[2]["key"])])
	# Act 2: remove the copy at index 0 by deck index (Upgrade costs 200 gold since FB-8, 3 Dec 2026 and the
	# gold of 8 Dec 2026: 200 left), then finish with the last 100 gold unspent.
	var size: int = host.series.decks[1].size()
	client.local_seat.send({"t": "reward_remove", "deck_index": 0})
	assert_bool(await _wait(func(): return int(_cview()["rewards"]["left"]) == 100)).is_true()
	client.local_seat.send({"t": "reward_finish"})
	assert_bool(await _wait(func(): return bool(_cview()["rewards"].get("done", false)))).is_true()
	# Assert 2
	assert_int(host.series.decks[1].size()).is_equal(size - 1)
	assert_array(client_errors).is_empty()


func test_client_add_and_duplicate_over_the_network(timeout := 60000) -> void:
	# Arrange
	await _connect({"seed": 42, "best_of": 3})
	host.local_seat.send({"t": "pick_starter", "index": 0})
	client.local_seat.send({"t": "pick_starter", "index": 1})
	assert_bool(await _wait(func(): return host.series.stage == Series.STAGE_GAME)).is_true()
	client.local_seat.send({"t": "concede"})
	assert_bool(await _wait(func(): return String(_cview().get("stage", "")) == Series.STAGE_REWARDS)).is_true()
	var size: int = host.series.decks[1].size()
	client_errors.clear()
	# Act
	client.local_seat.send({"t": "reward_duplicate", "deck_index": 5})
	assert_bool(await _wait(func(): return int(_cview()["rewards"]["left"]) == 200)).is_true()
	client.local_seat.send({"t": "reward_choose", "card_id": 70})
	await _wait(func(): return client_errors.has(Series.NOT_ENOUGH_POINTS), 120)
	# Assert: Duplicate (200 gold) worked; Add (400) with 200 gold left is refused with the shared message.
	assert_int(host.series.decks[1].size()).is_equal(size + 1)
	assert_bool(client_errors.has(Series.NOT_ENOUGH_POINTS)).is_true()
	assert_int(_cview()["deck"].size()).is_equal(size + 1)


func test_client_draft_bonus_over_the_network(timeout := 60000) -> void:
	# Arrange
	await _connect({"seed": 43, "deck_mode": "draft", "draft_quota": SMALL})
	for i in 3:
		var before: int = int(_cview()["draft"]["step"])
		client.local_seat.send({"t": "draft_pick", "index": 0})
		assert_bool(await _wait(func(): return int(_cview()["draft"]["step"]) > before)).is_true()
	assert_array(_cview()["draft"]["bonus_options"]).is_equal([82, 83])
	client_errors.clear()
	# Act
	client.local_seat.send({"t": "draft_bonus", "card_id": 83})
	assert_bool(await _wait(func(): return int(_cview()["draft"]["bonus"]) == 83)).is_true()
	# Owner, 8 Dec 2026: the basic unit starts unchosen and must be chosen before confirming.
	client.local_seat.send(DraftHelper.default_basic_cmd())
	assert_bool(await _wait(func(): return not (_cview()["draft"]["basic"] as Dictionary).is_empty())).is_true()
	client.local_seat.send({"t": "draft_confirm"})
	assert_bool(await _wait(func(): return host.series.deck_ready[1])).is_true()
	# Assert
	assert_int(host.series.decks[1].count(83)).is_equal(host.series.draft[1]["picked"].count(83) + 1)
	assert_array(client_errors).is_empty()
