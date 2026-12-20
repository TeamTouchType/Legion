extends GdUnitTestSuite
## The game history store (owner, 10 Dec 2026 b, #13; RunHistory): campaign runs won, lost and abandoned; duel series
## against a person or the gem-paying bot (never bot practice, the tutorial or the campaign's rooms); the
## game screen's Tracker; filters, lifetime figures, the bounds of the file, and Series' MVP per game.

const PATH := "user://test_run_history_unit.json"
const SAVES := "user://test_saves_run_history"

var _old_dir := ""
var _old_path := ""


func before_test() -> void:
	_old_dir = SeriesStore.DIR
	SeriesStore.DIR = SAVES   # its own: saving a series replaces (and records) one an earlier suite left
	_old_path = RunHistory.PATH
	RunHistory.PATH = PATH
	RunHistory.clear()
	CampaignRun.delete_save()


func after_test() -> void:
	for fn in AtomicFile.files(SAVES, ".json"):
		AtomicFile.remove("%s/%s" % [SAVES, fn])
	SeriesStore.DIR = _old_dir
	RunHistory.clear()
	RunHistory.PATH = _old_path
	RunHistory.forget()
	CampaignRun.delete_save()


# ------------------------------------------------------------------ helpers

## A run with a deck that has cleared `n` floors (one room per floor along its links).
func _run(n: int) -> CampaignRun:
	var run := CampaignRun.create("HSTRY234")
	run.deck = [35, 18, 13, 1, 2, 3]
	run.state = "map"
	var at := -1
	for i in n:
		var next: Array = CampaignMap.floor_ids(run.map, 0) if at == -1 else (run.room(at)["links"] as Array)
		at = int(next[0])
		run.visited.append(at)
	run.position = at
	return run


## A series view of seat `me` (Series.view_for's shape) with games `wins` (1 won by seat 0).
func _view(mode: String, wins: Array, me: int = 0, stage: String = Series.STAGE_OVER, extra: Dictionary = {}) -> Dictionary:
	var history := []
	var sc := [0, 0]
	for i in wins.size():
		var w := 0 if int(wins[i]) == 1 else 1
		sc[w] += 1
		history.append({"game": i + 1, "winner": w, "turns": 8 + i, "hp": [10 if w == 0 else 0, 0 if w == 0 else 12],
			"mvp": [13, 78]})
	var v := {"you": me, "stage": stage, "scores": sc, "best_of": 3, "names": ["Ada", "Mira"], "history": history,
		"forfeit_by": -1, "save_id": "sv_%s" % mode, "mode": mode, "bot_deck_pick": false, "deck_mode": "starter",
		"deck_name": "Embers", "deck": [{"id": 13, "upgrades": []}, {"id": 18, "upgrades": ["atk"]}]}
	v.merge(extra, true)
	return v


# ------------------------------------------------------------------ the store

func test_automated_runs_never_use_the_players_file() -> void:
	assert_str(RunMode.user_path(RunHistory.PLAYER_PATH, RunHistory.TEST_PATH)).is_equal(RunHistory.TEST_PATH)


func test_empty_history_has_no_runs_and_zero_lifetime() -> void:
	assert_array(RunHistory.runs()).is_empty()
	var lt := RunHistory.lifetime(RunHistory.runs())
	assert_int(int(lt["runs"])).is_equal(0)
	assert_int(int(lt["win_rate"])).is_equal(0)
	assert_int(int(lt["best_floor"])).is_equal(0)


func test_records_survive_a_reload_newest_first() -> void:
	for r in HistoryFixtures.sample():
		assert_bool(RunHistory.add(r)).is_true()
	RunHistory.forget()
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(7)
	assert_str(String(list[0]["id"])).is_equal(String(HistoryFixtures.sample()[0]["id"]))
	for i in range(1, list.size()):
		assert_bool(int(list[i - 1]["t"]) >= int(list[i]["t"])).is_true()


