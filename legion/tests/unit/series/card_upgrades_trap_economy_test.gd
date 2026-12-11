extends GdUnitTestSuite
## Owner, 10 Dec 2026: "Economy should not be an option for upgrades on a trap". data/card_upgrades.json gives Economy
## `not_on: ["trap"]`: it is never rolled for a Trap (CardUpgrades.available, the reward roll), never kept on one
## (normalise), and the rewards UI (CardStamps) agrees; every other card still may take it.


func _first_of(category: String) -> int:
	CardDB.ensure_loaded()
	for d in CardDB.all():
		if String(d["category"]) == category:
			return int(d["id"])
	return -1


func test_economy_is_never_allowed_on_a_trap() -> void:
	# Arrange
	var trap := _first_of("trap")
	assert_int(trap).is_not_equal(-1)
	# Act / Assert
	assert_bool(CardUpgrades.allowed_on(trap, "economy")).is_false()
	assert_bool("economy" in CardUpgrades.available(trap, [])).is_false()
	assert_array(CardUpgrades.normalise(trap, ["economy", "vitality"])).is_equal(["vitality"])
	assert_bool("economy" in CardStamps.allowed_for("trap")).is_false()


func test_traps_still_take_the_other_upgrades() -> void:
	var trap := _first_of("trap")
	for k in ["innate", "vitality", "empower"]:
		assert_bool(CardUpgrades.allowed_on(trap, k)).override_failure_message(k).is_true()
	# Owner's CSV (11 Dec 2026): a Trap takes every series upgrade but Economy and the Units-only ones.
	var all := ["innate", "vitality", "empower", "tag_team", "supplies", "magic_shield", "dimension_traveller"]
	assert_array(CardStamps.allowed_for("trap")).is_equal(all)
	assert_bool(CardStamps.can_upgrade("trap", all)).is_false()
	assert_bool(CardStamps.can_upgrade("trap", ["innate", "vitality"])).is_true()


func test_other_cards_may_still_roll_economy() -> void:
	for cat in ["unit", "spell", "power"]:
		var id := _first_of(cat)
		assert_bool(CardUpgrades.allowed_on(id, "economy")).override_failure_message(cat).is_true()
		assert_bool("economy" in CardStamps.allowed_for(cat)).override_failure_message(cat).is_true()


func test_the_upgrade_roll_of_a_trap_never_offers_economy() -> void:
	# Arrange: a series at the rewards stage with a Trap copy in seat 0's deck
	for sd in 12:
		var s := Series.new()
		s.setup({"seed": 100 + sd, "best_of": 3, "deck_mode": "starter", "names": ["A", "B"]})
		s.submit(0, {"t": "pick_starter", "index": 0})
		s.submit(1, {"t": "pick_starter", "index": 1})
		s.submit(0, {"t": "concede"})
		var at := -1
		for i in s.decks[0].size():
			if String(CardDB.get_def(int(s.decks[0][i]))["category"]) == "trap":
				at = i
				break
		if at == -1:
			continue
		# Act
		assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": at})).is_empty()
		# Assert
		var offer: Array = s.rewards[0]["upgrade_offer"]
		assert_bool("economy" in offer).override_failure_message("seed %d: %s" % [100 + sd, offer]).is_false()
		assert_int(offer.size()).is_equal(3)
		return
	fail("no starter deck held a Trap")
