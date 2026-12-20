extends GdUnitTestSuite
## H1 WP-4 (design review #14, #34, #35, #60, #61, #65, #69-#71, #89): destructive confirms are the
## Danger family with the cancel focused, and one primary per view.


func _family(b: BaseButton) -> String:
	return String(b.get_meta(Sfx.FAMILY_META, ""))


func test_danger_confirm_focuses_the_cancel() -> void:
	var d := ConfirmDialog.open(self, "Concede?", "Your opponent wins.", "Concede", func(): pass, "Keep playing", "Concede", "danger")
	await await_idle_frame()
	assert_str(_family(d.button_for("Concede"))).is_equal("danger")
	assert_str(_family(d.button_for("Keep playing"))).is_equal("secondary")
	assert_object(d.focus_button()).is_same(d.button_for("Keep playing"))
	assert_bool(d.button_for("Keep playing").has_focus()).is_true()
	d.close(false)


func test_primary_confirm_focuses_the_confirm() -> void:
	var d := ConfirmDialog.open(self, "Accept?", "Join?", "Join", func(): pass)
	await await_idle_frame()
	assert_str(_family(d.button_for("Join"))).is_equal("primary")
	assert_object(d.focus_button()).is_same(d.button_for("Join"))
	d.close(false)


func test_confirm_buttons_are_standard_size() -> void:
	var d := ConfirmDialog.open(self, "Delete deck", "Sure?", "Delete", func(): pass, "Cancel", "Deck builder", "danger")
	await await_idle_frame()
	var b := d.button_for("Delete")
	assert_float(b.custom_minimum_size.y).is_equal(ConfirmDialog.BUTTON_H)
	assert_float(b.custom_minimum_size.x).is_equal(ConfirmDialog.BUTTON_W)
	d.close(false)


func test_stance_answers_use_the_cards_grey_and_gold_badges() -> void:
	var atk: Button = auto_free(PromptButtons.stance_button("Attack stance", "Attack stance"))
	var def: Button = auto_free(PromptButtons.stance_button("Defense stance", "Defense stance"))
	# Gilt field (owner 5 Dec 2026): both are Gilt secondary boxes told apart by their glyph (sword / shield).
	assert_str(String(atk.get_meta(&"gilt_kind", ""))).is_equal("secondary")
	assert_str(String(def.get_meta(&"gilt_kind", ""))).is_equal("secondary")
	assert_bool((atk.get_child(0) as PromptButtons.StanceGlyph).defense).is_false()
	assert_bool((def.get_child(0) as PromptButtons.StanceGlyph).defense).is_true()
	assert_float(atk.custom_minimum_size.y).is_equal(PromptButtons.STANCE_H)
	# Owner 10 Dec 2026: "not blue/red, just yellow/grey like on the card": the card face's own badge textures.
	assert_object((atk.get_child(0) as PromptButtons.StanceGlyph).badge()).is_same(Gilt.part("atk_badge"))
	assert_object((def.get_child(0) as PromptButtons.StanceGlyph).badge()).is_same(Gilt.part("def_badge"))
