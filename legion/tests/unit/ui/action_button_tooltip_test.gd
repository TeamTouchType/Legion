extends GdUnitTestSuite
## Owner (7 Dec 2026): an effect button's tooltip (Sweeper's Break Spell / Trap) shows its own text only, with
## no status section ("Reveal: ...") under it. Other buttons keep their status sections.


func test_effect_button_tooltip_has_no_status_section() -> void:
	var b: GameActionRow.ActionButton = auto_free(GameActionRow.ActionButton.new("Break Spell / Trap", "ability"))
	b.tooltip_text = "Destroy a face-down Spell or Trap. If you do, Reveal it first."
	assert_bool(StatusHelp.keys_in(b.tooltip_text).is_empty()).is_false()
	assert_object(b._make_custom_tooltip(b.tooltip_text)).is_null()


func test_other_buttons_keep_the_status_section() -> void:
	var b: JuicyButton = auto_free(JuicyButton.new())
	var tip: Object = b._make_custom_tooltip("Apply 1 Reveal to a Unit.")
	assert_object(tip).is_not_null()
	(tip as Node).free()
