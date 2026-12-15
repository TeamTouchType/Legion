extends GdUnitTestSuite
## Owner, 14 Dec 2026 (#25): "in the right details pane when it shows you the effect modifications like krakeshin
## shows 'krakeshin +6/+0', firstly on hover we should show the effect text, and 2 if there's multiple applications
## of the same effect we should say 'Krakeshin x2 +12/+0' not list them individually". ChangeSources merges a card
## view's changes by source card and effect (the pane and the Card Details modal list the merged lines) and each line
## shows its source's effect text on hover (StatusTip.show_effect_for).

const KRAKESHIN := 70            # Ongoing: "If this Unit moves Zone: this Unit gains +6 ATK."
const SERPENT_BODY := 159        # Divine Serpent - Body: "Adjacent Units gain +6 DEF."
const POWER_OF_NORMAL := 53      # "Your Basic Units gain +8 ATK."
const TYDE := 172                # a card in Hand costs -1 AP this turn
const BASIC_MAGE := 1
const KINGPIN := 218             # a 3 AP Unit
const KRAKESHIN_ONGOING := "If this Unit moves Zone: this Unit gains +6 ATK."


## Krakeshin's own "moved" trigger resolving `times` times on unit `k` (the frame its trigger resolves in).
func _krakeshin_moves(m: MatchEngine, k: int, times: int) -> void:
	for i in times:
		var f := m.make_frame(k, 0, [], "Krakeshin (moved)", {"name": "moved", "self": k})
		m.call("_op_stat", f, {"target": "self", "atk": 6})


func _in_tree(n: Node) -> Node:
	get_tree().root.add_child(n)
	return auto_free(n)


func after_test() -> void:
	StatusTip.hide_all()


func test_two_applications_of_one_effect_merge_into_one_line_with_the_sum() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 2)
	var v := MatchView.card_view(m, k, 0)
	assert_array(CardDetailsPanel.change_parts(v)).contains_exactly(["Krakeshin ×2 +12/+0"])
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.gilt = true
	p.show_card(v)
	assert_int(p.count_text("Krakeshin ×2 +12/+0")).is_equal(1)
	assert_int(p.count_text("Krakeshin +6/+0")).is_equal(0)


func test_three_applications_read_x3() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 3)
	assert_array(CardDetailsPanel.change_parts(MatchView.card_view(m, k, 0))).contains_exactly(["Krakeshin ×3 +18/+0"])


func test_a_single_application_has_no_count() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 1)
	assert_array(CardDetailsPanel.change_parts(MatchView.card_view(m, k, 0))).contains_exactly(["Krakeshin +6/+0"])


func test_two_copies_applying_the_same_aura_count_together() -> void:
	var m := TB.make()
	TB.unit(m, 0, SERPENT_BODY, 0)
	var mid := TB.unit(m, 0, BASIC_MAGE, 1)
	TB.unit(m, 0, SERPENT_BODY, 2)
	assert_array(CardDetailsPanel.change_parts(MatchView.card_view(m, mid, 0))).contains_exactly(["Divine Serpent - Body ×2 +0/+12"])


func test_two_copies_of_a_power_count_together() -> void:
	var m := TB.make()
	TB.power(m, 0, POWER_OF_NORMAL, 0)
	TB.power(m, 0, POWER_OF_NORMAL, 1)
	var u := TB.unit(m, 0, BASIC_MAGE, 0)
	assert_array(CardDetailsPanel.change_parts(MatchView.card_view(m, u, 0))).contains_exactly(["Power of Normal ×2 +16/+0"])


func test_different_effects_of_one_card_stay_apart() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 2)
	var af := m.make_frame(k, 0, [], "Krakeshin: Curse and Blind")
	af["is_ability"] = true
	m.call("_op_stat", af, {"target": "self", "atk": 6})
	assert_array(CardDetailsPanel.change_parts(MatchView.card_view(m, k, 0))).contains_exactly(["Krakeshin ×2 +12/+0", "Krakeshin +6/+0"])


func test_the_same_effect_over_different_spans_stays_apart() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 1)
	var f := m.make_frame(k, 0, [], "Krakeshin (moved)", {"name": "moved", "self": k})
	m.call("_op_stat", f, {"target": "self", "atk": 6, "until": "turn"})
	assert_array(CardDetailsPanel.change_parts(MatchView.card_view(m, k, 0))).contains_exactly(["Krakeshin +6/+0", "Krakeshin +6/+0 (this turn)"])


## A view without the structured items (an older fixture or saved view) is merged from its lines by source and span.
func test_lines_without_items_merge_by_source_and_span() -> void:
	var v := {"uid": 1, "name": "Test", "category": "unit", "stat_parts": ["Base 10/10", "Krakeshin +6/+0", "Krakeshin +6/+0",
		"Buff +4/+0 (this turn)", "Freaky Funday: ATK/DEF switched"]}
	assert_array(ChangeSources.lines(v)).contains_exactly(["Krakeshin ×2 +12/+0", "Buff +4/+0 (this turn)", "Freaky Funday: ATK/DEF switched"])


