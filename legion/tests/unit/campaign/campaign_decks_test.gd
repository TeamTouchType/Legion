extends GdUnitTestSuite
## Campaign enemy decks, gems and the won fight's card offer (owner, 9 Dec 2026, batch 4):
##   - each fight room of a new run gets a campaign deck of its floor and kind (data/campaign_decks.json), drawn from
##     the run's seed, not repeated on one floor while another fits; its map card is the deck's main card and the
##     fight plays the deck under its name; a floor without a deck of that kind falls back to the nearest lower floor;
##   - a run saved before these decks (version 1: rooms name a Structure deck by index) still loads and plays;
##   - the run counts gems behind the scenes (GemBank.amount per fight won, rest and ? room); saved, 0 for old saves;
##   - the card offer after a won fight: the deck's main card in the middle, two other cards of the deck (basics
##     included) around it.

const FIXTURE := "res://tests/unit/campaign/fixtures/campaign_decks_fixture.json"


func before_test() -> void:
	SeriesStore.DIR = "user://test_saves_campaign_decks"
	CampaignRun.delete_save()
	CampaignDecks.reset_cache()
	CampaignRun.decks_path = CampaignDecks.PATH
	CardDB.ensure_loaded()


func after_test() -> void:
	CampaignRun.delete_save()
	CampaignDecks.reset_cache()
	CampaignRun.decks_path = CampaignDecks.PATH


func _fixture() -> Array:
	return CampaignDecks.load_all(FIXTURE)


