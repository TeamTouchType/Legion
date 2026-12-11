extends GdUnitTestSuite
## The card's rules back with ribbon headers (owner, 10 Dec 2026: "slightly redesign the card backs, please follow these
## designs", design "A · Ribbon Headers": each title sits on a ribbon that fades out from a solid colour edge).
## CardRulesBack lays the back out; GiltCardFace.back_plan / draw_rules_back forward to it. The fit itself (every
## card fits, short texts grow, long ones fill) stays covered by ui_final_card_text_fit_test.gd.

const BIG := Vector2(240, 360)
const HAND := Vector2(152.8, 229.2)
## Widths the back is drawn at: deck grid mini, hand, details, the floating previews (DeckCardGrid.PREVIEW).
const WIDTHS := [110.0, 152.8, 240.0, 300.0]


func _find(name: String) -> int:
	for c in CardDB.all():
		if String(c["name"]) == name:
			return int(c["id"])
	return -1


func _view(name: String) -> Dictionary:
	var id := _find(name)
	assert_int(id).override_failure_message("no card " + name).is_greater(-1)
	return MatchView.def_view(id)


func _items(lay: Dictionary, kind: String) -> Array:
	return (lay["items"] as Array).filter(func(it): return String(it["kind"]) == kind)


## Hue distance on the colour wheel (0..0.5).
func _hue_gap(a: Color, b: Color) -> float:
	var d := absf(a.h - b.h)
	return minf(d, 1.0 - d)


func test_every_section_gets_a_ribbon_in_card_order_with_its_text_under_it() -> void:
	for n in ["Neva the Divine Mother", "Zadus the Disavowed", "Dante", "Energy Capture", "Solomon, the Captain"]:
		var v := _view(n)
		var parts: Array = v.get("text_parts", [])
		var lay: Dictionary = GiltCardFace.back_plan(v, BIG)["lay"]
		var items: Array = lay["items"]
		var heads := _items(lay, "head")
		assert_int(heads.size()).override_failure_message(n).is_equal(parts.size())
		for i in heads.size():
			assert_str(String(heads[i]["title"])).is_equal(String(parts[i]["k"]))
			assert_str(String(heads[i]["text"])).is_equal(String(parts[i]["k"]).to_upper())
			# Its text follows it directly.
			var at := items.find(heads[i])
			assert_str(String(items[at + 1]["kind"])).override_failure_message("%s %s" % [n, parts[i]["k"]]).is_equal("text")
		# The header comes first: name, race line, divider.
		assert_array(items.slice(0, 3).map(func(it): return String(it["kind"]))).is_equal(["name", "sub", "rule"])


func test_ribbon_colours_follow_the_design() -> void:
	# The design's five: On Summon silver-grey, Start of Turn gold, Once Per Turn amber / bronze, Ongoing brown-bronze,
	# On Leave dark brown (owner, 11 Dec 2026: it read red, not the design's dark brown).
	var summon: Color = CardRulesBack.ribbon_colors("On Summon")[1]
	assert_float(summon.s).is_less(0.2)
	var start: Color = CardRulesBack.ribbon_colors("Start of Turn")[1]
	var once: Color = CardRulesBack.ribbon_colors("Once Per Turn")[1]
	var ongoing: Color = CardRulesBack.ribbon_colors("Ongoing")[1]
	var leave: Color = CardRulesBack.ribbon_colors("On Leave")[1]
	for c in [start, once, ongoing, leave]:
		assert_float(c.s).is_greater(0.3)
	# Warm hues running gold -> amber -> brown -> dark brown; none of them red.
	assert_float(start.h).is_between(0.1, 0.16)
	assert_float(once.h).is_between(0.06, 0.11)
	assert_float(ongoing.h).is_between(0.05, 0.1)
	assert_float(leave.h).is_between(0.05, 0.1)
	assert_float(ongoing.v).is_less(once.v)   # brown is darker than amber
	assert_float(leave.v).is_less(ongoing.v)   # and On Leave darker still
	# The edge bar is a lighter tone of its ribbon.
	for t in CardRulesBack.RIBBONS:
		var cols: Array = CardRulesBack.RIBBONS[t]
		assert_float((cols[0] as Color).get_luminance()).override_failure_message(t).is_greater((cols[1] as Color).get_luminance())


## The five design colours are the design's own (12.png, Ribbon Headers, sampled 11 Dec 2026): the edge bar as drawn,
## and the ribbon by the bar as it shows over the back (RIBBON_A of the colour over the dark ground).
func test_the_design_ribbons_composite_to_the_designs_pixels() -> void:
	var ground := Color("100c0a")
	var design := {"On Summon": ["efe3c8", "6d665a"], "Start of Turn": ["e6c766", "6a5b34"], "Once Per Turn": ["c99a4e", "5a4526"],
		"Ongoing": ["b5794a", "523824"], "On Leave": ["8e5e3e", "432d1f"]}
	for t in design:
		var cols: Array = CardRulesBack.ribbon_colors(t)
		assert_str((cols[0] as Color).to_html(false)).override_failure_message(t).is_equal(String(design[t][0]))
		var shown := ground.lerp(cols[1] as Color, CardRulesBack.RIBBON_A)
		var want := Color(String(design[t][1]))
		for ch in [shown.r - want.r, shown.g - want.g, shown.b - want.b]:
			assert_float(absf(ch) * 255.0).override_failure_message("%s ribbon shows %s, design %s" % [t, shown.to_html(false), want.to_html(false)]).is_less(2.5)


