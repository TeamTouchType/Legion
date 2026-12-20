extends GdUnitTestSuite
## Campaign mode (owner, 8 Dec 2026; design/campaign-mode.md): the map's rules, the run's seed, and each kind of
## room played through its Series (the draft, a fight won and lost, a rest, a ? room).

const SEEDS := 60


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign"
	CampaignRun.delete_save()


func after_test() -> void:
	CampaignRun.delete_save()


func _cfg() -> Dictionary:
	return CampaignRun.settings()["map"]


# ---------------------------------------------------------------- the map

func test_map_has_twelve_floors_and_a_boss_with_two_to_four_rooms_each() -> void:
	for sd in SEEDS:
		var m := CampaignMap.generate(sd, _cfg(), Series.load_starters())
		assert_int(int(m["tiers"])).is_equal(12)
		for t in 12:
			var n := CampaignMap.floor_ids(m, t).size()
			assert_int(n).override_failure_message("seed %d floor %d: %d rooms" % [sd, t, n]).is_between(2, 4)
		assert_int(CampaignMap.floor_ids(m, 11).size()).is_less_equal(3)
		assert_str(String(m["rooms"][int(m["boss"])]["kind"])).is_equal("boss")


## True when every room leads on (the boss excepted) and every room past the first floor can be reached.
func _connected(m: Dictionary) -> bool:
	return (m["rooms"] as Array).all(func(r): return (int(r["id"]) == int(m["boss"]) or not (r["links"] as Array).is_empty()) \
		and (int(r["tier"]) == 0 or not CampaignMap.parents(m, int(r["id"])).is_empty()))


func test_map_has_no_dead_ends_and_no_room_over_three_links() -> void:
	for sd in SEEDS:
		var m := CampaignMap.generate(sd, _cfg(), Series.load_starters())
		assert_bool(_connected(m)).override_failure_message("seed %d" % sd).is_true()
		for r in m["rooms"]:
			assert_int((r["links"] as Array).size()).override_failure_message("seed %d room %d" % [sd, r["id"]]).is_less_equal(3)
			assert_int(CampaignMap.parents(m, int(r["id"])).size()).override_failure_message("seed %d room %d in" % [sd, r["id"]]).is_less_equal(3)


func test_map_links_only_join_neighbouring_floors_and_never_cross() -> void:
	for sd in SEEDS:
		var m := CampaignMap.generate(sd, _cfg(), Series.load_starters())
		var rooms: Array = m["rooms"]
		for t in 11:
			var edges := []
			for id in CampaignMap.floor_ids(m, t):
				for to in rooms[id]["links"]:
					assert_int(int(rooms[to]["tier"])).is_equal(t + 1)
					edges.append([int(rooms[id]["lane"]), int(rooms[to]["lane"])])
			for e1 in edges:
				for e2 in edges:
					var crossed: bool = (e1[0] < e2[0] and e1[1] > e2[1])
					assert_bool(crossed).override_failure_message("seed %d floor %d: %s x %s" % [sd, t, e1, e2]).is_false()


func test_map_is_mostly_combats_with_a_few_elites_rests_and_unknowns_and_a_combat_first_floor() -> void:
	var counts := {}
	for sd in SEEDS:
		var m := CampaignMap.generate(sd, _cfg(), Series.load_starters())
		for id in CampaignMap.floor_ids(m, 0):
			assert_str(String(m["rooms"][id]["kind"])).is_equal("combat")
		for r in m["rooms"]:
			counts[r["kind"]] = int(counts.get(r["kind"], 0)) + 1
			if String(r["kind"]) in ["elite", "rest"]:
				for to in r["links"]:
					assert_str(String(m["rooms"][to]["kind"])).override_failure_message("seed %d: %s after %s" % [sd, m["rooms"][to]["kind"], r["kind"]]).is_not_equal(String(r["kind"]))
	assert_int(int(counts["combat"])).is_greater(int(counts["elite"]) + int(counts["rest"]) + int(counts["unknown"]))
	for k in ["elite", "rest", "unknown"]:
		assert_int(int(counts.get(k, 0))).is_greater(0)


