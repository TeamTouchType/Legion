extends GdUnitTestSuite
## Owner (7 Dec 2026): the field zones' lines carry a slight colour: the Power zones blue, the Trap / Spell zones red.


func test_trap_zones_are_red_and_power_zones_blue() -> void:
	var trap := CardLayouts.zone_rim("trap")
	var power := CardLayouts.zone_rim("power")
	assert_float(trap.r).is_greater(trap.b + 0.3)
	assert_float(power.b).is_greater(power.r + 0.3)
	# Their hues are the categories' own.
	assert_float(absf(trap.h - Gilt.category_color("trap").h)).is_less(0.02)
	assert_float(absf(power.h - Gilt.category_color("power").h)).is_less(0.02)


func test_zone_lines_stay_slight() -> void:
	for role in ["unit", "trap", "power"]:
		assert_float(CardLayouts.zone_rim(role).a).is_between(0.2, 0.5)
	# The unit zones keep the gold line.
	assert_float(absf(CardLayouts.zone_rim("unit").h - Gilt.GOLD.h)).is_less(0.02)

