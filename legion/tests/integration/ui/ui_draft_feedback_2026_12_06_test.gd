extends GdUnitTestSuite
## Owner feedback of 6 Dec 2026 on the pre-series draft (design/ui-feedback-2026-12-06.md P1-P19) through a
## real local draft series on the match screen: the "Draft" title and the cog (P1, P16), no eyebrows (P2), a
## click claims (P8), Change basic units only from Your Deck (P9), the bonus offer only from Your Deck with
## Back (P10), Your draft as small cards (P5), no scores before the first game but on the rewards (P6), Your
## Deck's groups (P17), and the locked-in wait's whole deck (P18).
## Story: design/ui-feedback-2026-12-06.md P1-P19.

const DIR := "user://test_saves_draft_1206"
const DraftHelper := preload("res://tests/helpers/draft_helper.gd")


func before_test() -> void:
	SeriesStore.DIR = DIR
	DirAccess.make_dir_recursive_absolute(DIR)


func after_test() -> void:
	for fn in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, fn])


func _screen(deck_mode: String = "draft") -> Array:
	var host: LocalHost = auto_free(LocalHost.new())
	add_child(host)
	host.start({"seed": 33, "best_of": 3, "deck_mode": deck_mode, "names": ["Ann", "Bea"], "mode": "local"})
	var gs: GameScreen = auto_free(GameScreen.new())
	gs.size = Vector2(1600, 1000)
	add_child(gs)
	await gs.attach(host.seats[0])
	for i in 4:
		await await_idle_frame()
	return [host, gs]


func _find(gs: GameScreen, n: String) -> Node:
	return gs.overlays.overlay_box.find_child(n, true, false)


## Drafts every card of seat 0 at the host and lets the screen catch up.
func _complete(host: LocalHost, gs: GameScreen) -> void:
	var guard := 0
	while not host.series.draft_complete(0) and guard < 80:
		host.handle(0, {"t": "draft_pick", "index": 0})
		guard += 1
	for i in 3:
		await await_idle_frame()
	gs.overlays.refresh()


func _texts(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)


# ---------------------------------------------------------------- P1 / P2 / P16

func test_p1_p16_top_bar_says_draft_with_a_cog_and_no_crumb() -> void:
	# Arrange
	var r := await _screen()
	var gs: GameScreen = r[1]
	var page := gs.overlays.overlay
	# Assert
	var title := page.top_bar.find_child("TitleLabel", true, false) as Label
	assert_str(title.text).is_equal("DRAFT")
	assert_bool(page.cog.is_visible_in_tree()).is_true()
	assert_bool(page.top_bar.back_button.is_visible_in_tree()).is_false()
	assert_bool(_texts(page.top_bar).any(func(t): return String(t).begins_with("Best of"))).is_false()


func test_p16_the_cog_opens_the_in_game_menu() -> void:
	# Arrange
	var r := await _screen()
	var gs: GameScreen = r[1]
	assert_bool(gs.menu.game_menu.visible).is_false()
	# Act
	gs.overlays.overlay.cog.pressed.emit()
	await await_idle_frame()
	# Assert: the menu Escape opens, with Return to menu (leaving the series) in it.
	assert_bool(gs.menu.game_menu.visible).is_true()
	assert_bool((gs.menu.items["return"] as Control).visible).is_true()
	gs.menu.close_menu()


## P16: the menu opens under the cog (right edges aligned, just below it), not under the field's Menu button.
func test_p16_the_menu_opens_under_the_cog() -> void:
	# Arrange
	var r := await _screen()
	var gs: GameScreen = r[1]
	var cog: Control = gs.overlays.overlay.cog
	# Act
	cog.pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	# Assert
	var m := gs.menu.game_menu.get_global_rect()
	var c := cog.get_global_rect()
	assert_float(absf(m.end.x - c.end.x)).is_less_equal(2.0)
	assert_float(m.position.y).is_greater_equal(c.end.y)
	assert_float(m.position.y - c.end.y).is_less_equal(16.0)
	gs.menu.close_menu()

func test_p2_draft_titles_have_no_eyebrow() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	# Assert: the offer
	var head := _find(gs, "PageHeader") as Control
	assert_object(head.find_child("Eyebrow", true, false)).is_null()
	assert_bool(_texts(gs.overlays.overlay_box).any(func(t): return String(t).to_upper().contains("SERIES DRAFT"))).is_false()
	# Act: Your Deck
	await _complete(host, gs)
	# Assert
	head = _find(gs, "PageHeader") as Control
	assert_object(head.find_child("Eyebrow", true, false)).is_null()
	assert_bool(_texts(gs.overlays.overlay_box).any(func(t): return String(t).to_upper().contains("DRAFT COMPLETE"))).is_false()


