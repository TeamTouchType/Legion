extends GdUnitTestSuite
## Rewards v2 (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): reward costs from
## mode_config `reward_costs`, refusals when a reward costs more than the points left, the new
## rewards (Add a card, Duplicate, Upgrade + pick, Remove by deck index), the generalised pending
## offer, the reward view's new fields, save/load of a pending upgrade offer, and spectators.
## Owner, 8 Dec 2026: reward points are gold, 100 gold per former point (Series.GOLD_PER_POINT); a
## series saved before gold is converted on load.

const SABOTEURS := 166      # Saboteurs' Guild, a Power in starter deck 0 (index 3)
const KRAKESHIN := 70       # a Unit in starter deck 0 (index 5)
const CHAOS_WITCH := 13     # not in starter deck 0
const EXTRA_INDEX := 13     # deck 0's first Extra Deck card (66)


## Starter decks 0 and 1, game 1 conceded by the first player: both seats at the rewards stage.
func _rewards_series(overrides: Dictionary = {}) -> Series:
	var s := Series.new()
	var o := {"seed": 11, "best_of": 3}
	o.merge(overrides, true)
	s.setup(o)
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(s.game.active, {"t": "concede"})
	return s


func test_reward_costs_come_from_mode_config() -> void:
	# Arrange
	var s := _rewards_series()
	# Act
	var costs: Dictionary = s.reward_costs()
	# Assert
	# Owner 3 Dec 2026 (FB-8): Add a card costs 4, Upgrade a card costs 2; owner 8 Dec 2026: x100 gold.
	assert_dict(costs).is_equal({"draft": 100, "add": 400, "duplicate": 200, "upgrade": 200, "remove": 100, "basic": 100, "extra_basic": 100, "heal": 300})
	assert_int(int(s.cfg["rewards_per_game"])).is_equal(400)


## Only a changed client can send it: the game offers a heal in campaign rooms alone.
func test_a_heal_outside_a_campaign_is_refused_and_costs_nothing() -> void:
	var s := _rewards_series()
	var before: Dictionary = s.rewards[0].duplicate(true)
	var said: Variant = s.submit(0, {"t": "reward_heal"})
	assert_str(str(said)).is_equal("Choose a reward.")
	assert_dict(s.rewards[0]).is_equal(before)
	assert_int(s.campaign_hp).is_equal(0)


func test_reward_costs_override_is_used() -> void:
	# Arrange
	var s := _rewards_series({"reward_costs": {"draft": 250, "add": 300, "duplicate": 200, "upgrade": 300, "remove": 100, "basic": 100, "extra_basic": 100}})
	# Act
	assert_str(s.submit(0, {"t": "reward_type", "category": "unit"})).is_empty()
	# Assert
	assert_int(int(s.rewards[0]["left"])).is_equal(150)


func test_add_a_card_spends_400_gold_and_appends_the_chosen_card() -> void:
	# Arrange
	var s := _rewards_series()
	var size: int = s.decks[0].size()
	# Act
	var err := s.submit(0, {"t": "reward_choose", "card_id": CHAOS_WITCH})
	# Assert
	assert_str(err).is_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(0)
	assert_int(s.decks[0].size()).is_equal(size + 1)
	assert_int(int(s.decks[0][-1])).is_equal(CHAOS_WITCH)
	assert_array(s.deck_upgrades[0][-1]).is_empty()
	assert_str(String(s.rewards[0]["taken"][-1])).is_equal("Added Chaos Witch")


