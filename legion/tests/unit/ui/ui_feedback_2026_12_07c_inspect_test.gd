extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026 (design/ui-feedback-2026-12-07c.md):
##   D6  the right-click Card Details modal (CardInspector's CardInfo): bigger Race / Type / Category tags,
##       smaller ATK / DEF boxes and a Cost box beside them (the cost gem of the card's cost kind)
##   D7  the same on the match's right-hand card details pane (CardDetailsPanel, Gilt look)
##   D8  in both, the rules text's keywords are bold and coloured as on the card's rules back (CardKeywords)

## The sizes before these notes (the regression floor / ceiling).
const OLD_TAG_PX := 13
const OLD_TAG_H := 24.0
const OLD_MODAL_STAT_H := 72.0
const OLD_PANE_STAT_PX := 22
const OLD_PANE_PAD_Y := 7

## Cards by kind: an Arcane unit, a Spirit unit, a Fusion unit and a 0 AP Spell.
const ARCANE_ID := 63
const SPIRIT_ID := 171
const FUSION_ID := 141
const SPELL_ID := 182


## A unit costing AP whose rules name a category (its text carries keywords).
func _ap_unit_id() -> int:
	for c in CardDB.all():
		if String(c["category"]) == "unit" and String(c["cost_kind"]) == "ap" and int(c["cost"]) > 0 \
				and String(c.get("on_summon", "")).contains("Unit"):
			return int(c["id"])
	return -1


func _info(v: Dictionary) -> CardInfo:
	var info: CardInfo = auto_free(CardInfo.new(17.0))
	info.show_card(v)
	return info


func _pane(v: Dictionary) -> CardDetailsPanel:
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.gilt = true
	p.show_card(v)
	return p


func _tags(root: Node) -> Array:
	return root.find_children("*", "GiltTag", true, false)


func _cost_box(root: Node) -> Node:
	return root.find_child("CostBox", true, false)


func _rules_text(root: Node) -> String:
	var out := ""
	for r in root.find_children("*", "RichTextLabel", true, false):
		out += (r as RichTextLabel).text + "\n"
	return out


# ------------------------------------------------------------------ D6: the Card Details modal

func test_modal_tags_are_bigger_than_before() -> void:
	# Arrange / Act
	var info := _info(MatchView.def_view(_ap_unit_id()))
	var tags := _tags(info)
	# Assert
	assert_bool(tags.is_empty()).is_false()
	for t in tags:
		assert_int((t as GiltTag).font_size).is_greater(OLD_TAG_PX)
		assert_float((t as GiltTag).custom_minimum_size.y).is_greater(OLD_TAG_H)


func test_modal_stat_boxes_are_smaller_than_before() -> void:
	var info := _info(MatchView.def_view(_ap_unit_id()))
	var boxes := info.find_children("*", "CardStatBox", true, false)
	assert_int(boxes.size()).is_equal(3)
	for b in boxes:
		assert_bool((b as CardStatBox).big).is_false()
		assert_float((b as CardStatBox).custom_minimum_size.y).is_less(OLD_MODAL_STAT_H)


func test_modal_cost_box_sits_beside_atk_def_with_the_card_cost() -> void:
	# Arrange
	var id := _ap_unit_id()
	var d := CardDB.get_def(id)
	# Act
	var info := _info(MatchView.def_view(id))
	# Assert: ATK, DEF, Cost in one row; the cost in AP gold with the gold gem; no cost tag repeats it.
	var boxes := info.find_children("*", "CardStatBox", true, false)
	assert_array(boxes.map(func(b): return (b as CardStatBox).label)).is_equal(["ATK", "DEF", "Cost"])
	var cb := boxes[2] as CardStatBox
	assert_str(cb.value_text()).is_equal(str(int(d["cost"])))
	assert_object(cb.glyph).is_same(Gilt.part("cost_gem"))
	# Owner, 8 Dec 2026: the number sits in the gem in the card's ink (it stood beside the gem in AP gold before)
	assert_bool(cb.value_in_glyph).is_true()
	assert_object(cb.tint).is_equal(GiltCardFace.COST_INK)
	assert_bool(cb.show_base).is_false()
	for t in _tags(info):
		assert_str((t as GiltTag).icon_name).is_not_equal("gem")


