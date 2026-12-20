extends GdUnitTestSuite
## Saved series and campaign runs written by release 0.8.26 (tests/fixtures/saves/0.8.26) still load: every field a
## player would miss is there, the series or run goes on from where it was, and saving it again writes the same keys and
## values. Tests that save and load with today's code can not see a key renamed on both sides; these can.
## The player's other files: tests/unit/progress/save_compat_player_files_test.gd.

const SaveFixture := preload("res://tests/helpers/save_fixture.gd")
const VERSION := "0.8.26"
const DIR := "user://test_saves_compat"
const SERIES := ["bot_rewards", "bot_first_player", "online_rewards", "draft_rewards"]
const RUNS := ["before_draft", "on_map", "after_rest", "with_upgrades"]
## Written anew by every save: the moment of saving, and the seconds played.
const CLOCK := ["saved_at", "play_secs"]

var _dir := ""


func before_test() -> void:
	_dir = SeriesStore.DIR
	SeriesStore.DIR = DIR
	CardDB.ensure_loaded()
	_wipe()


func after_test() -> void:
	_wipe()
	SeriesStore.DIR = _dir


func _wipe() -> void:
	CampaignRun.delete_save()
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


## Fixture `name`. `first_chosen` counts only at the who-goes-first stage: after the next game a save still holds the last
## game's, and loading drops it (0.8.26 did too).
func _raw(name: String) -> Dictionary:
	var d: Dictionary = SaveFixture.json(VERSION, name + ".json")
	if d.has("first_chosen"):
		d["first_chosen"] = d["first_chosen"] and d["stage"] == Series.STAGE_FIRST
	return d


## The fixture as the store keeps it, loaded back through the store.
func _stored(name: String) -> Series:
	var id := String(_raw("series/" + name)["save_id"])
	SaveFixture.install(VERSION, "series/%s.json" % name, "%s/%s.json" % [DIR, id])
	return SeriesStore.load_series(id)


func _run(name: String) -> CampaignRun:
	SaveFixture.install(VERSION, "campaign/%s.json" % name, CampaignRun.path())
	return CampaignRun.load_saved()


func _alike(saved: Variant, now: Variant, what: String, skip: Array = []) -> void:
	assert_array(SaveFixture.diff(saved, now, skip)).override_failure_message(
		"%s: %s" % [what, "\n".join(SaveFixture.diff(saved, now, skip))]).is_empty()


# ---------------------------------------------------------------- series

func test_saved_series_keeps_score_decks_and_players() -> void:
	for name in SERIES:
		# Arrange
		var raw := _raw("series/" + name)
		# Act
		var s := _stored(name)
		# Assert
		assert_object(s).override_failure_message(name + " does not load").is_not_null()
		for pair in [["names", s.names], ["stage", s.stage], ["scores", s.scores], ["game_no", s.game_no],
				["last_loser", s.last_loser], ["first_player", s.first_player], ["first_chosen", s.first_chosen],
				["history", s.history], ["decks", s.decks], ["deck_upgrades", s.deck_upgrades], ["deck_names", s.deck_names],
				["forfeit_by", s.forfeit_by], ["save_id", s.save_id], ["client_token", s.client_token],
				["telemetry_series_id", s.telemetry_ids["series"]], ["rng_state", str(s.rng.state)],
				["seat_ids", s.seat_ids.map(func(i): return str(i))]]:
			_alike(raw[pair[0]], pair[1], "%s %s" % [name, pair[0]])
		_alike(raw["cfg"]["best_of"], s.view_for(0)["best_of"], name + " best_of")
		_alike(raw["cfg"]["mode"], s.view_for(0)["mode"], name + " mode")


func test_saved_series_keeps_what_each_seat_has_seen() -> void:
	for name in SERIES:
		var raw := _raw("series/" + name)
		var s := _stored(name)
		for p in 2:
			assert_int((raw["seen_cards"][p] as Dictionary).size()).is_greater(0)
			for id in raw["seen_cards"][p]:
				assert_int(s.seen_cards[p].get(int(id), -1)).is_equal(int(raw["seen_cards"][p][id]))