func test_every_section_title_in_the_card_database_has_its_own_ribbon() -> void:
	var unknown := {}
	for d in CardDB.all():
		for p in MatchView.def_view(int(d["id"])).get("text_parts", []):
			var t := String(p.get("k", ""))
			if t != "" and CardRulesBack.ribbon_colors(t) == CardRulesBack.RIBBON_OTHER and t not in ["On Summon", "On Play"]:
				unknown[t] = true
	assert_array(unknown.keys()).override_failure_message("titles without a ribbon colour: %s" % [unknown.keys()]).is_empty()
	# Different kinds of section read apart: distinct ribbon colours for the kinds a card can carry together.
	var kinds := ["On Summon", "Start of Turn", "Once Per Turn", "Ongoing", "On Leave", "On Activation", "Condition",
		"Tribute Materials", "Transform"]
	for i in kinds.size():
		for j in range(i + 1, kinds.size()):
			var a: Color = CardRulesBack.ribbon_colors(kinds[i])[0]
			var b: Color = CardRulesBack.ribbon_colors(kinds[j])[0]
			var apart := _hue_gap(a, b) > 0.02 or absf(a.s - b.s) > 0.12 or absf(a.v - b.v) > 0.12
			assert_bool(apart).override_failure_message("%s and %s look alike" % [kinds[i], kinds[j]]).is_true()


func test_ribbons_use_the_games_section_icons() -> void:
	var lay: Dictionary = GiltCardFace.back_plan(_view("Zadus the Disavowed"), BIG)["lay"]
	var icons := _items(lay, "head").map(func(it): return String(it["icon"]))
	assert_array(icons).is_equal(["sparkles", "rotate-cw", "infinity", "skull"])
	for ic in icons:
		assert_object(Gilt.icon(ic)).is_not_null()


