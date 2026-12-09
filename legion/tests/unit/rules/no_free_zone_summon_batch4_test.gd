extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "if there is no zone for a summon, even an extra deck summon we should show that
## somewhere instead of silently failing". With every unit zone taken, a Hand summon and a Spirit summon are refused
## with MatchEngine.NO_FREE_UNIT_ZONE (the Spirit used to start and stop with nowhere to go), and the card's action
## row offers one disabled "No free zone" button.

const SPIRIT := 171   # Flying Sandworm


func _full_board() -> Array:
	var m := TB.make()
	TB.to_turn2(m)
	var p := m.active
	for s in 6:
		TB.unit(m, p, 1, s, "atk")
	return [m, p]


func test_a_hand_summon_with_no_free_zone_says_so() -> void:
	var r := _full_board()
	var m: MatchEngine = r[0]
	var p: int = r[1]
	var u := TB.card(m, p, 1, "hand")
	m.players[p]["ap"] = 0          # the zone is named even when the AP is short too
	assert_str(m.validate(p, {"t": "summon", "uid": u, "stance": "atk"})).is_equal(MatchEngine.NO_FREE_UNIT_ZONE)


func test_a_spirit_summon_with_no_free_zone_is_refused_up_front() -> void:
	var r := _full_board()
	var m: MatchEngine = r[0]
	var p: int = r[1]
	var u := TB.card(m, p, SPIRIT, "extra")
	assert_str(m.validate(p, {"t": "spirit", "uid": u, "stance": "atk"})).is_equal(MatchEngine.NO_FREE_UNIT_ZONE)


func test_the_hand_card_offers_one_disabled_no_free_zone_button() -> void:
	var r := _full_board()
	var m: MatchEngine = r[0]
	var p: int = r[1]
	var u := TB.card(m, p, 1, "hand")
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.mv = MatchView.build(m, p)
	gs.view = {"stage": "game", "match": gs.mv}
	gs.action_row = GameActionRow.new(gs)
	var acts := gs.action_row.actions_for_card(u)
	var summons := acts.filter(func(a): return String(a["t"]) in GameActionRow.SUMMON_KINDS)
	assert_int(summons.size()).is_equal(1)
	assert_bool(bool(summons[0]["ok"])).is_false()
	assert_str(String(summons[0]["label"])).is_equal(GameActionRow.NO_ZONE_LABEL)
	# A free zone brings the two summon buttons back.
	m.players[p]["units"][5] = -1
	gs.mv = MatchView.build(m, p)
	gs.view = {"stage": "game", "match": gs.mv}
	var back := gs.action_row.actions_for_card(u).filter(func(a): return String(a["t"]) in GameActionRow.SUMMON_KINDS)
	assert_int(back.size()).is_equal(2)
	assert_bool(back.all(func(a): return bool(a["ok"]))).is_true()