func test_add_a_card_refuses_a_basic_unit_or_unknown_card() -> void:
	# Arrange
	var s := _rewards_series()
	# Act / Assert
	assert_str(s.submit(0, {"t": "reward_choose", "card_id": TB.WATER})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_choose", "card_id": 99999})).is_not_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(400)


func test_add_a_card_accepts_an_extra_deck_card() -> void:
	# Arrange
	var s := _rewards_series()
	var extra_id := -1
	for id in CardOffers.choose_pool():
		if CardDB.is_extra_category(String(CardDB.get_def(int(id))["category"])):
			extra_id = int(id)
			break
	# Act / Assert
	assert_int(extra_id).is_not_equal(-1)
	assert_str(s.submit(0, {"t": "reward_choose", "card_id": extra_id})).is_empty()


func test_reward_costing_more_than_gold_left_is_refused() -> void:
	# Arrange: Duplicate (200) and Remove (100) leave 100 gold.
	var s := _rewards_series()
	s.submit(0, {"t": "reward_duplicate", "deck_index": 5})
	s.submit(0, {"t": "reward_remove", "deck_index": 0})
	var size: int = s.decks[0].size()
	# Act
	var e_add := s.submit(0, {"t": "reward_choose", "card_id": CHAOS_WITCH})
	var e_dup := s.submit(0, {"t": "reward_duplicate", "deck_index": 5})
	var e_up := s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	# Assert
	assert_str(e_add).is_equal(SeriesRewards.NOT_ENOUGH_GOLD)
	assert_str(e_dup).is_equal(SeriesRewards.NOT_ENOUGH_GOLD)
	assert_str(e_up).is_equal(SeriesRewards.NOT_ENOUGH_GOLD)
	assert_str(SeriesRewards.NOT_ENOUGH_GOLD).is_equal("Not enough reward points.")
	assert_int(s.decks[0].size()).is_equal(size)
	assert_int(int(s.rewards[0]["left"])).is_equal(100)
	# A 100-gold reward still works and finishes the rewards.
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_empty()
	assert_bool(bool(s.rewards[0]["done"])).is_true()


func test_duplicate_appends_a_copy_with_its_upgrades_for_200_gold() -> void:
	# Arrange: the copy at index 5 holds an upgrade; O29 (owner, 7 Dec 2026): the duplicate copies it.
	var s := _rewards_series()
	s.deck_upgrades[0][5] = ["economy"]
	var size: int = s.decks[0].size()
	# Act
	var err := s.submit(0, {"t": "reward_duplicate", "deck_index": 5})
	# Assert
	assert_str(err).is_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(200)
	assert_int(s.decks[0].size()).is_equal(size + 1)
	assert_int(int(s.decks[0][-1])).is_equal(KRAKESHIN)
	assert_array(s.deck_upgrades[0][-1]).is_equal(["economy"])
	assert_array(s.deck_upgrades[0][5]).is_equal(["economy"])
	# Owner, 10 Dec 2026: the chosen list names the copy's upgrades too.
	assert_str(String(s.rewards[0]["taken"][-1])).is_equal("Duplicated Krakeshin: Economy")


func test_duplicate_refuses_a_bad_deck_index() -> void:
	# Arrange
	var s := _rewards_series()
	# Act / Assert
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 999})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": -1})).is_not_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(400)


func test_upgrade_spends_200_gold_at_once_and_offers_three_upgrades() -> void:
	# Arrange
	var s := _rewards_series()
	# Act
	var err := s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	# Assert
	assert_str(err).is_empty()
	var r: Dictionary = s.rewards[0]
	assert_int(int(r["left"])).is_equal(200)
	assert_str(String(r["pending_kind"])).is_equal("upgrade")
	assert_bool(bool(r["pending"])).is_true()
	assert_int(int(r["upgrade_index"])).is_equal(5)
	assert_int(r["upgrade_offer"].size()).is_equal(3)
	for k in r["upgrade_offer"]:
		assert_array(CardUpgrades.keys()).contains([String(k)])
	assert_bool(bool(r["done"])).is_false()


func test_upgrade_pick_applies_the_chosen_upgrade_and_logs_it() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	var key := String(s.rewards[0]["upgrade_offer"][1])
	# Act
	var err := s.submit(0, {"t": "reward_upgrade_pick", "index": 1})
	# Assert
	assert_str(err).is_empty()
	assert_array(s.deck_upgrades[0][5]).is_equal([key])
	assert_str(String(s.rewards[0]["pending_kind"])).is_empty()
	assert_bool(bool(s.rewards[0]["pending"])).is_false()
	assert_array(s.rewards[0]["upgrade_offer"]).is_empty()
	assert_str(String(s.rewards[0]["taken"][-1])).is_equal("Upgraded Krakeshin: %s" % CardUpgrades.display_name(key))


func test_while_an_upgrade_offer_is_pending_only_its_pick_is_accepted() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	# Act / Assert
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_type", "category": "unit"})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_add", "index": 0})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_finish"})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_upgrade_pick", "index": 7})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_upgrade_pick", "index": 0})).is_empty()


