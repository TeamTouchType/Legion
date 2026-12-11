extends GdUnitTestSuite
## Local player statistics (Decks > Statistics): the store, the observer on the real series and
## rules engine (network host, campaign, network client), the facts list and the modal. G1 (owner,
## 7 Dec 2026): games against the bot are recorded nowhere and stored ones count in no figure.


func before_test() -> void:
	PlayerStats.clear()


func after_test() -> void:
	PlayerStats.clear()


func _series(mode: String) -> Series:
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 3})
	StatsObserver.attach(s, mode)
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	return s


func _fact(facts: Array, label: String) -> Dictionary:
	for f in facts:
		if f["label"] == label:
			return f
	return {}


func test_automated_runs_never_use_the_players_file() -> void:
	assert_str(PlayerStats.PATH).is_equal(PlayerStats.TEST_PATH)


func test_no_duels_means_no_facts() -> void:
	assert_array(PlayerStats.facts()).is_empty()


func test_host_duel_records_result_deck_and_damage() -> void:
	var s := _series("lan")
	s.game.change_hp(1, -7, " (test)")
	s.game.change_hp(1, -999, " (test)")
	s._on_game_over()
	var duels: Array = PlayerStats.load_data()["duels"]
	assert_int(duels.size()).is_equal(1)
	var d: Dictionary = duels[0]
	assert_str(String(d["mode"])).is_equal("lan")
	assert_bool(d["won"]).is_true()
	assert_int(int(d["best_hit"])).is_equal(999)
	assert_int(int(d["damage"])).is_equal(1006)
	var copies := 0
	for k in d["cards"]:
		copies += int(d["cards"][k])
	assert_int(copies).is_equal(s.decks[0].size())
	assert_str(String(d["deck"])).is_equal(String(s.deck_names[0]))


func test_damage_to_the_local_seat_is_not_counted_as_dealt() -> void:
	var s := _series("lan")
	s.game.change_hp(0, -5, " (test)")
	s.game.change_hp(0, -999, " (test)")
	s._on_game_over()
	var d: Dictionary = PlayerStats.load_data()["duels"][0]
	assert_bool(d["won"]).is_false()
	assert_int(int(d["damage"])).is_equal(0)


func test_a_hot_seat_series_is_never_recorded_and_its_stored_rows_count_in_no_figure() -> void:
	# Arrange: hot-seat (mode "local") was removed on 10 Dec 2026; an older build stored its rows
	var d := PlayerStats.empty()
	d["duels"] = [
		{"id": "00000000000000d1", "t": 100, "s": 1, "mode": "local", "won": null, "turns": 20, "ms": 60000, "best_hit": 70},
		{"id": "00000000000000a1", "t": 102, "s": 2, "mode": "steam", "won": true, "turns": 8, "ms": 300000, "best_hit": 6}]
	d["series"] = [{"id": "00000000000000d2", "t": 100, "s": 3, "mode": "local", "won": null, "score": [2, 1]}]
	PlayerStats.replace(d)
	PlayerStats.forget()
	# Act
	PlayerStats.record_duel({"mode": "local", "won": null, "turns": 9})
	PlayerStats.record_series("local", null, [2, 0])
	var data := PlayerStats.load_data()
	var facts := PlayerStats.facts()
	# Assert: the stored rows stay valid data (a cloud merge keeps them); nothing new was added; no figure counts them
	assert_int(data["duels"].size()).is_equal(2)
	assert_int(data["series"].size()).is_equal(1)
	assert_str(String(data["duels"][0]["mode"])).is_equal("local")
	assert_array(PlayerStats.counted(data["duels"])).has_size(1)
	assert_str(String(_fact(facts, "Duels played")["value"])).is_equal("1")
	assert_str(String(_fact(facts, "Duels played")["detail"])).is_equal("1 online")
	assert_str(String(_fact(facts, "Longest duel")["value"])).is_equal("8 turns")
	assert_bool(StatsObserver.recorded_mode("local")).is_false()


func test_series_result_is_recorded_once_from_the_local_seat() -> void:
	var s := _series("lan")
	for g in 2:
		s.game.change_hp(1, -999, " (test)")
		s._on_game_over()
		if s.stage != Series.STAGE_OVER:
			for p in 2:
				s.submit(p, {"t": "reward_finish"})
			s.submit(s.last_loser, {"t": "first_player", "who": 0})
			for q in 2:
				s.submit(q, {"t": "start_duel"})   # G05
	var series: Array = PlayerStats.load_data()["series"]
	assert_int(series.size()).is_equal(1)
	assert_bool(series[0]["won"]).is_true()
	assert_int(PlayerStats.load_data()["duels"].size()).is_equal(2)


