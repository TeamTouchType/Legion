extends GdUnitTestSuite
## Owner feedback of 18 Nov 2026 (design/owner-feedback-2026-11-18.md), P batch items B1, B2, B8, B9:
## status options styled like Type options, the
## card list's cost order (Basic units first).

const ULTIMATE_DRAGON := 151
const BASIC_MAGE := 1   # Basic Unit, 1 AP, Mage, Water


func _chip_texts(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return String((l as Label).text))


# ---------------------------------------------------------------- B1

# ---------------------------------------------------------------- B2

func test_b2_status_key_of_reads_status_option_labels() -> void:
	assert_str(PromptRules.status_key_of("1 Burn")).is_equal("burn")
	assert_str(PromptRules.status_key_of("2 Infiltrate")).is_equal("infiltrate")
	assert_str(PromptRules.status_key_of("Nimble")).is_equal("nimble")
	assert_str(PromptRules.status_key_of("Apply 1 Burn to a unit")).is_equal("")
	assert_str(PromptRules.status_key_of("Fire")).is_equal("")


func test_b2_a_mode_choice_of_statuses_is_a_status_choice() -> void:
	# Arrange: the options of Heretic of the Divine Order's buff ability (CardScripts.ANY_BUFF)
	var opts := []
	for o in CardScripts.ANY_BUFF:
		opts.append({"label": o["label"]})
	# Act / Assert
	assert_bool(PromptRules.is_status_choice({"kind": "mode", "options": opts})).is_true()
	assert_bool(PromptRules.is_status_choice({"kind": "mode", "options": [{"label": "1 Burn"}, {"label": "Draw a card"}]})).is_false()
	assert_bool(PromptRules.is_status_choice({"kind": "confirm", "options": opts})).is_false()
	assert_bool(PromptRules.is_type_choice({"kind": "mode", "options": opts})).is_false()


func test_b2_status_button_is_tinted_in_the_status_colour_with_its_badge() -> void:
	# Act
	var b: Button = auto_free(PromptButtons.status_button("1 Poison", 15))
	# Assert: the rim in the status accent, the badge where the Type icon sits, the label kept
	var acc := CardStatusIcons.accent("poison")
	var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
	assert_float(sb.border_color.g).is_equal_approx(acc.lightened(0.1).g, 0.01)
	assert_str(b.text).is_equal("1 Poison")
	var icons := b.get_children().filter(func(c): return c is CardStatusIcons.Token)
	assert_int(icons.size()).is_equal(1)
	assert_str((icons[0] as CardStatusIcons.Token).key).is_equal("poison")


# ---------------------------------------------------------------- B8

func test_b8_cost_order_puts_basic_units_first_then_cheaper_cards() -> void:
	# Arrange
	var idx := CardQuery.catalogue_index()
	var basic := {"id": 1, "category": "basic_unit", "cost_kind": "ap", "cost": 3}
	var cheap := {"id": 2, "category": "spell", "cost_kind": "ap", "cost": 1}
	var dear := {"id": 3, "category": "unit", "cost_kind": "ap", "cost": 4}
	var fusion := {"id": 4, "category": "fusion", "cost_kind": "fusion", "cost": null}
	# Act
	var order := [fusion, dear, cheap, basic]
	order.sort_custom(func(a, b): return CardQuery.cost_before(a, b, idx))
	# Assert
	assert_array(order.map(func(d): return int(d["id"]))).is_equal([1, 2, 3, 4])


func test_card_list_opens_in_the_sheet_index_order() -> void:
	# Owner, 24 Nov: lists follow the sheet's index (was by cost, Basics first, 18 Nov B8).
	var s: CardListScreen = auto_free(CardListScreen.new())
	add_child(s)
	var defs: Array = s.browser.visible_ids().map(func(id): return CardDB.get_def(int(id)))
	for i in range(1, defs.size()):
		assert_int(int(defs[i]["source"]["index"])).is_greater(int(defs[i - 1]["source"]["index"]))
	assert_str(String(s.browser.sort_opt.get_item_metadata(s.browser.sort_opt.selected))).is_equal("index")


# ---------------------------------------------------------------- B9

## B9 asked for a wider pane (was 380); the Gilt redesign set it at 356 px; owner feedback D5 (6 Dec 2026)
## removed it: the Collection's grid takes the page in six columns (owner B3, 7 Dec 2026; five before).
func test_b9_card_list_has_no_pane_and_six_columns() -> void:
	assert_int(CardListScreen.COLUMNS).is_equal(6)
	var s: CardListScreen = auto_free(CardListScreen.new())
	add_child(s)
	assert_int(s.browser.fit_columns).is_equal(6)
	assert_object(s.find_child("SelectedPanel", true, false)).is_null()
