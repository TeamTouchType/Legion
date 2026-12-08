extends GdUnitTestSuite
## Owner, 8 Dec 2026: "opponents nimble should be animated and have a sound effect". A unit moving zone (Nimble,
## or an effect's move) adds a public "move" presentation event from its old zone to its new one; the field
## slides the card across and the mover's opponent hears it (the mover hears their own zone pick).


func _fx_of(m: MatchEngine, kind: String) -> Array:
	var out := []
	for row in m.log_entries:
		for f in row["fx"]:
			if String(f.get("k", "")) == kind:
				out.append(f)
	return out


func test_a_nimble_move_adds_a_move_event_from_the_old_zone_to_the_new() -> void:
	# Arrange: Krakeshin (70) arrives with 3 Nimble in the front row, column 1
	var m := TB.make()
	var k := TB.summon(m, 0, 70, 0)
	# Act
	m.submit(0, {"t": "move", "uid": k})
	TB.choose(m, ["Front row, column 2"])
	# Assert
	var mv := _fx_of(m, "move")
	assert_int(mv.size()).is_equal(1)
	assert_object(mv[0]["from"]).is_equal({"p": 0, "zone": "unit", "slot": 0})
	assert_object(mv[0]["at"]).is_equal({"p": 0, "zone": "unit", "slot": int(m.cards[k]["slot"])})
	assert_int(int(m.cards[k]["slot"])).is_not_equal(0)


func test_a_move_sounds_for_the_opponent_only() -> void:
	# Arrange
	var e := {"k": "move", "from": {"p": 0, "zone": "unit", "slot": 0}, "at": {"p": 0, "zone": "unit", "slot": 1}}
	# Act / Assert: seat 1 watches seat 0's unit move; seat 0 already heard its own zone pick
	assert_str(Sfx.for_fx(e, 1)).is_equal(Sfx.MOVE_SFX)
	assert_str(Sfx.for_fx(e, 0)).is_equal("")