func test_every_fight_has_an_encounter_deck_and_a_card_to_show() -> void:
	var m := CampaignMap.generate(7, _cfg(), Series.load_starters())
	for r in m["rooms"]:
		if String(r["kind"]) in ["combat", "elite", "boss"]:
			assert_int(int(r["deck"])).is_greater_equal(0)
			assert_int(int(r["art"])).is_greater(0)


# ---------------------------------------------------------------- the seed

func test_the_same_seed_code_gives_the_same_run() -> void:
	var a := CampaignRun.create("ABCD-EFGH")
	var b := CampaignRun.create("abcdefgh")
	assert_str(a.seed_code).is_equal("ABCDEFGH")
	assert_str(JSON.stringify(a.map)).is_equal(JSON.stringify(b.map))
	assert_dict(a.series_config("draft")).is_equal(b.series_config("draft"))
	var c := CampaignRun.create("ZZZZ2222")
	assert_str(JSON.stringify(a.map)).is_not_equal(JSON.stringify(c.map))


func test_a_random_run_gets_a_shareable_code() -> void:
	var run := CampaignRun.create()
	assert_int(run.seed_code.length()).is_equal(CampaignRun.SEED_LEN)
	assert_str(CampaignRun.pretty_code("ABCDEFGH")).is_equal("ABCD-EFGH")


# ---------------------------------------------------------------- rooms

## A run past its draft: a small deck, on the map.
func _run_on_map(code: String = "TEST2345") -> CampaignRun:
	var run := CampaignRun.create(code)
	run.deck = [TB.FIRE, TB.FIRE, TB.FIRE, TB.FIRE, 38, 38]
	run.upgrades = []
	run.state = "map"
	return run


func _series(cfg: Dictionary) -> Series:
	var s := Series.new()
	s.setup(cfg)
	return s


## Owner, 10 Dec 2026: "instead of one of each card it should let you pick three units, 2 spells, 2 traps and 1 power"
## (mode_config.json campaign > draft), then the basic unit's four copies.
func test_the_campaign_draft_offers_three_units_two_spells_two_traps_one_power_and_four_basics_then_ends() -> void:
	var run := CampaignRun.create("DRAFT234")
	var s := _series(run.series_config("draft"))
	assert_dict(s.draft[0]["left"]).is_equal({"unit": 3, "spell": 2, "trap": 2, "power": 1})
	assert_int(int(s.cfg["draft"]["basic_copies"])).is_equal(4)
	assert_int(CampaignRun.draft_size(run.cfg)).is_equal(12)
	assert_array(s.draft_bonus_options()).is_empty()
	for cat in ["unit", "unit", "unit", "spell", "spell", "trap", "trap", "power"]:
		assert_str(s.submit(0, {"t": "draft_category", "category": cat})).is_empty()
		assert_str(s.submit(0, {"t": "draft_pick", "index": 0})).is_empty()
	assert_str(s.submit(0, {"t": "draft_category", "category": "unit"})).is_not_empty()
	assert_str(s.submit(0, {"t": "draft_confirm"})).is_equal("Choose your basic unit first.")
	assert_str(s.submit(0, {"t": "draft_basic", "basic_type": "Fire", "basic_race": "Mage"})).is_empty()
	assert_str(s.submit(0, {"t": "draft_confirm"})).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	assert_object(s.game).is_null()
	run.finish_series(s)
	assert_str(run.state).is_equal("map")
	assert_int(run.deck.size()).is_equal(12)
	assert_int(run.deck.count(TB.FIRE)).is_equal(4)


## Owner, 10 Dec 2026: a new run starts on its map with the Draft node first; no room can be entered until the draft is
## done, then the first floor opens.
func test_a_new_run_waits_for_its_draft_before_any_room_opens() -> void:
	var run := CampaignRun.create("DRAFTWAI")
	assert_str(run.state).is_equal("draft")
	assert_bool(run.drafting()).is_true()
	assert_array(run.reachable()).is_empty()
	assert_bool(run.enter(CampaignMap.floor_ids(run.map, 0)[0])).is_false()
	var s := _series(run.series_config("draft"))
	for cat in ["unit", "unit", "unit", "spell", "spell", "trap", "trap", "power"]:
		s.submit(0, {"t": "draft_category", "category": cat})
		s.submit(0, {"t": "draft_pick", "index": 0})
	s.submit(0, {"t": "draft_basic", "basic_type": "Fire", "basic_race": "Mage"})
	s.submit(0, {"t": "draft_confirm"})
	run.finish_series(s)
	assert_bool(run.drafting()).is_false()
	assert_array(run.reachable()).is_equal(CampaignMap.floor_ids(run.map, 0))