func test_ribbon_titles_stay_on_one_line_inside_their_ribbon_at_every_size() -> void:
	var bad := []
	for d in CardDB.all():
		var v := MatchView.def_view(int(d["id"]))
		for w in WIDTHS:
			var pl := GiltCardFace.back_plan(v, Vector2(w, w / GiltCardFace.ASPECT))
			var box: Rect2 = pl["rect"]
			for it in _items(pl["lay"], "head"):
				var f: Font = it["font"]
				var tw := f.get_string_size(String(it["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(it["fs"])).x * float(it["xk"])
				var x0 := float(it["bar_w"]) + float(it["ipad"]) + float(it["isz"]) + float(it["igap"])
				if x0 + tw > box.size.x + 0.5:
					bad.append("%s @%d: %s" % [d["name"], int(w), it["text"]])
				# The icon and the title fit the ribbon's height.
				if float(it["isz"]) > float(it["h"]) or f.get_height(int(it["fs"])) > float(it["h"]) * 1.05:
					bad.append("%s @%d: %s too tall" % [d["name"], int(w), it["text"]])
				# The ribbon spans the text column.
				if absf(float(it["w"]) - box.size.x) > 0.5:
					bad.append("%s @%d: %s ribbon %.1f of %.1f" % [d["name"], int(w), it["text"], float(it["w"]), box.size.x])
	assert_array(bad).override_failure_message("\n".join(bad.slice(0, 12))).is_empty()


func test_the_divider_is_short_and_centred() -> void:
	var pl := GiltCardFace.back_plan(_view("Neva the Divine Mother"), BIG)
	var rule: Dictionary = _items(pl["lay"], "rule")[0]
	assert_float(float(rule["w"])).is_less((pl["rect"] as Rect2).size.x * 0.5)


func test_upgrades_show_as_gilt_ribbons_after_the_rules() -> void:
	var v := _view("Neva the Divine Mother")
	v["upgrades"] = [{"key": "empower", "used": false}]
	var heads := _items(GiltCardFace.back_plan(v, BIG)["lay"], "head")
	var last: Dictionary = heads[heads.size() - 1]
	assert_str(String(last["title"])).is_equal(CardStamps.name_of("empower"))
	assert_object(last["edge"]).is_equal(CardRulesBack.RIBBON_UPGRADE[0])
	assert_str(String(last["icon"])).is_equal("circle-arrow-up")
	# Owner (11 Dec 2026, new seal art): the ribbon carries the upgrade's own wax seal, as on the face.
	assert_str(String(last["stamp_key"])).is_equal("empower")
	assert_bool(bool(last["used"])).is_false()


func test_a_flipped_card_draws_one_ribbon_title_per_section_in_order() -> void:
	var host: Control = auto_free(Control.new())
	add_child(host)
	var w := CardWidget.new()
	host.add_child(w)
	w.auto_hover = false
	var v := _view("Dante")
	w.setup(v, "big")
	w.flip_t = 1.0
	w.set_text_tracing(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var rows := w.text_trace().filter(func(r): return r[0] == "line" and r.size() > 7 and String(r[7]) == "ribbon")
	var want := (v["text_parts"] as Array).map(func(p): return String(p["k"]).to_upper())
	assert_array(rows.map(func(r): return String(r[1]))).is_equal(want)
	# Top to bottom, each left aligned past the icon.
	for i in range(1, rows.size()):
		assert_float((rows[i][3] as Vector2).y).is_greater((rows[i - 1][3] as Vector2).y)
	var plan := GiltCardFace.back_plan(v, w.card_rect().size)
	for r in rows:
		assert_float((r[3] as Vector2).x).is_greater((plan["rect"] as Rect2).position.x)


# ---------------------------------------------------------------- the panes (owner, 10 Dec 2026: "the details pane and
# inspect modal should both follow the same design as the card back")

func _ribbons(root: Node) -> Array:
	return root.find_children("*", "GiltRibbonHeader", true, false)


func test_a_rules_block_titles_each_section_with_a_ribbon_in_the_backs_colours() -> void:
	var block: GiltRulesBlock = auto_free(GiltRulesBlock.new([{"title": "On Summon", "text": "Apply 1 Shield."},
		{"title": "Once Per Turn · 1 AP", "text": "Heal +4 HP."}, {"title": "", "text": "Plain text."}], 15.0, 300.0))
	add_child(block)
	await get_tree().process_frame
	var heads := _ribbons(block)
	assert_int(heads.size()).is_equal(2)
	var a: GiltRibbonHeader = heads[0]
	var b: GiltRibbonHeader = heads[1]
	assert_str(a.label.text).is_equal("ON SUMMON")
	assert_str(b.label.text).is_equal("ONCE PER TURN · 1 AP")
	# The same colours as the rules back's ribbons (a title with a cost suffix still takes its section's colour).
	assert_object(a.edge).is_equal(CardRulesBack.ribbon_colors("On Summon")[0])
	assert_object(a.ribbon).is_equal(CardRulesBack.ribbon_colors("On Summon")[1])
	assert_object(b.ribbon).is_equal(CardRulesBack.ribbon_colors("Once Per Turn")[1])
	# The title sits on the ribbon, in the ribbon's ink, and the ribbon is taller than the title.
	assert_object(a.label.get_theme_color("font_color")).is_equal(CardRulesBack.TITLE_INK)
	assert_float(a.size.y).is_greater(a.label.size.y)


func test_a_panes_ribbon_only_runs_a_little_past_its_title_not_the_whole_column() -> void:
	# Owner, 11 Dec 2026 (Card Details modal): the ribbon "doesn't need to fill the width, it should just fill the ...
	# length ... as in the title".
	var block: GiltRulesBlock = auto_free(GiltRulesBlock.new([{"title": "On Summon", "text": "Apply 1 Shield."}], 15.0, 600.0))
	block.size = Vector2(600, 200)
	add_child(block)
	await get_tree().process_frame
	await get_tree().process_frame
	var h: GiltRibbonHeader = _ribbons(block)[0]
	var title_end := h.label.position.x + h.label.size.x
	assert_float(h.size.x).is_greater(400.0)                       # the header row still spans the column
	assert_float(h.band_width()).is_greater(title_end)              # the ribbon covers the whole title ...
	assert_float(h.band_width()).is_less(title_end + 100.0)         # ... and fades out soon after it
	assert_float(h.band_width()).is_less(h.size.x * 0.6)


func test_the_details_pane_and_the_card_details_modal_use_ribbon_headers() -> void:
	var v := _view("Zadus the Disavowed")
	var titles := (v["text_parts"] as Array).map(func(p): return String(p["k"]).to_upper())
	# The match's Card details pane.
	var pane: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	pane.gilt = true
	add_child(pane)
	pane.show_card(v)
	await get_tree().process_frame
	assert_array(_ribbons(pane).map(func(h): return (h as GiltRibbonHeader).label.text)).is_equal(titles)
	# The Card Details modal (right-click inspect).
	var host: Control = auto_free(Control.new())
	host.size = Vector2(1600, 1000)
	add_child(host)
	var ins := CardInspector.open(host, v)
	await get_tree().process_frame
	assert_array(_ribbons(ins.details()).map(func(h): return (h as GiltRibbonHeader).label.text)).is_equal(titles)
	# No old icon-and-caption headers are left beside them.
	for h in _ribbons(ins.details()):
		assert_object((h as GiltRibbonHeader).get_parent()).is_not_null()
	ins.queue_free()