func test_modal_cost_box_wears_the_arcane_and_spirit_gems() -> void:
	for pair in [[ARCANE_ID, "arcane"], [SPIRIT_ID, "spirit"]]:
		var cb := _cost_box(_info(MatchView.def_view(int(pair[0])))) as CardStatBox
		assert_object(cb).is_not_null()
		assert_object(cb.glyph).is_same(Gilt.part("cost_gem_" + String(pair[1])))
		assert_bool(cb.value_in_glyph).is_true()
		assert_object(cb.tint).is_equal(GiltCardFace.cost_ink(MatchView.def_view(int(pair[0]))))
		assert_str(cb.value_text()).is_equal(CardFaceParts.cost_text(MatchView.def_view(int(pair[0]))))


func test_modal_fusion_has_no_cost_box_and_a_spell_has_one_alone() -> void:
	assert_object(_cost_box(_info(MatchView.def_view(FUSION_ID)))).is_null()
	var info := _info(MatchView.def_view(SPELL_ID))
	assert_array(info.sections).contains(["cost"])
	assert_array(info.sections).not_contains(["stats"])
	var cb := _cost_box(info) as CardStatBox
	assert_str(cb.value_text()).is_equal(str(int(CardDB.get_def(SPELL_ID)["cost"])))


func test_modal_live_cheaper_cost_shows_its_base() -> void:
	# Arrange: a live unit whose AP cost an effect lowered from 3 to 2.
	var v := MatchView.def_view(_ap_unit_id())
	v["uid"] = 7
	v["cost"] = 2
	v["printed_cost"] = 3
	# Act
	var cb := _cost_box(_info(v)) as CardStatBox
	# Assert
	assert_bool(cb.show_base).is_true()
	assert_str(cb.note_text()).is_equal("Base 3")
	assert_bool(cb.lower_is_better).is_true()


# ------------------------------------------------------------------ D7: the match's details pane

func test_pane_tags_are_bigger_than_before() -> void:
	var p := _pane(MatchView.def_view(_ap_unit_id()))
	var tags := _tags(p)
	assert_bool(tags.is_empty()).is_false()
	for t in tags:
		assert_int((t as GiltTag).font_size).is_greater(OLD_TAG_PX)
		assert_float((t as GiltTag).custom_minimum_size.y).is_greater(OLD_TAG_H)


