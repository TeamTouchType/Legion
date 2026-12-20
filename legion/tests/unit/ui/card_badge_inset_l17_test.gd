extends GdUnitTestSuite
## L17 (owner feedback 2026-11-05): "atk/def indicators on the card on the field are slightly too large,
## they just overlap the border of the card, they should just fit within the bounds of the card border
## ... same for the cost/type circles, nudge them inset slightly to avoid the card edge".
##
## Every jewel set into a card face (cost gem, Type ring, ATK and DEF badges) sits inside the card's gilt border, on the
## full face and on the field token with its larger badges.


func _jewels(k: float) -> Dictionary:
	return {"gem": GiltCardFace.gem_rect_m(k), "ring": GiltCardFace.ring_rect_m(k), "atk": GiltCardFace.atk_rect_m(k),
		"def": GiltCardFace.def_rect_m(k)}


func test_jewels_fit_inside_the_border_on_both_faces() -> void:
	for k in [1.0, GiltCardFace.COMPACT_K]:
		var all := _jewels(k)
		for n in all:
			assert_bool(GiltCardFace.BORDER.encloses(all[n])).override_failure_message("%s at %.2f crosses the border" % [n, k]).is_true()


func test_jewels_never_touch_each_other() -> void:
	for k in [1.0, GiltCardFace.COMPACT_K]:
		var all := _jewels(k)
		for a in all:
			for b in all:
				if a != b:
					assert_bool((all[a] as Rect2).intersects(all[b])).override_failure_message("%s over %s at %.2f" % [a, b, k]).is_false()