func test_a_record_is_added_once() -> void:
	var r: Dictionary = HistoryFixtures.sample()[0]
	assert_bool(RunHistory.add(r)).is_true()
	assert_bool(RunHistory.add(r)).is_false()
	assert_int(RunHistory.runs().size()).is_equal(1)


func test_the_file_keeps_the_newest_max_runs() -> void:
	var base: Dictionary = HistoryFixtures.campaign("victory", 0)
	for i in RunHistory.MAX_RUNS + 5:
		var r := base.duplicate(true)
		r["id"] = "c:cap:%d" % i
		r["t"] = 1000 + i
		RunHistory.add(r)
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(RunHistory.MAX_RUNS)
	assert_str(String(list[-1]["id"])).is_equal("c:cap:5")


func test_sanitize_drops_garbage_and_bounds_fields() -> void:
	var d := {"runs": [42, {"id": "x", "kind": "nope", "result": "victory"},
		{"id": "c:ok", "kind": "campaign", "result": "victory", "t": 5, "floor": 999, "floors": 12, "hp": -3, "max_hp": 60,
			"path": ["combat", "dragon", "boss"], "deck": [1, "two", 3]}], "open": "bad"}
	var out := RunHistory.sanitize(d)
	assert_int((out["runs"] as Array).size()).is_equal(1)
	var r: Dictionary = out["runs"][0]
	assert_int(int(r["floor"])).is_equal(12)
	assert_int(int(r["hp"])).is_equal(0)
	assert_array(r["path"]).is_equal(["combat", "boss"])
	assert_array(r["deck"]).is_equal([1, 3])
	assert_dict(out["open"]).is_empty()


func test_filters() -> void:
	var list: Array = HistoryFixtures.sample()
	assert_int(RunHistory.filtered("all", list).size()).is_equal(7)
	assert_int(RunHistory.filtered("campaign", list).size()).is_equal(4)
	assert_int(RunHistory.filtered("series", list).size()).is_equal(3)
	for r in RunHistory.filtered("series", list):
		assert_str(String(r["kind"])).is_equal("series")


func test_lifetime_figures() -> void:
	var lt := RunHistory.lifetime(HistoryFixtures.sample())
	# Victories: two campaigns and two series of seven records.
	assert_int(int(lt["runs"])).is_equal(7)
	assert_int(int(lt["victories"])).is_equal(4)
	assert_int(int(lt["win_rate"])).is_equal(57)
	assert_int(int(lt["best_floor"])).is_equal(12)
	var gems := 0
	for r in HistoryFixtures.sample():
		gems += int(r["gems"])
	assert_int(int(lt["gems"])).is_equal(gems)


func test_text_helpers() -> void:
	assert_str(HistoryText.duration_text(2520)).is_equal("42 min")
	assert_str(HistoryText.duration_text(20)).is_equal("1 min")
	assert_str(HistoryText.duration_text(3900)).is_equal("1 h 5 min")
	assert_str(HistoryText.subline(HistoryFixtures.campaign("victory", 0))).is_equal("Zorath defeated")
	assert_str(HistoryText.subline(HistoryFixtures.campaign("defeat", 0))).is_equal("Fell to Rotmaw Brood")
	assert_str(HistoryText.subline(HistoryFixtures.campaign("abandoned", 0))).is_equal("")
	var lost := HistoryFixtures.series_record("defeat", 1, "The Ashen Court", 3, [0, 1, 0])
	assert_str(HistoryText.subline(lost)).is_equal("The Ashen Court wins 2 — 1")
	var won := HistoryFixtures.series_record("victory", 1, "Mira", 3, [1, 0, 1])
	assert_str(HistoryText.subline(won)).is_equal("You win 2 — 1")


# ------------------------------------------------------------------ campaign

