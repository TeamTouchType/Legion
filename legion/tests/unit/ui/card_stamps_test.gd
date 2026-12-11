extends GdUnitTestSuite
## Card upgrade stamps (owner, 24 Nov 2026; design/quick-specs/rewards-v2-upgrades.md): wax seals along
## the left edge of the card art under the cost gem (owner, 24 Nov: to the side, smaller); each
## names its upgrade and effect on hover; a used one is greyed; Innate is never offered to an Extra Deck
## card. The PNG art is used when present: round wax seals, no ribbons (owner, 11 Dec 2026).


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
	# Owner (11 Dec 2026): the 13 upgrades of design/data/upgrades-2026-12-11.csv, in its order.
	assert_array(CardStamps.keys()).is_equal(LIST_2026_12_11)
	assert_str(CardStamps.name_of("economy")).is_equal("Economy")
	assert_str(CardStamps.text_of("vitality")).contains("Heal")


func test_entries_read_match_and_deck_shapes_in_data_order() -> void:
	var from_match := CardStamps.entries({"upgrades": [{"key": "empower", "used": true}, {"key": "innate", "used": false}]})
	assert_array(from_match).is_equal([{"key": "innate", "used": false}, {"key": "empower", "used": true}])
	var from_deck := CardStamps.entries({"upgrades": ["vitality", "economy"]})
	assert_array(from_deck).is_equal([{"key": "economy", "used": false}, {"key": "vitality", "used": false}])
	assert_array(CardStamps.entries({})).is_empty()


func test_innate_is_never_for_an_extra_deck_card() -> void:
	assert_bool("innate" in CardStamps.allowed_for("fusion")).is_false()
	assert_bool("innate" in CardStamps.allowed_for("unit")).is_true()
	# A Fusion holding every other upgrade has none left; a Unit still has Innate.
	var others := CardStamps.allowed_for("fusion")
	assert_bool(CardStamps.can_upgrade("fusion", others)).is_false()
	assert_bool(CardStamps.can_upgrade("unit", others)).is_true()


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
	var c := r.position + r.size * CardStamps.ART_CENTRE
	assert_float(c.x).is_equal_approx(100.0, 0.01)
	assert_float(c.y).is_equal_approx(100.0, 0.01)


## The 13 upgrades of the owner's list of 11 Dec 2026 (design/data/upgrades-2026-12-11.csv).
const LIST_2026_12_11 := ["innate", "economy", "vitality", "empower", "tag_team", "supplies", "elemental",
	"cursed_idol", "dead_mans_switch", "magic_shield", "dimension_traveller", "gold_stash", "replay"]


func test_every_upgrade_has_seal_art() -> void:
	# Owner (11 Dec 2026): new seal art for each upgrade.
	var keys: Array = LIST_2026_12_11.duplicate()
	for k in CardStamps.keys():
		if not (k in keys):
			keys.append(k)
	for k in keys:
		assert_bool(ResourceLoader.exists(CardStamps.ART_DIR + "stamp_%s.png" % k)).override_failure_message("no art: " + String(k)).is_true()
		var t := CardStamps.texture(k)
		assert_object(t).override_failure_message(k).is_not_null()
		assert_object(CardStamps.texture_used(k)).override_failure_message(k).is_not_null()
		# Drawn about 21 px across from 256 px: mipmapped so it does not shimmer.
		assert_bool(t.get_image().has_mipmaps()).override_failure_message("no mipmaps: " + String(k)).is_true()


func test_the_seal_art_is_a_round_seal_without_ribbons() -> void:
	# Owner (11 Dec 2026): no flags hanging off, just a circle wax seal. Every solid pixel of the art lies in the
	# seal's circle (ART_SEAL_K, ART_CENTRE, a little room for the pooled wax edge), and the seal fills it.
	for k in LIST_2026_12_11:
		var img := CardStamps.texture(k).get_image()
		if img.is_compressed():
			img.decompress()
		var n := img.get_width()
		var c := CardStamps.ART_CENTRE * float(n)
		var rad := CardStamps.ART_SEAL_K * float(n) / 2.0
		var far := 0.0
		var lo := INF
		for y in range(0, n, 2):
			for x in range(0, n, 2):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var a := img.get_pixel(x, y).a
				if a > 0.9:
					far = maxf(far, d)
				elif d < lo:
					lo = d
		assert_float(far / rad).override_failure_message("%s reaches %.2f radii" % [k, far / rad]).is_less_equal(1.1)
		# Nothing see-through inside the seal (a ribbon gap, a hole).
		assert_float(lo / rad).override_failure_message("%s has a gap at %.2f radii" % [k, lo / rad]).is_greater(0.93)


func test_the_fallback_seal_takes_the_upgrades_colours() -> void:
	# A seal with no art still reads: the CSV colour (data `colours` first), several for the mixed ones.
	for k in LIST_2026_12_11:
		assert_bool(CardStamps.wax_colours(k).is_empty()).override_failure_message(k).is_false()
	assert_bool(CardStamps.wax("vitality").r > CardStamps.wax("vitality").b).is_true()
	assert_bool(CardStamps.wax("tag_team").b > CardStamps.wax("tag_team").r).is_true()
	assert_bool(CardStamps.wax("empower").g > CardStamps.wax("empower").r).is_true()
	assert_int(CardStamps.wax_colours("elemental").size()).is_greater_equal(3)
	assert_int(CardStamps.wax_colours("dimension_traveller").size()).is_greater_equal(2)
	assert_int(CardStamps.wax_colours("dead_mans_switch").size()).is_greater_equal(2)
	for d in CardStamps.defs():
		var raw = d.get("colours", [])
		if raw is Array and not (raw as Array).is_empty():
			assert_bool(CardStamps.wax_colours(String(d["key"]))[0].is_equal_approx(Color.html(String(raw[0])))).is_true()
	assert_bool(CardStamps.wax_colours("no_such_upgrade")[0].is_equal_approx(CardStamps.OTHER_WAX)).is_true()


func test_no_ribbons_are_drawn_anywhere() -> void:
	# Owner (11 Dec 2026): the ribbon tails are gone from the art and from the drawn fallback.
	var st = CardStamps.new()
	assert_bool(st.has_method("draw_ribbons")).is_false()
	# The Control fits the round seal in its square, centred.
	var ic: CardStamps.Icon = auto_free(CardStamps.Icon.new("vitality", 60.0))
	ic.size = Vector2(60, 60)
	assert_float(ic.seal_r()).is_equal_approx(60.0 * CardStamps.ART_SEAL_K / 2.0, 0.01)
	assert_float(ic.seal_centre().distance_to(Vector2(30, 30))).is_less(2.0)
