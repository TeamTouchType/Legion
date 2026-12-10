extends GdUnitTestSuite
## Owner feedback of 3 Dec 2026, batch 2 (design/owner-feedback-2026-12-03.md), the parts outside the
## card browser (card_browser_filters_test covers FB-1, FB-4, FB-5; card_list_screen_test FB-2, FB-3):
##   FB-6  the series panels (Host game ...) have no "Each player drafts" block; the draft count is the default
##   FB-7  the card face captions only Once Per Turn and a Unit's On Summon
##   FB-10 the details pane shows one Once Per Turn block per effect ("You can ..." sentence)

const ABYSSLORD := 59        # Fusion: two Once Per Turn effects
const MULTI_OPT := [59, 102, 143, 146, 60]   # 2026-12-08 sheet: Geolock (57) has one once-per-turn effect; Akiramari two
const TRITU := 176           # Unit: On Summon + Once Per Turn
const SORCERERS_FORCEFIELD := 46   # Trap: Condition + On Activation
const INTO_THE_VOID := 101   # Spell: On Activation + On Leave
const BAHATIA := 141         # Tribute Materials, Once Per Turn, Ongoing, On Leave


func after_test() -> void:
	NetSession.lan_enabled = false   # the LAN switch is left off, as shipped


func _face(id: int) -> String:
	return CardText.card_text(MatchView.def_view(id))


func _text_of(id: int, k: String) -> String:
	for p in MatchView.rules_parts(CardDB.get_def(id)):
		if String(p["k"]) == k:
			return String(p["t"])
	return ""


# ---------------------------------------------------------------- FB-7 card face captions

func test_face_captions_unit_on_summon_and_once_per_turn() -> void:
	var t := _face(TRITU)
	assert_str(t).contains("On Summon: " + _text_of(TRITU, MatchView.PART_SUMMON))
	assert_str(t).contains("Once Per Turn: " + _text_of(TRITU, MatchView.PART_ONCE))


func test_face_has_no_condition_or_on_activation_caption() -> void:
	# Arrange / Act
	var trap := _face(SORCERERS_FORCEFIELD)
	var spell := _face(INTO_THE_VOID)
	# Assert: the text is there, the caption is not.
	assert_str(trap).contains(_text_of(SORCERERS_FORCEFIELD, MatchView.PART_CONDITION))
	assert_str(trap).contains(_text_of(SORCERERS_FORCEFIELD, MatchView.PART_ACTIVATION))
	assert_str(trap).not_contains("Condition:")
	assert_str(trap).not_contains("On Activation:")
	assert_str(spell).not_contains("On Activation:")
	assert_str(spell).not_contains("On Leave:")
	assert_str(spell).contains(_text_of(INTO_THE_VOID, MatchView.PART_LEAVE))


func test_face_captions_only_once_per_turn_and_on_summon_on_every_card() -> void:
	var others := [MatchView.PART_CONDITION, MatchView.PART_MATERIALS, MatchView.PART_ACTIVATION,
		MatchView.PART_START, MatchView.PART_ONGOING, MatchView.PART_LEAVE, MatchView.TRANSFORM_PART]
	for d in CardDB.all():
		var id := int(d["id"])
		var face := _face(id)
		for line in face.split("\n"):
			for k in others:
				assert_bool(String(line).begins_with(String(k) + ": ")) \
					.override_failure_message("%d %s: %s" % [id, d["name"], line]).is_false()
		for p in MatchView.rules_parts(d):
			var k := String(p["k"])
			if k in [MatchView.PART_ONCE, MatchView.PART_SUMMON]:
				assert_str(face).override_failure_message("%d %s" % [id, d["name"]]).contains("%s: %s" % [k, p["t"]])


func test_details_pane_keeps_every_caption() -> void:
	# Arrange
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	# Act
	p.show_card(MatchView.def_view(SORCERERS_FORCEFIELD))
	# Assert
	assert_int(p.count_text("CONDITION")).is_equal(1)
	assert_int(p.count_text("ON ACTIVATION")).is_equal(1)