func test_campaign_victory_records_the_run() -> void:
	var run := _run(3)
	run.state = "won"
	run.hp = 31
	run.gems = 40
	assert_bool(RunHistory.record_campaign(run)).is_true()
	var r: Dictionary = RunHistory.runs()[0]
	assert_str(String(r["kind"])).is_equal("campaign")
	assert_str(String(r["result"])).is_equal("victory")
	assert_str(String(r["seed"])).is_equal("HSTRY234")
	assert_str(String(r["title"])).is_equal(CampaignRun.TITLE)
	assert_int((r["path"] as Array).size()).is_equal(3)
	assert_int(int(r["hp"])).is_equal(31)
	assert_int(int(r["max_hp"])).is_equal(run.max_hp)
	assert_array(r["deck"]).is_equal(run.deck)
	# Gems: what the run pays in all (earned plus the spare gold's share; nothing banked yet).
	assert_int(int(r["gems"])).is_equal(run.final_gems())
	assert_str(String(r["boss"])).is_equal(run.enemy_name(int(run.map["boss"])))


func test_campaign_defeat_ends_the_path_on_the_room_lost() -> void:
	var run := _run(2)
	var fight := -1
	for id in run.room(run.position)["links"]:
		if String(run.room(int(id))["kind"]) in ["combat", "elite"]:
			fight = int(id)
	if fight == -1:
		fight = int(run.room(run.position)["links"][0])
	run.current = fight
	run.state = "lost"
	run.hp = 0
	assert_bool(RunHistory.record_campaign(run)).is_true()
	var r: Dictionary = RunHistory.runs()[0]
	assert_str(String(r["result"])).is_equal("defeat")
	assert_int((r["path"] as Array).size()).is_equal(3)
	assert_str(String(r["path"][-1])).is_equal(String(run.room(fight)["kind"]))
	assert_int(int(r["floor"])).is_equal(3)
	assert_str(String(r["foe"])).is_equal(run.enemy_name(fight))


func test_campaign_elites_are_counted() -> void:
	var run := _run(6)
	var elites := 0
	for id in run.visited:
		if String(run.room(int(id))["kind"]) == "elite":
			elites += 1
	RunHistory.record_campaign(run, "abandoned")
	assert_int(int(RunHistory.runs()[0]["elites"])).is_equal(elites)


func test_abandoning_the_saved_run_records_it_with_its_banked_gems() -> void:
	var run := _run(2)
	run.gems = 25
	run.save()
	CampaignRun.abandon_saved()
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(1)
	assert_str(String(list[0]["result"])).is_equal("abandoned")
	assert_int(int(list[0]["gems"])).is_equal(25)


func test_a_run_left_at_its_draft_is_not_recorded() -> void:
	var run := CampaignRun.create("HSTRY234")
	assert_bool(RunHistory.record_campaign(run, "abandoned")).is_false()
	assert_bool(RunHistory.record_campaign(null, "abandoned")).is_false()
	assert_array(RunHistory.runs()).is_empty()


func test_the_run_keeps_its_start_and_play_time_across_a_save() -> void:
	var run := _run(1)
	run.started_at = 1796839200
	run.play_secs = 600
	var back := CampaignRun.from_save(run.to_save())
	assert_int(back.started_at).is_equal(1796839200)
	assert_bool(back.play_secs >= 600).is_true()
	# A run saved before the history: no start, no time.
	var old := run.to_save()
	old.erase("started_at")
	old.erase("play_secs")
	var b2 := CampaignRun.from_save(old)
	assert_int(b2.started_at).is_equal(0)
	assert_int(b2.play_secs).is_equal(0)


# ------------------------------------------------------------------ series

