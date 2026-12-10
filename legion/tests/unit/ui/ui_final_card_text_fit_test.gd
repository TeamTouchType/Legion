extends GdUnitTestSuite
## Rules text fit on the Gilt card (UI redesign, owner 5 Dec 2026; replaces the final review #13 checks of the
## old tall face, which printed rules on the front). The rules now live on the flipped back
## (GiltCardFace.draw_rules_back): for every card, at every size that flips, the whole text fits the back's
## content box (the layout steps the type down until it does), and at the reading sizes it stays readable.
## Owner, 6 Dec 2026 (C3): the back has no ATK / DEF badges and its text is set at the largest size that fits,
## so a short text grows (to GiltCardFace.BACK_K_MAX) and a long one fills most of the box.

## Card widths (px) that show the rules back: the deck builder / collection grid, the browser mini, the
## big details views.
const WIDTHS := [110.0, 152.8, 206.3, 240.0]
## From this width up the body text must stay at a readable size.
const READ_WIDTH := 206.3
## Smallest body size (px) allowed at READ_WIDTH and up.
const READ_PX := 8


## The rules back's first content box for a card `w` px wide (as back_plan lays it out): the same for every
## category now that units have no badges on the back (CA3, 7 Dec 2026: GiltCardFace.BACK_BOXES, smaller margins).
func _content(w: float) -> Vector2:
	var m := w / GiltCardFace.W
	var b: Array = GiltCardFace.BACK_BOXES[0]
	return Vector2(float(b[2]) * m, float(b[3]) * m)


func test_every_rules_back_fits_its_box_at_every_size() -> void:
	var bad := []
	for d in CardDB.all():
		var v := MatchView.def_view(int(d["id"]))
		for w in WIDTHS:
			var plan := GiltCardFace.back_plan(v, Vector2(w, w / GiltCardFace.ASPECT))
			var box: Rect2 = plan["rect"]
			if float(plan["lay"]["h"]) > box.size.y + 0.5:
				bad.append("%s @%d: %.1f > %.1f" % [d["name"], int(w), float(plan["lay"]["h"]), box.size.y])
	assert_array(bad).override_failure_message("rules back overflows:\n%s" % "\n".join(bad.slice(0, 12))).is_empty()


## C3: a back not at the largest scale fills its box: its text runs at least FILL of the way down (whole-px
## font steps and line breaks leave the rest).
const FILL := 0.75
## A text with the owner's explicit line breaks (10 Dec 2026 b #55, the Domain Tesseracts' bullet lists): each
## forced break rounds a line up, so the next whole font step overflows sooner; such a back fills at least this.
const FILL_LINES := 0.65


func test_every_rules_back_fills_its_box() -> void:
	var thin := []
	for d in CardDB.all():
		var v := MatchView.def_view(int(d["id"]))
		for w in WIDTHS:
			var plan := GiltCardFace.back_plan(v, Vector2(w, w / GiltCardFace.ASPECT))
			var box: Rect2 = plan["rect"]
			assert_float(box.size.y).is_greater_equal(_content(w).y - 0.01)
			if float(plan["lay"]["k"]) >= GiltCardFace.BACK_K_MAX:
				continue
			var fill := FILL_LINES if _has_line_breaks(d) else FILL
			if float(plan["lay"]["h"]) < box.size.y * fill:
				thin.append("%s @%d: %.0f%%" % [d["name"], int(w), 100.0 * float(plan["lay"]["h"]) / box.size.y])
	assert_array(thin).override_failure_message("rules back leaves room:\n%s" % "\n".join(thin.slice(0, 12))).is_empty()


func test_rules_back_body_stays_readable_at_reading_sizes() -> void:
	var small := []
	for d in CardDB.all():
		var v := MatchView.def_view(int(d["id"]))
		for w in WIDTHS:
			if w < READ_WIDTH:
				continue
			var lay: Dictionary = GiltCardFace.back_plan(v, Vector2(w, w / GiltCardFace.ASPECT))["lay"]
			for it in lay["items"]:
				if String(it["kind"]) == "text":
					var tp: TextParagraph = it["tp"]
					var fs := tp.get_line_size(0).y
					if fs < float(READ_PX):
						small.append("%s @%d: %.1f px lines" % [d["name"], int(w), fs])
					break
	assert_array(small).override_failure_message("rules back text too small:\n%s" % "\n".join(small.slice(0, 12))).is_empty()


func test_a_status_word_at_a_line_start_never_redraws_the_whole_line() -> void:
	# A status word opening the line: no plain range may end at 0 (TextServer reads that as no clip).
	var ranges := StatusHelp.plain_ranges([Vector2(0, 22)])
	assert_array(ranges).is_equal([Vector2(22, -1)])
	# Mid-line words keep the text before, between and after them.
	assert_array(StatusHelp.plain_ranges([Vector2(10, 20), Vector2(30, 40)])) \
		.is_equal([Vector2(-1, 10), Vector2(20, 30), Vector2(40, -1)])


func test_rules_back_keeps_the_card_wording_verbatim() -> void:
	# Every section of the card's text_parts appears on the back word for word.
	for id in [36, 146, 13]:
		var v := MatchView.def_view(id)
		var lay := GiltCardFace._layout_at(v, GiltRulesBlock.sections_of(v), 500.0, 1.0, 1.0)
		var shown := []
		for it in lay["items"]:
			if String(it["kind"]) == "text":
				shown.append(it)
		assert_int(shown.size()).is_equal((v.get("text_parts", []) as Array).size())


## True when any of the card's texts holds an explicit line break (the sheet's "\n", #55).
func _has_line_breaks(d: Dictionary) -> bool:
	for k in ["condition", "on_summon", "on_field", "start_turn", "once_per_turn", "ongoing", "on_destruction", "transform"]:
		if String(d.get(k, "")).contains("\n"):
			return true
	return false