func test_saved_rewards_keep_gold_left_and_the_open_offer() -> void:
	# Arrange: a card offer open for seat 0, then an upgrade offer open for seat 1.
	var raw := _raw("series/bot_rewards")
	var raw_online := _raw("series/online_rewards")
	# Act
	var mine: Dictionary = _stored("bot_rewards").view_for(0)["rewards"]
	var theirs: Dictionary = _stored("online_rewards").view_for(1)["rewards"]
	# Assert
	var r: Dictionary = raw["rewards"][0]
	assert_str(String(r["pending_kind"])).is_equal("draft")
	assert_int(mine["left"]).is_equal(int(r["left"]))
	assert_str(mine["pending_kind"]).is_equal("draft")
	assert_str(mine["offer_type"]).is_equal(String(r["offer_type"]))
	_alike(r["offer"], mine["offer"].map(func(c): return c["id"]), "offer")
	_alike(r["taken"], mine["taken"], "taken")
	var u: Dictionary = raw_online["rewards"][1]
	assert_str(theirs["pending_kind"]).is_equal("upgrade")
	assert_int(theirs["upgrade_index"]).is_equal(int(u["upgrade_index"]))
	_alike(u["upgrade_offer"], theirs["upgrade_offer"].map(func(x): return x["key"]), "upgrade offer")


func test_saved_series_keeps_tables_backs_and_card_looks() -> void:
	for name in ["bot_rewards", "online_rewards"]:
		var raw := _raw("series/" + name)
		var s := _stored(name)
		for p in 2:
			_alike(raw["cfg"]["cosmetics"][p], s.seat_cosmetics(p), "%s cosmetics %d" % [name, p])
			_alike(raw["cfg"]["looks"][p], s.seat_looks(p), "%s looks %d" % [name, p])
	assert_bool((_raw("series/online_rewards")["cfg"]["looks"][1] as Dictionary).is_empty()).is_false()


func test_saved_series_is_listed_to_continue() -> void:
	for name in SERIES:
		# Arrange
		var raw := _raw("series/" + name)
		_stored(name)
		# Act
		var found := SeriesStore.list().filter(func(e): return e["id"] == raw["save_id"])
		# Assert
		assert_int(found.size()).is_equal(1)
		var e: Dictionary = found[0]
		for k in ["names", "scores", "saved_at", "stage", "game_no"]:
			_alike(raw[k], e[k], "%s %s" % [name, k])
		_alike(raw["cfg"]["best_of"], e["best_of"], name)
		assert_str(e["mode"]).is_equal(String(raw["cfg"]["mode"]))
		assert_str(e["kind"]).is_equal(SeriesStore.KIND_ONLINE if name == "online_rewards" else SeriesStore.KIND_SERIES)


func test_saving_a_loaded_series_again_writes_the_same_file() -> void:
	for name in SERIES:
		# Arrange
		var raw := _raw("series/" + name)
		var s := _stored(name)
		# Act
		SeriesStore.save(s)
		# Assert: the same, but for the log line that says it was resumed.
		var now: Dictionary = SaveFixture.json_file("%s/%s.json" % [DIR, raw["save_id"]])
		assert_str(String(now["series_log"].pop_back())).contains("resumed from save (%s)" % raw["saved_at"])
		_alike(raw, now, name, CLOCK)


func test_saved_series_plays_on_from_its_stage() -> void:
	# Arrange: game 1 is over, seat 1 goes first in game 2 (chosen before the save).
	var s := _stored("bot_first_player")
	# Act
	for p in 2:
		assert_str(s.submit(p, {"t": "start_duel"})).is_empty()
	# Assert
	assert_str(s.stage).is_equal(Series.STAGE_GAME)
	assert_int(s.game_no).is_equal(2)
	assert_int(s.game.active).is_equal(1)
	var raw := _raw("series/bot_first_player")
	assert_bool(raw["first_chosen"]).is_true()
	for p in 2:
		var ids := []
		for u in s.game.cards:
			if int(s.game.cards[u]["owner"]) == p:
				ids.append(int(s.game.cards[u]["id"]))
		assert_array(ids).contains_exactly_in_any_order((raw["decks"][p] as Array).map(func(i): return int(i)))
	# And an open offer can still be taken.
	var r := _stored("bot_rewards")
	var offered := int(_raw("series/bot_rewards")["rewards"][0]["offer"][2])
	assert_str(r.submit(0, {"t": "reward_add", "index": 2})).is_empty()
	assert_int(r.decks[0].back()).is_equal(offered)