# ---------------------------------------------------------------- P8

func test_p8_no_claim_button_and_a_claimed_card_is_drafted() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	var offer := _find(gs, "Offer") as SpoilsOffer
	var id := int((offer.cards[2] as CardWidget).view["id"])
	assert_object(_find(gs, "ClaimCard")).is_null()
	# Act: the offer's claim signal (a left click on the card)
	offer.card_claimed.emit(2)
	# Assert
	assert_array(host.series.draft[0]["picked"]).is_equal([id])


# ---------------------------------------------------------------- P5 / P6

func test_p5_your_draft_shows_a_small_card_per_copy() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	# Act
	host.handle(0, {"t": "draft_pick", "index": 0})
	for i in 3:
		await await_idle_frame()
	# Assert: owner, 8 Dec 2026 - no basic unit is chosen yet, so only the drafted card is a tile.
	var grid := _find(gs, "YourDraft") as DeckCardGrid
	assert_object(grid).is_not_null()
	assert_int(grid.tiles().size()).is_equal(1)
	# Act: choose the basic unit.
	host.handle(0, DraftHelper.default_basic_cmd())
	for i in 3:
		await await_idle_frame()
	gs.overlays.refresh()
	# Assert: the drafted card and the basic unit's copies, as tiles
	grid = _find(gs, "YourDraft") as DeckCardGrid
	assert_object(grid).is_not_null()
	var dr: Dictionary = gs.view["draft"]
	assert_int(grid.tiles().size()).is_equal(1 + int(dr["basic_copies"]))
	assert_int(grid.tiles_of(int(dr["picked"][0]["id"])).size()).is_equal(1)
	assert_object(grid.preview).is_not_null()


func test_p6_no_score_on_the_draft_but_scores_on_the_rewards() -> void:
	# Arrange
	var r := await _screen()
	var gs: GameScreen = r[1]
	var sp := _find(gs, "SeriesPanel") as SeriesPanel
	# Assert: the pre-series draft
	for row in sp.players:
		assert_bool((row as SeriesPlayerRow).score_label.visible).is_false()
	# Arrange: a starter series at its rewards after game 1
	var r2 := await _screen("starter")
	var host2: LocalHost = r2[0]
	var gs2: GameScreen = r2[1]
	host2.handle(0, {"t": "pick_starter", "index": 0})
	host2.handle(1, {"t": "pick_starter", "index": 1})
	host2.handle(1, {"t": "concede"})
	for i in 4:
		await await_idle_frame()
	gs2.skip_effects()
	await await_idle_frame()
	gs2.overlays.refresh()
	# Assert: the rewards keep the score
	assert_str(String(gs2.view["stage"])).is_equal(Series.STAGE_REWARDS)
	var sp2 := gs2.overlays.overlay_box.find_child("SeriesPanel", true, false) as SeriesPanel
	assert_object(sp2).is_not_null()
	for row in sp2.players:
		assert_bool((row as SeriesPlayerRow).score_label.visible).is_true()
	assert_bool(gs2.overlays.overlay.cog.is_visible_in_tree()).is_true()


# ---------------------------------------------------------------- P9 / P10 / P17

func test_p9_change_basic_units_only_from_your_deck() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	assert_object(_find(gs, "BasicChip")).is_null()
	assert_object(_find(gs, "BasicChange")).is_null()
	await _complete(host, gs)
	assert_object(_find(gs, "BasicChip")).is_null()
	# Owner, 8 Dec 2026: no basic unit is chosen yet - an empty slot and Choose, no Change, and the deck
	# cannot be confirmed.
	assert_object(_find(gs, "BasicSlot")).is_not_null()
	assert_object(_find(gs, "ChangeBasicComplete")).is_null()
	assert_bool((_find(gs, "ConfirmSelections") as BaseButton).disabled).is_true()
	# Act: Your Deck's Choose
	(_find(gs, "ChooseBasic") as BaseButton).pressed.emit()
	await await_idle_frame()
	# Assert: Choose a basic unit, with Back to Your Deck
	assert_object(_find(gs, "BasicChange")).is_not_null()
	assert_str((_find(gs, "BasicChange") as GiltButton).text).is_equal("Choose")
	(_find(gs, "BasicBack") as BaseButton).pressed.emit()
	await await_idle_frame()
	assert_object(_find(gs, "DraftComplete")).is_not_null()
	# Arrange: a basic unit is chosen.
	host.handle(0, DraftHelper.default_basic_cmd())
	for i in 3:
		await await_idle_frame()
	gs.overlays.refresh()
	assert_bool((_find(gs, "ConfirmSelections") as BaseButton).disabled).is_false()
	# Act: Your Deck's Change
	(_find(gs, "ChangeBasicComplete") as BaseButton).pressed.emit()
	await await_idle_frame()
	# Assert: Change basic units, with Back to Your Deck
	assert_object(_find(gs, "BasicChange")).is_not_null()
	assert_str((_find(gs, "BasicChange") as GiltButton).text).is_equal("Change")
	(_find(gs, "BasicBack") as BaseButton).pressed.emit()
	await await_idle_frame()
	assert_object(_find(gs, "DraftComplete")).is_not_null()


