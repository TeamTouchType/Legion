extends GdUnitTestSuite
## Owner, 9 Dec 2026, batch 4: "when you go to attack a unit and there is a type advantage, the changed relevant value
## should be a more obvious colour if it is changed, and the +6 that appears above it should be larger".


func _painter(stat: String, value: int, bonus: int) -> CardPainter:
	var pt := CardPainter.new(null)
	pt.view = {"atk": 8, "def": 8, "zone": "unit"}
	pt.pv_stat = stat
	pt.pv_value = value
	pt.pv_bonus = bonus
	return pt


func test_a_raised_preview_value_is_vivid_green_and_a_lowered_one_vivid_red() -> void:
	assert_object(GiltCardFace.stat_value(_painter("atk", 14, 6), true)[1]).is_equal(GiltCardFace.PREVIEW_UP)
	assert_object(GiltCardFace.stat_value(_painter("def", 4, -4), false)[1]).is_equal(GiltCardFace.PREVIEW_DOWN)
	# No type advantage: the plain preview colour.
	assert_object(GiltCardFace.stat_value(_painter("atk", 8, 0), true)[1]).is_equal(Color("ffe08a"))