func test_which_series_are_recorded() -> void:
	assert_bool(RunHistory.records_series(_view("lan", [1]))).is_true()
	assert_bool(RunHistory.records_series(_view("steam", [1], 1))).is_true()
	# The bot when it pays gems (it picked its own deck), never bot practice.
	assert_bool(RunHistory.records_series(_view("bot", [1]))).is_true()
	assert_bool(RunHistory.records_series(_view("bot", [1], 0, Series.STAGE_OVER, {"bot_deck_pick": true}))).is_false()
	assert_bool(RunHistory.records_series(_view("tutorial", [1]))).is_false()
	assert_bool(RunHistory.records_series(_view("campaign", [1], 0, Series.STAGE_OVER, {"campaign": {}}))).is_false()
	assert_bool(RunHistory.records_series(_view("lan", [1], 0, Series.STAGE_OVER, {"spectator": true}))).is_false()


func test_series_record_reads_the_local_seat() -> void:
	# Seat 1 (a guest): its own HP first, its own MVP, the other seat's name.
	var v := _view("steam", [1, 0, 0], 1)
	assert_bool(RunHistory.record_series(v, 90)).is_true()
	var r: Dictionary = RunHistory.runs()[0]
	assert_str(String(r["result"])).is_equal("victory")
	assert_str(String(r["opp"])).is_equal("Ada")
	assert_str(String(r["title"])).is_equal("vs Ada")
	assert_array(r["score"]).is_equal([2, 1])
	var g0: Dictionary = r["games"][0]
	assert_bool(g0["won"]).is_false()
	assert_array(g0["hp"]).is_equal([0, 10])
	assert_int(int(g0["mvp"])).is_equal(78)
	assert_int(int(r["art"])).is_equal(13)
	assert_array(r["deck"]).is_equal([13, 18])
	assert_int(int(r["secs"])).is_equal(90)
	# A series against a friend pays no gems.
	assert_int(int(r["gems"])).is_equal(0)


func test_bot_series_records_the_gems_it_paid() -> void:
	var v := _view("bot", [1, 0, 1])
	RunHistory.record_series(v)
	var r: Dictionary = RunHistory.runs()[0]
	assert_int(int(r["gems"])).is_equal(SeriesGems.earned(v["history"], 0))
	assert_bool(int(r["gems"]) > 0).is_true()


func test_forfeits_decide_the_result() -> void:
	RunHistory.record_series(_view("lan", [1], 0, Series.STAGE_OVER, {"forfeit_by": 0, "save_id": "a"}))
	RunHistory.record_series(_view("lan", [1], 0, Series.STAGE_OVER, {"forfeit_by": 1, "save_id": "b"}))
	RunHistory.record_series(_view("lan", [1], 0, Series.STAGE_REWARDS, {"save_id": "c"}), 0, true)
	var by := {}
	for r in RunHistory.runs():
		by[String(r["id"])] = String(r["result"])
	assert_str(String(by["s:a"])).is_equal("abandoned")
	assert_str(String(by["s:b"])).is_equal("victory")
	assert_str(String(by["s:c"])).is_equal("abandoned")


func test_a_series_without_a_finished_game_is_not_recorded() -> void:
	assert_bool(RunHistory.record_series(_view("lan", []))).is_false()


func test_reward_lines_become_event_kinds() -> void:
	var ev := RunHistory.events_of(["Drafted Chaos Witch", "Removed Basic Mage", "Upgraded Hydra: +2 ATK",
		"Added another Basic Mage", "Claimed Hydra", "Something else"])
	assert_array(ev).is_equal(["draft", "remove", "upgrade", "basic", "claim"])


func test_tracker_records_the_series_once_with_its_rewards_and_time() -> void:
	var t := RunHistory.Tracker.new()
	var clock := [0]
	t.now_ms = func() -> int: return clock[0]
	var v1 := _view("lan", [1], 0, Series.STAGE_REWARDS)
	v1["game_no"] = 1
	v1["rewards"] = {"taken": ["Drafted Hydra", "Removed Basic Mage"]}
	t.see(v1)
	clock[0] = 125000
	var v2 := _view("lan", [1, 1], 0, Series.STAGE_OVER)
	t.see(v2)
	t.see(v2)
	t.close()
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(1)
	var r: Dictionary = list[0]
	assert_array(r["games"][0]["events"]).is_equal(["draft", "remove"])
	assert_int(int(r["secs"])).is_equal(125)
	# The open entry is gone once the series is recorded.
	assert_bool((RunHistory.load_data()["open"] as Dictionary).has("sv_lan")).is_false()