func test_p10_bonus_offer_opens_from_your_deck_and_back_returns() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	await _complete(host, gs)
	var opts: Array = gs.view["draft"].get("bonus_options", [])
	assert_array(opts).is_not_empty()
	# Assert: Your Deck first, no bonus offer by itself
	assert_object(_find(gs, "BonusOffer")).is_null()
	assert_object(_find(gs, "DraftComplete")).is_not_null()
	# Act: Add bonus card
	(_find(gs, "AddBonus") as BaseButton).pressed.emit()
	await await_idle_frame()
	# Assert: the offer, with Back (no Skip) styled as Change basic units' Back
	assert_object(_find(gs, "BonusOffer")).is_not_null()
	assert_object(_find(gs, "SkipBonus")).is_null()
	var back := _find(gs, "BonusBack") as GiltButton
	assert_str(back.text).is_equal("Back")
	assert_str(back.kind).is_equal("secondary")
	# Act: Back
	back.pressed.emit()
	await await_idle_frame()
	assert_object(_find(gs, "BonusOffer")).is_null()
	assert_object(_find(gs, "DraftComplete")).is_not_null()
	assert_int(int(host.series.draft[0].get("bonus", -1))).is_equal(-1)
	# Act: the slot opens it again; a claimed card is the bonus
	(_find(gs, "BonusSlot") as DeckSelectView.BonusSlot).pressed.emit()
	await await_idle_frame()
	(_find(gs, "BonusOffer") as SpoilsOffer).card_claimed.emit(0)
	for i in 3:
		await await_idle_frame()
	# Assert
	assert_int(int(host.series.draft[0].get("bonus", -1))).is_equal(int(opts[0]))
	assert_object(_find(gs, "DraftComplete")).is_not_null()
	assert_object(_find(gs, "RemoveBonus")).is_not_null()


func test_p17_p19_your_deck_groups_main_and_extra_without_tags() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	# Act
	await _complete(host, gs)
	# Assert: owner, 8 Dec 2026: the deck is in the right panel (Your draft), grouped Main / Extra, as while drafting;
	# the centre pane holds the basic unit and the bonus card, and no tags or counts.
	var pane := _find(gs, "DraftComplete") as Control
	var grid := _find(gs, "YourDraft") as DeckCardGrid
	assert_object(grid).is_not_null()
	assert_object(grid.header("main")).is_not_null()
	if grid.sections.has("extra") and grid.total("extra") > 0:
		assert_str(grid.header("extra").title.text).is_equal("EXTRA DECK")
	assert_object(pane.find_child("MainDeck", true, false)).is_null()
	assert_object(pane.find_child("DraftedCounts", true, false)).is_null()
	assert_array(pane.find_children("*", "GiltTag", true, false)).is_empty()


# ---------------------------------------------------------------- P18

func test_p18_locked_in_wait_shows_the_whole_deck_with_readable_cards() -> void:
	# Arrange
	var r := await _screen()
	var host: LocalHost = r[0]
	var gs: GameScreen = r[1]
	await _complete(host, gs)
	# Act
	host.handle(0, DraftHelper.default_basic_cmd())      # owner, 8 Dec 2026: the basic is chosen first
	host.handle(0, {"t": "draft_confirm"})
	for i in 4:
		await await_idle_frame()
	# Assert
	var wait := _find(gs, "DraftWait") as Control
	assert_object(wait).is_not_null()
	var sc := wait.find_child("DeckGrid", true, false) as ScrollContainer
	assert_object(sc).is_not_null()
	var cards := wait.find_children("*", "CardWidget", true, false)
	# One card per copy (O12, 7 Dec 2026), every copy of the deck.
	assert_int(cards.size()).is_equal((gs.view["deck"] as Array).size())
	# G8 (7 Dec 2026): never smaller than the readable card; a deck too big for the page scrolls.
	assert_float((cards[0] as Control).size.x).is_greater_equal(CardBrowser.READABLE_W)
	assert_object(wait.find_child("MainDeck", true, false)).is_not_null()
	var sp := _find(gs, "SeriesPanel") as SeriesPanel
	for row in sp.players:
		assert_bool((row as SeriesPlayerRow).score_label.visible).is_false()
