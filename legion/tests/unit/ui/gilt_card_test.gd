extends GdUnitTestSuite
## The Gilt card (UI redesign, owner 5 Dec 2026; design/ui-redesign-2026-12-05.md): modular parts tinted by
## category (units gold), race / type icons for every card, the cost gem by cost kind, hover flip to the rules
## back only where asked, no card-details tooltip, and the pale blue "can act" glow.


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
	# Owner, 5 Dec 2026: Spell green, Trap red, Power light blue, Fusion dark blue, Arcane purple, Spirit white,
	# Units gold.
	assert_object(Gilt.category_color("unit")).is_equal(Gilt.GOLD)
	var trap := Gilt.category_color("trap")
	assert_bool(trap.r > trap.g and trap.r > trap.b).is_true()
	var spell := Gilt.category_color("spell")
	assert_bool(spell.g > spell.r and spell.g > spell.b).is_true()
	var power := Gilt.category_color("power")
	var fusion := Gilt.category_color("fusion")
	assert_bool(power.b > power.r and fusion.b > fusion.r).is_true()
	assert_float(power.get_luminance()).is_greater(fusion.get_luminance())   # light blue vs dark blue
	var arcane := Gilt.category_color("arcane")
	assert_bool(arcane.b > arcane.g and arcane.r > arcane.g).is_true()
	assert_float(Gilt.category_color("spirit").s).is_less(0.1)   # white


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
	var swords := _view(_find("The Legendary Swordsman"))
	assert_str(GiltCardFace.cost_label(swords)).ends_with("A")
	var owl := _view(_find("Owlbear Druid"))
	assert_str(GiltCardFace.cost_label(owl)).is_equal("F")
	var soul := _view(_find("Soul of Just Balance"))
	assert_bool(GiltCardFace.cost_label(soul).is_valid_int()).is_true()   # the silver gem says Spirit
	assert_object(Gilt.part("cost_gem_fusion")).is_not_null()
	assert_object(Gilt.part("cost_gem_spirit")).is_not_null()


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
