extends GdUnitTestSuite
## Owner, 9 Dec 2026 (draft screen): bigger DRAFTED gems; no before / after in the basic picker while no basic
## unit is chosen (an empty card slot the chosen card fills); the rules' gold line shows the coin icon (the gem
## before the third list of 9 Dec 2026). The picker is inline once the draft is done (third list).

const DIR := "user://test_saves_fb1209_draft"
const DraftHelper := preload("res://tests/helpers/draft_helper.gd")
## The DRAFTED gems' largest size before 9 Dec 2026 (px).
const OLD_PIP_MAX := 11.0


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


## A finished draft, the default basic unit chosen when `choose_basic` (the basic picker is inline).
## Returns [host, gs].
func _basic_picker(choose_basic: bool) -> Array:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["Ann", "Bea"], "mode": "local"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	if choose_basic:
		host.handle(0, DraftHelper.default_basic_cmd())
	await _settle()
	gs.overlays.refresh()
	return [host, gs]


func test_basic_picker_without_a_basic_hides_before_after_and_shows_an_empty_slot() -> void:
	# Arrange / Act
	var r := await _basic_picker(false)
	var gs: GameScreen = r[1]
	# Assert: no now / after cards; an empty card-sized slot, no card in it yet
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	assert_object(picker).is_not_null()
	assert_bool((picker.find_child("Preview", true, false) as Control).is_visible_in_tree()).is_false()
	var slot := _find(gs, "BasicEmptySlot") as Control
	assert_object(slot).is_not_null()
	assert_bool(slot.is_visible_in_tree()).is_true()
	assert_vector(slot.size).is_equal(BasicUnitPicker.CARD)
	assert_bool((_find(gs, "BasicChosen") as Control).is_visible_in_tree()).is_false()


func test_basic_picker_without_a_basic_shows_the_card_once_type_and_race_are_picked() -> void:
	# Arrange
	var r := await _basic_picker(false)
	var gs: GameScreen = r[1]
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	var d := CardDB.get_def(Series.default_basic())
	# Act: a Type alone fills nothing
	picker.choose(String(d["type"]), "")
	await _settle()
	assert_bool((_find(gs, "BasicChosen") as Control).is_visible_in_tree()).is_false()
	# Act: then a Race
	picker.choose(String(d["type"]), String(d["race"]))
	await _settle()
	# Assert: the chosen card stands where the slot was; still no before / after
	var card := _find(gs, "BasicChosenCard") as CardWidget
	assert_bool(card.is_visible_in_tree()).is_true()
	assert_int(int(card.view.get("id", -1))).is_equal(Series.default_basic())
	assert_bool((_find(gs, "BasicEmptySlot") as Control).is_visible_in_tree()).is_false()
	assert_bool((picker.find_child("Preview", true, false) as Control).is_visible_in_tree()).is_false()
	assert_bool((_find(gs, "ConfirmSelections") as BaseButton).disabled).is_false()


func test_basic_picker_with_a_basic_shows_it_in_the_slot_without_before_after() -> void:
	# Arrange / Act: third list of 9 Dec 2026 - no separate Change step, so no before / after either
	var r := await _basic_picker(true)
	var gs: GameScreen = r[1]
	# Assert
	var picker := _find(gs, "BasicUnitPicker") as BasicUnitPicker
	assert_bool((picker.find_child("Preview", true, false) as Control).is_visible_in_tree()).is_false()
	var card := _find(gs, "BasicChosenCard") as CardWidget
	assert_bool(card.is_visible_in_tree()).is_true()
	assert_int(int(card.view.get("id", -1))).is_equal(Series.default_basic())


func test_drafted_gems_are_bigger_for_a_short_draft_and_fit_a_long_one() -> void:
	for total in [4, 12, 24]:
		# Arrange
		var l: DeckSelectView.CategoryList = auto_free(DeckSelectView.CategoryList.new())
		l.size = Vector2(330, 800)
		# Act
		l.set_progress(1, total)
		add_child(l)
		await await_idle_frame()
		# Assert: the campaign's 4 picks at the largest size, 12 bigger than before, every row inside the wallet
		var p := l.find_child("DraftPips", true, false) as DeckSelectView.SpreadPips
		if total == 4:
			assert_float(p.pip_px).is_equal(DeckSelectView.DRAFT_PIP_MAX)
		if total == 12:
			assert_float(p.pip_px).is_greater(OLD_PIP_MAX)
		assert_float(p.custom_minimum_size.x).is_less_equal(250.0)
		assert_float(p.step() * (total - 1) + p.pip_px).is_less_equal(p.size.x + 0.5)


func test_rules_show_reward_gold_with_the_coin_icon() -> void:
	# Arrange / Act
	var rules := DeckSelectView.mode_rules()
	# Assert
	var gold: Array = rules.filter(func(r): return String(r[1]).contains("gold"))
	assert_int(gold.size()).is_equal(1)
	assert_str(String(gold[0][0])).is_equal("coins")