func test_cost_lines_merge_with_a_count_and_the_sum() -> void:
	var m := TB.make()
	var c := TB.card(m, 1, KINGPIN)
	for i in 2:
		m.call("_op_cost_turn", {"src": TB.card(m, 1, TYDE), "vars": {"c": [c]}, "ctl": 1}, {"target": "$c", "n": -1})
	m.turn += 1
	var v := MatchView.card_view(m, c, 1)
	assert_array(CardDetailsPanel.change_parts(v)).contains_exactly(["Tyde, Councillor of The Order ×2 -2 AP (this turn)"])
	assert_array(ChangeSources.lines({"cost_parts": ["Snow Tiger Paladin -1 AP", "Snow Tiger Paladin -1 AP", "Magical Council -1 AP"]})) \
		.contains_exactly(["Snow Tiger Paladin ×2 -2 AP", "Magical Council -1 AP"])


func test_the_card_details_modal_lists_the_merged_line() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 2)
	var info: CardInfo = auto_free(CardInfo.new())
	info.show_card(MatchView.card_view(m, k, 0))
	assert_int(info.all_text().count("Krakeshin ×2 +12/+0")).is_equal(1)
	assert_int(info.all_text().count("Krakeshin +6/+0")).is_equal(0)


func test_an_entry_carries_its_sources_effect_text_verbatim() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 2)
	var ents := ChangeSources.entries(MatchView.card_view(m, k, 0))
	assert_str(String(ents[0]["effect"])).is_equal(KRAKESHIN_ONGOING)
	assert_str(ChangeSources.effect_text(SERPENT_BODY, "aura", "stat", 0, 6)).is_equal("Adjacent Units gain +6 DEF.")
	assert_str(ChangeSources.effect_text(TYDE, "", "cost", 0, 0, -1)).is_equal("You can make a card in Hand cost -1 AP until the end of this turn.")
	assert_str(ChangeSources.effect_text(-1, "", "stat", 4, 0)).is_empty()


func test_hovering_a_line_shows_the_effect_text_with_its_keywords_marked() -> void:
	var m := TB.make()
	var k := TB.unit(m, 0, KRAKESHIN, 0)
	_krakeshin_moves(m, k, 2)
	var p: CardDetailsPanel = _in_tree(CardDetailsPanel.new())
	p.gilt = true
	p.show_card(MatchView.card_view(m, k, 0))
	var rows := p.find_children("Source", "PanelContainer", true, false)
	assert_int(rows.size()).is_equal(1)
	var row: ChangeSources.Row = rows[0]
	row.show_tip()
	assert_str(StatusTip.shown_detail()).is_equal(KRAKESHIN_ONGOING)
	assert_str(StatusTip.shown_text()).is_empty()
	assert_str(StatusTip.shown_effect_bbcode()).contains("[b]+6 ATK[/b]")
	assert_str(StatusTip.shown_effect_bbcode()).contains("[color=")   # "Unit" in its category colour
	assert_float(StatusTip.shown_size().y).override_failure_message("a one-line effect makes a short tip").is_less(90.0)
	assert_float(StatusTip.shown_size().x).is_less_equal(StatusHelp.SECTION_W + 60.0)
	row._on_exit()
	assert_str(StatusTip.shown_detail()).is_empty()


func test_a_cost_line_shows_its_sources_effect_on_hover_in_the_modal() -> void:
	var m := TB.make()
	var c := TB.card(m, 0, KINGPIN)
	TB.special(m, 0, TYDE, 0)
	TB.choose_uids(m, [c])
	var info: CardInfo = _in_tree(CardInfo.new())
	info.show_card(MatchView.card_view(m, c, 0))
	var rows := info.find_children("Source", "PanelContainer", true, false)
	assert_int(rows.size()).is_equal(1)
	(rows[0] as ChangeSources.Row).show_tip()
	assert_str(StatusTip.shown_detail()).is_equal("You can make a card in Hand cost -1 AP until the end of this turn.")


## A source with no card behind it ("effect") has no tooltip.
func test_a_line_with_no_source_card_shows_no_tooltip() -> void:
	var p: CardDetailsPanel = _in_tree(CardDetailsPanel.new())
	p.gilt = true
	p.show_card({"uid": 1, "name": "Test", "category": "unit", "cost_kind": "ap", "cost": 3, "printed_cost": 3, "zone": "unit",
		"statuses": {}, "runes": 0, "text": "", "text_parts": [], "support": "full", "race": "Mage", "type": "Fire",
		"printed_atk": 10, "printed_def": 10, "atk": 14, "def": 10, "stat_parts": ["Base 10/10", "effect +4/+0"]})
	var row: ChangeSources.Row = p.find_children("Source", "PanelContainer", true, false)[0]
	row.show_tip()
	assert_str(StatusTip.shown_detail()).is_empty()
	assert_int(row.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