func test_bot_look_ahead_copies_record_nothing() -> void:
	var s := _series("lan")
	var sim: MatchEngine = s.game.clone_for_sim()
	assert_object(sim.stats_observer).is_null()
	sim.change_hp(1, -999, " (sim)")
	assert_int(PlayerStats.load_data()["duels"].size()).is_equal(0)


# ---------------------------------------------------------------- G1: bot games

func test_a_bot_series_records_no_duel_series_or_draft_pick() -> void:
	# Arrange: a series against the bot, observed the way LocalHost does
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 1})
	# Card collection (owner, 10 Dec 2026): a bot game counts towards card mastery, so an observer watches it, but
	# it records no statistics.
	CardCollection.PATH = "user://test_player_stats_bot_mastery.json"
	CardCollection.reset_cache()
	StatsObserver.attach(s, "bot")
	assert_object(s.stats_observer).is_not_null()
	assert_bool(StatsObserver.current.record_stats).is_false()
	# Act: the game events a bot series would send, and a finished duel
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	assert_object(s.game).is_not_null()
	s.game.change_hp(1, -999, " (test)")
	CardCollection.grant(int(s.decks[0][0]))   # owner, 11 Dec 2026: only a card the player owns gains mastery
	s._on_game_over()
	assert_int(CardCollection.mastery(int(s.decks[0][0]))["wins"]).is_equal(1)   # the won game counts for mastery
	DirAccess.remove_absolute(CardCollection.PATH)
	CardCollection.PATH = CardCollection.TEST_PATH
	CardCollection.reset_cache()
	# Assert: no statistics recorded
	var data := PlayerStats.load_data()
	assert_array(data["duels"]).is_empty()
	assert_array(data["series"]).is_empty()
	assert_dict(PlayerStats.draft_picks(data)).is_empty()
	assert_array(PlayerStats.facts()).is_empty()


func test_a_bot_series_stops_the_recording_of_the_series_before_it() -> void:
	var lan := _series("lan")
	assert_object(lan.stats_observer).is_not_null()
	var bot := Series.new()
	bot.setup({"seed": 12, "best_of": 1})
	StatsObserver.attach(bot, "bot")
	assert_object(lan.stats_observer).is_null()


func test_record_functions_refuse_bot_results() -> void:
	PlayerStats.record_duel({"mode": "bot", "won": true, "turns": 6})
	PlayerStats.record_series("bot", true, [1, 0])
	PlayerStats.forget()
	assert_array(PlayerStats.load_data()["duels"]).is_empty()
	assert_array(PlayerStats.load_data()["series"]).is_empty()
	assert_bool(StatsObserver.recorded_mode("bot")).is_false()
	assert_bool(StatsObserver.recorded_mode("tutorial")).is_false()
	for m in ["lan", "steam", "campaign"]:
		assert_bool(StatsObserver.recorded_mode(m)).is_true()


func test_stored_bot_rows_are_kept_but_counted_in_no_figure() -> void:
	# Arrange: a record saved before G1 with bot rows, plus one online duel and series
	var d := PlayerStats.empty()
	d["duels"] = [
		{"id": "00000000000000b1", "t": 100, "s": 1, "mode": "bot", "won": true, "turns": 3, "ms": 900000, "best_hit": 90, "plays": {"61": 40}},
		{"id": "00000000000000b2", "t": 101, "s": 2, "mode": "bot", "won": false, "turns": 30},
		{"id": "00000000000000a1", "t": 102, "s": 3, "mode": "steam", "won": false, "turns": 8, "ms": 300000, "best_hit": 6, "plays": {"33": 2}}]
	d["series"] = [{"id": "00000000000000c1", "t": 100, "s": 4, "mode": "bot", "won": true, "score": [1, 0]},
		{"id": "00000000000000c2", "t": 103, "s": 5, "mode": "steam", "won": false, "score": [0, 1]}]
	PlayerStats.replace(d)
	PlayerStats.forget()
	# Act
	var data := PlayerStats.load_data()
	var f := PlayerStats.facts()
	# Assert: stored data is untouched
	assert_int(data["duels"].size()).is_equal(3)
	assert_int(data["series"].size()).is_equal(2)
	assert_str(String(data["duels"][0]["mode"])).is_equal("bot")
	# ... and every figure is the online duel's alone
	assert_str(String(_fact(f, "Duels played")["value"])).is_equal("1")
	assert_str(String(_fact(f, "Duels played")["detail"])).is_equal("1 online")
	assert_str(String(_fact(f, "Win rate")["value"])).is_equal("0%")
	assert_str(String(_fact(f, "Online record")["value"])).is_equal("0 - 1")
	assert_str(String(_fact(f, "Series won")["value"])).is_equal("0 of 1")
	assert_dict(_fact(f, "Fastest win")).is_empty()
	assert_str(String(_fact(f, "Longest duel")["value"])).is_equal("8 turns")
	assert_str(String(_fact(f, "Biggest single hit")["value"])).is_equal("6 damage")
	assert_str(String(_fact(f, "Most played card")["value"])).is_equal(PlayerStats._name("33"))
	assert_str(String(_fact(f, "Time in duels")["value"])).is_equal("5 min")
	for x in f:
		assert_bool(String(x["label"]).to_lower().contains("bot")).is_false()
		assert_bool(String(x["detail"]).contains("bot")).is_false()


