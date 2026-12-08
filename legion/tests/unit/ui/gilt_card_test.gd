extends GdUnitTestSuite
## The Gilt card (UI redesign, owner 5 Dec 2026; design/ui-redesign-2026-12-05.md): modular parts tinted by
## category (units gold), race / type icons for every card, the cost gem by cost kind, hover flip to the rules
## back only where asked, no card-details tooltip, and the pale blue "can act" glow.
## Owner feedback of 6 Dec 2026 (design/ui-feedback-2026-12-06.md): C2 one rounder corner shared by the card and
## every overlay, thin bright halos for hover / selected / can act; C3 no ATK / DEF on the rules back and its
## text set at the largest size that fits.


func _view(id: int) -> Dictionary:
	return MatchView.def_view(id)


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return -1


func test_category_parts_are_tinted_and_units_stay_gold() -> void:
	for base in ["border", "name_bg", "category_line"]:
		var gold := Gilt.part(base)
		assert_object(gold).override_failure_message("missing part %s" % base).is_not_null()
		for cat in ["unit", "basic_unit"]:
			assert_object(Gilt.part_for(base, cat)).is_same(gold)
		for cat in ["spell", "trap", "power", "fusion", "arcane", "spirit"]:
			var t := Gilt.part_for(base, cat)
			assert_object(t).is_not_null()
			assert_object(t).override_failure_message("%s %s is not tinted" % [base, cat]).is_not_same(gold)


func test_owner_category_colours() -> void:
	# Owner, 5 Dec 2026: Spell green, Trap red, Spirit white, Units gold; owner, 7 Dec 2026 (G9): Fusion purple;
	# owner, 8 Dec 2026: Power dark blue, Arcane light blue (the two swapped).
	assert_object(Gilt.category_color("unit")).is_equal(Gilt.GOLD)
	var trap := Gilt.category_color("trap")
	assert_bool(trap.r > trap.g and trap.r > trap.b).is_true()
	var spell := Gilt.category_color("spell")
	assert_bool(spell.g > spell.r and spell.g > spell.b).is_true()
	var power := Gilt.category_color("power")
	var arcane := Gilt.category_color("arcane")
	assert_bool(power.b > power.r and power.b > power.g and arcane.b > arcane.r).is_true()
	assert_float(arcane.get_luminance()).is_greater(power.get_luminance())   # light blue vs dark blue
	assert_float(UIStyle.CATEGORY_COLORS["arcane"].get_luminance()).is_greater(UIStyle.CATEGORY_COLORS["power"].get_luminance())
	var fusion := Gilt.category_color("fusion")
	assert_bool(fusion.b > fusion.g and fusion.r > fusion.g).is_true()   # purple
	assert_float(Gilt.category_color("spirit").s).is_less(0.1)   # white


## The mean colour of the opaque pixels of `t`.
func _ink(t: Texture2D) -> Color:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sum := Color(0, 0, 0, 0)
	var n := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if c.a > 0.8:
				sum += Color(c.r, c.g, c.b, 0.0)
				n += 1
	return Color(sum.r / n, sum.g / n, sum.b / n) if n > 0 else Color.BLACK


func test_power_frames_are_darker_blue_than_arcane_frames() -> void:
	# Owner, 8 Dec 2026: Power cards dark blue, Arcane cards light blue (the border, name banner and category line
	# pictures are tinted per category by tools/card_parts/build_card_parts.py).
	for base in ["border", "name_bg", "category_line"]:
		# Arrange
		var power := _ink(Gilt.part_for(base, "power"))
		var arcane := _ink(Gilt.part_for(base, "arcane"))
		# Act / Assert
		assert_float(arcane.get_luminance()).override_failure_message("%s: arcane %s not lighter than power %s" % [base, arcane, power]).is_greater(power.get_luminance())


func test_every_race_and_type_in_the_database_has_an_icon() -> void:
	var missing := []
	for c in CardDB.all():
		var race := String(c.get("race", ""))
		var type := String(c.get("type", ""))
		if race != "" and Gilt.race_icon(race) == null:
			missing.append("race " + race)
		if type != "" and Gilt.type_icon(type) == null:
			missing.append("type " + type)
	assert_array(missing).is_empty()
	assert_object(Gilt.race_icon("")).is_null()   # no race: the grey pennant without an icon
	assert_object(Gilt.type_icon("")).is_null()   # no type: the empty type ring
	assert_object(Gilt.part("pennant")).is_not_null()
	assert_object(Gilt.part("pennant_plain")).is_not_null()


func test_cost_labels_follow_the_cost_kind() -> void:
	# O20 (7 Dec 2026): Arcane's grey stone rune says Arcane; the number stands alone (it was "nA").
	var swords := _view(_find("The Legendary Swordsman"))
	assert_bool(GiltCardFace.cost_label(swords).is_valid_int()).is_true()
	assert_str(GiltCardFace.gem_kind(swords)).is_equal("arcane")
	var owl := _view(_find("Owlbear Druid"))
	assert_str(GiltCardFace.cost_label(owl)).is_equal("F")
	var soul := _view(_find("Soul of Just Balance"))
	assert_bool(GiltCardFace.cost_label(soul).is_valid_int()).is_true()   # the silver gem says Spirit
	assert_object(Gilt.part("cost_gem_fusion")).is_not_null()
	assert_object(Gilt.part("cost_gem_spirit")).is_not_null()
	assert_object(Gilt.part("cost_gem_arcane")).is_not_null()


