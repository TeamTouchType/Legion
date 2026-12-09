extends GdUnitTestSuite
## Owner, 9 Dec 2026 (third list, the draft screen): once every card is drafted the basic unit picker shows inline
## as the main view (Type and Race rows and the card slot) with no Back or Choose; Confirm deck, held until a Type
## and a Race make a basic unit, confirms with the basic chosen there and carries no card count; the chosen card's
## shadow in its slot is subtle. Same flow for the campaign's draft (no bonus card) and a series draft.

const DIR := "user://test_saves_fb1209_draft_inline"
## The picker's GlowHolder shadow the slot used before (alpha, blur px, drop px).
const OLD_SHADOW_A := 0.7
const OLD_SHADOW_BLUR := 22.0
const OLD_SHADOW_DY := 10.0


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


func _settle() -> void:
	for i in 4:
		await await_idle_frame()


func _find(gs: GameScreen, n: String) -> Node:
	return gs.overlays.overlay_box.find_child(n, true, false)


## A finished local draft of seat 0 on the match screen, no basic unit chosen; `bonus` false drops the bonus card
## (as the campaign's draft). Returns [host, gs].
func _finished(bonus: bool = true) -> Array:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	var cfg := {"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["Ann", "Bea"], "mode": "local"}
	if not bonus:
		cfg["draft_bonus_cards"] = []
	host.start(cfg)
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	await _settle()
	gs.overlays.refresh()
	await _settle()
	return [host, gs]


func test_finished_draft_shows_the_basic_picker_inline_without_back_or_choose() -> void:
	for bonus in [true, false]:
		# Arrange / Act
		var r := await _finished(bonus)
		var gs: GameScreen = r[1]
		# Assert: the picker and its empty slot in the centre pane straight away; no step buttons
		var pane := _find(gs, "DraftComplete") as Control
		assert_object(pane).is_not_null()
		var picker := pane.find_child("BasicUnitPicker", true, false) as BasicUnitPicker
		assert_object(picker).is_not_null()
		assert_bool(picker.is_visible_in_tree()).is_true()
		assert_bool((pane.find_child("BasicEmptySlot", true, false) as Control).is_visible_in_tree()).is_true()
		for n in ["ChooseBasic", "BasicSlot", "BasicBack", "BasicChange", "ChangeBasicComplete"]:
			assert_object(_find(gs, n)).is_null()
		# The bonus card's column only where the mode offers one.
		assert_bool(pane.find_child("DraftBonus", true, false) != null).is_equal(bonus)
		# The only button under the slot is Confirm deck (the bonus column's Add aside).
		var buttons := pane.find_children("*", "GiltButton", true, false).map(func(b): return (b as Node).name)
		assert_array(buttons).is_equal(["AddBonus", "ConfirmSelections"] if bonus else ["ConfirmSelections"])


func test_confirm_deck_is_enabled_only_once_a_type_and_a_race_are_picked() -> void:
	# Arrange
	var r := await _finished()
	var gs: GameScreen = r[1]
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	var confirm := _find(gs, "ConfirmSelections") as BaseButton
	var d := CardDB.get_def(Series.default_basic())
	assert_bool(confirm.disabled).is_true()
	# Act: a Type alone
	picker.choose(String(d["type"]), "")
	# Assert
	assert_bool(confirm.disabled).is_true()
	# Act: and a Race
	picker.choose(String(d["type"]), String(d["race"]))
	# Assert
	assert_bool(confirm.disabled).is_false()


func test_confirm_deck_has_no_card_count() -> void:
	for bonus in [true, false]:
		# Arrange / Act
		var r := await _finished(bonus)
		var gs: GameScreen = r[1]
		# Assert
		assert_str((_find(gs, "ConfirmSelections") as GiltButton).text).is_equal("Confirm deck")


func test_confirm_deck_locks_the_deck_in_with_the_picked_basic() -> void:
	# Arrange
	var r := await _finished()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	var want := Series.basic_for("Fire", "Mage")
	picker.choose("Fire", "Mage")
	# Act
	(_find(gs, "ConfirmSelections") as BaseButton).pressed.emit()
	await _settle()
	# Assert: the deck is locked in with that basic unit's copies
	var s: Series = host.series
	assert_bool(bool(s.deck_ready[0])).is_true()
	var copies := int(s.cfg["draft"]["basic_copies"])
	assert_int((s.decks[0] as Array).count(want)).is_greater_equal(copies)


func test_another_type_after_choosing_changes_the_basic() -> void:
	# Arrange
	var r := await _finished()
	var gs: GameScreen = r[1]
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	picker.choose("Fire", "Mage")
	# Act
	picker.choose("Water", "Mage")
	await _settle()
	# Assert: the slot shows the new one, Confirm deck stays free
	var card := _find(gs, "BasicChosenCard") as CardWidget
	assert_int(int(card.view.get("id", -1))).is_equal(Series.basic_for("Water", "Mage"))
	assert_bool((_find(gs, "ConfirmSelections") as BaseButton).disabled).is_false()


func test_picked_basic_shows_in_your_draft_and_survives_a_rerender() -> void:
	# Arrange
	var r := await _finished()
	var gs: GameScreen = r[1]
	var want := Series.basic_for("Fire", "Mage")
	var copies := int(gs.view["draft"].get("basic_copies", 0))
	# Act
	(_find(gs, "BasicUnitPicker") as BasicUnitPicker).choose("Fire", "Mage")
	await _settle()
	# Assert: Your draft counts its copies
	assert_int((_find(gs, "YourDraft") as DeckCardGrid).tiles_of(want).size()).is_equal(copies)
	# Act: the page rebuilds (a resize, the bonus offer and back)
	gs.overlays.refresh()
	await _settle()
	# Assert: the pick is kept
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	assert_int(int(picker.chosen().get("id", -1))).is_equal(want)
	assert_bool((_find(gs, "ConfirmSelections") as BaseButton).disabled).is_false()


func test_chosen_basic_slot_has_a_subtle_shadow() -> void:
	# Arrange / Act
	var r := await _finished()
	var gs: GameScreen = r[1]
	# Assert: the slot's holder draws the subtle shadow, lighter than the picker's
	assert_object(_find(gs, "BasicChosen")).is_instanceof(DeckSelectView.SlotHolder)
	assert_float(DeckSelectView.SLOT_SHADOW.a).is_less_equal(OLD_SHADOW_A / 2.0)
	assert_float(DeckSelectView.SLOT_SHADOW_BLUR).is_less(OLD_SHADOW_BLUR)
	assert_float(DeckSelectView.SLOT_SHADOW_DY).is_less(OLD_SHADOW_DY)
