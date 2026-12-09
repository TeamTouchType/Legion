extends GdUnitTestSuite
## Owner, 8 Dec 2026: "When you finish your draft picks, instead of showing you your deck in the middle with change
## basic/bonus card bottom right, put deck back to the bottom right like when drafting, and put the change
## basic/bonus card in the middle section and large, put the spread back behind the button bar chart icon button,
## also make the top section take up less height, make the best of X circle and the you/bot opponent cards smaller
## so there is more space for the cards at the bottom (that last point should be for the normal draft screen too)".

const DIR := "user://test_saves_fb1208_draft"
## The series header before (the 132 px dial, 16 / 14 px row padding).
const OLD_DIAL := 132.0
const OLD_ROW_PAD_Y := 14.0
const DraftHelper := preload("res://tests/helpers/draft_helper.gd")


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


## A draft screen after `picks` picks (-1: every pick made), with the default basic unit chosen when
## `choose_basic` (owner, 8 Dec 2026: the basic starts unchosen). Returns [host, gs].
func _draft(picks: int, choose_basic: bool = false) -> Array:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["Ann", "Bea"], "mode": "local"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80 and (picks < 0 or guard < picks):
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	if choose_basic:
		host.handle(0, DraftHelper.default_basic_cmd())
	await _settle()
	gs.overlays.refresh()
	await _settle()
	return [host, gs]


func test_finished_draft_shows_the_basic_unit_and_bonus_card_large_in_the_centre() -> void:
	# Arrange / Act
	var r := await _draft(-1, true)
	var gs: GameScreen = r[1]
	# Assert: both tools in the centre pane, large, inside the centre column; none left in the left panel
	var pane := _find(gs, "DraftComplete") as Control
	assert_object(pane).is_not_null()
	var basic := pane.find_child("BasicCard", true, false) as Control
	assert_object(basic).is_not_null()
	assert_vector(basic.size).is_equal(DeckSelectView.TOOLS_CARD)
	assert_object(pane.find_child("ChangeBasicComplete", true, false)).is_not_null()
	if not (gs.view["draft"].get("bonus_options", []) as Array).is_empty():
		assert_object(pane.find_child("AddBonus", true, false)).is_not_null()
		assert_vector((pane.find_child("BonusSlot", true, false) as Control).size).is_equal(DeckSelectView.TOOLS_CARD)
	var centre := gs.overlays.centre_rect(gs.overlays.overlay.frame_size(), 112.0)
	var br := basic.get_global_rect()
	assert_bool(br.position.x >= centre.position.x - 1.0 and br.end.x <= centre.end.x + 1.0).is_true()
	var left := _find(gs, "DraftCategories") as Control
	assert_object(left.find_child("ChangeBasicComplete", true, false)).is_null()
	assert_object(left.find_child("BasicCard", true, false)).is_null()
	assert_object(pane.find_child("ConfirmSelections", true, false)).is_not_null()


func test_finished_draft_without_a_basic_shows_an_empty_large_slot_and_choose_in_the_centre() -> void:
	# Arrange / Act: owner, 8 Dec 2026 - every card drafted, no basic unit chosen yet.
	var r := await _draft(-1)
	var gs: GameScreen = r[1]
	# Assert: the basic column holds an empty slot (the card's size) and Choose; the deck cannot be confirmed.
	var pane := _find(gs, "DraftComplete") as Control
	assert_object(pane).is_not_null()
	var col := pane.find_child("DraftBasic", true, false) as Control
	assert_object(col).is_not_null()
	var slot := col.find_child("BasicSlot", true, false) as Control
	assert_object(slot).is_not_null()
	assert_vector(slot.size).is_equal(DeckSelectView.TOOLS_CARD)
	assert_object(col.find_child("ChooseBasic", true, false)).is_not_null()
	assert_object(col.find_child("BasicCard", true, false)).is_null()
	assert_object(col.find_child("ChangeBasicComplete", true, false)).is_null()
	assert_bool((pane.find_child("ConfirmSelections", true, false) as BaseButton).disabled).is_true()

func test_finished_draft_keeps_your_draft_at_the_right_with_the_charts_behind_the_button() -> void:
	# Arrange
	var r := await _draft(-1)
	var gs: GameScreen = r[1]
	var sp := _find(gs, "SeriesPanel") as Control
	# Assert: Your draft (one tile per copy) in the series panel; the charts hidden until the button is pressed
	var grid := sp.find_child("YourDraft", true, false) as DeckCardGrid
	assert_object(grid).is_not_null()
	var copies := 0
	var counts := DeckSelectView.draft_counts(gs.view["draft"])
	for id in counts:
		copies += int(counts[id])
	var tiles := 0
	for id in grid.tiles_by_id:
		tiles += (grid.tiles_by_id[id] as Array).size()
	assert_int(tiles).is_equal(copies)
	assert_object(_find(gs, "DeckComposition")).is_null()
	var btn := sp.find_child("DraftChartsButton", true, false) as BaseButton
	assert_object(btn).is_not_null()
	# Act
	btn.button_pressed = true
	await _settle()
	# Assert
	assert_object(_find(gs, "DeckComposition")).is_not_null()


func test_draft_series_header_is_smaller_while_drafting_and_once_finished() -> void:
	for picks in [2, -1]:
		# Arrange / Act
		var r := await _draft(picks)
		var gs: GameScreen = r[1]
		var sp := _find(gs, "SeriesPanel") as SeriesPanel
		# Assert: a smaller dial and tighter player rows
		assert_float(sp.dial.px).is_less(OLD_DIAL * 0.75)
		for row in sp.players:
			assert_bool((row as SeriesPlayerRow).compact).is_true()
			assert_float((row as SeriesPlayerRow).pad().y).is_less(OLD_ROW_PAD_Y)
		# The drafted cards start higher up the panel than under the old header (dial 132, rows 14 px padded).
		var sec := sp.find_child("SectionYourDraft", true, false) as Control
		assert_float(sec.global_position.y - sp.global_position.y).is_less(360.0)
		gs.queue_free()
		await _settle()