## Owner, 10 Dec 2026: a campaign room's paid Draft a card offers the category pennants of a series' rewards (not one
## "All cards" pennant).
func test_a_campaign_rooms_draft_a_card_offers_the_series_categories() -> void:
	var run := _run_on_map()
	var id: int = run.reachable()[0]
	run.enter(id)
	var s := _series(run.series_config("combat", id))
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	s.submit(1, {"t": "concede"})
	assert_array(s.view_for(0)["rewards"]["types"]).is_equal(Series.REWARD_TYPES)


func test_a_won_fight_pays_its_gold_offers_a_card_of_the_beaten_deck_and_keeps_the_hp_lost() -> void:
	var run := _run_on_map()
	run.hp = 50
	var id: int = run.reachable()[0]
	assert_bool(run.enter(id)).is_true()
	var cfg := run.series_config("combat", id)
	var s := _series(cfg)
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	assert_int(int(s.game.players[0]["hp"])).is_equal(50)
	s.game.players[0]["hp"] = 41                 # the fight cost 9 HP
	assert_str(s.submit(1, {"t": "concede"})).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_REWARDS)
	var r: Dictionary = s.rewards[0]
	assert_int(int(r["left"])).is_equal(200)
	# Owner, 9 Dec 2026, batch 4: nothing is forced; Claim reward (free) offers the beaten deck's cards.
	assert_str(String(r["pending_kind"])).is_equal("")
	var enemy: Array = cfg["campaign_room"]["decks"][1]
	for c in r["spoils"]:
		assert_bool(int(c) in enemy).is_true()
	var took: int = r["spoils"][0]
	assert_str(s.submit(0, {"t": "reward_claim", "index": 0})).is_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(200)
	# Then only Draft a card and Remove a card, 100 gold each.
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 0})).is_equal("That reward is not offered here.")
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(100)
	assert_str(s.submit(0, {"t": "reward_finish"})).is_empty()
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	run.finish_series(s)
	assert_int(run.gold).is_equal(100)
	assert_int(run.hp).is_equal(41)
	assert_int(run.position).is_equal(id)
	assert_int(run.just_done).is_equal(id)
	assert_bool(took in run.deck).is_true()
	assert_int(run.deck.size()).is_equal(6)      # one card in, one out


func test_hp_gained_in_a_fight_never_rises_above_max() -> void:
	var run := _run_on_map()
	run.hp = 58
	var id: int = run.reachable()[0]
	run.enter(id)
	var s := _series(run.series_config("combat", id))
	s.game.players[0]["hp"] = 75
	s.submit(1, {"t": "concede"})
	assert_int(s.campaign_hp).is_equal(60)


func test_an_elite_pays_four_hundred() -> void:
	var run := _run_on_map()
	for r in run.map["rooms"]:
		if String(r["kind"]) == "elite":
			assert_int(int(run.series_config("combat", int(r["id"]))["campaign_room"]["earn"])).is_equal(400)
			return
	fail("no elite in the map")


func test_a_lost_fight_ends_the_run_and_removes_its_save() -> void:
	var run := _run_on_map()
	var id: int = run.reachable()[0]
	run.enter(id)
	run.save()
	assert_bool(CampaignRun.has_saved()).is_true()
	var s := _series(run.series_config("combat", id))
	s.submit(0, {"t": "concede"})
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	run.finish_series(s)
	assert_str(run.state).is_equal("lost")
	run.save()
	assert_bool(CampaignRun.has_saved()).is_false()


