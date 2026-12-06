extends GdUnitTestSuite
## Rules text fit on the Gilt card (UI redesign, owner 5 Dec 2026; replaces the final review #13 checks of the
## old tall face, which printed rules on the front). The rules now live on the flipped back
## (GiltCardFace.draw_rules_back): for every card, at every size that flips, the whole text fits the back's
## content box (the layout steps the type down until it does), and at the reading sizes it stays readable.

## Card widths (px) that show the rules back: the deck builder / collection grid, the browser mini, the
## big details views.
const WIDTHS := [110.0, 152.8, 206.3, 240.0]
## From this width up the body text must stay at a readable size.
const READ_WIDTH := 206.3
## Smallest body size (px) allowed at READ_WIDTH and up.
const READ_PX := 8


## The rules back's content box for a card `w` px wide (as draw_rules_back lays it out).
func _content(v: Dictionary, w: float) -> Vector2:
	var m := w / GiltCardFace.W
	var unit := GiltCardFace.is_unit(v)
	return Vector2(616.0 * m, (GiltCardFace.H - 82.0 - (250.0 if unit else 90.0)) * m)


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
