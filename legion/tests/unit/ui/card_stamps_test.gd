extends GdUnitTestSuite
## Card upgrade stamps (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): wax seals along
## the left edge of the card art under the cost gem (owner, 24 Nov: to the side, smaller); each
## names its upgrade and effect on hover; a used one is greyed; Innate is never offered to an Extra Deck
## card. The owner's PNG art is used when present.


func before_test() -> void:
	CardStamps.reset_cache()


func _unit_id() -> int:
	for d in CardDB.all():
		if String(d["category"]) == "unit" and Series.is_offerable(int(d["id"])):
			return int(d["id"])
	return -1


func _view(ups: Array) -> Dictionary:
	var v := MatchView.summary_view(Series.card_summary(_unit_id()))
	v["upgrades"] = ups
	return v


func test_upgrade_data_is_read_from_the_json() -> void:
	assert_array(CardStamps.keys()).is_equal(["innate", "economy", "vitality", "empower"])
	assert_str(CardStamps.name_of("economy")).is_equal("Economy")
	assert_str(CardStamps.text_of("vitality")).contains("Heal 10 HP")


func test_entries_read_match_and_deck_shapes_in_data_order() -> void:
	var from_match := CardStamps.entries({"upgrades": [{"key": "empower", "used": true}, {"key": "innate", "used": false}]})
	assert_array(from_match).is_equal([{"key": "innate", "used": false}, {"key": "empower", "used": true}])
	var from_deck := CardStamps.entries({"upgrades": ["vitality", "economy"]})
	assert_array(from_deck).is_equal([{"key": "economy", "used": false}, {"key": "vitality", "used": false}])
	assert_array(CardStamps.entries({})).is_empty()


func test_innate_is_never_for_an_extra_deck_card() -> void:
	assert_bool("innate" in CardStamps.allowed_for("fusion")).is_false()
	assert_bool("innate" in CardStamps.allowed_for("unit")).is_true()
	assert_bool(CardStamps.can_upgrade("fusion", ["economy", "vitality", "empower"])).is_false()
	assert_bool(CardStamps.can_upgrade("unit", ["economy", "vitality", "empower"])).is_true()


func test_column_sits_on_the_left_edge_under_the_gem_clear_of_the_atk_badge() -> void:
	# Owner (24 Nov): to the side, not over the middle of the art.
	for g in [CardLayouts.TALL, CardLayouts.FIELD]:
		for kind in ["ap", "arcane", "spirit"]:
			for n in [1, 2, 3, 4]:
				var r := CardStamps.R_TALL if float(g["w"]) > 100.0 else CardStamps.R_FIELD
				var lay := CardStamps.column_layout(g, kind, n, r)
				var rr: float = lay["r"]
				var cs: Array = lay["centres"]
				var gem_bottom := CardLayouts.gem_center(g, kind).y + float(g["gem_r"]) * CardFaceParts.gem_reach(kind)
				assert_float((cs[0] as Vector2).y - rr).is_greater_equal(gem_bottom)
				assert_float((cs[n - 1] as Vector2).y + rr).is_less_equal(CardStamps.column_bottom(g) + 0.01)
				for c in cs:
					assert_float((c as Vector2).x).is_equal_approx(rr + CardStamps.EDGE_IN, 0.001)
					# Left of the art's centre: the middle of the artwork stays clear.
					assert_float((c as Vector2).x + rr).is_less(float(g["w"]) * 0.35)


func test_a_single_seal_is_about_two_thirds_of_the_first_size() -> void:
	# Owner (24 Nov, second look): smaller than the first 32 px seal on a hand card.
	var lay := CardStamps.column_layout(CardLayouts.TALL, "ap", 1, CardStamps.R_TALL)
	assert_float(float(lay["r"]) * 2.0).is_between(19.0, 23.0)
	# Several overlap but each still shows most of itself.
	var four := CardStamps.column_layout(CardLayouts.TALL, "ap", 4, CardStamps.R_TALL)
	var step: float = (four["centres"][1] as Vector2).y - (four["centres"][0] as Vector2).y
	assert_float(step).is_greater_equal(float(four["r"]) * CardStamps.MIN_STEP_K - 0.01)


func test_each_stamp_on_a_card_names_its_upgrade_and_effect() -> void:
	var cw: CardWidget = auto_free(CardWidget.new().setup(_view([{"key": "economy", "used": false}, {"key": "empower", "used": true}]), "hand"))
	add_child(cw)
	await await_idle_frame()
	var hits := cw.status_hits().filter(func(h): return h.has("stamp"))
	assert_int(hits.size()).is_equal(2)
	var by_key := {}
	for h in hits:
		by_key[String(h["stamp"])] = h
	assert_str(String(by_key["economy"]["label"])).is_equal("Economy")
	assert_str(String(by_key["economy"]["detail"])).is_equal(CardStamps.text_of("economy"))
	assert_str(String(by_key["empower"]["label"])).is_equal("Empower")
	# The lower seal lies on top, so it answers the pointer first where they overlap.
	assert_str(String(hits[0]["stamp"])).is_equal("empower")


func test_a_card_without_upgrades_has_no_stamps() -> void:
	var cw: CardWidget = auto_free(CardWidget.new().setup(_view([]), "board"))
	add_child(cw)
	await await_idle_frame()
	assert_array(cw.status_hits().filter(func(h): return h.has("stamp"))).is_empty()


func test_a_used_stamp_is_grey_and_dimmed() -> void:
	var c := CardStamps.used_col(Color("c42828"), true)
	assert_float(c.s).is_less(0.01)
	assert_float(c.a).is_equal_approx(CardStamps.USED_ALPHA, 0.001)
	assert_bool(CardStamps.used_col(Color("c42828"), false).is_equal_approx(Color("c42828"))).is_true()


func test_the_owners_art_is_used_when_present() -> void:
	for k in CardStamps.keys():
		if FileAccess.file_exists(CardStamps.ART_DIR + "stamp_%s.png" % k):
			assert_object(CardStamps.texture(k)).override_failure_message(k).is_not_null()
			assert_object(CardStamps.texture_used(k)).override_failure_message(k).is_not_null()
	assert_object(CardStamps.texture("no_such_upgrade")).is_null()


func test_art_rect_puts_the_seal_centre_on_the_point() -> void:
	var r := CardStamps.art_rect(Vector2(100, 100), 20.0)
	assert_float(r.size.x).is_equal_approx(40.0 / CardStamps.ART_SEAL_K, 0.01)
	assert_float(r.position.y + r.size.y * CardStamps.ART_CENTRE_Y).is_equal_approx(100.0, 0.01)
	assert_float(r.get_center().x).is_equal_approx(100.0, 0.01)
