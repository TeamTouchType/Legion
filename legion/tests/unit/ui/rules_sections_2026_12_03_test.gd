extends GdUnitTestSuite
## 2026-12-03 (owner): the rules sections follow the sheet's split columns, one titled block each:
## Condition, Tribute Materials, On Activation / On Summon, Start of Turn, Once Per Turn, Ongoing,
## On Leave (was On Destruction), Transform; no "[On Field]" prefix, no "Activates" / "Effect", and no
## effect shown twice (Bahatia).

const BAHATIA := 141
const SORCERERS_FORCEFIELD := 46      # a Trap: Condition + On Activation
const NEVA := 161                     # On Summon, Start of Turn, Once Per Turn, Ongoing
const INTO_THE_VOID := 101            # a Spell with an On Leave
const SOUL_OF_CRASHING_OCEAN := 160   # Transform last


func _keys(id: int) -> Array:
	var keys := []
	for p in MatchView.rules_parts(CardDB.get_def(id)):
		keys.append(String(p["k"]))
	return keys


func test_bahatia_sections_follow_the_sheet_columns() -> void:
	assert_array(_keys(BAHATIA)).is_equal(["Tribute Materials", "Once Per Turn", "Ongoing", "On Leave"])


func test_trap_reads_condition_then_on_activation() -> void:
	assert_array(_keys(SORCERERS_FORCEFIELD)).is_equal(["Condition", "On Activation"])


func test_unit_timings_are_separate_sections_in_column_order() -> void:
	assert_array(_keys(NEVA)).is_equal(["On Summon", "Start of Turn", "Once Per Turn", "Ongoing"])


func test_spell_leave_effect_is_titled_on_leave() -> void:
	assert_array(_keys(INTO_THE_VOID)).is_equal(["On Activation", "On Leave"])


func test_transform_section_comes_last() -> void:
	var keys := _keys(SOUL_OF_CRASHING_OCEAN)
	assert_str(String(keys[-1])).is_equal(MatchView.TRANSFORM_PART)


func test_no_old_captions_on_any_card() -> void:
	for d in CardDB.all():
		for k in _keys(int(d["id"])):
			assert_bool(k in ["Activates", "Materials", "Effect", "On Field", "On Destruction", "Once per turn"]) \
				.override_failure_message("%d %s: %s" % [int(d["id"]), d["name"], k]).is_false()


func test_bahatia_details_state_each_effect_once() -> void:
	# Arrange
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	# Act
	p.show_card(MatchView.def_view(BAHATIA))
	# Assert: one Once Per Turn block (the rules section), no extra ability block repeating it.
	assert_int(p.count_text("ONCE PER TURN")).is_equal(1)
	assert_bool(p.sections.has("abilities")).is_false()


func test_no_card_repeats_a_once_per_turn_ability() -> void:
	for d in CardDB.all():
		var v := MatchView.def_view(int(d["id"]))
		if not v.has("abilities"):
			continue
		var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
		p.show_card(v)
		# 2026-12-03 batch 2 (FB-10): a Once Per Turn section with several effects is one block per
		# effect; never an extra ability block on top of it.
		var want := 1
		for part in MatchView.rules_parts(d):
			if String(part["k"]) == MatchView.PART_ONCE:
				want = CardDetailsPanel.split_once_effects(part).size()
		assert_int(p.count_text("ONCE PER TURN")).override_failure_message("%d %s" % [int(d["id"]), d["name"]]).is_less_equal(want)
