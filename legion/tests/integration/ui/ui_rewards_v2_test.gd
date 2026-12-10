extends GdUnitTestSuite
## Rewards v2 on the real series and match screen (owner, 24 Nov 2026; design/quick-specs/
## rewards-v2-upgrades.md): the reward list beside one centre column, every reward fitting the page
## without it scrolling (1600x900 and 1280x720), Add a card's list holding exactly the pool, and the
## Duplicate, Upgrade (copy, roll, pick) and Add flows reaching the deck. Also the draft bonus card's
## slot / card states and the deck popup's stamps.

const DIR := "user://test_saves_rewards_v2"


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	UIStyle.reduce_motion = true


func after_test() -> void:
	UIStyle.reduce_motion = false
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


## A hot-seat series at the rewards stage after game 1 (seat 1 won), before any screen sees it.
func _series_at_rewards() -> Series:
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	return s


func _host(s: Series) -> LocalHost:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"resume": s})
	return host


func _screen(host: LocalHost, sz: Vector2 = Vector2(1600, 900)) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = sz
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 4:
		await await_idle_frame()
	return gs


func _settle() -> void:
	for i in 4:
		await await_idle_frame()


func _rows(gs: GameScreen) -> Array:
	return gs.overlays.overlay_box.find_children("Reward_*", "RewardRow", true, false)


func _confirm(gs: GameScreen) -> BaseButton:
	return gs.overlays.overlay_box.find_child("RewardConfirm", true, false) as BaseButton


func _deck_cells(gs: GameScreen) -> Array:
	return gs.overlays.overlay_box.find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("deck_group"))


## True when the open reward fits the page's centre column (the page itself never scrolls).
func _fits(gs: GameScreen) -> bool:
	var stage := gs.overlays.overlay_box.find_child("RewardStage", false, false) as Control
	return stage != null and stage.get_combined_minimum_size().y <= stage.size.y + 1.0


func test_rewards_list_is_every_reward_in_order_with_draft_open() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	# Act
	var rows := _rows(gs)
	# Assert
	# Every reward but the campaign's own: Heal (a rest's; owner, 8 Dec 2026) and Claim reward (a won fight's, batch 4).
	assert_array(rows.map(func(r): return (r as RewardRow).key)).is_equal(GameRewardPanels.REWARDS.map(func(r): return r[0]).filter(func(k): return not (k in GameRewardPanels.CAMPAIGN_ONLY)))
	assert_bool((rows[0] as RewardRow).selected).is_true()
	assert_int(rows.filter(func(r): return (r as RewardRow).selected).size()).is_equal(1)
	assert_object(gs.overlays.overlay_box.find_child("RewardPane", true, false)).is_not_null()


func test_opponent_done_is_a_tick_on_their_seat_plate_not_a_line() -> void:
	# Arrange: Bea has finished her rewards.
	var s := _series_at_rewards()
	s.submit(1, {"t": "reward_finish"})
	var gs := await _screen(_host(s))
	# Act
	var ticks := gs.overlays.overlay_box.find_children("ReadyTick", "", true, false)
	var texts := gs.overlays.overlay_box.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	# Assert
	assert_int(ticks.size()).is_equal(1)
	assert_bool(texts.any(func(t): return String(t).contains("finished choosing"))).is_false()


func test_every_pane_fits_the_modal_at_both_window_sizes() -> void:
	for sz in [Vector2(1600, 900), Vector2(1280, 720)]:
		# Arrange
		var s := _series_at_rewards()
		var gs := await _screen(_host(s), sz)
		for key in ["draft", "add", "duplicate", "upgrade", "remove", "basic", "extra_basic"]:
			# Act
			gs.overlays.rewards.choose_mode(key)
			await _settle()
			# Assert
			assert_str(gs.overlays.rewards.mode).override_failure_message("%s at %s" % [key, sz]).is_equal(key)
			assert_bool(_fits(gs)).override_failure_message("%s overflows at %s" % [key, sz]).is_true()
		gs.queue_free()
		await _settle()