func test_only_bot_rows_stored_means_no_facts() -> void:
	var d := PlayerStats.empty()
	d["duels"] = [{"id": "00000000000000b1", "t": 100, "s": 1, "mode": "bot", "won": true, "turns": 3}]
	PlayerStats.replace(d)
	assert_array(PlayerStats.facts()).is_empty()


func test_dialog_shows_no_bot_record() -> void:
	assert_bool(StatsDialog.RECORD_FACTS.has("Record vs bot")).is_false()


func test_tutorial_is_not_recorded() -> void:
	var s := Series.new()
	s.setup({"seed": 3, "best_of": 1})
	StatsObserver.attach(s, "tutorial")
	assert_object(s.stats_observer).is_null()


func test_network_client_records_each_duel_once_and_the_series() -> void:
	var tel := {"series": "s9", "game": "g1"}
	var base := {"you": 1, "tel_ids": tel, "deck_name": "Ashen Host", "deck": [{"id": 1}, {"id": 1}, {"id": 2}]}
	var v := base.duplicate(true)
	v.merge({"stage": "game", "history": []})
	StatsObserver.client_view(v, "steam")
	v = base.duplicate(true)
	v.merge({"stage": "rewards", "history": [{"game": 1, "winner": 1, "turns": 9}]})
	StatsObserver.client_view(v, "steam")
	StatsObserver.client_view(v, "steam")   # a repeated view adds nothing
	v = base.duplicate(true)
	v.merge({"stage": "over", "scores": [0, 2], "history": [{"game": 1, "winner": 1, "turns": 9}, {"game": 2, "winner": 1, "turns": 5}]})
	StatsObserver.client_view(v, "steam")
	StatsObserver.client_view(v, "steam")
	var data := PlayerStats.load_data()
	assert_int(data["duels"].size()).is_equal(2)
	assert_bool(data["duels"][1]["won"]).is_true()
	assert_str(String(data["duels"][0]["deck"])).is_equal("Ashen Host")
	assert_int(int(data["duels"][0]["cards"]["1"])).is_equal(2)
	assert_str(String(data["duels"][0]["mode"])).is_equal("steam")
	assert_int(data["series"].size()).is_equal(1)
	assert_bool(data["series"][0]["won"]).is_true()


func test_facts_summarise_record_streaks_cards_and_decks() -> void:
	var a := {"mode": "steam", "turns": 8, "ms": 600000, "deck": "Spirit, the Virtuous", "cards": {"33": 2, "61": 1}, "plays": {"33": 3}, "summons": 2, "spells": 1, "damage": 30, "best_hit": 12}
	for won in [true, true, false, true, true, true]:
		var d := a.duplicate(true)
		d["won"] = won
		PlayerStats.record_duel(d)
	var fast := a.duplicate(true)
	fast.merge({"won": true, "turns": 4, "plays": {"61": 9}, "best_hit": 20}, true)
	PlayerStats.record_duel(fast)
	PlayerStats.record_series("steam", true, [2, 1])
	PlayerStats.record_series("steam", false, [0, 2])
	PlayerStats.record_draft_pick(33)
	PlayerStats.record_draft_pick(33)
	PlayerStats.record_draft_done()
	PlayerStats.forget()   # the facts come from the saved file
	var f := PlayerStats.facts()
	assert_str(String(_fact(f, "Duels played")["value"])).is_equal("7")
	assert_str(String(_fact(f, "Duels played")["detail"])).is_equal("7 online")
	assert_str(String(_fact(f, "Win rate")["value"])).is_equal("86%")
	assert_str(String(_fact(f, "Online record")["value"])).is_equal("6 - 1")
	assert_str(String(_fact(f, "Series won")["value"])).is_equal("1 of 2")
	assert_str(String(_fact(f, "Best win streak")["value"])).is_equal("4")
	assert_str(String(_fact(f, "Best win streak")["detail"])).is_equal("current streak 4")
	assert_str(String(_fact(f, "Fastest win")["value"])).is_equal("4 turns")
	assert_str(String(_fact(f, "Longest duel")["value"])).is_equal("8 turns")
	assert_str(String(_fact(f, "Biggest single hit")["value"])).is_equal("20 damage")
	assert_str(String(_fact(f, "Most played card")["value"])).is_equal(PlayerStats._name("33"))
	assert_str(String(_fact(f, "Most played card")["detail"])).is_equal("played 18 times")
	assert_str(String(_fact(f, "Your best card")["detail"])).is_equal("won 6 of 7 duels it was in your deck")
	assert_str(String(_fact(f, "Favourite deck")["value"])).is_equal("Spirit, the Virtuous")
	assert_str(String(_fact(f, "Most drafted card")["detail"])).is_equal("picked 2 times in 1 drafts")
	assert_str(String(_fact(f, "Time in duels")["value"])).is_equal("1 h 10 min")