func _rng(sd: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	return r


# ---------------------------------------------------------------- the loader

func test_loader_keeps_valid_decks_normalised_and_skips_broken_entries() -> void:
	# Act
	var decks := _fixture()
	# Assert: 6 good decks; no id, an unknown kind and no cards are skipped.
	assert_array(decks.map(func(d): return d["id"])).is_equal(["f1-a", "f1-b", "f3-a", "f3-e", "solo", "boss-x"])
	var d: Dictionary = decks[0]
	assert_int(typeof(d["tier"])).is_equal(TYPE_INT)
	assert_int(typeof(d["main_card"])).is_equal(TYPE_INT)
	assert_bool((d["main"] as Array).all(func(i): return typeof(i) == TYPE_INT)).is_true()


func test_a_missing_file_gives_no_decks() -> void:
	assert_array(CampaignDecks.load_all("res://tests/unit/campaign/fixtures/no_such_file.json")).is_empty()


func test_pick_draws_a_deck_of_the_floor_and_kind() -> void:
	var decks := _fixture()
	for sd in 20:
		var dk := CampaignDecks.pick(decks, 1, "combat", _rng(sd))
		assert_array(["f1-a", "f1-b"]).contains([String(dk["id"])])
	assert_str(String(CampaignDecks.pick(decks, 3, "elite", _rng(1))["id"])).is_equal("f3-e")
	assert_str(String(CampaignDecks.pick(decks, 13, "boss", _rng(1))["id"])).is_equal("boss-x")


func test_pick_avoids_the_decks_already_on_the_floor_while_another_fits() -> void:
	var decks := _fixture()
	for sd in 20:
		assert_str(String(CampaignDecks.pick(decks, 1, "combat", _rng(sd), ["f1-a"])["id"])).is_equal("f1-b")
	# Both used: a repeat rather than nothing.
	assert_array(["f1-a", "f1-b"]).contains([String(CampaignDecks.pick(decks, 1, "combat", _rng(3), ["f1-a", "f1-b"])["id"])])


func test_pick_falls_back_to_the_nearest_lower_floor_then_another_kind() -> void:
	var decks := _fixture()
	# Floor 4 has no combat deck: floor 3's (the nearest lower), not floor 5's.
	assert_str(String(CampaignDecks.pick(decks, 4, "combat", _rng(1))["id"])).is_equal("f3-a")
	# Floor 7 elite: the only elite deck is floor 3's.
	assert_str(String(CampaignDecks.pick(decks, 7, "elite", _rng(1))["id"])).is_equal("f3-e")
	# Floor 1 elite: no elite at or below floor 1, so the nearest higher one.
	assert_str(String(CampaignDecks.pick(decks, 1, "elite", _rng(1))["id"])).is_equal("f3-e")
	# No elite at all: a combat deck of the floor.
	var no_elite := decks.filter(func(d): return d["kind"] != "elite")
	assert_array(["f1-a", "f1-b"]).contains([String(CampaignDecks.pick(no_elite, 1, "elite", _rng(1))["id"])])
	# No boss deck: the strongest elite (the highest floor's).
	var no_boss := decks.filter(func(d): return d["kind"] != "boss")
	assert_str(String(CampaignDecks.pick(no_boss, 13, "boss", _rng(1))["id"])).is_equal("f3-e")


# ---------------------------------------------------------------- the real file

func test_every_deck_of_the_game_loads_and_can_be_played() -> void:
	# Arrange / act
	var decks := CampaignDecks.load_all()
	# Assert: the file is there, and every deck's cards (and main card) exist.
	assert_bool(decks.is_empty()).override_failure_message("data/campaign_decks.json missing or empty").is_false()
	for dk in decks:
		assert_str(CampaignDecks.problem(dk)).is_empty()
		assert_bool(int(dk["main_card"]) in (dk["main"] + dk["extra"])).override_failure_message("%s: main card not in the deck" % dk["id"]).is_true()
		assert_int(int(dk["tier"])).is_between(1, CampaignDecks.BOSS_TIER)
	# 4 combat and 2 elite decks per floor, 3 bosses (owner).
	for t in range(1, 13):
		assert_int(decks.filter(func(d): return int(d["tier"]) == t and d["kind"] == "combat").size()).is_equal(4)
		assert_int(decks.filter(func(d): return int(d["tier"]) == t and d["kind"] == "elite").size()).is_equal(2)
	assert_int(decks.filter(func(d): return d["kind"] == "boss").size()).is_equal(3)


func test_every_deck_of_the_game_starts_a_fight() -> void:
	# Each deck as the encounter of a fight room: the Series starts its game with the deck's cards.
	var run := _run_on_map("ALLDECKS")
	var id: int = run.reachable()[0]
	for dk in CampaignDecks.load_all():
		run.room(id)["deck_id"] = String(dk["id"])
		var cfg := run.series_config("combat", id)
		var s := Series.new()
		s.setup(cfg)
		assert_str(s.stage).override_failure_message(String(dk["id"])).is_equal(Series.STAGE_GAME)
		assert_str(String(s.names[1])).is_equal(String(dk["name"]))
		assert_array(cfg["campaign_room"]["decks"][1]).is_equal(dk["main"] + dk["extra"])


func test_a_new_runs_fights_play_campaign_decks_of_their_floor_and_kind() -> void:
	for code in ["ABCDEFGH", "ZZZZ2222", "TIER2345", "QWERTYUP"]:
		# Act
		var run := CampaignRun.create(code)
		var decks := CampaignDecks.load_all()
		var per_floor := {}
		for r in run.map["rooms"]:
			var kind := String(r["kind"])
			if not (kind in ["combat", "elite", "boss"]):
				assert_str(String(r["deck_id"])).is_empty()
				continue
			var dk := CampaignDecks.by_id(decks, String(r["deck_id"]))
			# Assert: a deck of the room's floor and kind; the map card is its main card.
			assert_bool(dk.is_empty()).override_failure_message("%s room %d: no deck" % [code, r["id"]]).is_false()
			assert_str(String(dk["kind"])).is_equal(kind)
			if kind != "boss":
				assert_int(int(dk["tier"])).is_equal(int(r["tier"]) + 1)
			assert_int(int(r["art"])).is_equal(int(dk["main_card"]))
			assert_str(run.enemy_name(int(r["id"]))).is_equal(String(dk["name"]))
			var key := "%d:%s" % [int(r["tier"]), kind]
			per_floor[key] = per_floor.get(key, []) + [String(r["deck_id"])]
		# No deck twice on a floor while the floor's decks of that kind last (4 combat, 2 elite).
		for key in per_floor:
			var ids: Array = per_floor[key]
			var cap := 2 if String(key).ends_with("elite") else 4
			var distinct := {}
			for i in ids:
				distinct[i] = true
			assert_int(distinct.size()).override_failure_message("%s %s: %s" % [code, key, ids]).is_equal(mini(ids.size(), cap))


func test_the_same_seed_gives_the_same_decks() -> void:
	var a := CampaignRun.create("SAMEDECK")
	var b := CampaignRun.create("SAMEDECK")
	assert_array(a.map["rooms"].map(func(r): return r["deck_id"])).is_equal(b.map["rooms"].map(func(r): return r["deck_id"]))


func test_a_fixture_run_uses_the_fixture_decks() -> void:
	# Arrange: the decks file pointed at the fixture.
	CampaignRun.decks_path = FIXTURE
	# Act
	var run := CampaignRun.create("FIXTURE2")
	# Assert: every fight has a fixture deck (falling back where a floor has none).
	var ids := _fixture().map(func(d): return d["id"])
	for r in run.map["rooms"]:
		if String(r["kind"]) in ["combat", "elite", "boss"]:
			assert_array(ids).contains([String(r["deck_id"])])
		if String(r["kind"]) == "boss":
			assert_str(String(r["deck_id"])).is_equal("boss-x")


# ---------------------------------------------------------------- old saves

## A version 1 save (before campaign decks and gems): its rooms name Structure decks by index.
func _v1_save() -> Dictionary:
	var run := CampaignRun.create("OLDSAVE2")
	run.state = "map"
	run.deck = [1, 1, 1, 1, 38, 47, 82, 40]
	run.upgrades = [[], [], [], [], [], [], [], []]
	var d := JSON.parse_string(JSON.stringify(run.to_save())) as Dictionary
	d["version"] = 1
	d.erase("gems")
	var starters := Series.load_starters()
	for r in d["map"]["rooms"]:
		r.erase("deck_id")
		if String(r["kind"]) in ["combat", "elite", "boss"]:
			r["deck"] = int(r["id"]) % starters.size()
	return d


func test_a_run_saved_before_campaign_decks_still_loads_and_plays_its_structure_decks() -> void:
	# Arrange
	var d := _v1_save()
	var starters := Series.load_starters()
	# Act
	var run := CampaignRun.from_save(d)
	# Assert
	assert_object(run).is_not_null()
	assert_int(run.gems).is_equal(0)
	var id: int = run.reachable()[0]
	var want: Dictionary = starters[int(run.room(id)["deck"])]
	var cfg := run.series_config("combat", id)
	assert_str(String(cfg["names"][1])).is_equal(String(want["name"]))
	assert_array(cfg["campaign_room"]["decks"][1]).is_equal(want["main"] + want["extra"])
	var s := Series.new()
	s.setup(cfg)
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	# Saved again, it is a version 2 save that keeps its Structure decks.
	var again := CampaignRun.from_save(JSON.parse_string(JSON.stringify(run.to_save())))
	assert_int(int(run.to_save()["version"])).is_equal(CampaignRun.SAVE_VERSION)
	assert_str(again.enemy_name(id)).is_equal(String(want["name"]))


func test_a_deck_id_no_longer_in_the_file_is_replaced_by_one_of_its_floor() -> void:
	var run := _run_on_map("RENAMED2")
	var id: int = run.reachable()[0]
	run.room(id)["deck_id"] = "gone-deck"
	var dk := run.enemy(id)
	assert_bool(dk.is_empty()).is_false()
	var floor_names := CampaignDecks.load_all().filter(func(d): return int(d["tier"]) == 1 and d["kind"] == "combat").map(func(d): return d["name"])
	assert_array(floor_names).contains([String(dk["name"])])


# ---------------------------------------------------------------- gems

func _run_on_map(code: String) -> CampaignRun:
	var run := CampaignRun.create(code)
	run.deck = [TB.FIRE, TB.FIRE, TB.FIRE, TB.FIRE, 38, 38]
	run.upgrades = []
	run.state = "map"
	return run


func _won(run: CampaignRun, id: int) -> void:
	run.current = id
	var s := Series.new()
	s.setup(run.series_config("combat", id))
	s.submit(1, {"t": "concede"})
	if s.stage == Series.STAGE_REWARDS:
		s.submit(0, {"t": "leave_room"})
	run.finish_series(s)


func _first(run: CampaignRun, kind: String) -> int:
	for r in run.map["rooms"]:
		if String(r["kind"]) == kind:
			return int(r["id"])
	return -1


func test_gems_count_each_fight_won_by_its_kind() -> void:
	var run := _run_on_map("GEMFIGHT")
	_won(run, run.reachable()[0])
	assert_int(run.gems).is_equal(GemBank.amount("combat"))
	assert_int(GemBank.amount("combat")).is_equal(100)   # owner, 14 Dec 2026: "Double all gem rewards" (was 50)
	var elite := _first(run, "elite")
	_won(run, elite)
	assert_int(run.gems).is_equal(100 + 160)
	_won(run, int(run.map["boss"]))
	assert_int(run.gems).is_equal(100 + 160 + 500)
	assert_str(run.state).is_equal("won")


func test_gems_count_rests_and_unknown_rooms_visited() -> void:
	var run := _run_on_map("GEMREST2")
	var q: int = run.reachable()[0]
	run.enter(q)
	run.finish_unknown()
	assert_int(run.gems).is_equal(20)
	var rest := _first(run, "rest")
	run.current = rest
	var s := Series.new()
	s.setup(run.series_config("rest", rest))
	s.submit(0, {"t": "reward_finish"})
	run.finish_series(s)
	assert_int(run.gems).is_equal(40)


func test_a_lost_fight_adds_no_gems_but_keeps_those_earned() -> void:
	var run := _run_on_map("GEMLOST2")
	run.gems = 130
	var id: int = run.reachable()[0]
	run.current = id
	var s := Series.new()
	s.setup(run.series_config("combat", id))
	s.submit(0, {"t": "concede"})
	run.finish_series(s)
	assert_str(run.state).is_equal("lost")
	assert_int(run.gems).is_equal(130)


func test_gems_survive_save_and_load() -> void:
	var run := _run_on_map("GEMSAVE2")
	run.gems = 90
	run.save()
	assert_int(CampaignRun.load_saved().gems).is_equal(90)


# ---------------------------------------------------------------- the card offer after a won fight

func test_the_offer_puts_the_main_card_in_the_middle_of_two_others_of_the_deck() -> void:
	var run := _run_on_map("SPOILS22")
	var foe := [111, 111, 111, 111, 33, 214, 179, 51]
	for sd in 12:
		# Act
		var offer := run.spoils(foe, sd, 33)
		# Assert
		assert_int(offer.size()).is_equal(3)
		assert_int(int(offer[1])).is_equal(33)
		assert_int(int(offer[0])).is_not_equal(int(offer[2]))
		for c in offer:
			assert_array([111, 33, 214, 179, 51]).contains([int(c)])   # basics too (batch 4, later)


func test_the_offer_is_seeded() -> void:
	var run := _run_on_map("SPOILS22")
	var foe := [111, 111, 111, 111, 33, 214, 179, 51]
	assert_array(run.spoils(foe, 5, 33)).is_equal(run.spoils(foe, 5, 33))


func test_a_deck_with_few_non_basic_cards_offers_what_it_has_main_first() -> void:
	var run := _run_on_map("SPOILS22")
	assert_array(run.spoils([111, 111, 33, 33], 1, 33)).is_equal([33, 111])
	assert_array(run.spoils([33, 33], 1, 33)).is_equal([33])


## Owner, 9 Dec 2026, batch 4 (later): the two other cards are drawn from every card of the deck, basics included,
## and both may be basics.
func test_the_other_offered_cards_may_both_be_basics() -> void:
	var run := _run_on_map("SPOILS22")
	var foe := [111, 111, 111, 111, 1, 1, 1, 1, 33, 214]
	var both_basic := 0
	for sd in 60:
		var offer := run.spoils(foe, sd, 33)
		assert_int(int(offer[1])).is_equal(33)
		assert_int(int(offer[0])).is_not_equal(int(offer[2]))
		if CardDB.get_def(int(offer[0]))["category"] == "basic_unit" and CardDB.get_def(int(offer[2]))["category"] == "basic_unit":
			both_basic += 1
	assert_int(both_basic).is_greater(0)


func test_a_won_campaign_fight_offers_the_rooms_main_card_in_the_middle() -> void:
	var run := _run_on_map("MAINCARD")
	var id: int = run.reachable()[0]
	run.current = id
	var s := Series.new()
	s.setup(run.series_config("combat", id))
	s.submit(1, {"t": "concede"})
	var offer: Array = s.rewards[0]["spoils"]
	assert_int(offer.size()).is_equal(3)
	assert_int(int(offer[1])).is_equal(int(run.room(id)["art"]))


## Owner, 9 Dec 2026, batch 4: a won fight's rewards are three separate options: Claim reward (the beaten deck's
## cards, free, once), Draft a card (paid, three cards from the whole pool) and Remove a card (paid).
func _won_fight(code: String) -> Series:
	var run := _run_on_map(code)
	var id: int = run.reachable()[0]
	run.current = id
	var s := Series.new()
	var cfg := run.series_config("combat", id)
	cfg["gold"] = 1000
	s.setup(cfg)
	s.submit(1, {"t": "concede"})
	return s


func test_a_won_fight_lists_claim_draft_and_remove_with_nothing_pending() -> void:
	var s := _won_fight("CLAIMLIST")
	var v: Dictionary = s.view_for(0)["rewards"]
	assert_array(v["kinds"]).is_equal(["claim", "draft", "remove"])
	assert_bool(GameRewardPanels.pending_kind(v) == "").is_true()
	assert_int((v["spoils"] as Array).size()).is_equal(3)
	# Owner, 10 Dec 2026: the series' category pennants, not one "All cards".
	assert_array(v["types"]).is_equal(Series.REWARD_TYPES)
	assert_int(GameRewardPanels.cost_of("claim", v)).is_equal(0)


func test_claim_reward_is_free_and_taken_once() -> void:
	var s := _won_fight("CLAIMONCE")
	var gold := int(s.rewards[0]["left"])
	var before: int = s.decks[0].size()
	var want := int(s.rewards[0]["spoils"][1])
	assert_str(s.submit(0, {"t": "reward_claim", "index": 1})).is_equal("")
	assert_int(s.decks[0].size()).is_equal(before + 1)
	assert_int(int(s.decks[0][-1])).is_equal(want)
	assert_int(int(s.rewards[0]["left"])).is_equal(gold)
	assert_str(s.submit(0, {"t": "reward_claim", "index": 0})).is_not_equal("")
	assert_int(s.decks[0].size()).is_equal(before + 1)


## Owner, 10 Dec 2026: a campaign's paid Draft a card is drafted by category, as a series' (it was the whole pool,
## "all", since batch 4).
func test_campaign_draft_offers_cards_of_the_chosen_category_for_gold() -> void:
	var s := _won_fight("DRAFTALL")
	var gold := int(s.rewards[0]["left"])
	assert_str(s.submit(0, {"t": "reward_type", "category": "all"})).is_not_equal("")
	assert_str(s.submit(0, {"t": "reward_type", "category": "unit"})).is_equal("")
	assert_int(int(s.rewards[0]["left"])).is_equal(gold - int(s.reward_costs()["draft"]))
	var pool := Series.reward_pool("unit")
	var offer: Array = s.rewards[0]["offer"]
	assert_int(offer.size()).is_equal(3)
	for id in offer:
		assert_bool(int(id) in pool).is_true()
	# The free claim waits while the paid offer is open, and is still there after it.
	assert_str(s.submit(0, {"t": "reward_claim", "index": 0})).is_not_equal("")
	assert_str(s.submit(0, {"t": "reward_add", "index": 0})).is_equal("")
	assert_str(s.submit(0, {"t": "reward_claim", "index": 0})).is_equal("")


func test_the_all_pool_holds_every_draftable_category() -> void:
	var cats := {}
	for id in Series.reward_pool("all"):
		cats[String(CardDB.get_def(int(id))["category"])] = true
	for c in ["unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]:
		assert_bool(cats.has(c)).override_failure_message(c).is_true()


func test_a_run_won_by_beating_the_boss_shows_the_last_floor_on_its_page() -> void:
	# Arrange: the boss beaten through its Series, as in play.
	var run := _run_on_map("BOSSPAGE")
	_won(run, int(run.map["boss"]))
	assert_str(run.state).is_equal("won")
	# Act
	var page := CampaignEventScreen.run_over(run)
	# Assert: the crown reads the map's last floor ("12 / 12"), as the floor track's count.
	assert_str(String(page._figures[0][1])).is_equal("%d / %d" % [run.floors(), run.floors()])
	page.free()


## Owner, 9 Dec 2026, batch 4: with the reward claimed and too little gold for the rest, the screen shows the finished
## rewards (as a series does once its points are spent), not a disabled reward.
func test_nothing_left_once_the_reward_is_claimed_and_the_gold_is_spent() -> void:
	var run := _run_on_map("SPENTALL")
	var id: int = run.reachable()[0]
	run.current = id
	var s := Series.new()
	var cfg := run.series_config("combat", id)
	cfg["gold"] = 0
	s.setup(cfg)
	s.submit(1, {"t": "concede"})
	s.rewards[0]["left"] = int(s.reward_costs()["draft"])   # gold for one draft only
	var deck: Array = s.decks[0].map(func(i): return Series.card_summary(int(i)))
	var v: Dictionary = s.view_for(0)["rewards"]
	assert_bool(GameRewardPanels.nothing_left(v, deck)).is_false()
	assert_str(s.submit(0, {"t": "reward_claim", "index": 0})).is_equal("")
	assert_str(s.submit(0, {"t": "reward_type", "category": "spell"})).is_equal("")
	v = s.view_for(0)["rewards"]
	assert_bool(GameRewardPanels.nothing_left(v, deck)).is_false()      # the drafted offer waits for its pick
	assert_str(s.submit(0, {"t": "reward_add", "index": 0})).is_equal("")
	deck = s.decks[0].map(func(i): return Series.card_summary(int(i)))
	v = s.view_for(0)["rewards"]
	assert_int(int(v["left"])).is_equal(0)
	assert_bool(GameRewardPanels.nothing_left(v, deck)).is_true()
	assert_str(s.stage).is_equal(Series.STAGE_REWARDS)                 # Continue (reward_finish) leaves


## Owner, 9 Dec 2026, batch 4: the early tiers lean on basics and simple 1-cost cards, not zero-cost ones (they
## flood the Field and stall the game): at most 0 / 1 / 2 zero-cost cards in tiers 1-2 / 3-4 / 5-6 besides the
## deck's own main card; and every deck keeps at least 3 different non-basic cards (Claim reward offers 3).
func test_early_decks_cap_their_zero_cost_cards_and_keep_three_offerable_cards() -> void:
	var cap := {1: 0, 2: 0, 3: 1, 4: 1, 5: 2, 6: 2}
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_decks.json"))
	for dk in data["decks"]:
		var t := int(dk["tier"])
		var mc := int(dk["main_card"])
		var nonbasic := {}
		var zeros := 0
		for i in (dk["main"] + dk["extra"]):
			var c := CardDB.get_def(int(i))
			if String(c["category"]) == "basic_unit":
				continue
			nonbasic[int(i)] = true
			if int(i) != mc and String(c.get("cost_kind", "")) == "ap" and int(c.get("cost", 0) if c.get("cost") != null else 0) == 0:
				zeros += 1
		if cap.has(t):
			assert_int(zeros).override_failure_message("%s: %d zero-cost cards" % [dk["id"], zeros]).is_less_equal(int(cap[t]))
		assert_int(nonbasic.size()).override_failure_message("%s: %d non-basic cards" % [dk["id"], nonbasic.size()]).is_greater_equal(3)