func test_draft_card_categories_are_banners_side_by_side_at_both_window_sizes() -> void:
	# Gilt (5 Dec 2026, reward-screen.png): the card categories are tall banners in one row, the first chosen.
	for sz in [Vector2(1600, 900), Vector2(1280, 720)]:
		# Arrange
		var s := _series_at_rewards()
		var gs := await _screen(_host(s), sz)
		# Act
		var pane := gs.overlays.overlay_box.find_child("RewardPane", true, false) as Control
		var banners := pane.find_children("Type_*", "", true, false)
		# Assert: one banner per type, same size, side by side inside the centre; none lit (RW1, 7 Dec 2026: a
		# click drafts, there is no selection).
		assert_int(banners.size()).is_equal((gs.view["rewards"]["types"] as Array).size())
		assert_bool(banners.all(func(b): return b is CategoryBanner)).is_true()
		assert_bool(banners.any(func(b): return (b as CategoryBanner).selected)).is_false()
		for k in banners.size():
			var r := (banners[k] as Control).get_global_rect()
			assert_bool(pane.get_global_rect().grow(1.0).encloses(Rect2(r.position.x, pane.get_global_rect().position.y, r.size.x, 1))).override_failure_message(str(sz)).is_true()
			if k > 0:
				assert_float(r.position.x).is_greater((banners[k - 1] as Control).get_global_rect().end.x)
				assert_vector(r.size).is_equal((banners[0] as Control).size)
		gs.queue_free()
		await _settle()


func test_choosing_a_card_type_offers_three_cards() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	var banner := gs.overlays.overlay_box.find_child("Type_unit", true, false) as CategoryBanner
	# Act: one click on the Unit banner (RW1: it drafts at once).
	banner.picked.emit()
	await _settle()
	# Assert
	assert_str(String(s.rewards[0]["pending_kind"])).is_equal("draft")
	assert_int(gs.overlays.overlay_box.find_children("*", "CardWidget", true, false).filter(func(w): return w.has_meta("reward_offer")).size()).is_equal(3)


func test_add_a_card_lists_exactly_the_pool_and_adds_the_pick() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	var rw := gs.overlays.rewards
	rw.choose_mode("add")
	await _settle()
	var b: CardBrowser = rw._browser
	var pool: Array = gs.view["rewards"]["choose_ids"]
	assert_int(b.visible_count()).is_equal(pool.size())
	assert_bool(_confirm(gs).disabled).is_true()
	var id := int(b.visible_ids()[0])
	var before: int = s.decks[0].count(id)
	# Act
	b.select(id)
	_confirm(gs).pressed.emit()
	await _settle()
	# Assert
	assert_int(s.decks[0].count(id)).is_equal(before + 1)
	assert_int(int(s.rewards[0]["left"])).is_equal(int(s.cfg["rewards_per_game"]) - GameRewardPanels.cost_of("add", gs.view["rewards"]))


func test_add_a_card_list_survives_a_rebuild() -> void:
	# Arrange: the list is built once; a re-render (the opponent finishing) must reuse it.
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	gs.overlays.rewards.choose_mode("add")
	await _settle()
	var first: CardBrowser = gs.overlays.rewards._browser
	# Act
	host.handle(1, {"t": "reward_finish"})
	await _settle()
	# Assert
	assert_object(gs.overlays.rewards._browser).is_same(first)
	assert_bool(first.is_visible_in_tree()).is_true()


func test_duplicate_a_card_adds_a_plain_copy() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	gs.overlays.rewards.choose_mode("duplicate")
	await _settle()
	var cell: CardWidget = _deck_cells(gs)[1]
	var id := int(cell.view["id"])
	var before: int = s.decks[0].count(id)
	# Act
	cell.pressed.emit(cell)
	_confirm(gs).pressed.emit()
	await _settle()
	# Assert
	assert_int(s.decks[0].count(id)).is_equal(before + 1)
	assert_int(int(s.rewards[0]["left"])).is_equal(200)   # 400 gold - 200 (owner, 8 Dec 2026: points are gold)


func test_upgrade_a_card_rolls_three_stamps_and_the_pick_reaches_the_copy() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	gs.overlays.rewards.choose_mode("upgrade")
	await _settle()
	assert_bool(_confirm(gs).disabled).is_true()
	var cell: CardWidget = _deck_cells(gs)[0]
	# Act: pick a copy and Upgrade; the roll replaces the grid.
	cell.pressed.emit(cell)
	_confirm(gs).pressed.emit()
	await _settle()
	var choices := gs.overlays.overlay_box.find_children("Stamp_*", "", true, false)
	assert_int(choices.size()).is_equal(3)
	assert_bool(_rows(gs).all(func(r): return (r as RewardRow).selected or (r as RewardRow).disabled)).is_true()
	assert_bool((gs.overlays.overlay_box.find_child("FinishRewards", true, false) as BaseButton).disabled).is_true()
	var key := String((choices[1] as Node).name).trim_prefix("Stamp_")
	choices[1].emit_signal("pressed")
	await _settle()
	# Assert
	var all_ups: Array = []
	for u in s.deck_upgrades[0]:
		all_ups.append_array(u)
	assert_bool(key in all_ups).is_true()
	assert_str(String(s.rewards[0].get("pending_kind", ""))).is_equal("")