func test_while_a_draft_offer_is_pending_only_its_pick_is_accepted() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_type", "category": "unit"})
	# Act / Assert
	assert_str(String(s.rewards[0]["pending_kind"])).is_equal("draft")
	assert_str(s.submit(0, {"t": "reward_upgrade_pick", "index": 0})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_choose", "card_id": CHAOS_WITCH})).is_not_empty()
	assert_str(s.submit(0, {"t": "reward_add", "index": 0})).is_empty()
	assert_str(String(s.rewards[0]["taken"][-1])).starts_with("Drafted ")


func test_upgrade_offers_only_the_upgrades_the_copy_lacks() -> void:
	# Arrange: the copy already has every upgrade it may take in a series but Empower (owner's CSV of 11 Dec 2026: 13
	# upgrades, the campaign-only ones never offered here).
	var s := _rewards_series()
	var all := CardUpgrades.available(int(s.decks[0][5]), [])
	assert_bool("empower" in all).is_true()
	s.deck_upgrades[0][5] = all.filter(func(k): return k != "empower")
	# Act
	assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": 5})).is_empty()
	# Assert
	assert_array(s.rewards[0]["upgrade_offer"]).is_equal(["empower"])


func test_upgrade_is_refused_when_the_copy_has_every_upgrade() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][5] = CardUpgrades.keys()
	# Act
	var err := s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	# Assert
	assert_str(err).is_not_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(400)
	assert_str(String(s.rewards[0]["pending_kind"])).is_empty()


func test_upgrade_never_offers_innate_for_an_extra_deck_card() -> void:
	# Arrange / Act: several rolls on the Extra Deck copy.
	for seed_value in [1, 2, 3, 4, 5, 6]:
		var s := _rewards_series({"seed": seed_value})
		assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": EXTRA_INDEX})).is_empty()
		# Assert
		assert_bool("innate" in s.rewards[0]["upgrade_offer"]).is_false()
		assert_int(s.rewards[0]["upgrade_offer"].size()).is_equal(3)


func test_remove_by_deck_index_removes_that_copy_and_its_upgrades() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][1] = ["vitality"]
	var size: int = s.decks[0].size()
	# Act
	var err := s.submit(0, {"t": "reward_remove", "deck_index": 1})
	# Assert
	assert_str(err).is_empty()
	assert_int(s.decks[0].size()).is_equal(size - 1)
	assert_int(s.deck_upgrades[0].size()).is_equal(size - 1)
	for u in s.deck_upgrades[0]:
		assert_bool("vitality" in u).is_false()
	assert_str(String(s.rewards[0]["taken"][-1])).is_equal("Removed Basic Beast")


func test_remove_by_card_id_still_works_and_prefers_a_plain_copy() -> void:
	# Arrange: the first Basic Beast copy is upgraded, the second is plain.
	var s := _rewards_series()
	s.deck_upgrades[0][0] = ["empower"]
	# Act
	var err := s.submit(0, {"t": "reward_remove", "card_id": 4})
	# Assert
	assert_str(err).is_empty()
	assert_int(s.decks[0].count(4)).is_equal(2)
	assert_array(s.deck_upgrades[0][0]).is_equal(["empower"])
	assert_int(s.deck_upgrades[0].size()).is_equal(s.decks[0].size())


func test_remove_refuses_a_bad_deck_index() -> void:
	# Arrange
	var s := _rewards_series()
	# Act / Assert
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 500})).is_not_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(400)


func test_reward_view_has_costs_choose_ids_and_pending_fields() -> void:
	# Arrange
	var s := _rewards_series()
	s.deck_upgrades[0][5] = ["economy"]
	# Act
	var v: Dictionary = s.view_for(0)
	# Assert
	var r: Dictionary = v["rewards"]
	assert_dict(r["costs"]).is_equal(s.reward_costs())
	assert_bool(r["choose_ids"].has(CHAOS_WITCH)).is_true()
	assert_bool(r["choose_ids"].has(TB.WATER)).is_false()
	for id in r["choose_ids"]:
		assert_bool(id is int).is_true()
	assert_str(String(r["pending_kind"])).is_empty()
	assert_array(r["upgrade_offer"]).is_empty()
	assert_int(int(r["upgrade_index"])).is_equal(-1)
	assert_int(v["deck"].size()).is_equal(s.decks[0].size())
	assert_int(int(v["deck"][5]["deck_index"])).is_equal(5)
	assert_array(v["deck"][5]["upgrades"]).is_equal(["economy"])
	assert_array(v["deck"][0]["upgrades"]).is_empty()


func test_reward_view_shows_the_upgrade_offer_with_names_and_text() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	# Act
	var r: Dictionary = s.view_for(0)["rewards"]
	# Assert
	assert_str(String(r["pending_kind"])).is_equal("upgrade")
	assert_int(int(r["upgrade_index"])).is_equal(5)
	assert_int(r["upgrade_offer"].size()).is_equal(3)
	for o in r["upgrade_offer"]:
		assert_dict(o).is_equal(CardUpgrades.info(String(o["key"])))
		assert_str(String(o["name"])).is_not_empty()
		assert_str(String(o["text"])).is_not_empty()