# ---------------------------------------------------------------- campaign runs

func test_saved_run_keeps_deck_hp_gold_gems_and_place() -> void:
	for name in RUNS:
		# Arrange
		var raw := _raw("campaign/" + name)
		# Act
		var run := _run(name)
		# Assert
		assert_object(run).override_failure_message(name + " does not load").is_not_null()
		for pair in [["seed_code", run.seed_code], ["state", run.state], ["deck", run.deck], ["upgrades", run.upgrades],
				["hp", run.hp], ["max_hp", run.max_hp], ["gold", run.gold], ["gems", run.gems],
				["gems_banked", run.gems_banked], ["position", run.position], ["visited", run.visited],
				["just_done", run.just_done], ["map", run.map], ["started_at", run.started_at], ["play_secs", run.play_secs]]:
			_alike(raw[pair[0]], pair[1], "%s %s" % [name, pair[0]])
	# The fixtures hold something to lose.
	var last := _run("with_upgrades")
	assert_int(last.gold + last.gems).is_greater(0)
	assert_int(last.gems_banked).is_greater(0)
	assert_int(last.upgrades.filter(func(u): return not u.is_empty()).size()).is_greater(1)


func test_saved_run_is_summed_up_for_the_menu() -> void:
	var raw := _raw("campaign/after_rest")
	_run("after_rest")
	var sum := CampaignRun.saved_summary()
	for pair in [["hp", "hp"], ["max_hp", "max_hp"], ["gold", "gold"], ["seed_code", "seed"], ["saved_at", "saved_at"]]:
		_alike(raw[pair[0]], sum[pair[1]], pair[1])
	assert_int(sum["floor"]).is_equal((raw["visited"] as Array).size())


func test_saved_run_goes_on_from_its_room() -> void:
	# A drafted run enters the next room; its enemy is the deck the map names.
	for name in ["on_map", "after_rest", "with_upgrades"]:
		var raw := _raw("campaign/" + name)
		var run := _run(name)
		var next: Array = raw["map"]["rooms"][int(raw["position"])]["links"]
		_alike(next, run.reachable(), name)
		assert_bool(run.enter(run.reachable()[0])).is_true()
	# One still before its draft waits for it.
	assert_bool(_run("before_draft").drafting()).is_true()
	assert_array(_run("before_draft").reachable()).is_empty()


func test_saved_run_meets_the_same_enemies() -> void:
	var raw := _raw("campaign/on_map")
	var run := _run("on_map")
	var fights := 0
	for r in raw["map"]["rooms"]:
		if String(r["kind"]) in ["combat", "elite", "boss"]:
			fights += 1
			var deck := CampaignDecks.by_id(CampaignDecks.load_all(CampaignRun.decks_path), String(r["deck_id"]))
			assert_bool(deck.is_empty()).override_failure_message("deck %s is gone" % r["deck_id"]).is_false()
			assert_str(run.enemy_name(int(r["id"]))).is_equal(String(deck["name"]))
	assert_int(fights).is_greater(12)


func test_saving_a_loaded_run_again_writes_the_same_file() -> void:
	for name in RUNS:
		var raw := _raw("campaign/" + name)
		_run(name).save()
		var now: Dictionary = SaveFixture.json_file(CampaignRun.path())
		_alike(raw, now, name, CLOCK)
		assert_int(int(now["play_secs"])).is_greater_equal(int(raw["play_secs"]))
		assert_bool(now.has("saved_at")).is_true()