func test_shared_card_names_carry_their_type() -> void:
	var names := {}
	for c in CardDB.all():
		names[c["name"]] = int(names.get(c["name"], 0)) + 1
	for c in CardDB.all():
		if names[c["name"]] > 1:
			assert_str(PlayerStats._name(str(c["id"]))).is_equal("%s (%s)" % [c["name"], c["type"]])
			return


func test_store_keeps_only_the_newest_duels() -> void:
	for i in PlayerStats.MAX_DUELS + 3:
		PlayerStats.record_duel({"mode": "lan", "won": true, "turns": i})
	var duels: Array = PlayerStats.load_data()["duels"]
	assert_int(duels.size()).is_equal(PlayerStats.MAX_DUELS)
	assert_int(int(duels[0]["turns"])).is_equal(3)


func test_dialog_lists_every_fact_and_closes_on_escape() -> void:
	PlayerStats.record_duel({"mode": "lan", "won": true, "turns": 6, "ms": 120000})
	var root := Control.new()
	add_child(root)
	var d := StatsDialog.open(root)
	# WP-9 (#95): the values count up on open; read them once the count has landed.
	await await_millis(int((UIStyle.motion("count") + UIStyle.motion("stagger") * 12.0 + 0.2) * 1000.0))
	var texts := []
	for l in d.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	for f in PlayerStats.facts():
		assert_bool(texts.has(f["label"])).is_true()
		assert_bool(texts.has(f["value"])).is_true()
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	d._input(ev)
	await get_tree().process_frame
	assert_bool(is_instance_valid(d)).is_false()
	root.queue_free()


func test_empty_dialog_shows_only_no_duels_yet() -> void:
	# Owner, 9 Dec 2026, batch 4 (show, don't tell): the trophy and "No duels yet", no explaining sentence.
	var root := Control.new()
	add_child(root)
	var d := StatsDialog.open(root)
	await get_tree().process_frame
	var texts := d.leaf.body.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	assert_array(texts).is_equal(["No duels yet"])
	root.queue_free()


# ---------------------------------------------------------------- campaign games (owner, 10 Dec 2026)

func test_a_campaign_game_records_a_won_duel_for_the_player_seat() -> void:
	# Arrange: a campaign room (one game, the player in seat 0 against the bot), observed as LocalHost does
	var s := _series("campaign")
	# Act: the player wins the room
	s.game.change_hp(1, -999, " (test)")
	s._on_game_over()
	# Assert: one duel, mode campaign, counted as the player's win (a result, not a null)
	var duels: Array = PlayerStats.load_data()["duels"]
	assert_int(duels.size()).is_equal(1)
	assert_str(String(duels[0]["mode"])).is_equal("campaign")
	assert_bool(duels[0]["won"]).is_true()
	assert_int(int(duels[0]["damage"])).is_equal(999)


func test_a_campaign_room_adds_no_series_row() -> void:
	# Arrange: a one-game campaign room
	var s := Series.new()
	s.setup({"seed": 11, "best_of": 1, "mode": "campaign"})
	StatsObserver.attach(s, "campaign")
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	# Act: the room is won, which also ends its one-game series
	s.game.change_hp(1, -999, " (test)")
	s._on_game_over()
	s.stats_observer.on_series_event(s, "series_over", {})
	# Assert: the duel counts, the room is not a series
	var data := PlayerStats.load_data()
	assert_int(data["duels"].size()).is_equal(1)
	assert_array(data["series"]).is_empty()


func test_campaign_duels_show_in_the_statistics_but_bot_practice_does_not() -> void:
	# Arrange: one campaign win, one campaign loss and a bot practice win
	PlayerStats.record_duel({"mode": "campaign", "won": true, "turns": 6})
	PlayerStats.record_duel({"mode": "campaign", "won": false, "turns": 8})
	PlayerStats.record_duel({"mode": "bot", "won": true, "turns": 5})
	# Act
	var facts := PlayerStats.facts()
	# Assert
	assert_str(String(_fact(facts, "Duels played")["value"])).is_equal("2")
	assert_str(String(_fact(facts, "Duels played")["detail"])).is_equal("2 campaign")
	assert_str(String(_fact(facts, "Campaign record")["value"])).is_equal("1 - 1")
	assert_bool(StatsObserver.recorded_mode("campaign")).is_true()
	assert_bool(StatsObserver.recorded_mode("bot")).is_false()
