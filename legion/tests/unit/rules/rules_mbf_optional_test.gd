extends GdUnitTestSuite
## D13 (owner feedback 2026-12-07c, design/ui-feedback-2026-12-07c.md): Man's Best Friend (73) "If your Warrior Unit
## in this Column would be Destroyed: you can Exhaust this Unit to apply 1 Eternal to that Unit" is optional. Its
## controller is asked Yes/No before the Warrior is destroyed (EffectEngine.ask_guards); the bot says Yes when the
## Eternal can save the Warrior.

const MBF := 73                    # Man's Best Friend, Beast 4/0
const WARRIOR := 3                 # Basic Warrior (Water) 8/8
const BEAST := 4                   # Basic Beast


## Destroys `uids` by one effect of player `by` (an effect frame with a destroy op, as a Spell's).
func _destroy_by_effect(m: MatchEngine, uids: Array, by: int = 1) -> void:
	var f := m.make_frame(-1, by, [{"op": "destroy", "target": "$v"}], "test effect")
	f["vars"]["v"] = uids
	m.push_frame(f)
	m.run()


func _answer(m: MatchEngine, label: String) -> void:
	assert_str(TB.choose(m, [label])).is_empty()


## Player 0's Warrior (front, column 1) with Man's Best Friend behind it (same column).
func _guarded(m: MatchEngine) -> Array:
	var war := TB.unit(m, 0, WARRIOR, 0)
	var dog := TB.unit(m, 0, MBF, 3)
	return [war, dog]


# ---------------------------------------------------------------- the prompt

# @cards 73
func test_effect_destroying_a_guarded_warrior_asks_its_controller() -> void:
	# Arrange
	var m := TB.make()
	var g := _guarded(m)
	# Act
	_destroy_by_effect(m, [g[0]], 1)
	# Assert: a Yes/No prompt from Man's Best Friend, to the Warrior's controller, before anything happened
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_int(int(m.pending["player"])).is_equal(0)
	assert_int(int(m.pending["source"])).is_equal(g[1])
	assert_int(int(m.pending["guard"])).is_equal(g[1])
	assert_int(int(m.pending["victim"])).is_equal(g[0])
	assert_array(m.pending["options"].map(func(o): return String(o["label"]))).is_equal(["Yes", "No"])
	assert_bool(m.on_field(g[0]) and m.on_field(g[1])).is_true()


# @cards 73
func test_yes_exhausts_mans_best_friend_and_saves_the_warrior() -> void:
	# Arrange
	var m := TB.make()
	var g := _guarded(m)
	_destroy_by_effect(m, [g[0]], 1)
	# Act
	_answer(m, "Yes")
	# Assert: the Eternal it applied was used up saving the Warrior
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[g[0]]["zone"])).is_equal("unit")
	assert_int(m.status_count(g[0], "eternal")).is_equal(0)
	assert_str(String(m.cards[g[1]]["zone"])).is_equal("exhaust")
	assert_int(TB.log_index(m, "Man's Best Friend is exhausted")).is_greater(-1)


# @cards 73
func test_no_destroys_the_warrior_and_mans_best_friend_stays() -> void:
	# Arrange
	var m := TB.make()
	var g := _guarded(m)
	_destroy_by_effect(m, [g[0]], 1)
	# Act
	_answer(m, "No")
	# Assert
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[g[0]]["zone"])).is_equal("spent")
	assert_str(String(m.cards[g[1]]["zone"])).is_equal("unit")
	assert_int(TB.log_index(m, "Man's Best Friend is exhausted")).is_equal(-1)


# @cards 73
func test_battle_destroying_a_guarded_warrior_asks_the_defender() -> void:
	# Arrange: player 1 attacks player 0's guarded Warrior with a stronger unit
	var m := TB.make()
	TB.p1_battle(m)
	var g := _guarded(m)
	var a := TB.unit(m, 1, TB.WATER, 0, "atk", 30)
	# Act
	assert_str(TB.attack(m, a, g[0])).is_empty()
	# Assert: asked before the battle is logged; the Warrior is still there
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	assert_int(int(m.pending["player"])).is_equal(0)
	assert_int(int(m.pending["guard"])).is_equal(g[1])
	assert_int(TB.log_index(m, "Battle:")).is_equal(-1)
	assert_bool(m.on_field(g[0])).is_true()


# @cards 73
func test_battle_yes_saves_the_warrior_once_and_logs_the_battle_once() -> void:
	# Arrange
	var m := TB.make()
	TB.p1_battle(m)
	var g := _guarded(m)
	var a := TB.unit(m, 1, TB.WATER, 0, "atk", 30)
	var hp: int = m.players[0]["hp"]
	TB.attack(m, a, g[0])
	# Act
	_answer(m, "Yes")
	# Assert: saved, the dog Exhausted, the Damage dealt once
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[g[0]]["zone"])).is_equal("unit")
	assert_str(String(m.cards[g[1]]["zone"])).is_equal("exhaust")
	assert_int(int(m.players[0]["hp"])).is_equal(hp - (30 - 8))
	assert_int(TB.log_text(m).count("Battle:")).is_equal(1)