# ---------------------------------------------------------------- FB-10 one block per effect

func test_split_once_effects_cuts_at_each_you_can() -> void:
	# Arrange
	var part := {"k": MatchView.PART_ONCE, "t": "You can apply 1 Paralyse to a Unit. You can apply 1 Infiltrate to a Unit."}
	# Act
	var out := CardDetailsPanel.split_once_effects(part)
	# Assert
	assert_int(out.size()).is_equal(2)
	assert_str(String(out[0]["t"])).is_equal("You can apply 1 Paralyse to a Unit.")
	assert_str(String(out[1]["t"])).is_equal("You can apply 1 Infiltrate to a Unit.")
	for o in out:
		assert_str(String(o["k"])).is_equal(MatchView.PART_ONCE)


func test_split_once_effects_keeps_follow_on_sentences_with_their_effect() -> void:
	var part := {"k": MatchView.PART_ONCE, "t": "You can draw a card. Then discard a card. You can heal 5 HP."}
	var out := CardDetailsPanel.split_once_effects(part)
	assert_int(out.size()).is_equal(2)
	assert_str(String(out[0]["t"])).is_equal("You can draw a card. Then discard a card.")
	assert_str(String(out[1]["t"])).is_equal("You can heal 5 HP.")


func test_split_once_effects_single_effect_is_unchanged() -> void:
	var part := {"k": MatchView.PART_ONCE, "t": "You can add a Water Unit from Draw to Hand. It gains 2 ATK."}
	assert_array(CardDetailsPanel.split_once_effects(part)).is_equal([part])


func test_abysslord_details_show_two_once_per_turn_blocks() -> void:
	# Arrange
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	# Act
	p.show_card(MatchView.def_view(ABYSSLORD))
	# Assert
	assert_int(p.count_text("ONCE PER TURN")).is_equal(2)
	assert_int(p.count_text("Paralyse")).is_greater_equal(1)
	assert_bool(p.sections.has("abilities")).is_false()


func test_every_named_multi_effect_card_has_two_blocks() -> void:
	for id in MULTI_OPT:
		var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
		p.show_card(MatchView.def_view(id))
		assert_int(p.count_text("ONCE PER TURN")).override_failure_message("card %d" % id).is_equal(2)


func test_bahatia_still_one_once_per_turn_block() -> void:
	var p: CardDetailsPanel = auto_free(CardDetailsPanel.new())
	p.show_card(MatchView.def_view(BAHATIA))
	assert_int(p.count_text("ONCE PER TURN")).is_equal(1)
	assert_bool(p.sections.has("abilities")).is_false()


# ---------------------------------------------------------------- FB-6 no draft summary

func test_series_panels_have_no_draft_summary() -> void:
	# Arrange: Draft chosen.
	var opts := SessionOptions.new()
	opts.series["deck_mode"] = "draft"
	var mm: MainMenu = auto_free(MainMenu.new(opts))
	NetSession.lan_enabled = true   # the Host LAN panel exists only while the LAN switch is on
	for t in ["host_online", "bot", "host_lan"]:
		# Act
		var p: Control = auto_free(mm._leaf_panel(t))
		# Assert
		assert_object(p.find_child("DraftSummary", true, false)).override_failure_message(t).is_null()
		for l in p.find_children("*", "Label", true, false):
			assert_bool((l as Label).text.to_upper().contains("EACH PLAYER DRAFTS")).override_failure_message(t).is_false()
	# The draft count keeps its default: no stale quota is ever sent.
	assert_bool(opts.series.has("draft_quota")).is_false()
	# Owner, 10 Dec 2026, batch b (#18): the lobby and Versus Bot open with nothing preselected; the dev-only panels
	# built after them (Host LAN) shows Custom decks.
	assert_str(String(opts.series["deck_mode"])).is_equal("starter")