func test_spectator_never_sees_reward_offers_or_decks() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	s.submit(1, {"t": "reward_type", "category": "unit"})
	# Act
	var v: Dictionary = s.spectator_view(0, 0)
	# Assert
	assert_bool(v.has("rewards")).is_false()
	assert_bool(v.has("deck")).is_false()
	var text := JSON.stringify(v)
	assert_bool(text.contains("upgrade_offer")).is_false()
	assert_bool(text.contains("choose_ids")).is_false()


func test_pending_upgrade_offer_survives_save_and_load() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_upgrade", "deck_index": 5})
	var offer: Array = s.rewards[0]["upgrade_offer"].duplicate()
	# Act: through JSON like SeriesStore.
	var d = JSON.parse_string(JSON.stringify(s.to_save()))
	var r := Series.from_save(d)
	# Assert
	assert_str(String(r.rewards[0]["pending_kind"])).is_equal("upgrade")
	assert_bool(bool(r.rewards[0]["pending"])).is_true()
	assert_int(int(r.rewards[0]["upgrade_index"])).is_equal(5)
	assert_array(r.rewards[0]["upgrade_offer"]).is_equal(offer)
	assert_int(int(r.rewards[0]["left"])).is_equal(200)
	assert_str(r.submit(0, {"t": "reward_upgrade_pick", "index": 0})).is_empty()
	assert_array(r.deck_upgrades[0][5]).is_equal([offer[0]])


func test_old_save_with_a_pending_card_offer_loads_as_a_draft_offer() -> void:
	# Arrange: a pre-v2 save has `pending` and no `pending_kind` or deck_upgrades.
	var s := _rewards_series()
	s.submit(0, {"t": "reward_type", "category": "unit"})
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	d.erase("deck_upgrades")
	for rw in d["rewards"]:
		rw.erase("pending_kind")
		rw.erase("upgrade_offer")
		rw.erase("upgrade_index")
	# Act
	var r := Series.from_save(d)
	# Assert
	assert_str(String(r.rewards[0]["pending_kind"])).is_equal("draft")
	assert_str(String(r.rewards[1]["pending_kind"])).is_empty()
	assert_str(r.submit(0, {"t": "reward_add", "index": 0})).is_empty()


func test_finishing_with_gold_left_is_still_allowed() -> void:
	# Arrange
	var s := _rewards_series()
	s.submit(0, {"t": "reward_duplicate", "deck_index": 5})
	# Act
	var err := s.submit(0, {"t": "reward_finish"})
	# Assert
	assert_str(err).is_empty()
	assert_bool(bool(s.rewards[0]["done"])).is_true()


func test_save_from_before_gold_converts_points_to_gold_on_load() -> void:
	# Arrange: a save in points (rewards_per_game 4, costs 1-4), seat 0 with 3 points left after a remove.
	var s := _rewards_series()
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_empty()
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	d["cfg"]["rewards_per_game"] = 4
	d["cfg"]["reward_costs"] = {"draft": 1, "add": 4, "duplicate": 2, "upgrade": 2, "remove": 1, "basic": 1, "extra_basic": 1}
	d["rewards"][0]["left"] = 3
	d["rewards"][1]["left"] = 4
	# Act
	var r := Series.from_save(d)
	# Assert: x Series.GOLD_PER_POINT (100).
	assert_int(Series.GOLD_PER_POINT).is_equal(100)
	assert_int(int(r.cfg["rewards_per_game"])).is_equal(400)
	assert_int(int(r.reward_costs()["add"])).is_equal(400)
	assert_int(int(r.reward_costs()["duplicate"])).is_equal(200)
	assert_int(int(r.reward_costs()["remove"])).is_equal(100)
	assert_int(int(r.rewards[0]["left"])).is_equal(300)
	assert_int(int(r.rewards[1]["left"])).is_equal(400)
	# The converted gold spends at the converted costs.
	assert_str(r.submit(0, {"t": "reward_duplicate", "deck_index": 5})).is_empty()
	assert_int(int(r.rewards[0]["left"])).is_equal(100)


func test_save_in_gold_is_not_converted_again_on_load() -> void:
	# Arrange
	var s := _rewards_series()
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_empty()
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	# Act
	var r := Series.from_save(d)
	# Assert
	assert_int(int(r.cfg["rewards_per_game"])).is_equal(400)
	assert_int(int(r.reward_costs()["remove"])).is_equal(100)
	assert_int(int(r.rewards[0]["left"])).is_equal(300)
	assert_int(int(r.rewards[1]["left"])).is_equal(400)