# @cards 73
func test_battle_no_destroys_the_warrior() -> void:
	# Arrange
	var m := TB.make()
	TB.p1_battle(m)
	var g := _guarded(m)
	var a := TB.unit(m, 1, TB.WATER, 0, "atk", 30)
	TB.attack(m, a, g[0])
	# Act
	_answer(m, "No")
	# Assert
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[g[0]]["zone"])).is_equal("spent")
	assert_str(String(m.cards[g[1]]["zone"])).is_equal("unit")


# ---------------------------------------------------------------- when it is not offered

# @cards 73
func test_no_prompt_for_a_non_warrior_or_another_column() -> void:
	# Arrange: a Beast in the dog's column, a Warrior in another column
	var m := TB.make()
	var dog := TB.unit(m, 0, MBF, 3)
	var beast := TB.unit(m, 0, BEAST, 0)
	var far := TB.unit(m, 0, WARRIOR, 1)
	# Act
	_destroy_by_effect(m, [beast, far], 1)
	# Assert
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[beast]["zone"])).is_equal("spent")
	assert_str(String(m.cards[far]["zone"])).is_equal("spent")
	assert_str(String(m.cards[dog]["zone"])).is_equal("unit")


# @cards 73
func test_an_exhausted_mans_best_friend_cannot_offer_again() -> void:
	# Arrange: the dog already saved the Warrior once
	var m := TB.make()
	var g := _guarded(m)
	_destroy_by_effect(m, [g[0]], 1)
	_answer(m, "Yes")
	# Act
	_destroy_by_effect(m, [g[0]], 1)
	# Assert
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[g[0]]["zone"])).is_equal("spent")


# @cards 73
func test_one_effect_destroying_two_guarded_warriors_asks_for_each() -> void:
	# Arrange: two Warriors, each with its own Man's Best Friend (columns 1 and 2)
	var m := TB.make()
	var g1 := _guarded(m)
	var war2 := TB.unit(m, 0, WARRIOR, 1)
	var dog2 := TB.unit(m, 0, MBF, 4)
	_destroy_by_effect(m, [g1[0], war2], 1)
	# Act: No for the first, Yes for the second
	assert_int(int(m.pending["victim"])).is_equal(g1[0])
	_answer(m, "No")
	assert_int(int(m.pending["victim"])).is_equal(war2)
	_answer(m, "Yes")
	# Assert
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[g1[0]]["zone"])).is_equal("spent")
	assert_str(String(m.cards[g1[1]]["zone"])).is_equal("unit")
	assert_str(String(m.cards[war2]["zone"])).is_equal("unit")
	assert_str(String(m.cards[dog2]["zone"])).is_equal("exhaust")


# @cards 73
func test_yes_saves_the_warrior_when_the_same_effect_also_destroys_the_dog() -> void:
	# Arrange: the dog in front, listed first: both would be destroyed at the same time
	var m := TB.make()
	var dog := TB.unit(m, 0, MBF, 0)
	var war := TB.unit(m, 0, WARRIOR, 3)
	_destroy_by_effect(m, [dog, war], 1)
	# Act
	_answer(m, "Yes")
	# Assert: the Warrior is saved; the dog was Exhausted (not destroyed)
	assert_bool(m.pending.is_empty()).is_true()
	assert_str(String(m.cards[war]["zone"])).is_equal("unit")
	assert_str(String(m.cards[dog]["zone"])).is_equal("exhaust")


# ---------------------------------------------------------------- the bot

# @cards 73
func test_bot_uses_mans_best_friend() -> void:
	# Arrange: the bot (seat 0) is asked while its Warrior is attacked
	var m := TB.make()
	TB.p1_battle(m)
	var g := _guarded(m)
	var a := TB.unit(m, 1, TB.WATER, 0, "atk", 30)
	TB.attack(m, a, g[0])
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	# Act
	var cmd := BotBrain.new(0, 3).decide(m)
	# Assert
	assert_str(String(cmd.get("t", ""))).is_equal("choose")
	assert_str(String(m.pending["options"][cmd["indices"][0]]["label"])).is_equal("Yes")
	assert_str(m.submit(0, cmd)).is_empty()
	assert_str(String(m.cards[g[0]]["zone"])).is_equal("unit")


# @cards 73
func test_bot_declines_when_its_warrior_cannot_receive_the_eternal() -> void:
	# Arrange: Curse blocks the Eternal, so Exhausting the dog would save nothing
	var m := TB.make()
	TB.p1_battle(m)
	var g := _guarded(m)
	m.apply_status(g[0], "curse", 1)
	var a := TB.unit(m, 1, TB.WATER, 0, "atk", 30)
	TB.attack(m, a, g[0])
	assert_str(TB.pend_kind(m)).is_equal("confirm")
	# Act
	var cmd := BotBrain.new(0, 3).decide(m)
	# Assert
	assert_str(String(m.pending["options"][cmd["indices"][0]]["label"])).is_equal("No")