func test_deck_popup_shows_upgraded_copies_apart_with_their_stamps() -> void:
	# Arrange: one copy of the deck's first card holds Economy.
	var s := _series_at_rewards()
	s.deck_upgrades[0][0] = ["economy"]
	var gs := await _screen(_host(s))
	# Act
	gs.overlays._show_deck()
	await _settle()
	# Assert
	var stamped := gs.overlays.pile_box.find_children("*", "CardWidget", true, false).filter(func(w): return not (w as CardWidget).view.get("upgrades", []).is_empty())
	assert_int(stamped.size()).is_equal(1)
	assert_array((stamped[0] as CardWidget).view["upgrades"]).is_equal(["economy"])


func test_out_of_reach_rewards_are_greyed_with_100_gold_left() -> void:
	# Arrange: Duplicate a card (200 gold) and Remove a card (100) leave 100 gold.
	var s := _series_at_rewards()
	s.submit(0, {"t": "reward_duplicate", "deck_index": 0})
	s.submit(0, {"t": "reward_remove", "deck_index": 0})
	var gs := await _screen(_host(s))
	# Act
	var rows := {}
	for r in _rows(gs):
		rows[(r as RewardRow).key] = r
	# Assert
	assert_int(int(gs.view["rewards"]["left"])).is_equal(100)
	for k in ["add", "duplicate", "upgrade"]:
		assert_bool((rows[k] as RewardRow).disabled).override_failure_message(k).is_true()
	for k in ["draft", "remove"]:
		assert_bool((rows[k] as RewardRow).disabled).override_failure_message(k).is_false()


func test_draft_bonus_column_offers_a_slot_then_the_card_with_remove() -> void:
	# Arrange
	var v: DeckSelectView = DeckSelectView.new(null)
	var dr := {"bonus_options": [82, 83], "bonus": -1}
	# Act
	var empty: Control = auto_free(v.bonus_column(dr))
	dr["bonus"] = 82
	var taken: Control = auto_free(v.bonus_column(dr))
	# Assert
	assert_object(empty.find_child("BonusSlot", true, false)).is_not_null()
	assert_str((empty.find_child("AddBonus", true, false) as GiltButton).text).is_equal("Add")   # O24: under its BONUS CARD caption
	assert_object(taken.find_child("BonusCard", true, false)).is_not_null()
	assert_object(taken.find_child("AddBonus", true, false)).is_null()
	assert_str((taken.find_child("RemoveBonus", true, false) as GiltButton).text).is_equal("Remove")
	assert_object(v.bonus_column({})).is_null()


## Owner, 10 Dec 2026: the rewards page's series panel is smaller (the compact dial and player rows) and names you by
## your profile name, not "You".
func test_rewards_series_panel_is_compact_and_shows_your_name() -> void:
	# Arrange: a bot series at the rewards stage, with a chosen profile name.
	PlayerProfile.path_override = "user://test_rewards_v2_profile.cfg"
	PlayerProfile.reset_cache()
	PlayerProfile.save("Ann", "")
	var s := Series.new()
	s.setup({"seed": 31, "best_of": 3, "deck_mode": "starter", "names": ["Player 1", "Bot"], "mode": "bot"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	var gs := await _screen(_host(s))
	# Act
	var sp := gs.overlays.overlay_box.find_child("SeriesPanel", true, false) as SeriesPanel
	# Assert
	assert_object(sp).is_not_null()
	assert_float(sp.dial.px).is_equal(SeriesPanel.COMPACT_DIAL)
	assert_bool((sp.players[0] as SeriesPlayerRow).compact).is_true()
	assert_str((sp.players[0] as SeriesPlayerRow).name_label.text).is_equal("Ann")
	DirAccess.remove_absolute(PlayerProfile.path_override)
	PlayerProfile.path_override = ""
	PlayerProfile.reset_cache()