func test_beating_the_boss_wins_without_rewards() -> void:
	var run := _run_on_map()
	var boss := int(run.map["boss"])
	run.current = boss
	var s := _series(run.series_config("combat", boss))
	s.submit(1, {"t": "concede"})
	assert_str(s.stage).is_equal(Series.STAGE_OVER)
	run.finish_series(s)
	assert_str(run.state).is_equal("won")


# ---------------------------------------------------------------- the rest site (owner, 10 Dec 2026 b, #10)

## The rest's gold costs and heal (data/mode_config.json campaign "rest_costs", "rest_heal").
func _rest_cost(key: String) -> int:
	return int((CampaignRun.settings()["rest_costs"] as Dictionary)[key])


## A rest room of a run at `hp` HP with `gold`.
func _rest(hp: int, gold: int) -> Array:
	var run := _run_on_map()
	run.hp = hp
	run.gold = gold
	run.current = 0
	return [run, _series(run.series_config("rest", 0))]


func test_rest_costs_and_heal_come_from_mode_config() -> void:
	# Arrange / act
	var s: Series = _rest(20, 700)[1]
	# Assert: the design's prices (Heal 30, Duplicate 60, Upgrade 150) and "Restore 20 HP", from the data.
	for k in ["heal", "duplicate", "upgrade"]:
		assert_int(int(s.reward_costs()[k])).override_failure_message(k).is_equal(_rest_cost(k))
	assert_int(_rest_cost("heal")).is_equal(30)
	assert_int(_rest_cost("duplicate")).is_equal(60)
	assert_int(_rest_cost("upgrade")).is_equal(150)
	assert_int(int(s.campaign["heal"])).is_equal(int(CampaignRun.settings()["rest_heal"]))
	assert_int(int(s.campaign["heal"])).is_equal(20)


func test_a_rest_offers_heal_duplicate_and_upgrade_and_carries_the_result_into_the_run() -> void:
	# Arrange
	var pair := _rest(20, 700)
	var run: CampaignRun = pair[0]
	var s: Series = pair[1]
	assert_str(s.stage).is_equal(Series.STAGE_REWARDS)
	assert_object(s.game).is_null()
	assert_str(s.submit(0, {"t": "reward_type", "category": "unit"})).is_equal("That reward is not offered here.")
	# Act: Heal, Duplicate (a 38), Upgrade (the first upgradable copy) and its first seal.
	assert_str(s.submit(0, {"t": "reward_heal"})).is_empty()
	assert_int(s.campaign_hp).is_equal(40)
	assert_int(int(s.rewards[0]["left"])).is_equal(700 - _rest_cost("heal"))
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 4})).is_empty()
	assert_int(int(s.rewards[0]["left"])).is_equal(700 - _rest_cost("heal") - _rest_cost("duplicate"))
	var ui := -1
	for i in s.decks[0].size():
		if not CardUpgrades.available(int(s.decks[0][i]), s.deck_upgrades[0][i]).is_empty():
			ui = i
			break
	assert_int(ui).is_not_equal(-1)
	assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": ui})).is_empty()
	var key := String(s.rewards[0]["upgrade_offer"][0])
	assert_str(s.submit(0, {"t": "reward_upgrade_pick", "index": 0})).is_empty()
	s.submit(0, {"t": "reward_finish"})
	run.finish_series(s)
	# Assert: HP, gold, the copy added and the upgrade on its card carry into the run.
	var left := 700 - _rest_cost("heal") - _rest_cost("duplicate") - _rest_cost("upgrade")
	assert_int(run.hp).is_equal(40)
	assert_int(run.gold).is_equal(left)
	assert_int(run.deck.count(38)).is_equal(3)
	assert_bool(key in (run.upgrades[ui] as Array)).is_true()