func test_tracker_records_a_forfeit_as_abandoned_when_the_screen_closes() -> void:
	var t := RunHistory.Tracker.new()
	t.see(_view("steam", [1], 0, Series.STAGE_GAME))
	t.sent({"t": "forfeit_series"})
	t.close()
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(1)
	assert_str(String(list[0]["result"])).is_equal("abandoned")


func test_tracker_keeps_time_of_a_series_saved_for_later() -> void:
	var t := RunHistory.Tracker.new()
	var clock := [0]
	t.now_ms = func() -> int: return clock[0]
	t.see(_view("lan", [1], 0, Series.STAGE_REWARDS))
	clock[0] = 60000
	t.close()
	assert_array(RunHistory.runs()).is_empty()
	assert_int(int(RunHistory.load_data()["open"]["sv_lan"]["secs"])).is_equal(60)
	# Resumed later on a new screen and finished: both sessions count.
	var t2 := RunHistory.Tracker.new()
	var c2 := [0]
	t2.now_ms = func() -> int: return c2[0]
	t2.see(_view("lan", [1], 0, Series.STAGE_FIRST))
	c2[0] = 30000
	t2.see(_view("lan", [1, 1]))
	assert_int(int(RunHistory.runs()[0]["secs"])).is_equal(90)


func test_tracker_ignores_bot_practice_and_the_tutorial() -> void:
	var t := RunHistory.Tracker.new()
	t.see(_view("bot", [1], 0, Series.STAGE_OVER, {"bot_deck_pick": true}))
	t.see(_view("tutorial", [1]))
	t.close()
	assert_array(RunHistory.runs()).is_empty()


func test_a_real_series_records_through_its_views() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 1, "mode": "lan", "names": ["Ada", "Mira"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	var t := RunHistory.Tracker.new()
	t.see(s.view_for(0))
	s.game.change_hp(1, -999, " (test)")
	if s.stage != Series.STAGE_OVER:
		s._on_game_over()
	t.see(s.view_for(0))
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(1)
	assert_str(String(list[0]["result"])).is_equal("victory")
	assert_int((list[0]["games"] as Array).size()).is_equal(1)
	assert_int((list[0]["deck"] as Array).size()).is_greater(0)


func test_deleting_a_saved_series_records_it_as_abandoned() -> void:
	var s := Series.new()
	s.setup({"seed": 9, "best_of": 3, "mode": "lan", "names": ["Ada", "Mira"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.game.change_hp(1, -999, " (test)")
	if s.stage == Series.STAGE_GAME:
		s._on_game_over()
	SeriesStore.save(s)
	SeriesStore.delete(s.save_id)
	var list := RunHistory.runs()
	assert_int(list.size()).is_equal(1)
	assert_str(String(list[0]["result"])).is_equal("abandoned")
	assert_str(String(list[0]["id"])).is_equal("s:" + s.save_id)


func test_mvp_is_the_most_played_card_per_seat() -> void:
	var m := MatchEngine.new()
	m.played = [{13: 2, 18: 2, 35: 1}, {}]
	var mvp := Series.mvp_of(m)
	# A tie goes to the dearer card (Chaos Witch costs 3, Corrupted Narzyl 1).
	assert_int(int(mvp[0])).is_equal(13)
	assert_int(int(mvp[1])).is_equal(-1)


func test_a_finished_game_saves_its_mvp_in_the_history() -> void:
	var s := Series.new()
	s.setup({"seed": 7, "best_of": 3, "mode": "lan"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.game.played[0][35] = 3
	s.game.change_hp(1, -999, " (test)")
	if s.history.is_empty():
		s._on_game_over()
	assert_array(s.history[0]["mvp"]).is_equal([35, -1])
