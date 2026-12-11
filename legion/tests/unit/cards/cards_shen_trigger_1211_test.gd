extends GdUnitTestSuite
## Owner, 11 Dec 2026 (#12): "Shen the world dragon makes the little bounce and sound like his defense position effect
## procs even when he's in attack mode". Shen's (21) "If this Unit is in Defence Stance: Units your opponent Summons
## lose -8 ATK" only triggers (the trigger fx: the card's bounce and its cue, and the "Trigger:" log line) while Shen
## is in Defence Stance; in Attack Stance an opposing summon sets nothing off.

const SHEN := 21
const BATTLE_KOMODO := 35          # 12/6, cost 1, no On Summon


func _answer_all(m: MatchEngine, n: int = 12) -> void:
	for i in n:
		if m.pending.is_empty():
			return
		m.submit(m.pending["player"], {"t": "choose", "id": m.pending["id"], "indices": [0]})


## The "trigger" fx (the bounce and cue at a card) logged since entry `from`, at Shen's position.
func _trigger_fx_at(m: MatchEngine, uid: int, from: int) -> int:
	var at: Dictionary = m.fx_pos(uid)
	var n := 0
	for i in range(from, m.log_entries.size()):
		for fx in m.log_entries[i]["fx"]:
			if String(fx.get("k", "")) == "trigger" and fx.get("at", {}) == at:
				n += 1
	return n


func _trigger_lines(m: MatchEngine, from: int) -> Array:
	var out := []
	for i in range(from, m.log_entries.size()):
		var t := String(m.log_entries[i]["pub"])
		if t.begins_with("Trigger: Shen"):
			out.append(t)
	return out


# @cards 21
func test_shen_in_attack_stance_does_not_trigger_on_an_opposing_summon() -> void:
	# Arrange
	var m := CF.p1_main()
	var shen := TB.unit(m, 0, SHEN, 0, "atk")
	var from := m.log_entries.size()
	# Act
	var k := TB.summon(m, 1, BATTLE_KOMODO, 0)
	_answer_all(m)
	# Assert: no bounce / cue, no log line, and the summoned unit keeps its ATK.
	assert_int(_trigger_fx_at(m, shen, from)).is_equal(0)
	assert_array(_trigger_lines(m, from)).is_empty()
	assert_int(m.atk_of(k)).is_equal(12)


# @cards 21
func test_shen_in_defence_stance_triggers_and_weakens_the_summon() -> void:
	# Arrange
	var m := CF.p1_main()
	var shen := TB.unit(m, 0, SHEN, 0, "def")
	var from := m.log_entries.size()
	# Act
	var k := TB.summon(m, 1, BATTLE_KOMODO, 0)
	_answer_all(m)
	# Assert: the trigger plays at Shen once and the summon loses 8 ATK.
	assert_int(_trigger_fx_at(m, shen, from)).is_equal(1)
	assert_int(_trigger_lines(m, from).size()).is_equal(1)
	assert_int(m.atk_of(k)).is_equal(12 - 8)


# @cards 21
func test_shen_switched_to_defence_starts_triggering() -> void:
	# Arrange: Shen in Attack, then turned to Defence.
	var m := CF.p1_main()
	var shen := TB.unit(m, 0, SHEN, 0, "atk")
	m.cards[shen]["stance"] = "def"
	var from := m.log_entries.size()
	# Act
	var k := TB.summon(m, 1, BATTLE_KOMODO, 0)
	_answer_all(m)
	# Assert
	assert_int(_trigger_fx_at(m, shen, from)).is_equal(1)
	assert_int(m.atk_of(k)).is_equal(12 - 8)
