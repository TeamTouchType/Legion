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


# Owner D9 (7 Dec 2026): signed ATK / DEF changes and HP heal / damage are highlighted too.

func test_signed_stat_changes_are_marked_bold_without_a_stat_colour() -> void:
	# Arrange: real card wording.
	var text := "If this Unit is in the Front Row: this Unit gains +16 DEF. You can make one of your opponent's Units lose -4 ATK."
	# Act
	var w := _words(text)
	# Assert
	assert_array(w).contains_exactly([
		["Unit", "category", "unit"],
		["Unit", "category", "unit"],
		["+16 DEF", "stat", "def"],
		["Units", "category", "unit"],
		["-4 ATK", "stat", "atk"],
	])
	# Owner, 10 Dec 2026: "ATK/DEF in card effect descriptions should not be red/blue, just bold".
	for m in CardKeywords.spans("gains +16 DEF and loses -4 ATK"):
		assert_bool(CardKeywords.is_plain(m)).is_true()
		assert_object(m["col"]).is_not_equal(CardDetailsPanel.STAT_EDGE[String(m["key"]).to_upper()])


func test_atk_def_change_marks_each_stat_as_its_own_word() -> void:
	# Arrange
	var text := "Adjacent Units gain +6 ATK/DEF; Shen gains +2 ATK and DEF."
	# Act
	var w := _words(text)
	# Assert: "+6 ATK" and "DEF" (the slash and "and" stay plain).
	assert_array(w).contains_exactly([
		["Units", "category", "unit"],
		["+6 ATK", "stat", "atk"],
		["DEF", "stat", "def"],
		["+2 ATK", "stat", "atk"],
		["DEF", "stat", "def"],
	])


## Owner, 10 Dec 2026: "the words damage and heal should not be highlighted in a colour, just the number and sign and
## HP": only "-10 HP" is red and "+10 HP" green; "Damage" and "Heal" stay plain body text.
func test_heal_and_damage_mark_only_the_signed_hp_green_and_red() -> void:
	# Arrange: real card wording.
	var text := "On Summon: Your opponent takes -10 HP Damage, then Heal +10 HP."
	# Act
	var marks := CardKeywords.spans(text)
	var w := _words(text)
	# Assert
	assert_array(w).contains_exactly([
		["-10 HP", "hp", "damage"],
		["+10 HP", "hp", "heal"],
	])
	var bb := CardKeywords.bbcode(text, false)
	assert_str(bb).contains("[/b] Damage")
	assert_str(bb).contains("then Heal [b]")
	assert_object(marks[0]["col"]).is_equal(CardKeywords.DAMAGE_COLOR)
	assert_object(marks[1]["col"]).is_equal(CardKeywords.HEAL_COLOR)


func test_ap_costs_stay_ap_beside_stat_and_hp_changes() -> void:
	# Arrange: real card wording (an AP cost next to a heal, and an HP cost next to a lost AP).
	var text := "Once Per Turn: You can lose -1 AP to Heal +10 HP. At the start of your next turn: you take -10 HP Damage, lose -2 AP."
	# Act
	var w := _words(text)
	# Assert
	assert_array(w).contains_exactly([
		["-1 AP", "ap", "ap"],
		["+10 HP", "hp", "heal"],
		["-10 HP", "hp", "damage"],
		["-2 AP", "ap", "ap"],
	])


func test_unsigned_thresholds_and_stat_names_are_not_changes() -> void:
	# "20 ATK or less" is a threshold, "ATK/DEF" a stat name, "30 HP more" a comparison: none is a change.
	var w := _words("Summon a Unit with 20 ATK or less; switch the ATK/DEF; if your opponent has at least 30 HP more than you.")
	assert_array(w).contains_exactly([["Unit", "category", "unit"]])


func test_every_signed_stat_or_hp_change_in_the_card_database_is_marked() -> void:
	# Every "+N ATK", "-N DEF", "+N HP"... written on a card is covered by a stat or hp mark.
	var re := RegEx.create_from_string("[+-]\\d+ ?(ATK|DEF|HP)")
	var seen := 0
	for c in CardDB.all():
		for f in ["condition", "on_summon", "on_field", "start_turn", "once_per_turn", "ongoing", "on_destruction", "transform"]:
			var text := String(c.get(f, ""))
			var marks := CardKeywords.spans(text)
			for m in re.search_all(text):
				seen += 1
				var hit := marks.any(func(mk): return int(mk["from"]) <= m.get_start() and int(mk["to"]) >= m.get_end() \
					and mk["kind"] in [CardKeywords.KIND_STAT, CardKeywords.KIND_HP])
				assert_bool(hit).override_failure_message("%s: %s" % [c["name"], text]).is_true()
	assert_int(seen).is_greater(40)


func test_bbcode_sets_marks_bold_in_their_colour_and_links_statuses() -> void:
	# Arrange
	var text := "Apply 1 Poison to a Unit; it gains +4 ATK [x]."
	# Act
	var bb := CardKeywords.bbcode(text)
	# Assert
	assert_str(bb).contains("[url=%spoison][b][color=#%s]Poison[/color][/b][/url]" % [StatusHelp.META, CardStatusIcons.accent("poison").to_html(false)])
	assert_str(bb).contains("[b][color=#%s]Unit[/color][/b]" % Gilt.category_color("unit").to_html(false))
	assert_str(bb).contains("[b]+4 ATK[/b]")   # owner, 10 Dec 2026: bold, no stat colour
	assert_str(bb).contains("[lb]x]")
	assert_str(CardKeywords.bbcode(text, false)).not_contains("[url")


func test_type_names_in_capitals_are_coloured_as_their_type() -> void:
	# Owner, 11 Dec 2026: Domain Tesseract - Type lists "WATER: ...", "LIGHTNING: ..." in capitals.
	var marks := CardKeywords.spans("● WATER: x.\n● LIGHTNING: y.\n● LIGHT: z.")
	var types := marks.filter(func(m): return String(m["kind"]) == CardKeywords.KIND_TYPE)
	assert_array(types.map(func(m): return String(m["key"]))).is_equal(["Water", "Lightning", "Light"])
	assert_object(types[1]["col"]).is_equal(Gilt.TYPE_COLORS["Lightning"])


func test_race_names_in_capitals_are_coloured_as_their_race() -> void:
	# Domain Tesseract - Race lists "MAGE: ...", "DRAGON: ..." in capitals.
	var marks := CardKeywords.spans("● MAGE: x.\n● DRAGON: y.")
	var races := marks.filter(func(m): return String(m["kind"]) == CardKeywords.KIND_RACE)
	assert_array(races.map(func(m): return String(m["key"]))).is_equal(["Mage", "Dragon"])
