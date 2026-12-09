extends GdUnitTestSuite
## Bot memory (owner, 8 Dec 2026): the match records which of each seat's cards the other seat has seen,
## as a player at the table would remember them, and a series keeps that memory from game to game.


func test_a_summoned_unit_is_seen_by_the_opponent_only() -> void:
	var m := TB.make()
	var u := TB.summon(m, 0, TB.FIRE, 1)
	assert_int(int(m.seen[1].get(u, -1))).is_equal(TB.FIRE)
	assert_bool(m.seen_ever[1].has(u)).is_true()
	assert_bool(m.seen[0].has(u)).is_false()


func test_a_card_in_hand_is_not_seen() -> void:
	var m := TB.make()
	var h := TB.card(m, 0, TB.EARTH, "hand")
	m.note_seen()
	assert_bool(m.seen[1].has(h)).is_false()
	assert_bool(m.seen_ever[1].has(h)).is_false()


func test_a_seen_card_shuffled_into_the_draw_loses_its_place_but_stays_remembered() -> void:
	var m := TB.make()
	var u := TB.summon(m, 0, TB.FIRE, 1)
	m.move_to_pile(u, "draw")
	m.note_seen()
	assert_bool(m.seen[1].has(u)).is_false()
	assert_int(int(m.seen_ever[1].get(u, -1))).is_equal(TB.FIRE)


func test_a_look_ahead_copy_keeps_the_memory_but_never_adds_to_it() -> void:
	var m := TB.make()
	var u := TB.summon(m, 0, TB.FIRE, 1)
	var c := m.clone_for_sim()
	assert_bool(c.seen[1].has(u)).is_true()
	assert_bool(c.track_seen).is_false()
	var u2 := TB.unit(c, 0, TB.EARTH, 2)
	c.note_seen()
	assert_bool(c.seen[1].has(u2)).is_false()
	assert_bool(m.seen[1].has(u2)).is_false()


func test_series_memory_keeps_the_most_copies_seen_in_one_game() -> void:
	var known := {TB.FIRE: 2, TB.EARTH: 1}
	var ever := {10: TB.FIRE, 11: TB.EARTH, 12: TB.EARTH, 13: TB.PHYSICAL}
	var out := Series.merged_seen(known, ever)
	assert_int(int(out[TB.FIRE])).is_equal(2)
	assert_int(int(out[TB.EARTH])).is_equal(2)
	assert_int(int(out[TB.PHYSICAL])).is_equal(1)


func test_series_memory_survives_save_and_load() -> void:
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 3, "deck_mode": "starter", "names": ["A", "B"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	s.seen_cards[1] = {TB.FIRE: 3}
	var back := Series.from_save(JSON.parse_string(JSON.stringify(s.to_save())))
	assert_int(int(back.seen_cards[1].get(TB.FIRE, 0))).is_equal(3)
	assert_dict(back.seen_cards[0]).is_empty()


func test_series_remembers_the_cards_seen_in_a_finished_game() -> void:
	var s := Series.new()
	s.setup({"seed": 5, "best_of": 3, "deck_mode": "starter", "names": ["A", "B"]})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	TB.unit(s.game, 0, TB.FIRE, 1)
	s.game.note_seen()
	s.submit(0, {"t": "concede"})
	assert_int(int(s.seen_cards[1].get(TB.FIRE, 0))).is_greater_equal(1)