func test_each_rest_reward_is_taken_once_per_visit() -> void:
	# Arrange
	var s: Series = _rest(10, 1000)[1]
	# Act / assert: each one once; the second is refused and spends nothing.
	assert_str(s.submit(0, {"t": "reward_heal"})).is_empty()
	assert_str(s.submit(0, {"t": "reward_heal"})).is_equal(SeriesRewards.ALREADY_TAKEN)
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 0})).is_empty()
	var left := int(s.rewards[0]["left"])
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 1})).is_equal(SeriesRewards.ALREADY_TAKEN)
	assert_int(int(s.rewards[0]["left"])).is_equal(left)
	assert_int(s.campaign_hp).is_equal(30)
	assert_array(s.rewards[0]["used"]).is_equal(["heal", "duplicate"])
	assert_array(s.view_for(0)["rewards"]["used"]).is_equal(["heal", "duplicate"])
	assert_str(String(s.view_for(0)["rewards"]["room"])).is_equal("rest")


func test_a_rest_upgrade_counts_as_taken_once_its_gold_is_spent() -> void:
	# Arrange
	var s: Series = _rest(60, 1000)[1]
	var ui := -1
	for i in s.decks[0].size():
		if not CardUpgrades.available(int(s.decks[0][i]), s.deck_upgrades[0][i]).is_empty():
			ui = i
			break
	# Act: the card chosen (the gold spent, the seals rolled), then one seal taken.
	s.submit(0, {"t": "reward_upgrade", "deck_index": ui})
	assert_array(s.rewards[0]["used"]).is_equal(["upgrade"])
	s.submit(0, {"t": "reward_upgrade_pick", "index": 0})
	# Assert: no second upgrade.
	assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": ui})).is_equal(SeriesRewards.ALREADY_TAKEN)


func test_a_rest_reward_the_gold_cannot_pay_is_refused() -> void:
	# Arrange: 80 gold (Heal or Duplicate, not Upgrade).
	var s: Series = _rest(30, 80)[1]
	# Act / assert: Upgrade refused; after Duplicate (20 left) Heal is too.
	assert_str(s.submit(0, {"t": "reward_upgrade", "deck_index": 0})).is_equal(SeriesRewards.NOT_ENOUGH_GOLD)
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": 0})).is_empty()
	assert_str(s.submit(0, {"t": "reward_heal"})).is_equal(SeriesRewards.NOT_ENOUGH_GOLD)
	assert_int(int(s.rewards[0]["left"])).is_equal(80 - _rest_cost("duplicate"))
	assert_array(s.rewards[0]["used"]).is_equal(["duplicate"])


func test_heal_stops_at_max_hp() -> void:
	# Arrange: 55 of 60.
	var s: Series = _rest(55, 300)[1]
	# Act
	s.submit(0, {"t": "reward_heal"})
	# Assert: never past the max.
	assert_int(s.campaign_hp).is_equal(60)


func test_heal_at_full_hp_is_refused_and_not_counted_as_taken() -> void:
	# Arrange
	var s: Series = _rest(60, 300)[1]
	# Act / assert
	assert_str(s.submit(0, {"t": "reward_heal"})).is_equal("You are at full HP.")
	assert_int(int(s.rewards[0]["left"])).is_equal(300)
	assert_array(s.rewards[0].get("used", [])).is_empty()


func test_a_fights_rewards_are_not_once_per_visit() -> void:
	# Arrange: a won fight's rewards with plenty of gold.
	var run := _run_on_map()
	run.gold = 1000
	var room: int = run.reachable()[0]
	run.enter(room)
	var s := _series(run.series_config("combat", room))
	s.submit(1, {"t": "concede"})
	assert_str(s.stage).is_equal(Series.STAGE_REWARDS)
	# Act / assert: Remove a card twice.
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_empty()
	assert_str(s.submit(0, {"t": "reward_remove", "deck_index": 0})).is_empty()


func test_an_unknown_room_pays_two_hundred_and_moves_the_player_there() -> void:
	var run := _run_on_map()
	var id: int = run.reachable()[1]
	run.enter(id)
	assert_int(run.finish_unknown()).is_equal(200)
	assert_int(run.gold).is_equal(200)
	assert_int(run.position).is_equal(id)


func test_rooms_behind_the_player_are_passed_and_only_linked_rooms_are_reachable() -> void:
	var run := _run_on_map()
	var first: Array = run.reachable()
	run.enter(first[0])
	run.finish_unknown()
	assert_bool(run.is_passed(first[1])).is_true()
	assert_bool(run.is_passed(first[0])).is_false()
	assert_array(run.reachable()).is_equal(run.room(first[0])["links"])
	assert_bool(run.enter(first[1])).is_false()


