extends GdUnitTestSuite
## Mirror of Metamorphosis (212): with two of them on the Field the Race declared last holds, in the match and in the
## copies the bot looks ahead on (MatchEngine.clone_for_sim).

const MIRROR := 212
const MAGE := 1


func _declare(m: MatchEngine, power: int, race: String) -> void:
	assert_str(TB.ability(m, power)).is_equal("")
	assert_str(TB.choose(m, [race])).is_equal("")
	assert_bool(m.pending.is_empty()).is_true()


# @cards 212
func test_c212_the_last_of_two_declarations_holds() -> void:
	# Arrange
	var m := TB.make()
	var unit := TB.unit(m, 0, MAGE, 0)
	var first := TB.power(m, 0, MIRROR, 0)
	var second := TB.power(m, 0, MIRROR, 1)
	# Act / Assert: whichever of the two it comes from
	_declare(m, second, "Beast")
	_declare(m, first, "Dragon")
	assert_str(m.unit_race(unit)).is_equal("Dragon")


# @cards 212
func test_c212_a_declaration_in_a_look_ahead_copy_replaces_the_live_one() -> void:
	# Arrange: a declaration made in the live match
	var m := TB.make()
	var unit := TB.unit(m, 0, MAGE, 0)
	var first := TB.power(m, 0, MIRROR, 0)
	var second := TB.power(m, 0, MIRROR, 1)
	_declare(m, first, "Dragon")
	# Act: the other Mirror declares on the copy, which starts with an empty log
	var copy := m.clone_for_sim()
	_declare(copy, second, "Beast")
	# Assert
	assert_str(copy.unit_race(unit)).is_equal("Beast")
	assert_str(m.unit_race(unit)).is_equal("Dragon")
