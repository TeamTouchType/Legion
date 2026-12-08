extends GdUnitTestSuite
## Owner feedback of 7 Dec 2026 on the series screens (design/ui-feedback-2026-12-07.md), through real local
## series on the match screen:
## - RW1: a click on a Draft a card banner drafts it (no Select / Confirm); the three cards show in the rewards
##   page's centre, in the banners' place, the footer where it was.
## - RW2: the next game's "Waiting for <opponent> to ready up" modal is its real height from its first frame.
## - O12 / O25: the View deck modal shows one card per copy (no copy dots) under the Main deck / Extra deck
##   headers.
## - O27: the rewards wait has no tags under its line.
## - O28: the series panel's Chosen list shows each reward as a small card with its change badge.
## - O24: once drafting is done the basic unit (Change) and the bonus card (Add) are in the left panel; Your Deck
##   shows one card per copy.
## - DR1: Your Deck's series panel shows the deck's composition charts.
## Story: design/ui-feedback-2026-12-07.md RW1 RW2 O12 O24 O25 O27 O28 DR1.

const DIR := "user://test_saves_fb1207_draft"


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


func _screen(host: LocalHost) -> GameScreen:
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	return gs


func _settle() -> void:
	for i in 4:
		await await_idle_frame()


func _find(gs: GameScreen, n: String) -> Node:
	return gs.overlays.overlay_box.find_child(n, true, false)


## A draft series's screen with every card of seat 0 drafted.
func _complete_draft() -> Array:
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
	await _settle()
	gs.overlays.refresh()
	await _settle()
	return [host, gs]


# ---------------------------------------------------------------- RW1

func test_rw1_a_click_on_a_banner_drafts_it_without_a_confirm_button() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	UIStyle.reduce_motion = true   # the first screen loads the settings, which may turn it off
	var left := int(s.rewards[0]["left"])
	# Assert: no Draft button under the banners
	assert_object(_find(gs, "RewardConfirm")).is_null()
	# Act: one click on the Spell banner
	(_find(gs, "Type_spell") as CategoryBanner).picked.emit()
	await _settle()
	# Assert: the cost is spent and three Spells are offered
	assert_str(String(s.rewards[0]["pending_kind"])).is_equal("draft")
	assert_int(int(s.rewards[0]["left"])).is_equal(left - GameRewardPanels.cost_of("draft", gs.view["rewards"]))
	var offer := _find(gs, "DraftOffer") as SpoilsOffer
	assert_object(offer).is_not_null()
	assert_int(offer.cards.size()).is_equal(3)
	for w in offer.cards:
		assert_str(String((w as CardWidget).view.get("category", ""))).is_equal("spell")


func test_rw1_the_offer_shows_in_the_centre_of_the_same_page() -> void:
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	var foot_before := (_find(gs, "RewardsFooter") as Control).get_global_rect()
	# Act
	(_find(gs, "Type_unit") as CategoryBanner).picked.emit()
	await _settle()
	# Assert: the rewards list (locked) and the series panel stay; the offer is in the centre pane; the footer
	# has not moved; the title names the offer.
	assert_object(_find(gs, "RewardMenu")).is_not_null()
	assert_object(_find(gs, "SeriesPanel")).is_not_null()
	var pane := _find(gs, "RewardPane") as Control
	assert_bool(pane.is_ancestor_of(_find(gs, "DraftOffer"))).is_true()
	var foot_after := (_find(gs, "RewardsFooter") as Control).get_global_rect()
	assert_float(foot_after.position.y).is_equal_approx(foot_before.position.y, 1.0)
	var title := (_find(gs, "PageHeader") as Node).find_child("Title", true, false) as Control
	assert_object(title).is_not_null()
	for row in gs.overlays.overlay_box.find_children("Reward_*", "RewardRow", true, false):
		var rr := row as RewardRow
		assert_bool(rr.selected or rr.disabled).is_true()