func test_a_run_survives_save_and_load_and_replays_an_unfinished_room() -> void:
	var run := _run_on_map()
	run.gold = 321
	run.hp = 33
	var id: int = run.reachable()[0]
	run.enter(id)
	run.save()
	var back := CampaignRun.load_saved()
	assert_object(back).is_not_null()
	assert_str(back.seed_code).is_equal(run.seed_code)
	assert_int(back.gold).is_equal(321)
	assert_int(back.hp).is_equal(33)
	assert_str(JSON.stringify(back.map)).is_equal(JSON.stringify(run.map))
	assert_int(back.current).is_equal(-1)
	assert_bool(id in back.reachable()).is_true()


func test_campaign_rooms_are_never_saved_as_series() -> void:
	var run := _run_on_map()
	var id: int = run.reachable()[0]
	run.enter(id)
	var s := _series(run.series_config("combat", id))
	s.submit(1, {"t": "concede"})
	SeriesStore.save(s)
	assert_array(SeriesStore.list()).is_empty()


# ---------------------------------------------------------------- basic units (both draft modes)

func test_a_normal_draft_starts_with_no_basic_unit_and_cannot_be_confirmed_without_one() -> void:
	var s := _series({"seed": 3, "best_of": 3, "deck_mode": "draft", "names": ["A", "B"]})
	assert_int(int(s.draft[0]["basic"])).is_equal(-1)
	assert_dict(s.view_for(0)["draft"]["basic"]).is_empty()
	while not s.draft_complete(0):
		var st: Dictionary = s.draft[0]
		for cat in Series.DRAFT_CATEGORIES:
			if int(st["left"].get(cat, 0)) > 0:
				s.submit(0, {"t": "draft_category", "category": cat})
				break
		s.submit(0, {"t": "draft_pick", "index": 0})
	assert_str(s.submit(0, {"t": "draft_confirm"})).is_equal("Choose your basic unit first.")
	s.submit(0, {"t": "draft_basic", "basic_type": "Water", "basic_race": "Mage"})
	assert_str(s.submit(0, {"t": "draft_confirm"})).is_empty()


## Owner, 9 Dec 2026, batch 4: elites start at 80 HP and bosses at 120; regular fights at 60.
func test_elites_start_at_80_hp_and_bosses_at_120() -> void:
	var run := CampaignRun.create("HPCHECKS")
	var want := {"combat": 60, "elite": 80, "boss": 120}
	var seen := {}
	for rm in run.map["rooms"]:
		var id := int(rm["id"])
		var kind := String(rm["kind"])
		if not want.has(kind) or seen.has(kind):
			continue
		seen[kind] = true
		var cfg := run.series_config(kind, id)
		assert_int(int(cfg["campaign_room"]["enemy_hp"])).is_equal(int(want[kind]))
		var s := Series.new()
		s.setup(cfg)
		assert_int(int(s.game.players[1]["hp"])).override_failure_message(kind).is_equal(int(want[kind]))
		assert_int(int(s.game.players[0]["hp"])).is_equal(run.hp)
	assert_int(seen.size()).is_equal(3)


## Owner, 9 Dec 2026, batch 4: every map has 3-5 rests, 4-6 ? rooms and 4-6 elites, and two elites or two rests
## still never follow each other.
func test_maps_hold_3_to_5_rests_and_4_to_6_unknowns_and_elites() -> void:
	for i in 40:
		var run := CampaignRun.create("CNT%05d" % i)
		var c := {"rest": 0, "unknown": 0, "elite": 0}
		for r in run.map["rooms"]:
			var k := String(r["kind"])
			if c.has(k):
				c[k] += 1
			if k in ["elite", "rest"]:
				for to in r["links"]:
					assert_str(String(run.room(int(to))["kind"])).is_not_equal(k)
		assert_int(c["rest"]).is_between(3, 5)
		assert_int(c["unknown"]).is_between(4, 6)
		assert_int(c["elite"]).is_between(4, 6)
