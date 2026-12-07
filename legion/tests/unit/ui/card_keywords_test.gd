extends GdUnitTestSuite
## Owner (7 Dec 2026): on the rules back, status names, card categories, AP costs and races are set in bold
## and colour coded (CardKeywords).


func _words(text: String) -> Array:
	return CardKeywords.spans(text).map(func(m): return [text.substr(int(m["from"]), int(m["to"]) - int(m["from"])), m["kind"], m["key"]])


func test_finds_statuses_categories_ap_costs_and_races() -> void:
	var w := _words("Apply 1 Poison to a Dragon Unit. That Spell costs -1 AP; Paralysed Warriors gain 2 AP.")
	assert_array(w).is_equal([
		["Poison", "status", "poison"],
		["Dragon", "race", "Dragon"],
		["Unit", "category", "unit"],
		["Spell", "category", "spell"],
		["-1 AP", "ap", "ap"],
		["Paralysed", "status", "paralyse"],
		["Warriors", "race", "Warrior"],
		["2 AP", "ap", "ap"],
	])


func test_a_category_before_unit_is_one_word_in_its_colour() -> void:
	var w := _words("Summon a Spirit Unit or two Basic Units, then Fusion Summon.")
	assert_array(w).is_equal([
		["Spirit Unit", "category", "spirit"],
		["Basic Units", "category", "basic_unit"],
		["Fusion", "category", "fusion"],
	])


func test_lower_case_words_and_parts_of_words_are_left_alone() -> void:
	assert_array(CardKeywords.spans("the unit burns with spirit; Dragonfly, Unity, MAP, Godly")).is_empty()


func test_each_kind_has_its_colour() -> void:
	var by_key := {}
	for m in CardKeywords.spans("Burn a Trap for 1 AP with a Mage"):
		by_key[m["key"]] = m["col"]
	assert_object(by_key["burn"]).is_equal(CardStatusIcons.accent("burn"))
	assert_object(by_key["trap"]).is_equal(Gilt.category_color("trap"))
	assert_object(by_key["ap"]).is_equal(UIStyle.COST_COLORS["ap"])
	assert_object(by_key["Mage"]).is_equal(CardKeywords.RACE_COLORS["Mage"])
	# Every race has its own colour.
	var cols := {}
	for r in CardDB.RACES:
		cols[CardKeywords.RACE_COLORS[r].to_html()] = true
	assert_int(cols.size()).is_equal(CardDB.RACES.size())


func test_paragraph_keeps_the_text_and_shapes_the_marked_words_bold() -> void:
	var text := "Destroy a Spell. Draw 1."
	var marks := CardKeywords.spans(text)
	var plain := Gilt.body_font()
	var bold := Gilt.body_font(CardKeywords.BOLD)
	var tp := CardKeywords.paragraph(text, marks, plain, bold, 20, 400.0)
	var srv := TextServerManager.get_primary_interface()
	var rid := tp.get_line_rid(0)
	var r := tp.get_line_range(0)
	assert_int(r.y - r.x).is_equal(text.length())
	# The bold word is wider than the same word shaped plain.
	var bold_w := 0.0
	for x in srv.shaped_text_get_selection(rid, 10, 15):
		bold_w += x.y - x.x
	assert_float(bold_w).is_greater(plain.get_string_size("Spell", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x)


func test_rules_back_text_carries_its_marks_and_still_fits() -> void:
	var id := -1
	for c in CardDB.all():
		if String(c.get("on_summon", "")).contains(" AP") and String(c.get("on_summon", "")).contains("Unit"):
			id = int(c["id"])
			break
	assert_int(id).is_greater(-1)
	var v := MatchView.def_view(id)
	var ps := Vector2(240, 339.3)
	var plan := GiltCardFace.back_plan(v, ps)
	var texts: Array = (plan["lay"]["items"] as Array).filter(func(it): return it["kind"] == "text")
	assert_bool(texts.is_empty()).is_false()
	var kinds := {}
	for it in texts:
		for m in it["marks"]:
			kinds[m["kind"]] = true
	assert_bool(kinds.has("ap")).is_true()
	assert_bool(kinds.has("category")).is_true()
	assert_float(float(plan["lay"]["h"])).is_less_equal((plan["rect"] as Rect2).size.y + 0.5)


func test_types_are_highlighted_in_their_type_colour() -> void:
	# Owner (7 Dec 2026): Types (Physical, Fire...) too; "Lightning" is not read as "Light".
	var w := _words("Make this Unit become Water, Fire, Earth or Lightning Type. Light Unit + Physical Unit.")
	assert_array(w).is_equal([
		["Unit", "category", "unit"],
		["Water", "type", "Water"],
		["Fire", "type", "Fire"],
		["Earth", "type", "Earth"],
		["Lightning", "type", "Lightning"],
		["Light", "type", "Light"],
		["Unit", "category", "unit"],
		["Physical", "type", "Physical"],
		["Unit", "category", "unit"],
	])
	for m in CardKeywords.spans("Dark"):
		assert_object(m["col"]).is_equal(Gilt.TYPE_COLORS["Dark"])
