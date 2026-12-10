extends GdUnitTestSuite
## Owner, 10 Dec 2026: "Duplicating a card in the rewards screen should keep the upgrade on it, it shows it duplicated
## on the field but not on the deck view/rewards screen". The Duplicate picker shows each set of stamps apart (an
## upgraded copy can be picked as itself, with its stamps), the copy made carries the upgrade in the deck data, and the
## rewards picker and the View deck modal both draw the stamps on both copies.

const DIR := "user://test_saves_rewards_dup_upgrade"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A hot-seat series at the rewards stage after game 1, its first Unit copy holding Vitality; returns [series, index].
func _series_with_upgraded_unit() -> Array:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	var at := -1
	for i in s.decks[0].size():
		if String(CardDB.get_def(int(s.decks[0][i]))["category"]) == "unit":
			at = i
			break
	assert_int(at).is_not_equal(-1)
	s.deck_upgrades[0][at] = ["vitality"]
	return [s, at]


func _screen(s: Series) -> GameScreen:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"resume": s})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 900)
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	return gs


func _settle() -> void:
	for i in 4:
		await await_idle_frame()


func _stamped_cells(gs: GameScreen, id: int) -> Array:
	return gs.overlays.overlay_box.find_children("*", "CardWidget", true, false).filter(func(w):
		return w.has_meta("deck_group") and int((w as CardWidget).view.get("id", -1)) == id \
			and ((w as CardWidget).view.get("upgrades", []) as Array).has("vitality"))


func test_duplicating_an_upgraded_card_keeps_the_upgrade_in_the_deck_and_on_screen() -> void:
	# Arrange
	var pair := await _series_with_upgraded_unit()
	var s: Series = pair[0]
	var at: int = pair[1]
	var id := int(s.decks[0][at])
	var gs := await _screen(s)
	gs.overlays.rewards.choose_mode("duplicate")
	await _settle()
	# Assert 1: the upgraded copy is pickable as itself, its stamp drawn
	var cells := _stamped_cells(gs, id)
	assert_int(cells.size()).is_equal(1)
	# Act: duplicate it
	var cell: CardWidget = cells[0]
	cell.pressed.emit(cell)
	(gs.overlays.overlay_box.find_child("RewardConfirm", true, false) as BaseButton).pressed.emit()
	await _settle()
	# Assert 2: the deck holds two copies with Vitality
	var upgraded := 0
	for i in s.decks[0].size():
		if int(s.decks[0][i]) == id and (s.deck_upgrades[0][i] as Array).has("vitality"):
			upgraded += 1
	assert_int(upgraded).is_equal(2)
	# Assert 3: the series view's deck says so, the picker shows the stamped group twice (pips), the deck modal both
	var in_view := (gs.view["deck"] as Array).filter(func(e): return int(e["id"]) == id and (e["upgrades"] as Array).has("vitality"))
	assert_int(in_view.size()).is_equal(2)
	gs.overlays.rewards.choose_mode("duplicate")
	await _settle()
	var groups := GameRewardPanels.deck_groups(gs.view["deck"], true).filter(func(g): return int(g["id"]) == id and (g["upgrades"] as Array).has("vitality"))
	assert_int(groups.size()).is_equal(1)
	assert_int(int(groups[0]["count"])).is_equal(2)
	assert_int(_stamped_cells(gs, id).size()).is_equal(1)
	gs.overlays._show_deck()
	await _settle()
	var stamped := gs.overlays.pile_box.find_children("*", "CardWidget", true, false).filter(func(w):
		return int((w as CardWidget).view.get("id", -1)) == id and ((w as CardWidget).view.get("upgrades", []) as Array).has("vitality"))
	assert_int(stamped.size()).is_equal(2)


func test_the_chosen_list_shows_the_duplicated_copys_upgrade() -> void:
	# Arrange
	var pair := await _series_with_upgraded_unit()
	var s: Series = pair[0]
	var at: int = pair[1]
	var id := int(s.decks[0][at])
	var nm := String(CardDB.get_def(id)["name"])
	# Act
	assert_str(s.submit(0, {"t": "reward_duplicate", "deck_index": at})).is_empty()
	# Assert: the taken line names the upgrade and the chosen card carries its stamp
	var line := String((s.rewards[0]["taken"] as Array).back())
	assert_str(line).is_equal("Duplicated %s: Vitality" % nm)
	var e := ChosenReward.entry_of(line)
	assert_int(int(e["id"])).is_equal(id)
	assert_array(e["upgrades"]).is_equal(["vitality"])
	assert_str(String(GameRewardPanels.reward_kind(line)["kind"])).is_equal("duplicate")
	var plain := ChosenReward.entry_of("Duplicated %s" % nm)
	assert_int(int(plain["id"])).is_equal(id)
	assert_array(plain["upgrades"]).is_empty()