func test_rw1_claiming_an_offered_card_brings_the_banners_back() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	(_find(gs, "Type_unit") as CategoryBanner).picked.emit()
	await _settle()
	var offer := _find(gs, "DraftOffer") as SpoilsOffer
	var id := int((offer.cards[0] as CardWidget).view["id"])
	# Act
	offer.card_claimed.emit(0)
	await _settle()
	# Assert
	assert_bool(s.decks[0].has(id)).is_true()
	assert_object(_find(gs, "DraftOffer")).is_null()
	assert_object(_find(gs, "Type_unit")).is_not_null()


func test_rw1_a_banner_cannot_draft_without_the_picks() -> void:
	# Arrange: the view says no pick is left.
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	gs.view["rewards"]["left"] = 0
	# Act
	var ok := gs.overlays.rewards.draft_category("unit")
	await _settle()
	# Assert: nothing sent
	assert_bool(ok).is_false()
	assert_str(String(s.rewards[0].get("pending_kind", ""))).is_equal("")


func test_rw1_with_motion_the_banners_leave_before_the_draft_is_sent() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	UIStyle.reduce_motion = false
	# Act
	(_find(gs, "Type_trap") as CategoryBanner).picked.emit()
	# Assert: held while the banners leave (the chosen one lit), then sent; a second click meanwhile is ignored
	assert_bool(gs.overlays.rewards.folding()).is_true()
	assert_bool((_find(gs, "Type_trap") as CategoryBanner).selected).is_true()
	assert_bool(gs.overlays.rewards.draft_category("unit")).is_false()
	assert_str(String(s.rewards[0].get("pending_kind", ""))).is_equal("")
	await get_tree().create_timer(UIStyle.dur(GameRewardPanels.BANNER_EXIT) + 0.4).timeout
	await _settle()
	assert_str(String(s.rewards[0]["pending_kind"])).is_equal("draft")
	assert_str(String(s.rewards[0]["offer_type"])).is_equal("trap")
	assert_object(_find(gs, "DraftOffer")).is_not_null()


# ---------------------------------------------------------------- RW2