func test_sub_line_names_race_type_and_category() -> void:
	var witch := _view(_find("Chaos Witch"))
	assert_str(GiltCardFace.sub_line(witch)).is_equal("Mage · Dark · Unit")
	var dome := _view(_find("Mithral Dome"))
	assert_str(GiltCardFace.sub_line(dome)).is_equal("Trap")


func test_hover_flips_only_where_asked() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = true   # instant flip
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.setup(_view(1), "mini")
	w.mouse_entered.emit()
	assert_float(w.flip_t).is_equal(0.0)
	w.mouse_exited.emit()
	w.flip_on_hover = true
	w.mouse_entered.emit()
	assert_float(w.flip_t).is_equal(1.0)
	w.mouse_exited.emit()
	assert_float(w.flip_t).is_equal(0.0)
	UIStyle.reduce_motion = was


func test_hidden_and_set_cards_never_flip() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.setup({"hidden": true, "zone": "hand"}, "board")
	w.flip_on_hover = true
	w.mouse_entered.emit()
	assert_float(w.flip_t).is_equal(0.0)
	UIStyle.reduce_motion = was


func test_no_card_details_tooltip() -> void:
	var w: CardWidget = auto_free(CardWidget.new())
	w.setup(_view(1), "hand")
	assert_str(w.tooltip_text).is_equal("")
	assert_str(w._get_tooltip(Vector2(10, 10))).is_equal("")


func test_can_act_glow_is_pale_blue() -> void:
	var c := UIStyle.READY
	assert_bool(c.b > c.r and c.b > 0.9).is_true()
	assert_float(c.s).is_less(0.5)   # pale, not saturated


## C2: every card shape rounds with one corner, rounder than the design's 24 / 764 (which read as square at
## grid sizes), never below 4 px from 40 px wide; the overlays use the same corner.
func test_cards_share_one_rounder_corner() -> void:
	for w in [94.7, 110.0, 152.8, 205.0, 240.0]:
		var r := GiltCardFace.radius_for(w)
		assert_float(r).is_greater(24.0 * w / GiltCardFace.W)
		assert_float(r).is_greater_equal(GiltCardFace.CORNER_MIN_PX)
	assert_float(GiltCardFace.radius_for(56.0)).is_equal(GiltCardFace.CORNER_MIN_PX)
	# A tiny card (the opponent's 26 px hand backs) keeps a proportionate corner.
	assert_float(GiltCardFace.radius_for(26.0)).is_equal_approx(2.6, 0.001)
	var pt := CardPainter.new(null)
	pt.ps = Vector2(152.8, 216)
	assert_float(GiltCardFace.corner_radius(pt)).is_equal_approx(GiltCardFace.radius_for(152.8), 0.001)


## C2: the hover / selected / can-act halo is thin: a crisp line and a short falloff, a few px at hand size, a
## little more on big cards, and never the old ~13 px glow.
func test_glow_halo_is_thin() -> void:
	var hand := Rect2(Vector2.ZERO, CardWidget.SIZES["hand"])
	var big := Rect2(Vector2.ZERO, CardWidget.SIZES["big"])
	var field := Rect2(Vector2.ZERO, CardWidget.SIZES["board"])
	assert_float(CardOverlays.halo_extent(hand)).is_between(4.0, 6.5)
	assert_float(CardOverlays.halo_line(hand)).is_between(1.0, 2.0)
	assert_float(CardOverlays.halo_extent(big)).is_less_equal(8.5)
	assert_float(CardOverlays.halo_extent(field)).is_less(CardOverlays.halo_extent(hand))
	assert_float(CardOverlays.halo_extent(field)).is_greater_equal(3.5)   # still reads on the field
	# Ready keeps its pale blue (UIStyle.READY) and breathes its brightness only, never fading out.
	assert_float(CardOverlays.READY_MIN).is_between(0.5, 1.0)


## C2: a selected card's brackets sit just outside its halo, on arcs concentric with the card's corner.
func test_selection_brackets_hug_the_halo() -> void:
	var was := UIStyle.reduce_motion
	UIStyle.reduce_motion = true
	var hand := Rect2(Vector2.ZERO, CardWidget.SIZES["hand"])
	# The bracket ring at rest: halo extent plus 1.5 px (s = 1 at hand size), so ~7 px out, as tight as before.
	var grow := CardOverlays.halo_extent(hand) + 1.5
	assert_float(grow).is_less_equal(8.0)
	assert_int((CardOverlays.BRACKET_GLOW as Array).size()).is_equal(1)
	assert_float(float(CardOverlays.BRACKET_GLOW[0][0])).is_less_equal(3.0)
	UIStyle.reduce_motion = was