func test_pane_stat_boxes_are_smaller_than_before() -> void:
	var p := _pane(MatchView.def_view(_ap_unit_id()))
	var row := p.find_child("Stats", true, false)
	assert_object(row).is_not_null()
	assert_int(row.get_child_count()).is_equal(3)
	for box in row.get_children():
		var sb := (box as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		assert_float(sb.content_margin_top).is_less(OLD_PANE_PAD_Y)
	for l in row.find_children("*", "Label", true, false):
		assert_int((l as Label).get_theme_font_size("font_size")).is_less(OLD_PANE_STAT_PX)


func test_pane_cost_box_shows_the_card_cost_with_its_gem() -> void:
	# Arrange
	var id := _ap_unit_id()
	# Act
	var p := _pane(MatchView.def_view(id))
	# Assert
	var cb := _cost_box(p)
	assert_object(cb).is_not_null()
	assert_str((cb.find_child("Value", true, false) as Label).text).is_equal(str(int(CardDB.get_def(id)["cost"])))
	# Owner, 8 Dec 2026: the number sits in the gem, in the card's ink (it stood beside the gem in gold before)
	assert_object((cb.find_child("Value", true, false) as Label).get_theme_color("font_color")).is_equal(GiltCardFace.COST_INK)
	assert_object((cb.find_child("Gem", true, false) as TextureRect).texture).is_same(Gilt.part("cost_gem"))
	for t in _tags(p):
		assert_str((t as GiltTag).icon_name).is_not_equal("gem")


func test_pane_spell_shows_a_cost_box_and_fusion_none() -> void:
	var p := _pane(MatchView.def_view(SPELL_ID))
	assert_array(p.sections).contains(["cost"])
	assert_object(_cost_box(p)).is_not_null()
	assert_object(_cost_box(_pane(MatchView.def_view(FUSION_ID)))).is_null()
	var a := _pane(MatchView.def_view(ARCANE_ID))
	assert_object((_cost_box(a).find_child("Gem", true, false) as TextureRect).texture).is_same(Gilt.part("cost_gem_arcane"))


func test_pane_cost_number_sits_inside_its_gem_for_ap_arcane_and_spirit() -> void:
	# Owner, 8 Dec 2026: "cost on the details modal/right pane should have the number in the gem like on the
	# card, same for arcane and spirit".
	for id in [_ap_unit_id(), ARCANE_ID, SPIRIT_ID]:
		# Arrange
		var v := MatchView.def_view(id)
		var p := _pane(v)
		# Act
		var cb := _cost_box(p)
		var gem := cb.find_child("Gem", true, false) as TextureRect
		var val := cb.find_child("Value", true, false) as Label
		# Assert
		assert_object(val.get_parent()).override_failure_message("card %d: the number is not in the gem" % id).is_same(gem)
		assert_int(val.horizontal_alignment).is_equal(HORIZONTAL_ALIGNMENT_CENTER)
		assert_str(val.text).is_equal(GiltCardFace.cost_label(v))
		assert_object(val.get_theme_color("font_color")).is_equal(GiltCardFace.cost_ink(v))


# ------------------------------------------------------------------ D8: keywords in both

func test_pane_and_modal_rules_set_keywords_bold_in_colour() -> void:
	# Arrange
	var v := MatchView.def_view(_ap_unit_id())
	var unit_mark := "[b][color=#%s]Unit" % Gilt.category_color("unit").to_html(false)
	# Act / Assert
	for root in [_pane(v), _info(v)]:
		assert_str(_rules_text(root)).contains(unit_mark)
		for r in root.find_children("*", "RichTextLabel", true, false):
			assert_object((r as RichTextLabel).get_theme_font("bold_font")).is_same(Gilt.body_font(CardKeywords.BOLD))


func test_pane_and_modal_status_words_stay_hover_links() -> void:
	# Arrange: a card whose rules name a status.
	var id := -1
	for c in CardDB.all():
		if String(c.get("on_summon", "")).contains("Poison"):
			id = int(c["id"])
			break
	assert_int(id).is_greater(-1)
	var v := MatchView.def_view(id)
	# Act / Assert: the status word is a StatusHelp link, in bold and its status colour.
	for root in [_pane(v), _info(v)]:
		assert_str(_rules_text(root)).contains("[url=%spoison][b][color=#%s]Poison" % [StatusHelp.META, CardStatusIcons.accent("poison").to_html(false)])
		for r in root.find_children("*", "RichTextLabel", true, false):
			assert_bool((r as RichTextLabel).has_meta("status_help")).is_true()


func test_pane_rules_mark_stat_and_hp_changes() -> void:
	# Arrange: a card that heals ("Heal +N HP").
	var id := -1
	for c in CardDB.all():
		if String(c.get("on_summon", "")).contains("Heal +"):
			id = int(c["id"])
			break
	assert_int(id).is_greater(-1)
	# Act
	var t := _rules_text(_pane(MatchView.def_view(id)))
	# Assert
	# Owner, 10 Dec 2026: the word "Heal" plain, only the signed HP in green.
	assert_str(t).contains("Heal [b][color=#%s]+" % CardKeywords.HEAL_COLOR.to_html(false))