func test_rw2_the_ready_up_wait_is_its_real_height_from_the_first_frame() -> void:
	# Arrange: Ann won game 1, both finished rewards, Ann pressed Ready up (Bea has not).
	var s := Series.new()
	s.setup({"seed": 22, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(1, {"t": "concede"})
	s.submit(0, {"t": "reward_finish"})
	s.submit(1, {"t": "reward_finish"})
	s.submit(0, {"t": "start_duel"})
	var gs := await _screen(_host(s))
	assert_int(gs.overlays.overlay_box.find_children("*", "WaitPlate", true, false).size()).is_equal(1)
	var panel := gs.overlays.overlay.modal_panel
	var settled := panel.size.y
	# Act: a fresh build, measured before any frame lays it out (the frame the owner saw)
	gs.overlays.refresh()
	var first := panel.size.y
	# Assert: the same height as once settled (it was over 1300 px for one frame)
	assert_float(first).is_equal_approx(settled, 2.0)
	assert_float(first).is_less(600.0)
	await _settle()
	assert_float(panel.size.y).is_equal_approx(settled, 2.0)


# ---------------------------------------------------------------- O2

func test_o2_series_result_is_centred_on_the_whole_window() -> void:
	# Arrange: Bea wins games 1 and 2 (Ann concedes); a window wider than the design.
	var s := Series.new()
	s.setup({"seed": 22, "best_of": 3, "deck_mode": "starter", "names": ["Ann", "Bea"], "mode": "local"})
	s.submit(0, {"t": "pick_starter", "index": 0})
	s.submit(1, {"t": "pick_starter", "index": 1})
	s.submit(0, {"t": "concede"})
	s.submit(0, {"t": "reward_finish"})
	s.submit(1, {"t": "reward_finish"})
	s.submit(0, {"t": "first_player", "who": 0})
	s.submit(0, {"t": "start_duel"})
	s.submit(1, {"t": "start_duel"})
	s.submit(0, {"t": "concede"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1777, 1000)
	add_child(gs)
	await gs.attach(_host(s).seats[0])
	await _settle()
	# Assert: the series result modal, centred on the screen (not on the field between the side panels)
	assert_str(String(gs.view["stage"])).is_equal(Series.STAGE_OVER)
	var page := gs.overlays.overlay
	assert_str(page.mode).is_equal("modal")
	assert_bool(page.get_global_rect().is_equal_approx(gs.get_global_rect())).is_true()
	var c := page.modal_panel.get_global_rect().get_center()
	assert_vector(c).is_equal_approx(gs.get_global_rect().get_center(), Vector2(1.5, 1.5))


# ---------------------------------------------------------------- O12 / O25

func test_o12_o25_view_deck_shows_one_card_per_copy_under_main_and_extra_headers() -> void:
	# Arrange
	var s := _series_at_rewards()
	var gs := await _screen(_host(s))
	var deck: Array = gs.view["deck"]
	# Act
	gs.overlays._show_deck()
	await _settle()
	# Assert
	var m := gs.overlays.pile_box as Control
	assert_int(m.find_children("*", "CardWidget", true, false).size()).is_equal(deck.size())
	assert_array(m.find_children("Copies", "", true, false)).is_empty()
	assert_array(m.find_children("*", "GiltPips", true, false)).is_empty()
	# G8: readable cards; the modal's list scrolls.
	assert_float((m.find_children("*", "CardWidget", true, false)[0] as Control).size.x).is_greater_equal(CardBrowser.READABLE_W)
	assert_object(m.find_child("DeckGrid", true, false) as ScrollContainer).is_not_null()
	var main := m.find_child("MainDeck", true, false) as Control
	assert_object(main).is_not_null()
	var n_extra := deck.filter(func(c): return DeckStore.is_extra(int(c["id"]))).size()
	var main_n := int((main.find_child("Value", true, false) as Label).text)
	assert_int(main_n).is_equal(deck.size() - n_extra)
	var extra := m.find_child("ExtraDeck", true, false) as Control
	if n_extra > 0:
		assert_int(int((extra.find_child("Value", true, false) as Label).text)).is_equal(n_extra)
	else:
		assert_object(extra).is_null()


func test_o12_copy_entries_repeat_each_copy_in_catalogue_order() -> void:
	var a := Series.card_summary(71)
	var b := Series.card_summary(13)
	var cards := [a.merged({"deck_index": 0, "upgrades": []}), b.merged({"deck_index": 1, "upgrades": ["economy"]}),
		a.merged({"deck_index": 2, "upgrades": []}), b.merged({"deck_index": 3, "upgrades": []})]
	var out := GameSeriesOverlay.copy_entries(cards)
	assert_int(out.size()).is_equal(4)
	for e in out:
		assert_int(int(e["count"])).is_equal(1)
	# Copies of a card side by side, the plain copy before the upgraded one.
	var ids := out.map(func(e): return int(e["id"]))
	assert_int(ids[0]).is_equal(ids[1])
	assert_int(ids[2]).is_equal(ids[3])
	var bs := out.filter(func(e): return int(e["id"]) == 13)
	assert_array(bs[0]["upgrades"]).is_empty()
	assert_array(bs[1]["upgrades"]).is_equal(["economy"])


# ---------------------------------------------------------------- O27 / O28

func test_o27_rewards_wait_has_no_tags_under_its_line() -> void:
	# Arrange: Ann drafted a card and finished.
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	host.handle(0, {"t": "reward_type", "category": "unit"})
	await _settle()
	host.handle(0, {"t": "reward_add", "index": 0})
	host.handle(0, {"t": "reward_finish"})
	await _settle()
	# Assert
	var wait := _find(gs, "RewardsWait") as Control
	assert_object(wait).is_not_null()
	assert_array(wait.find_children("*", "LedgerChip", true, false)).is_empty()
	assert_array(wait.find_children("*", "ChosenReward", true, false)).is_empty()
	assert_object(wait.find_child("RewardsChosen", true, false)).is_null()
	# The rewards still show in the series panel.
	assert_int((_find(gs, "SeriesPanel") as Node).find_children("*", "ChosenReward", true, false).size()).is_equal(1)


func test_o28_chosen_shows_each_reward_as_a_card_with_its_change_badge() -> void:
	# Arrange
	var s := _series_at_rewards()
	var host := _host(s)
	var gs := await _screen(host)
	host.handle(0, {"t": "reward_type", "category": "unit"})
	await _settle()
	var drafted := int(s.rewards[0]["offer"][0])
	host.handle(0, {"t": "reward_add", "index": 0})
	var removed := int(s.decks[0][0])
	host.handle(0, {"t": "reward_remove", "deck_index": 0, "card_id": removed})
	await _settle()
	# Assert: the Chosen section holds two small cards, no chips; added then removed
	var sp := _find(gs, "SeriesPanel") as Node
	assert_array(sp.find_children("*", "LedgerChip", true, false)).is_empty()
	var chosen := sp.find_children("*", "ChosenReward", true, false)
	assert_int(chosen.size()).is_equal(2)
	var c0 := chosen[0] as ChosenReward
	var c1 := chosen[1] as ChosenReward
	assert_int(int(c0.card.view.get("id", -1))).is_equal(drafted)
	assert_str(String(c0.entry["change"])).is_equal("added")
	assert_object(c0.find_child("Badge_added", true, false)).is_not_null()
	assert_int(int(c1.card.view.get("id", -1))).is_equal(removed)
	assert_object(c1.find_child("Badge_removed", true, false)).is_not_null()
	# Owner, 8 Dec 2026: cards two to a row, filling the panel's width; no Games list in the panel
	assert_float(c0.size.x * 2.0 + GameRewardPanels.CHOSEN_GAP.x).is_less_equal(SeriesPanel.INNER_W)
	assert_float(c0.size.x * 3.0 + GameRewardPanels.CHOSEN_GAP.x * 2.0).is_greater(SeriesPanel.INNER_W)
	assert_object(sp.find_child("SectionGames", true, false)).is_null()


# ---------------------------------------------------------------- O24 / DR1

func test_o24_change_basic_and_add_bonus_move_into_the_left_panel() -> void:
	# Arrange
	var r := await _complete_draft()
	var gs: GameScreen = r[1]
	# Assert
	var left := _find(gs, "DraftCategories") as Control
	assert_object(left.find_child("ChangeBasicComplete", true, false)).is_not_null()
	assert_object(left.find_child("BasicCard", true, false)).is_not_null()
	if not (gs.view["draft"].get("bonus_options", []) as Array).is_empty():
		assert_object(left.find_child("AddBonus", true, false)).is_not_null()
	assert_bool((left.find_child("Wallet", true, false) as Control).visible).is_false()
	var pane := _find(gs, "DraftComplete") as Control
	assert_object(pane.find_child("ChangeBasicComplete", true, false)).is_null()
	assert_object(pane.find_child("BasicCard", true, false)).is_null()
	assert_object(pane.find_child("BonusSlot", true, false)).is_null()


func test_o24_your_deck_shows_one_card_per_copy_across_the_centre() -> void:
	# Arrange
	var r := await _complete_draft()
	var gs: GameScreen = r[1]
	var picked: Array = gs.view["draft"]["picked"]
	# Assert
	var pane := _find(gs, "DraftComplete") as Control
	var cards := pane.find_children("*", "CardWidget", true, false)
	assert_int(cards.size()).is_equal(picked.size())
	assert_array(pane.find_children("*", "GiltPips", true, false)).is_empty()
	# G8: readable cards across the whole centre (the deck scrolls when it does not fit).
	assert_float((cards[0] as Control).size.x).is_greater_equal(CardBrowser.READABLE_W)
	var centre := gs.overlays.centre_rect(gs.overlays.overlay.frame_size(), 112.0)
	for c in cards:
		var cr := (c as Control).get_global_rect()
		assert_bool(cr.position.x >= centre.position.x - 2.0 and cr.end.x <= centre.end.x + 2.0).is_true()


func test_dr1_your_deck_shows_the_composition_charts_at_the_right() -> void:
	# Arrange
	var r := await _complete_draft()
	var gs: GameScreen = r[1]
	# Assert: in the series panel, fed with every copy of the deck (drafted cards and basic units)
	var sp := _find(gs, "SeriesPanel") as Control
	var charts := sp.find_child("DeckComposition", true, false) as DeckCompositionCharts
	assert_object(charts).is_not_null()
	var counts := DeckSelectView.draft_counts(gs.view["draft"])
	var copies := 0
	for id in counts:
		copies += int(counts[id])
	assert_int(charts.entries("category").reduce(func(acc, e): return acc + int(e[1]), 0)).is_equal(copies)
	assert_bool(sp.get_global_rect().encloses(charts.get_global_rect())).is_true()
	# Not on the offer pages: Change basic units shows Your draft instead.
	(_find(gs, "ChangeBasicComplete") as BaseButton).pressed.emit()
	await _settle()
	assert_object(_find(gs, "DeckComposition")).is_null()


func test_drafting_has_the_deck_builders_chart_button_for_the_composition() -> void:
	# Owner (7 Dec 2026): while drafting, the deck view's chart button brings up the draft's composition charts.
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 33, "best_of": 3, "deck_mode": "draft", "names": ["Ann", "Bea"], "mode": "local"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	await _settle()
	for i in 3:
		host.handle(0, {"t": "draft_pick", "index": 0})
	await _settle()
	gs.overlays.refresh()
	await _settle()
	# Arrange: the button sits by "Your draft"; the charts are hidden.
	var btn := _find(gs, "DraftChartsButton") as BaseButton
	assert_object(btn).is_not_null()
	assert_object(btn.get_parent()).is_same(_find(gs, "SectionYourDraft"))
	assert_object(_find(gs, "DeckComposition")).is_null()
	# Act: press it.
	btn.button_pressed = true
	await _settle()
	# Assert: the composition of the cards drafted so far shows over Your draft, inside the series panel.
	var charts := _find(gs, "DeckComposition") as DeckCompositionCharts
	assert_object(charts).is_not_null()
	var counts := DeckSelectView.draft_counts(gs.view["draft"])
	var copies := 0
	for id in counts:
		copies += int(counts[id])
	assert_int(charts.entries("category").reduce(func(acc, e): return acc + int(e[1]), 0)).is_equal(copies)
	var stack := _find(gs, "DraftStack") as Control
	assert_bool(stack.get_global_rect().grow(1.0).encloses((_find(gs, "DraftChartsOverlay") as Control).get_global_rect())).is_true()
	# Another pick re-renders the page: the charts stay up, now counting the new card.
	host.handle(0, {"t": "draft_pick", "index": 0})
	await _settle()
	gs.overlays.refresh()
	await _settle()
	assert_bool((_find(gs, "DraftChartsButton") as BaseButton).button_pressed).is_true()
	charts = _find(gs, "DeckComposition") as DeckCompositionCharts
	assert_int(charts.entries("category").reduce(func(acc, e): return acc + int(e[1]), 0)).is_equal(copies + 1)
	# Pressed again: hidden.
	(_find(gs, "DraftChartsButton") as BaseButton).button_pressed = false
	await _settle()
	assert_object(_find(gs, "DeckComposition")).is_null()