## C3: the rules back no longer carries the ATK / DEF badges, for units as for anything else.
func test_rules_back_has_no_stat_badges() -> void:
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.auto_hover = false
	w.setup(_view(_find("Chaos Witch")), "big")
	w.flip_t = 1.0
	w.set_text_tracing(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var trace := w.text_trace()
	assert_bool(trace.is_empty()).is_false()   # the back was drawn (its paragraphs are traced)
	var stats := trace.filter(func(r): return r[0] == "centred" and r.size() > 4 and String(r[4]) in ["atk", "def"])
	assert_array(stats).is_empty()
	var plan := GiltCardFace.back_plan(_view(_find("Chaos Witch")), Vector2(240, 240 / GiltCardFace.ASPECT))
	assert_bool(plan.has("stats")).is_false()
	# The front still shows them.
	w.flip_t = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	var front := w.text_trace().filter(func(r): return r[0] == "centred" and r.size() > 4 and String(r[4]) in ["atk", "def"])
	assert_int(front.size()).is_equal(2)


## The body text size of a rules back layout (px), or 0 when it has no rules text.
func _body_fs(lay: Dictionary) -> int:
	for it in lay["items"]:
		if String(it["kind"]) == "text":
			return int(it["fs"])
	return 0


## C3: a short text grows to fill the back: drawn larger than the old fixed size (39 / 764 of the width), up
## to BACK_K_MAX; a long one still shrinks to fit, never below BACK_K_MIN.
func test_short_rules_text_grows_and_long_text_shrinks() -> void:
	var w := 240.0
	var ps := Vector2(w, w / GiltCardFace.ASPECT)
	var old_fs := roundi(39.0 * w / GiltCardFace.W)
	var short := GiltCardFace.back_plan(_view(_find("Kamikaze Krew")), ps)
	assert_int(_body_fs(short["lay"])).is_greater(old_fs)
	assert_float(float(short["lay"]["k"])).is_equal(GiltCardFace.BACK_K_MAX)
	var mid := GiltCardFace.back_plan(_view(_find("Chaos Witch")), ps)
	assert_int(_body_fs(mid["lay"])).is_greater(old_fs)
	assert_float(float(mid["lay"]["h"])).is_less_equal((mid["rect"] as Rect2).size.y + 0.5)
	var small := Vector2(110.0, 110.0 / GiltCardFace.ASPECT)
	var long := GiltCardFace.back_plan(_view(_find("Akiramari")), small)
	assert_float(float(long["lay"]["k"])).is_less(1.0)
	assert_float(float(long["lay"]["k"])).is_greater_equal(GiltCardFace.BACK_K_MIN)
	assert_float(float(long["lay"]["h"])).is_less_equal((long["rect"] as Rect2).size.y + 0.5)


## C3: the scale chosen is the largest that fits: a step up overflows the box (unless already at the cap).
func test_rules_back_scale_is_the_largest_that_fits() -> void:
	var ps := Vector2(152.8, 216)
	for n in ["Chaos Witch", "Wukong, Monk of Agility", "Akiramari", "Fog of War"]:
		var v := _view(_find(n))
		var plan := GiltCardFace.back_plan(v, ps)
		var box: Rect2 = plan["rect"]
		var k := float(plan["lay"]["k"])
		if k >= GiltCardFace.BACK_K_MAX:
			continue
		var sections := GiltRulesBlock.sections_of(v)
		var up := GiltCardFace._layout_k(v, sections, box.size.x, ps.x / GiltCardFace.W, k * 1.04)
		assert_float(float(up["h"])).override_failure_message("%s could be larger" % n).is_greater(box.size.y)


func test_rules_back_lists_upgrades_as_sections() -> void:
	var v := _view(_find("Chaos Witch"))
	v["upgrades"] = [{"key": "empower", "used": false}]
	var plan := GiltCardFace.back_plan(v, Vector2(240, 240 / GiltCardFace.ASPECT))
	var heads := []
	for it in plan["lay"]["items"]:
		if String(it["kind"]) == "head":
			heads.append(it)
	assert_int(heads.size()).is_equal((v["text_parts"] as Array).size() + 1)


## Owner, 5 Dec 2026: "The cards on the field should have the name as well": the field token prints the whole
## name once, inside its banner, at a readable size.
func test_field_token_shows_its_name() -> void:
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.auto_hover = false
	var v := _view(_find("Corrupted Narzyl"))
	v["zone"] = "unit"
	w.setup(v, "board")
	w.set_text_tracing(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var names := w.text_trace().filter(func(r): return r[0] == "line" and r.size() > 7 and r[7] == "name")
	assert_int(names.size()).is_equal(1)
	assert_str(String(names[0][1])).is_equal(String(v["name"]))
	assert_int(int(names[0][2])).is_greater_equal(7)   # px on the 94.7 px token
	var banner: Rect2 = names[0][8]
	assert_float(float(names[0][4])).is_less_equal(banner.size.x)
